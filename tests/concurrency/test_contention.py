# 实现责任人：唐林
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, time, timedelta
from threading import Event

import pytest

from app.database import transaction
from app.services.reservation.bookings import apply_action, insert_booking

from scripts.demo_concurrency import run_race


@pytest.mark.concurrency
def test_one_winner():
    results, active = run_race()
    assert len(active) == 1
    assert len({session for session, *_ in results}) == 2
    assert {row[1] for row in results} == {"READ-COMMITTED"}
    assert {row[-1] for row in results} == {"COMMIT", "ROLLBACK 预约时段冲突"}


@pytest.mark.concurrency
def test_waiter_succeeds_after_first_transaction_rolls_back():
    waiting = Event()
    with transaction() as db, db.cursor() as c:
        c.execute("SELECT CURRENT_DATE()")
        start = datetime.combine(c.fetchone()[0] + timedelta(days=188), time(10))
        end = start + timedelta(hours=1)
        first, second = [insert_booking(c, 1, 4, 1, 1, start, end, 1) for _ in range(2)]

    def waiter():
        with transaction() as db, db.cursor() as c:
            c.execute("SET SESSION innodb_lock_wait_timeout=5")
            waiting.set()
            apply_action(c, 1, second, "assign", 2)

    try:
        with ThreadPoolExecutor(max_workers=1) as pool:
            with pytest.raises(RuntimeError, match="回滚首单"):
                with transaction() as db, db.cursor() as c:
                    apply_action(c, 1, first, "assign", 1)
                    future = pool.submit(waiter)
                    assert waiting.wait(5)
                    with pytest.raises(TimeoutError):
                        future.result(timeout=0.1)
                    raise RuntimeError("回滚首单")
            future.result(timeout=6)
        with transaction() as db, db.cursor() as c:
            c.execute("SELECT id,status FROM reservation WHERE id IN (%s,%s)", (first, second))
            assert dict(c.fetchall()) == {first: "PENDING", second: "ASSIGNED"}
    finally:
        with transaction() as db, db.cursor() as c:
            for booking in (first, second):
                apply_action(c, 1, booking, "cancel")
