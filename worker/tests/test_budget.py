from concurrent.futures import ThreadPoolExecutor
import asyncio
import httpx
import pytest
from budget import Budget, BudgetError
from provider import Sarvam, ProviderError

def test_budget_restart_and_parallel_reservations(tmp_path):
    path=str(tmp_path/'budget.db')
    budget=Budget.initialize(path,17)
    def reserve(_):
        try:
            Budget(path).reserve()
            return True
        except BudgetError:
            return False
    with ThreadPoolExecutor(max_workers=12) as executor:
        assert sum(executor.map(reserve,range(100)))==17
    with pytest.raises(BudgetError): budget.reserve()
    with pytest.raises(FileExistsError): Budget.initialize(path,100)

def test_missing_and_corrupt_never_reset(tmp_path):
    path=tmp_path/'budget.db'
    with pytest.raises(BudgetError): Budget(str(path)).reserve()
    assert not path.exists()
    path.write_text('corrupted')
    with pytest.raises(BudgetError): Budget(str(path)).reserve()
    assert path.read_text()=='corrupted'

def test_timeout_still_spends_before_request(tmp_path):
    calls=0
    def upstream(request):
        nonlocal calls
        calls+=1
        raise httpx.ReadTimeout('provider failed',request=request)
    async def go():
        budget=Budget.initialize(str(tmp_path/'budget.db'),1)
        async with httpx.AsyncClient(transport=httpx.MockTransport(upstream)) as client:
            provider=Sarvam(client,'dummy',budget)
            with pytest.raises(ProviderError): await provider.speak('hello','en-IN')
            with pytest.raises(ProviderError,match='paid_call_budget_unavailable'): await provider.translate('hello','en-IN','hi-IN')
    asyncio.run(go())
    assert calls==1
