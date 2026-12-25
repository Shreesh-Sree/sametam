import asyncio, base64, httpx, pytest
from budget import Budget
from provider import Evidence, Sarvam, ProviderError, check_roundtrip, numbers

def test_exact_quote():
    assert Evidence('Meena has 15 seeds.','Meena has 15 seeds.','How many?').validate()
    assert not Evidence('Meena has 15 seeds.','Meena has 50 seeds.','How many?').validate()

def test_number_name_negation_mutations():
    fact=Evidence('Meena did not plant 15 seeds.','Meena did not plant 15 seeds.','Did Meena plant them?',('15',),('Meena',),True)
    assert check_roundtrip(fact,'Meena did not plant fifteen seeds.','en-IN')
    assert not check_roundtrip(fact,'Meena did not plant 50 seeds.','en-IN')
    assert not check_roundtrip(fact,'Meena planted 15 seeds.','en-IN')
    assert not check_roundtrip(fact,'Ravi did not plant 15 seeds.','en-IN')

def test_indic_numbers():
    assert numbers('१५','hi-IN')=={'15':1}
    assert numbers('डेढ़','hi-IN')=={'1.5':1}
    assert numbers('மூன்று','ta-IN')=={'3':1}

def test_real_adapter_contract_without_network(tmp_path):
    async def go():
        def handler(req):
            assert req.headers['api-subscription-key']=='dummy-test-key'
            if req.url.path=='/translate': return httpx.Response(200,json={'translated_text':'नमस्ते'})
            if req.url.path=='/text-to-speech': return httpx.Response(200,json={'audios':[base64.b64encode(b'RIFF\x00\x00\x00\x00WAVE').decode()]})
            return httpx.Response(404)
        async with httpx.AsyncClient(transport=httpx.MockTransport(handler),timeout=5) as c:
            p=Sarvam(c,'dummy-test-key',Budget.initialize(str(tmp_path/'budget.db'),10))
            assert await p.translate('Hello','en-IN','hi-IN')=='नमस्ते'
            assert (await p.speak('नमस्ते','hi-IN')).startswith(b'RIFF')
    asyncio.run(go())

def test_provider_failure_safe(tmp_path):
    async def go():
        async with httpx.AsyncClient(transport=httpx.MockTransport(lambda _:httpx.Response(429,json={'secret':'private'}))) as c:
            with pytest.raises(ProviderError,match='provider_http_429') as err: await Sarvam(c,'dummy-test-key',Budget.initialize(str(tmp_path/'budget.db'),10)).speak('hello','en-IN')
            assert 'private' not in str(err.value)
    asyncio.run(go())
