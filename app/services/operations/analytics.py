# 实现责任人：陈思睿
"""F06–F08. Compute metrics in MySQL, including zero-activity instruments."""

from datetime import datetime

from ...database import connection
from .operations import missing, rows
from .validation import interval, invalid, positive


RESOURCE_SQL = """
WITH request_slot AS (
    SELECT CAST(%s AS DATETIME) AS t0, CAST(%s AS DATETIME) AS t1, %s AS samples
), usage_by_device AS (
    SELECT r.instrument_id, SUM(TIMESTAMPDIFF(SECOND,r.start_at,r.end_at)) AS seconds_used,
           SUM(r.sample_count) AS samples_used
    FROM reservation r CROSS JOIN request_slot s
    WHERE r.start_at >= DATE(s.t0) AND r.start_at < DATE(s.t0) + INTERVAL 1 DAY
        AND r.status IN ('ASSIGNED','RUNNING','COMPLETED')
    GROUP BY r.instrument_id
), capacities AS (
    SELECT i.*, GREATEST(0,CAST(i.daily_limit_seconds AS SIGNED)-COALESCE(u.seconds_used,0)) AS remaining_seconds,
           GREATEST(0,CAST(i.daily_sample_limit AS SIGNED)-COALESCE(u.samples_used,0)) AS remaining_samples
    FROM v_instrument_state i LEFT JOIN usage_by_device u ON u.instrument_id=i.id
    WHERE i.laboratory_id=%s AND (%s IS NULL OR i.category_id=%s)
), candidates AS (
    SELECT i.id,i.asset_no,i.name,i.category_id,i.current_status AS status,
           i.remaining_seconds,i.remaining_samples,
           CASE WHEN i.current_status='RETIRED' THEN '已报废'
                WHEN i.current_status='FAULT' THEN '仪器异常'
                WHEN i.current_status='MAINTENANCE' THEN '维护中'
                WHEN s.t0 < NOW() THEN '开始时间已过'
                WHEN TIME(s.t0) < i.open_time OR TIME(s.t1) > i.close_time THEN '非开放时段'
                WHEN EXISTS (SELECT 1 FROM maintenance m WHERE m.instrument_id=i.id
                    AND m.status <> 'CANCELLED' AND m.start_at < s.t1 AND m.end_at > s.t0) THEN '维护冲突'
                WHEN EXISTS (SELECT 1 FROM reservation r WHERE r.instrument_id=i.id
                    AND r.status IN ('ASSIGNED','RUNNING') AND r.start_at < s.t1 AND r.end_at > s.t0) THEN '预约冲突'
                WHEN TIMESTAMPDIFF(SECOND,s.t0,s.t1) > i.remaining_seconds THEN '当日机时不足'
                WHEN s.samples > i.remaining_samples THEN '当日样品额度不足'
                ELSE '' END AS reason
    FROM capacities i CROSS JOIN request_slot s
)
SELECT c.*, reason='' AS available FROM candidates c ORDER BY available DESC,asset_no
"""


def resources(lab, args):
    start, end = interval(args)
    if start.date() != end.date():
        invalid("预约不得跨日")
    category = positive(args["category_id"]) if args.get("category_id") else None
    samples = positive(args.get("sample_count", 1))
    with connection() as db, db.cursor(dictionary=True) as cur:
        items = rows(cur, RESOURCE_SQL, (start, end, samples, lab, category, category))
        for item in items:
            item["available"] = bool(item["available"])
            item["remaining_seconds"] = int(item["remaining_seconds"])
            item["remaining_samples"] = int(item["remaining_samples"])
        return {"items": items}


def technicians(lab):
    with connection() as db, db.cursor(dictionary=True) as cur:
        return {"items": rows(cur, """SELECT id,staff_no,name FROM technician
                WHERE laboratory_id=%s ORDER BY staff_no""", (lab,))}


def workload(lab, args):
    tech = positive(args.get("technician_id"))
    start, end = interval(args)
    with connection() as db, db.cursor(dictionary=True) as cur:
        return read_workload(cur, lab, tech, start, end)


def read_workload(cur, lab, tech, start, end):
    cur.execute("SELECT id FROM technician WHERE laboratory_id=%s AND id=%s", (lab, tech))
    if not cur.fetchone():
        missing()
    summary = rows(cur, """
        SELECT COUNT(*) AS completed_count,
               COALESCE(SUM(TIMESTAMPDIFF(SECOND,r.actual_start,r.actual_end)),0) AS used_seconds,
               COALESCE(SUM(r.actual_samples),0) AS samples
        FROM reservation r JOIN instrument i ON i.id=r.instrument_id
        WHERE i.laboratory_id=%s AND r.technician_id=%s AND r.status='COMPLETED'
          AND r.actual_start >= %s AND r.actual_start < %s
    """, (lab, tech, start, end))[0]
    events = rows(cur, """
        SELECT e.id,e.reported_at,e.description,e.status,e.resolution,i.asset_no,r.booking_no
        FROM incident e JOIN instrument i ON i.id=e.instrument_id
        LEFT JOIN reservation r ON r.id=e.reservation_id
        WHERE i.laboratory_id=%s AND COALESCE(e.technician_id,r.technician_id)=%s
          AND e.reported_at >= %s AND e.reported_at < %s ORDER BY e.reported_at DESC
    """, (lab, tech, start, end))
    return {"summary": summary, "items": events}


def monthly(lab, args):
    month = args.get("month", "")
    try:
        first = datetime.strptime(month, "%Y-%m").date()
        if not 1000 <= first.year <= 9998 or len(month) != 7:
            raise ValueError
    except (TypeError, ValueError):
        invalid("月份格式应为 YYYY-MM")
    with connection() as db, db.cursor(dictionary=True) as cur:
        items = rows(cur, "CALL monthly_report(%s,%s)", (lab, first))
        while cur.nextset():
            cur.fetchall()
        return {"items": items, "month": month}
