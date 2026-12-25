from fastapi.testclient import TestClient
from app import create_app

class Mock:
    async def speak(self,text,lang): return b'RIFF\x00\x00\x00\x00WAVE'
    async def translate(self,text,source,target,*,independent=False):
        return 'Meena did not plant 15 seeds.' if independent else 'मीना ने १५ बीज नहीं बोए।'

TOKEN={'x-worker-token':'test-only'}
def test_auth_and_no_recording():
    with TestClient(create_app(Mock(),'test-only')) as c:
        assert c.post('/v1/speak',json={'text':'hello','language':'en-IN'}).status_code==403
        assert c.post('/v1/recording',headers=TOKEN,json={'audio':'never'}).status_code==404
        assert c.get('/openapi.json',headers=TOKEN).status_code==404

def test_validation_does_not_echo_input():
    with TestClient(create_app(Mock(),'test-only')) as c:
        r=c.post('/v1/speak',headers=TOKEN,json={'text':'private secret example','language':'bad'})
        assert r.status_code==422 and 'private secret' not in r.text

def test_verify_rejects_unanchored():
    with TestClient(create_app(Mock(),'test-only')) as c:
        d={'paragraph':'Meena planted 15 seeds.','text':'Meena planted 50 seeds.','question':'How many?','source_names':['Meena'],'source':'en-IN','target':'hi-IN'}
        r=c.post('/v1/verify-translation',headers=TOKEN,json=d)
        assert r.json()['status']=='abstain'

def test_verify_checks_and_speak():
    with TestClient(create_app(Mock(),'test-only')) as c:
        text='Meena did not plant 15 seeds.'
        d={'paragraph':text,'text':text,'question':'How many?','source_names':['Meena'],'source':'en-IN','target':'hi-IN'}
        r=c.post('/v1/verify-translation',headers=TOKEN,json=d)
        assert r.json()['status']=='screen_pass'
        r=c.post('/v1/speak',headers=TOKEN,json={'text':'hello','language':'en-IN'})
        assert r.headers['cache-control']=='no-store' and r.content.startswith(b'RIFF')
