"""Untrusted proposals: free checks, independent translations, direct structured semantic veto."""
from __future__ import annotations
import asyncio
import unicodedata
from provider import numbers, normalize, has_negation, ProviderError
from contract import QuestionsReply, QuestionsRequest, Question, Evidence, Dropped

FIELDS=frozenset({'who','action','object','recipient','place','time','quantity','kinship','inclusion','polarity'})
AUDIT_FLAGS=frozenset({'question_equivalent','answer_equivalent','source_supports_answer','target_supports_answer','uncertain'})

def whole_anchor(needle: str, text: str) -> bool:
    needle,text=normalize(needle),normalize(text)
    if not needle:return False
    def word(c):return c.isalnum() or unicodedata.category(c).startswith('M') or c=='_'
    offset=0
    while (i:=text.find(needle,offset))>=0:
        j=i+len(needle)
        if (i==0 or not word(text[i-1])) and (j==len(text) or not word(text[j])):
            return True
        offset=i+1
    return False

def ordered_pivot_match(left: str, right: str) -> bool:
    """Legacy comparison retained for adversarial regression tests; no longer a release gate."""
    return ' '.join(normalize(left).split()) == ' '.join(normalize(right).split())

def semantic_audit_clear(value, count: int) -> bool:
    if not isinstance(value,dict) or set(value)!=AUDIT_FLAGS|{'pairs'}:return False
    if any(value[k] is not True for k in AUDIT_FLAGS-{'uncertain'}) or value['uncertain'] is not False:return False
    pairs=value['pairs']
    if not isinstance(pairs,list) or len(pairs)!=count:return False
    for pair in pairs:
        if not isinstance(pair,dict) or set(pair)!={'source','target'}:return False
        left,right=pair['source'],pair['target']
        if not all(isinstance(x,dict) and set(x)==FIELDS for x in (left,right)):return False
        if any(v is not None and (not isinstance(v,str) or not v.strip() or len(v)>200) for side in (left,right) for v in side.values()):return False
        if not left['action'] or not left['who'] or not left['polarity']:return False
        if any((normalize(left[k]) if left[k] is not None else None)!=(normalize(right[k]) if right[k] is not None else None) for k in FIELDS):return False
    return True

def known_distinction_lost(source: str,target: str,source_lang:str,target_lang:str)->bool:
    # Narrow veto for known Tamil/Hindi distinctions; never treats absence as proof.
    if (source_lang,target_lang)!=('ta-IN','hi-IN'):return False
    return any(a in source and any(b in target for b in wrong) for a,wrong in [
        ('மாமா',('चाचा','ताऊ')),('அக்கா',('छोटी बहन',)),('தங்கை',('बड़ी बहन',)),
        ('நாங்கள்',('तुम भी','आप भी','तुम्हारे सहित','आपके साथ हम सब')),
    ])

async def check_candidate(provider, candidate, request: QuestionsRequest, index:int):
    paragraphs={p.id:p.text for p in request.paragraphs}
    kind=candidate.get('kind');question=candidate.get('question');answer=candidate.get('answer');items=candidate.get('evidence')
    # yes/no disabled for live questions until entailment evaluation is validated.
    if kind not in {'number','name','thing'} or not isinstance(question,str) or not isinstance(answer,str) or not answer.strip() or not isinstance(items,list) or not 1<=len(items)<=2:return 'CHECK_UNAVAILABLE'
    if not 0<len(question)<=300 or len(answer)>150 or whole_anchor(answer,question):return 'ANSWER_IN_QUESTION'
    prepared=[];has_answer=False
    for item in items:
        if not isinstance(item,dict):return 'QUOTE_NOT_ON_PAGE'
        pid=item.get('paragraph_id');quote=item.get('quote');names=item.get('names',[])
        if not isinstance(pid,str) or not isinstance(quote,str) or not 0<len(quote)<=300 or quote not in paragraphs.get(pid,''):return 'QUOTE_NOT_ON_PAGE'
        has_answer |= whole_anchor(answer,quote)
        if not isinstance(names,list) or len(names)>2 or any(not isinstance(n,str) or not n or not whole_anchor(n,quote) for n in names):return 'NAME_CHANGED'
        prepared.append((pid,quote,names))
    # Every structural veto runs before any paid translation.
    if not has_answer:return 'QUOTE_NOT_ON_PAGE'
    cache={};sem=asyncio.Semaphore(3)
    async def translate(text,source,target,independent=False):
        if source==target:return text
        key=(text,source,target,independent)
        if key in cache:return await asyncio.shield(cache[key])
        async def call():
            async with sem:return await provider.translate(text,source,target,independent=independent)
        task=cache[key]=asyncio.create_task(call())
        return await asyncio.shield(task)
    async def pivot(text,language):return await translate(text,language,'en-IN',True)
    async def compare(original,translated,names):
        left,right=await asyncio.gather(pivot(original,request.page_lang),pivot(translated,request.parent_lang))
        if numbers(left,'en-IN')!=numbers(right,'en-IN'):return 'NUMBER_CHANGED'
        if has_negation(left,'en-IN')!=has_negation(right,'en-IN'):return 'NEGATION_CHANGED'
        if known_distinction_lost(original,translated,request.page_lang,request.parent_lang):return 'PIVOT_CHANGED'
        for name in names:
            name_en=await pivot(name,request.page_lang)
            if not whole_anchor(name_en,left) or not whole_anchor(name_en,right):return 'NAME_CHANGED'
        return None
    try:
        checked=[];pairs=[]
        for pid,quote,names in prepared:
            translated=await translate(quote,request.page_lang,request.parent_lang)
            reason=await compare(quote,translated,names)
            if reason:return reason
            checked.append(Evidence(paragraph_id=pid,quote=quote,translated=translated))
            pairs.append({'original':quote,'translated':translated})
        spoken,answer_parent=await asyncio.gather(translate(question,request.page_lang,request.parent_lang),translate(answer,request.page_lang,request.parent_lang))
        if whole_anchor(answer_parent,spoken):return 'ANSWER_IN_QUESTION'
        for a,b in [(question,spoken),(answer,answer_parent)]:
            reason=await compare(a,b,[])
            if reason:return reason
        audit=await provider.semantic_veto(request.page_lang,request.parent_lang,pairs,question,answer,spoken,answer_parent)
        if not semantic_audit_clear(audit,len(pairs)):return 'PIVOT_CHANGED'
        return Question(id=f'q{index}',kind=kind,spoken=spoken,evidence=checked)
    finally:
        # Do not let translation tasks continue if the request is cancelled/deadlines expire.
        for task in cache.values():
            if not task.done():task.cancel()
        if cache:await asyncio.gather(*cache.values(),return_exceptions=True)

async def questions(provider,request:QuestionsRequest)->QuestionsReply:
    raw=await provider.propose([p.model_dump() for p in request.paragraphs],request.page_lang,request.max_questions)
    accepted=[];dropped=[]
    for i,candidate in enumerate(raw,1):
        if not isinstance(candidate,dict):dropped.append(Dropped(reason='CHECK_UNAVAILABLE'));continue
        try:checked=await check_candidate(provider,candidate,request,i)
        except (ProviderError,ValueError,TypeError,AttributeError,KeyError):checked='CHECK_UNAVAILABLE'
        if isinstance(checked,str):dropped.append(Dropped(reason=checked))
        else:accepted.append(checked)
    if not accepted:raise ProviderError('no_safe_question')
    return QuestionsReply(questions=accepted,dropped=dropped)
