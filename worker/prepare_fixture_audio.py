"""Explicit offline-build operation: synthesize the six original sample-story clips once."""
import asyncio, os, pathlib, tempfile, wave, io
import httpx
from provider import Sarvam
from budget import Budget
CLIPS={
    '1-question.wav':'मीना ने कितने बीज बोए?',
    '1-evidence.wav':'मीना ने तीन बीज बोए।',
    '2-question.wav':'बारिश के बाद मीना ने क्या नहीं किया?',
    '2-evidence.wav':'बारिश के बाद मीना ने पौधों को पानी नहीं दिया।',
    '3-question.wav':'मीना ने किसके साथ पौधे बाँटे?',
    '3-evidence.wav':'मीना ने अपने दोस्त अरुण के साथ पौधे बाँटे।',
}
async def main():
    # Runtime auth comes only from the environment; do not log it.
    output=pathlib.Path(__file__).resolve().parents[1]/'fixtures'/'audio'
    output.mkdir(exist_ok=True)
    async with httpx.AsyncClient(timeout=30,follow_redirects=False) as client:
        p=Sarvam(client,os.environ['SARVAM_API_KEY'],Budget(os.environ['BUDGET_DB']),os.environ.get('SARVAM_TTS_MODEL','bulbul:v3'))
        for name,text in CLIPS.items():
            path=output/name
            if path.exists():raise RuntimeError(f'already exists: {name}')
            data=await p.speak(text,'hi-IN')
            with wave.open(io.BytesIO(data)) as audio:
                seconds=audio.getnframes()/audio.getframerate()
                if not 0.3<seconds<30 or audio.getnchannels()!=1 or len(data)>2_000_000:raise ValueError('invalid clip')
            path.write_bytes(data)
            print(name, f'{seconds:.2f}s',len(data),flush=True)
if __name__=='__main__':asyncio.run(main())
