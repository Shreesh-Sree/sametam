import asyncio
import pytest
from contract import QuestionsRequest
from questions import questions
from provider import ProviderError, parse_blocks

REQ=QuestionsRequest(page_lang='en-IN',parent_lang='hi-IN',paragraphs=[{'id':'p1','order':1,'text':'Mina did not plant 15 seeds.','box':[.1,.1,.9,.2]}])
class Mock:
    def __init__(self, mutation=None):self.mutation=mutation
    async def semantic_veto(self,source,target,pairs,question,answer,spoken,translated_answer):
        slots=dict(who='Mina',action='plant',object='seeds',recipient=None,place=None,time=None,quantity='15',kinship=None,inclusion=None,polarity='negative')
        return dict(pairs=[dict(source=slots,target=slots) for _ in pairs],question_equivalent=True,answer_equivalent=True,source_supports_answer=True,target_supports_answer=True,uncertain=False)
    async def propose(self,paragraphs,language,limit):
        return [{'kind':'number','question':'How many seeds did Mina not plant?','answer':'15','evidence':[{'paragraph_id':'p1','quote':'Mina did not plant 15 seeds.' if self.mutation!='quote' else 'Mina planted 50 seeds.','names':['Mina']}]}]
    async def translate(self,text,source,target,*,independent=False):
        if source=='hi-IN' and target=='en-IN':return {'मीना ने 15 बीज नहीं बोए।':'Mina did not plant 15 seeds.','मीना ने 50 बीज नहीं बोए।':'Mina did not plant 50 seeds.','मीना ने 15 बीज बोए।':'Mina planted 15 seeds.','रीना ने 15 बीज नहीं बोए।':'Rina did not plant 15 seeds.','मीना ने कितने बीज नहीं बोए?':'How many seeds did Mina not plant?','15':'15'}[text]
        if text=='Mina did not plant 15 seeds.':return {'number':'मीना ने 50 बीज नहीं बोए।','negation':'मीना ने 15 बीज बोए।','name':'रीना ने 15 बीज नहीं बोए।'}.get(self.mutation,'मीना ने 15 बीज नहीं बोए।')
        if text=='15':return '15'
        return 'मीना ने कितने बीज नहीं बोए?'

def test_safe_question():
    result=asyncio.run(questions(Mock(),REQ));assert len(result.questions)==1 and not result.dropped
@pytest.mark.parametrize('mutation',['number','negation','name','quote'])
def test_mutated_questions_fail_closed(mutation):
    with pytest.raises(ProviderError,match='no_safe_question'):asyncio.run(questions(Mock(mutation),REQ))
def test_ocr_rejects_unreadable_and_inverted_box():
    base={'status':'completed','documents':[{'partial':False,'pages':[{'blocks':[{'reading_order':1,'text':'A short story.','layout_tag':'paragraph','bbox_norm':[.1,.1,.9,.9]}]}]}]}
    assert parse_blocks(base)[0]['text']=='A short story.'
    base['documents'][0]['pages'][0]['blocks'][0]['bbox_norm']=[.9,.1,.1,.9]
    with pytest.raises(ProviderError):parse_blocks(base)

@pytest.mark.parametrize('left,right',[
    ('Mina found the goat.','The goat found Mina.'),
    ('Mina gave Ravi 15 seeds.','Ravi gave Mina 15 seeds.'),
    ('Mina saw the goat by the tree.','Mina saw the goat by the pond.'),
    ('Mina fed the goat yesterday.','Mina fed the goat tomorrow.'),
    ('Mina found a blue book.','Mina found a red book.'),
])
def test_ordered_pivot_blocks_semantic_changes(left,right):
    from questions import ordered_pivot_match
    assert not ordered_pivot_match(left,right)
    assert ordered_pivot_match(left,left)

def test_numeric_word_and_unicode_contractions():
    from provider import numbers,has_negation
    assert numbers('six goats','en-IN') != numbers('nine goats','en-IN')
    assert has_negation('does not work','en-IN')
    assert has_negation('doesn’t work','en-IN')
    assert has_negation("didn't work",'en-IN')

def test_exact_answer_is_whole_word():
    from questions import whole_anchor
    assert not whole_anchor('no','notebook')
    assert whole_anchor('no','No, it did not.')
    assert whole_anchor('15','Mina had 15 seeds.')
    assert not whole_anchor('15','150 seeds')

def test_semantic_schema_rejects_collapse_and_uncertainty():
    from questions import semantic_audit_clear,known_distinction_lost
    slots=dict(who='Meena',action='find',object='goat',recipient=None,place='river',time='morning',quantity=None,kinship=None,inclusion=None,polarity='positive')
    good=dict(pairs=[dict(source=slots,target=dict(slots))],question_equivalent=True,answer_equivalent=True,source_supports_answer=True,target_supports_answer=True,uncertain=False)
    assert semantic_audit_clear(good,1)
    for key,replacement in [('who','goat'),('action','lose'),('place','pond'),('time','night'),('kinship','paternal uncle'),('inclusion','inclusive')]:
        bad={**good,'pairs':[{'source':slots,'target':{**slots,key:replacement}}]}
        assert not semantic_audit_clear(bad,1)
    assert not semantic_audit_clear({**good,'uncertain':True},1)
    assert not semantic_audit_clear({**good,'source_supports_answer':False},1)
    assert known_distinction_lost('மாமா மீனாவுக்கு விதை கொடுத்தார்','चाचा ने मीना को बीज दिया।','ta-IN','hi-IN')
    assert known_distinction_lost('அக்கா பழம் கொடுத்தாள்','छोटी बहन ने फल दिया।','ta-IN','hi-IN')
    assert known_distinction_lost('நாங்கள் காட்டிற்குச் சென்றோம்','हम सब, तुम भी, जंगल गए।','ta-IN','hi-IN')

def test_free_anchor_validation_no_translations():
    class Invalid(Mock):
        async def propose(self,*_):
            return [{'kind':'thing','question':'What did Mina plant?','answer':'apple','evidence':[{'paragraph_id':'p1','quote':'Mina did not plant 15 seeds.','names':['Mina']}]}]
        async def translate(self,*_,**__):raise AssertionError('paid translation must never start')
    with pytest.raises(ProviderError,match='no_safe_question'):asyncio.run(questions(Invalid(),REQ))
