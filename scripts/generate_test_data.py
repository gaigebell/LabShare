# 实现责任人：唐林
"""Reproducible, past-only lab histories. Use python -m scripts.generate_test_data."""

from datetime import datetime, timedelta

from app.database import transaction

FIRST = datetime(2024, 3, 1, 8)
COUNT = 10_000
PREFIX = "BENCH-B-"


def history(i):
    day, slot = divmod(i, 10)
    start = FIRST + timedelta(days=day, minutes=slot*30)
    end = start + timedelta(minutes=30)
    samples = 1 + (i*7) % 9
    return (f"{PREFIX}{i:05d}", start, end, samples, start,
            start + timedelta(minutes=20 + i % 11), samples, start - timedelta(days=2))


def generate():
    with transaction() as db, db.cursor() as c:
        # Restrict writes to the isolated synthetic, seeded instrument/technician.
        c.execute("SELECT id FROM instrument WHERE id=1 AND asset_no='EM-0001' "
                  "AND laboratory_id=1 FOR UPDATE")
        if c.fetchone() is None:
            raise RuntimeError("缺少演示仪器，请在独立演示库初始化 --demo")
        c.execute("SELECT id FROM technician WHERE id=1 AND staff_no='T001' "
                  "AND laboratory_id=1 FOR UPDATE")
        if c.fetchone() is None:
            raise RuntimeError("缺少演示技术员")
        c.execute("SELECT COUNT(*) FROM reservation WHERE booking_no LIKE %s", (PREFIX+"%",))
        existing = c.fetchone()[0]
        if existing not in (0, COUNT):
            raise RuntimeError("历史样本不完整，请先核对演示库，未覆盖任何记录")
        if existing == 0:
            c.execute("SET @labshare_history=1")
            try:
                for first in range(0, COUNT, 500):
                    c.executemany("""
                        INSERT INTO reservation
                            (booking_no,applicant_id,group_id,instrument_id,technician_id,status,
                             start_at,end_at,sample_count,actual_start,actual_end,actual_samples,created_at)
                        VALUES (%s,1,1,1,1,'COMPLETED',%s,%s,%s,%s,%s,%s,%s)
                    """, [history(i)
                          for i in range(first, first+500)])
            finally:
                c.execute("SET @labshare_history=NULL")
        c.execute("SELECT COUNT(*),MIN(start_at),MAX(end_at) FROM reservation "
                  "WHERE booking_no LIKE %s AND status='COMPLETED'", (PREFIX+"%",))
        count, first_start, last_end = c.fetchone()
        if (count, first_start, last_end) != (COUNT, FIRST, history(COUNT-1)[2]):
            raise RuntimeError("样本总量或日期范围不匹配")
    print(f"预约样本 {count} 条 · 仪器 1 · {first_start} 至 {last_end}")
    return count


if __name__ == "__main__":
    generate()
