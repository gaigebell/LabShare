# 实现责任人：唐林
"""Lab-scoped booking reads and transaction boundaries for the F03 workflow."""

from datetime import datetime, timedelta, timezone
from uuid import uuid4

from app.api import ApiError
from app.database import connection, transaction

CHINA = timezone(timedelta(hours=8))


def positive(data, key):
    value = data.get(key) if isinstance(data, dict) else None
    if isinstance(value, str) and value.isascii() and value.isdecimal() and len(value) <= 20:
        value = int(value)
    maximum = 2**64 - 1 if key.endswith("_id") else 2**32 - 1
    if type(value) is not int or not 1 <= value <= maximum:
        raise ApiError(400, "INVALID_INPUT", f"{key} 必须为范围内的正整数")
    return value


def local_time(value):
    try:
        if not isinstance(value, str) or len(value) < 16:
            raise ValueError
        result = datetime.fromisoformat(value)
        if result.tzinfo:
            result = result.astimezone(CHINA).replace(tzinfo=None)
        if result.year < 1000 or result.microsecond:
            raise ValueError
        return result
    except (ValueError, OverflowError):
        raise ApiError(400, "INVALID_INPUT", "请提供精确到分钟或秒的起止时间") from None


def serialize(row):
    return {
        key: (value.replace(tzinfo=CHINA).isoformat() if isinstance(value, datetime)
              else str(value) if value is not None and (key == "id" or key.endswith("_id"))
              else value)
        for key, value in row.items()
    }


def query(cursor, statement, params=()):
    cursor.execute(statement, params)
    return [serialize(row) for row in cursor.fetchall()]


def overview(lab, page, execution=False):
    offset = (positive({'page': page}, 'page') - 1) * 20
    with connection() as db, db.cursor(dictionary=True) as c:
        items = query(c, """
            SELECT r.id,r.booking_no,r.status,r.start_at,r.end_at,r.sample_count,
                   r.actual_start,r.actual_end,r.actual_samples,
                   TIMESTAMPDIFF(SECOND,r.actual_start,r.actual_end) AS actual_seconds,
                   a.name AS applicant,g.name AS group_name,t.name AS technician,
                   i.asset_no,i.name AS instrument
              FROM reservation r JOIN instrument i ON i.id=r.instrument_id
              JOIN applicant a ON a.id=r.applicant_id JOIN research_group g ON g.id=r.group_id
              LEFT JOIN technician t ON t.id=r.technician_id
             WHERE i.laboratory_id=%s
               AND (%s=0 OR r.status IN ('ASSIGNED','RUNNING','COMPLETED'))
             ORDER BY (r.status IN ('COMPLETED','CANCELLED')),
                      IF(r.status IN ('COMPLETED','CANCELLED'),r.start_at,NULL) DESC, r.id DESC LIMIT 21 OFFSET %s
        """, (lab, int(execution), offset))
        results = {"items": items[:20], "has_more": len(items) > 20}
        if execution:
            return results
        applicants = query(c, """
            SELECT ag.applicant_id,ag.group_id,CONCAT(a.name,' · ',g.name) AS name
              FROM applicant_group ag JOIN applicant a ON a.id=ag.applicant_id
              JOIN research_group g ON g.id=ag.group_id
             WHERE ag.is_active AND a.is_active AND g.is_active ORDER BY a.id,g.id
        """)
        return dict(results, applicants=applicants)


def candidates(lab, booking):
    with connection() as db, db.cursor(dictionary=True) as c:
        return query(c, """
            SELECT t.id,t.name,t.staff_no FROM reservation r
              JOIN instrument i ON i.id=r.instrument_id
              JOIN technician t ON t.laboratory_id=i.laboratory_id
              JOIN qualification q ON q.technician_id=t.id AND q.category_id=i.category_id
             WHERE r.id=%s AND i.laboratory_id=%s AND r.status='PENDING'
               AND t.is_active AND q.valid_from<=r.start_at AND q.valid_until>=r.end_at
               AND NOT EXISTS (
                   SELECT 1 FROM reservation busy
                    WHERE busy.technician_id=t.id AND busy.status IN ('ASSIGNED','RUNNING')
                      AND busy.start_at<r.end_at AND busy.end_at>r.start_at)
             ORDER BY t.staff_no
        """, (booking, lab))


def insert_booking(c, lab, instrument, applicant, group, start, end, samples):
    c.execute("SELECT id FROM instrument WHERE id=%s AND laboratory_id=%s FOR UPDATE",
              (instrument, lab))
    if not c.fetchone():
        raise ApiError(404, "NOT_FOUND", "找不到本室仪器")
    c.execute("""
        INSERT INTO reservation
            (booking_no,applicant_id,group_id,instrument_id,start_at,end_at,sample_count)
        VALUES (%s,%s,%s,%s,%s,%s,%s)
    """, (f"R{start:%y%m%d}-{uuid4().hex[:12].upper()}", applicant, group, instrument, start, end, samples))
    return c.lastrowid


def create(lab, data):
    instrument = positive(data, "instrument_id")
    applicant = positive(data, "applicant_id")
    group = positive(data, "group_id")
    samples = positive(data, "sample_count")
    start, end = local_time(data.get("start_at")), local_time(data.get("end_at"))
    if start.date() != end.date() or start >= end:
        raise ApiError(400, "INVALID_INPUT", "须在同日且开始早于结束")
    with transaction() as db, db.cursor() as c:
        booking = insert_booking(c, lab, instrument, applicant, group, start, end, samples)
        c.execute("SELECT booking_no FROM reservation WHERE id=%s", (booking,))
        number = c.fetchone()[0]
    return {"id": str(booking), "booking_no": number, "status": "PENDING"}


def apply_action(c, lab, booking, action, technician=None, samples=None):
    c.execute("CALL sp_booking_action(%s,%s,%s,%s,%s)",
              (lab, booking, action, technician, samples))
    while c.nextset():
        pass


def change(lab, booking, action, data):
    technician = positive(data, "technician_id") if action == "assign" else None
    samples = positive(data, "actual_samples") if action == "complete" else None
    with transaction() as db, db.cursor(dictionary=True) as c:
        apply_action(c, lab, booking, action, technician, samples)
        c.execute("""
            SELECT id,status,actual_start,actual_end,actual_samples,
                   TIMESTAMPDIFF(SECOND,actual_start,actual_end) AS actual_seconds
              FROM reservation WHERE id=%s
        """, (booking,))
        return serialize(c.fetchone())
