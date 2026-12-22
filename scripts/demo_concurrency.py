"""Run with python -m scripts.demo_concurrency in an initialized, independent demo DB."""

from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, time, timedelta
from threading import Barrier
from time import perf_counter, sleep

from mysql.connector import Error

from app.database import transaction
from app.services.member_b.bookings import apply_action, insert_booking


def run_race():
    # Leave the immutable cancelled history, release all occupied slots at the end.
    lab, instrument = 1, 4
    with transaction() as db, db.cursor() as c:
        c.execute("SELECT CURRENT_DATE()")
        start = datetime.combine(c.fetchone()[0] + timedelta(days=187), time(10))
        end = start + timedelta(hours=1)
        bookings = [insert_booking(c, lab, instrument, 1, 1, start, end, 4) for _ in range(2)]
    gate = Barrier(2, timeout=10)

    def worker(booking, technician):
        with transaction() as db, db.cursor() as c:
            c.execute("SELECT CONNECTION_ID(),@@transaction_isolation")
            session, isolation = c.fetchone()
            c.execute("SET SESSION innodb_lock_wait_timeout=5")
            gate.wait()
            before = perf_counter()
            try:
                apply_action(c, lab, booking, "assign", technician=technician)
                # The winning session keeps its instrument lock while its peer waits.
                sleep(0.25)
            except Error as exc:
                exc.race_details = (session, isolation, round((perf_counter()-before)*1000))
                raise
            return session, isolation, round((perf_counter()-before)*1000), "COMMIT"

    def attempt(booking, technician):
        try:
            return worker(booking, technician)
        except Error as exc:
            if exc.errno != 1644 or exc.msg != "预约时段冲突":
                raise
            return *exc.race_details, "ROLLBACK " + exc.msg

    try:
        with ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(attempt, bookings, (1, 2)))
        with transaction() as db, db.cursor() as c:
            c.execute("""
                SELECT id,sample_count FROM reservation WHERE instrument_id=%s
                  AND status IN ('ASSIGNED','RUNNING') AND start_at<%s AND end_at>%s
            """, (instrument, end, start))
            active = c.fetchall()
        verdicts = sorted(row[-1] for row in results)
        if (results[0][0] == results[1][0] or verdicts != ["COMMIT", "ROLLBACK 预约时段冲突"]
                or len(active) != 1 or active[0][0] not in bookings or active[0][1] != 4):
            raise AssertionError((results, active))
        print(f"仪器 {instrument}  时段 [{start}, {end})")
        for booking, (session, isolation, elapsed, verdict) in zip(bookings, results):
            print(f"预约 {booking}  连接 {session}  {isolation}  {elapsed} ms  {verdict}")
        print(f"最终有效预约数 {len(active)}，有效单号 {active[0][0]}，计划样品 {active[0][1]}")
        return results, active
    finally:
        with transaction() as db, db.cursor() as c:
            for booking in bookings:
                apply_action(c, lab, booking, "cancel")


if __name__ == "__main__":
    run_race()
