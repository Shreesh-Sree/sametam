"""Run against separate Rust and FastAPI processes, mocking only upstream Sarvam HTTP."""
import argparse, concurrent.futures, os, socket, sqlite3, struct, subprocess, sys, tempfile, time, uuid,zlib
from pathlib import Path
import httpx
from budget import Budget
TOKEN='integration-only-token-long-enough'
CODE='private-integration-code'
def free_port():
    with socket.socket() as s:
        s.bind(('127.0.0.1',0));return s.getsockname()[1]
def png():
    def chunk(tag,val):return struct.pack('>I',len(val))+tag+val+struct.pack('>I',zlib.crc32(tag+val)&0xffffffff)
    return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',32,32,8,2,0,0,0))+chunk(b'IDAT',zlib.compress((b'\x00'+b'\xff'*96)*32))+chunk(b'IEND',b'')
def wait_ready(url):
    for _ in range(100):
        try:
            if httpx.get(url+'/health',timeout=.2,trust_env=False).status_code==200:return
        except httpx.HTTPError:pass
        time.sleep(.05)
    raise RuntimeError('service not ready')
def run(bin, audio_dir=None):
    worker=Path(__file__).resolve().parents[1]
    sys.path.insert(0,str(worker.parent/'scripts'))
    from serve_sample import fixture_audio_directory
    # Default is always source-only; exercise local clips only when explicitly requested.
    if audio_dir is not None:
        audio_dir=fixture_audio_directory(Path(audio_dir).resolve())
        if audio_dir is None:raise ValueError('Requested audio directory has no clips')
    with tempfile.TemporaryDirectory() as tmp:
        ledger=str(Path(tmp)/'budget.db')
        Budget.initialize(ledger,150)
        def spent():
            with sqlite3.connect(ledger) as db:return db.execute('SELECT spent FROM budget').fetchone()[0]
        wp,gp=free_port(),free_port()
        wurl,gurl=f'http://127.0.0.1:{wp}',f'http://127.0.0.1:{gp}'
        env={'PATH':os.environ.get('PATH',''),'PYTHONPATH':str(worker)+os.pathsep+str(worker/'tests'),'WORKER_TOKEN':TOKEN,'BUDGET_DB':ledger}
        w=subprocess.Popen([sys.executable,'-m','uvicorn','mock_sarvam_process:app','--host','127.0.0.1','--port',str(wp),'--no-access-log'],cwd=worker,env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        gateway_env={'PATH':os.environ.get('PATH',''),'WORKER_URL':wurl,'WORKER_TOKEN':TOKEN,'PHOTO_ACCESS_CODE':CODE,'SAMETAM_BIND':f'127.0.0.1:{gp}'}
        if audio_dir is not None:gateway_env['FIXTURE_AUDIO_DIR']=str(audio_dir)
        g=subprocess.Popen([str(Path(bin).resolve())],env=gateway_env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        try:
            wait_ready(wurl);wait_ready(gurl)
            with httpx.Client(base_url=gurl,timeout=10,trust_env=False) as c:
                start={'fixture_id':'garden','page_lang':'ta-IN','parent_lang':'hi-IN'}
                health=c.get('/health').json();assert health['fixture_audio_available'] is (audio_dir is not None),health
                first=c.post('/sessions',json=start).json()
                path='/sessions/'+first['session_id']
                audio=path+'/turns/'+first['turn']['turn_id']+'/audio/question'
                # Saturate public quota, then vary all anonymous route shapes.
                for _ in range(255):assert c.post('/sessions',json=start).status_code==200
                for i in range(1744):
                    route=i%7
                    if route==0:
                        result=c.get(audio)
                        assert result.status_code==(200 if audio_dir is not None else 503),result.text
                        if audio_dir is None:assert result.json()['error']=='audio_unavailable'
                    elif route==1:assert c.post('/sessions',json=start).status_code==503
                    elif route==2:assert c.get(path).status_code==200
                    elif route==3:assert c.post(path+'/recording',content=b'x').status_code==403
                    elif route==4:assert c.get(audio.replace('question','evidence')).status_code==404
                    elif route==5:assert c.post('/sessions/photo?page_lang=en-IN&parent_lang=hi-IN',content=png()).status_code==403
                    else:assert c.get('/health').status_code==200
                assert spent()==0,spent()
                response=c.post('/sessions/photo?page_lang=en-IN&parent_lang=hi-IN',headers={'content-type':'image/png','x-story-consent':'authorized-nonpersonal-page','x-photo-access-code':CODE},content=png())
                assert response.status_code==200,response.text
                live=response.json();lpath='/sessions/'+live['session_id'];turn=live['turn']['turn_id']
                q=lpath+'/turns/'+turn+'/audio/question'
                before=spent()
                with concurrent.futures.ThreadPoolExecutor(max_workers=10) as ex:
                    codes=list(ex.map(lambda _:c.get(q).status_code,range(10)))
                assert codes==[200]*10,codes
                assert spent()==before+1,(before,spent())
                assert c.post(lpath+'/events',json={'event_id':str(uuid.uuid4()),'turn_id':turn,'kind':'question_played'}).status_code==200
                assert c.post(lpath+'/events',json={'event_id':str(uuid.uuid4()),'turn_id':turn,'kind':'answered'}).status_code==200
                evidence=lpath+'/turns/'+turn+'/audio/evidence'
                with concurrent.futures.ThreadPoolExecutor(max_workers=2) as ex:
                    old=spent();pending=ex.submit(c.get,evidence)
                    for _ in range(100):
                        if spent()>old:break
                        time.sleep(.005)
                    assert spent()==old+1
                    assert c.delete(lpath).status_code==204
                    assert pending.result().status_code==404
                assert c.get(lpath).status_code==404
                mode='text-only' if audio_dir is None else 'local audio'
                print(f'PASS ({mode}): 2,000 anonymous requests, zero paid calls; coded photo survives fixture saturation; 10 concurrent replays = 1 call; delayed evidence after deletion rejected.')
        finally:
            for p in [g,w]:
                p.terminate()
                try:p.wait(5)
                except subprocess.TimeoutExpired:p.kill();p.wait()
if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--gateway',required=True)
    parser.add_argument('--fixture-audio-dir', type=Path, help='Optional complete local WAV set; default text-only')
    args=parser.parse_args()
    run(args.gateway,args.fixture_audio_dir)
