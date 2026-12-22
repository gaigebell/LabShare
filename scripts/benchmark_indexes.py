# 实现责任人：陈思睿
"""DB05. Run via python -m scripts.benchmark_indexes after generating B's dataset.

Only the connection-local temporary copy has its indexes modified.
"""

from datetime import timedelta
from statistics import median
from time import perf_counter_ns

from app.database import connection

QUERY = """
    SELECT id, start_at, end_at, sample_count
    FROM c_slot_benchmark
    WHERE instrument_id=%s AND start_at >= %s AND start_at < %s
      AND status IN ('ASSIGNED','RUNNING','COMPLETED')
    ORDER BY start_at,id
"""


def measure(cur, args):
    cur.execute("EXPLAIN ANALYZE " + QUERY, args)
    plan = "\n".join(row[0] for row in cur)
    timings = []
    for _ in range(12):
        start = perf_counter_ns()
        cur.execute(QUERY, args)
        result = cur.fetchall()
        timings.append((perf_counter_ns() - start) / 1e6)
    return result, plan, median(timings[3:])


def benchmark():
    with connection() as db, db.cursor() as cur:
        cur.execute("SELECT VERSION(), COUNT(*) FROM reservation")
        version, size = cur.fetchone()
        if size < 10_000:
            raise ValueError("预约不足 10,000 条，请先运行 python -m scripts.generate_test_data")
        cur.execute("CREATE TEMPORARY TABLE c_slot_benchmark LIKE reservation")
        cur.execute("INSERT INTO c_slot_benchmark SELECT * FROM reservation")
        if cur.rowcount != size:
            raise RuntimeError("快照预约数量不符")
        cur.execute("""SELECT instrument_id,DATE(start_at),COUNT(*) AS n
                       FROM c_slot_benchmark WHERE status IN ('ASSIGNED','RUNNING','COMPLETED')
                       GROUP BY instrument_id,DATE(start_at)
                       ORDER BY n DESC, instrument_id,DATE(start_at) LIMIT 1""")
        sample = cur.fetchone()
        if not sample:
            raise ValueError("没有有效的预约样本")
        device, day, _ = sample
        args = device, day, day + timedelta(days=1)
        cur.execute("ALTER TABLE c_slot_benchmark DROP INDEX ix_reservation_slot_c")
        original, before_plan, before_time = measure(cur, args)
        cur.execute("""CREATE INDEX ix_reservation_slot_c ON c_slot_benchmark
                       (instrument_id,start_at,end_at)""")
        indexed, after_plan, after_time = measure(cur, args)
        if not original or original != indexed:
            raise RuntimeError("索引前后查询不一致或无数据")
        return {
            "mysql": version, "rows": size, "params": args, "matches": len(indexed),
            "before_plan": before_plan, "after_plan": after_plan,
            "before_ms": before_time, "after_ms": after_time,
        }


if __name__ == "__main__":
    results = benchmark()
    print("MySQL {mysql} | rows={rows} | {params} | identical rows={matches}".format(**results))
    print("InnoDB temporary snapshot / warm up 3 times / median of 9, including fetch")
    print(QUERY)
    for label in ("before", "after"):
        print(label, results[label + "_ms"], "ms")
        print(results[label + "_plan"])
