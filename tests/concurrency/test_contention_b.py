import pytest

from scripts.demo_concurrency import run_race


@pytest.mark.concurrency
def test_one_winner():
    results, active = run_race()
    assert len(active) == 1
    assert len({session for session, *_ in results}) == 2
    assert {row[1] for row in results} == {"READ-COMMITTED"}
    assert {row[-1] for row in results} == {"COMMIT", "ROLLBACK 预约时段冲突"}
