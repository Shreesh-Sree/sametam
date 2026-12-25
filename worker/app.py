"""Internal-only service. Run on a private interface; never expose to public clients."""
from __future__ import annotations
import asyncio
import base64
import os
import secrets
from time import monotonic
from contextlib import asynccontextmanager
import httpx
from fastapi import FastAPI, Header, HTTPException, Request, Query
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse, Response
from pydantic import BaseModel, ConfigDict, Field, field_validator
from budget import Budget
from contract import QuestionsRequest, PageReply
from questions import questions
from provider import PAID_DEADLINE, LANGUAGES, ProviderError, Sarvam, Evidence, check_roundtrip, numbers, has_negation, NEGATIONS

class Strict(BaseModel):
    model_config = ConfigDict(extra='forbid')

class SpeechInput(Strict):
    text: str = Field(min_length=1,max_length=1000)
    language: str
    @field_validator('language')
    @classmethod
    def lang(cls, v):
        if v not in LANGUAGES: raise ValueError('unsupported_language')
        return v

class TranslateInput(Strict):
    text: str = Field(min_length=1,max_length=1000)
    source: str
    target: str
    @field_validator('source','target')
    @classmethod
    def lang(cls, v):
        if v not in LANGUAGES: raise ValueError('unsupported_language')
        return v

class VerifyInput(TranslateInput):
    paragraph: str = Field(min_length=1,max_length=4000)
    question: str = Field(min_length=1,max_length=300)
    source_names: list[str] = Field(max_length=12)


def create_app(provider=None, token: str|None=None) -> FastAPI:
    @asynccontextmanager
    async def lifespan(app):
        app.state.token=token or os.environ.get('WORKER_TOKEN','')
        app.state.provider=provider
        app.state.sem=asyncio.Semaphore(4)
        async with httpx.AsyncClient(timeout=httpx.Timeout(20,connect=5),follow_redirects=False) as client:
            if provider is None and os.environ.get('SARVAM_API_KEY') and os.environ.get('BUDGET_DB'):
                app.state.provider=Sarvam(client,os.environ['SARVAM_API_KEY'],Budget(os.environ['BUDGET_DB']),os.environ.get('SARVAM_TTS_MODEL','bulbul:v3'))
            yield
    app=FastAPI(title='Reading worker',docs_url=None,redoc_url=None,openapi_url=None,lifespan=lifespan)
    @app.exception_handler(RequestValidationError)
    async def invalid(_:Request,__:RequestValidationError):
        return JSONResponse({'error':'invalid_request'},status_code=422,headers={'Cache-Control':'no-store'})
    @app.exception_handler(ProviderError)
    async def provider_error(_:Request,exc:ProviderError):
        return JSONResponse({'error':'provider_unavailable'},status_code=502,headers={'Cache-Control':'no-store'})
    @app.middleware('http')
    async def guard(req:Request,call_next):
        if req.url.path!='/health':
            supplied=req.headers.get('x-worker-token','')
            configured=app.state.token
            if not configured or not secrets.compare_digest(supplied.encode(),configured.encode()):
                return JSONResponse({'error':'forbidden'},status_code=403)
            if req.method=='POST':
                try: size=int(req.headers.get('content-length','-1'))
                except ValueError: size=-1
                limit=4_000_000 if req.url.path=='/v1/page' else 32768
                if not 0<size<=limit: return JSONResponse({'error':'body_limit'},status_code=413)
        out=await call_next(req)
        out.headers['Cache-Control']='no-store'
        return out
    def get_provider():
        if app.state.provider is None: raise HTTPException(status_code=503,detail='provider_not_configured')
        return app.state.provider
    @app.get('/health')
    async def health(): return {'status':'ok','provider_configured':app.state.provider is not None}
    @app.post('/v1/page')
    async def page(req:Request,lang:str=Query(pattern='^(ta-IN|en-IN)$')):
        if req.headers.get('content-type')!='image/jpeg': raise HTTPException(415,detail='unsupported_image')
        image=bytearray()
        async for chunk in req.stream():
            if len(image)+len(chunk)>4_000_000: raise HTTPException(413,detail='body_limit')
            image.extend(chunk)
        p=get_provider()
        async with app.state.sem:
            result=await p.parse_page(bytes(image),lang)
        return PageReply(paragraphs=result)
    @app.post('/v1/questions')
    async def propose_questions(data:QuestionsRequest):
        p=get_provider()
        deadline=PAID_DEADLINE.set(monotonic()+45)
        try:
            async with asyncio.timeout(45):
                async with app.state.sem:
                    return await questions(p,data)
        except TimeoutError:
            raise ProviderError("request_deadline") from None
        finally:
            PAID_DEADLINE.reset(deadline)
    @app.post('/v1/speak')
    async def speak(data:SpeechInput):
        p=get_provider()
        async with app.state.sem:
            audio=await p.speak(data.text,data.language)
        return Response(audio,media_type='audio/wav')
    @app.post('/v1/translate')
    async def translate(data:TranslateInput):
        p=get_provider()
        async with app.state.sem:
            return {'text':await p.translate(data.text,data.source,data.target)}
    @app.post('/v1/verify-translation')
    async def verify(data:VerifyInput):
        if data.source not in NEGATIONS or data.text not in data.paragraph:
            return {'status':'abstain','reason':'unsupported_or_unanchored'}
        if any(not name or name not in data.text for name in data.source_names):
            return {'status':'abstain','reason':'invalid_name_anchor'}
        fact=Evidence(data.paragraph,data.text,data.question,tuple(numbers(data.text,data.source).elements()),tuple(data.source_names),has_negation(data.text,data.source))
        p=get_provider()
        async with app.state.sem:
            translated=await p.translate(data.text,data.source,data.target)
            back=await p.translate(translated,data.target,data.source,independent=True)
        if not check_roundtrip(fact,back,data.source):
            return {'status':'abstain','reason':'roundtrip_screen_failed'}
        return {'status':'screen_pass','text':translated,'back_translation':back,'limitations':'numeric, name and negation checks only; not semantic proof'}
    return app

app=create_app()
