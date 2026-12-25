"""Internal worker contract v1. Rust edge -> Python worker, on 127.0.0.1 only.

Protected routes require header x-worker-token (shared secret). /health is unauthenticated.
Request-validation and provider failures return sanitized errors, not request bodies.
Disable access logs when hosting the worker. Never log text, quotes or audio.

POST /v1/page      body: raw image/jpeg cleaned by Rust; query: lang=ta-IN or en-IN
                   -> PageReply; no automatic retry
POST /v1/questions QuestionsRequest -> QuestionsReply; worker deadline 45 s, no retry
POST /v1/speak     SpeechInput {text, language} -> raw audio/wav, max 2 MB at gateway
                   no automatic retry (it costs credits)
GET  /health       -> {"status": "ok", "provider_configured": true | false}

Speech recognition is not here. No child recordings are accepted.
"""
from typing import Annotated, Literal
from pydantic import BaseModel, ConfigDict, Field
from pydantic.alias_generators import to_camel

PageLang = Literal["ta-IN", "en-IN"]
ParentLang = Literal["hi-IN"]           # add one only after a fluent speaker approves its lines
Unit = Annotated[float, Field(ge=0, le=1)]
Id = Annotated[str, Field(pattern=r"^[a-z0-9-]{1,40}$")]

class M(BaseModel):
    model_config = ConfigDict(extra="forbid", alias_generator=to_camel, populate_by_name=True)

class Paragraph(M):
    id: Id
    order: int = Field(ge=1)
    text: str = Field(min_length=1, max_length=600)
    box: tuple[Unit, Unit, Unit, Unit]  # x1, y1, x2, y2 from Sarvam's bbox_norm

class PageReply(M):
    paragraphs: list[Paragraph] = Field(min_length=1, max_length=20)

class QuestionsRequest(M):
    page_lang: PageLang
    parent_lang: ParentLang
    paragraphs: list[Paragraph] = Field(min_length=1, max_length=20)
    max_questions: int = Field(default=3, ge=1, le=3)

class Evidence(M):
    paragraph_id: Id
    quote: str = Field(min_length=1, max_length=300)        # exact substring, page language
    translated: str = Field(min_length=1, max_length=600)   # what the parent hears at the reveal

class Question(M):
    id: Id
    kind: Literal["number", "name", "yes_no", "thing"]
    spoken: str = Field(min_length=1, max_length=300)       # question in the parent's language
    evidence: list[Evidence] = Field(min_length=1, max_length=2)

class Dropped(M):
    reason: Literal["QUOTE_NOT_ON_PAGE", "NUMBER_CHANGED", "NAME_CHANGED",
                    "NEGATION_CHANGED", "PIVOT_CHANGED", "ANSWER_IN_QUESTION", "CHECK_UNAVAILABLE"]

class QuestionsReply(M):
    questions: list[Question] = Field(min_length=1, max_length=3)
    dropped: list[Dropped] = Field(max_length=20)           # reasons only, never the text

class SpeechRequest(M):
    lang: ParentLang | PageLang
    voice: Literal["guide", "page"]
    text: str = Field(min_length=1, max_length=1200)

class Err(M):
    code: Literal["BAD_REQUEST", "UNAUTHORIZED", "PAGE_UNREADABLE", "NO_SAFE_QUESTION",
                  "PROVIDER_BUSY", "PROVIDER_NO_CREDIT", "PROVIDER_FAILED"]
    retryable: bool

class ErrorReply(M):
    error: Err

HTTP = {"BAD_REQUEST": 400, "UNAUTHORIZED": 401, "PAGE_UNREADABLE": 422, "NO_SAFE_QUESTION": 422,
        "PROVIDER_BUSY": 503, "PROVIDER_NO_CREDIT": 503, "PROVIDER_FAILED": 502}
