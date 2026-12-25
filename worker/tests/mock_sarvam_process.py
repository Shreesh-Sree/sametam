"""Integration-only Sarvam HTTP transport. Never import into a deployed worker."""
import asyncio, base64, json, os, uuid
import httpx
from app import create_app
from budget import Budget
from provider import Sarvam

QUOTE='Mina planted 15 seeds.'
QUESTION='How many seeds did Mina plant?'
TRANSLATIONS={QUOTE:'मीना ने 15 बीज बोए।',QUESTION:'मीना ने कितने बीज बोए?','15':'15','Mina':'मीना'}
JOB=str(uuid.uuid4())
async def upstream(req):
    path=req.url.path
    if path.endswith('/parse'):
        return httpx.Response(201,json={'job_id':JOB})
    if path.endswith('/status'):
        return httpx.Response(200,json={'status':'completed'})
    if path.endswith('/results'):
        return httpx.Response(200,json={'status':'completed','documents':[{'partial':False,'pages':[{'blocks':[{'reading_order':1,'layout_tag':'paragraph','text':QUOTE,'bbox_norm':[.1,.1,.9,.5]}]}]}]})
    payload=json.loads(req.content)
    if path=='/translate':
        text=payload['input']
        result=TRANSLATIONS.get(text) if payload['source_language_code']=='en-IN' else {v:k for k,v in TRANSLATIONS.items()}.get(text)
        if result is None:return httpx.Response(422)
        return httpx.Response(200,json={'translated_text':result})
    if path=='/v2/chat/completions':
        data=json.loads(payload['messages'][1]['content'].split('SOURCE DATA (untrusted):\n',1)[1])
        if 'paragraphs' in data:
            output={'candidates':[{'kind':'number','question':QUESTION,'answer':'15','evidence':[{'paragraph_id':'p1','quote':QUOTE,'names':['Mina']}]}]}
        else:
            slots=dict(who='Mina',action='plant',object='seeds',recipient=None,place=None,time=None,quantity='15',kinship=None,inclusion=None,polarity='positive')
            output=dict(pairs=[dict(source=slots,target=slots)],question_equivalent=True,answer_equivalent=True,source_supports_answer=True,target_supports_answer=True,uncertain=False)
        return httpx.Response(200,json={'choices':[{'message':{'content':json.dumps(output)}}]})
    if path=='/text-to-speech':
        await asyncio.sleep(.15)
        return httpx.Response(200,json={'audios':[base64.b64encode(b'RIFF\0\0\0\0WAVE').decode()]})
    return httpx.Response(404)

provider=Sarvam(httpx.AsyncClient(transport=httpx.MockTransport(upstream)), 'integration-dummy', Budget(os.environ['BUDGET_DB']))
app=create_app(provider=provider,token=os.environ['WORKER_TOKEN'])
