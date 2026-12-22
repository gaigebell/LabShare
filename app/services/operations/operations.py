# 实现责任人：陈思睿
"""Only a locked, lab-owned instrument may be scheduled or reported."""

from ...api import ApiError
from ...database import connection, transaction
from .validation import content, interval, local_time, object_data, positive


def rows(cur, sql, params):
    cur.execute(sql, params)
    result = cur.fetchall()
    for item in result:
        for key, value in item.items():
            if value is not None and (key == "id" or key.endswith("_id")):
                item[key] = str(value)
            elif value is not None and key.endswith("_at"):
                item[key] = value.isoformat() + "+08:00"
    return result


def listing(lab, *, incidents):
    with connection() as db, db.cursor(dictionary=True) as cur:
        instruments = rows(cur, """
            SELECT id,asset_no,name,current_status AS status FROM v_instrument_state
            WHERE laboratory_id=%s AND current_status <> 'RETIRED' ORDER BY asset_no
        """, (lab,))
        if not incidents:
            plans = rows(cur, """
                SELECT m.*,i.asset_no FROM v_maintenance m JOIN instrument i ON i.id=m.instrument_id
                WHERE i.laboratory_id=%s ORDER BY m.start_at DESC
            """, (lab,))
            return {"items": plans, "instruments": instruments}
        items = rows(cur, """
            SELECT e.*,i.asset_no,i.status AS instrument_status,r.booking_no
            FROM incident e JOIN instrument i ON i.id=e.instrument_id
            LEFT JOIN reservation r ON r.id=e.reservation_id
            WHERE i.laboratory_id=%s ORDER BY e.id DESC
        """, (lab,))
        # Expose recent choices only. A booking ID can also be supplied directly.
        bookings = rows(cur, """
            SELECT r.id,r.instrument_id,r.booking_no FROM reservation r JOIN instrument i
            ON i.id=r.instrument_id WHERE i.laboratory_id=%s AND r.status IN ('ASSIGNED','RUNNING','COMPLETED')
            ORDER BY r.start_at DESC LIMIT 100
        """, (lab,))
        history = rows(cur, """
            SELECT h.id,h.changed_at,i.asset_no,h.source_id,h.source_type,h.old_status,h.new_status,
                   h.reason,JSON_UNQUOTE(JSON_EXTRACT(h.old_data,'$.description')) AS description
            FROM history_log h JOIN instrument i ON i.id=h.instrument_id
            WHERE i.laboratory_id=%s ORDER BY h.id DESC LIMIT 50
        """, (lab,))
        return {"items": items, "instruments": instruments, "bookings": bookings, "history": history}


def missing():
    raise ApiError(404, "NOT_FOUND", "本实验室未找到指定记录")


def lock_instrument(cur, lab, device):
    cur.execute("SELECT status FROM instrument WHERE id=%s AND laboratory_id=%s FOR UPDATE",
                (device, lab))
    result = cur.fetchone()
    if not result:
        missing()
    if result[0] == "RETIRED":
        raise ApiError(409, "INVALID_STATE", "已报废仪器不接受变更")


def lock_parent(cur, lab, record, *, incident):
    # Parent never changes. Read only the routing ID, then lock and verify it again.
    sql = ("SELECT instrument_id FROM incident WHERE id=%s" if incident else
           "SELECT instrument_id FROM maintenance WHERE id=%s")
    cur.execute(sql, (record,))
    row = cur.fetchone()
    if not row:
        missing()
    lock_instrument(cur, lab, row[0])
    cur.execute(sql + " FOR UPDATE", (record,))
    if cur.fetchone() != row:
        missing()


def save_plan(lab, data, record=None):
    object_data(data)
    args = (*interval(data), content(data.get("reason")))
    with transaction() as db, db.cursor() as cur:
        if record is None:
            device = positive(data.get("instrument_id"))
            lock_instrument(cur, lab, device)
            cur.execute("""INSERT INTO maintenance (start_at,end_at,reason,instrument_id)
                           VALUES (%s,%s,%s,%s)""", (*args, device))
            record = cur.lastrowid
        else:
            lock_parent(cur, lab, record, incident=False)
            cur.execute("UPDATE maintenance SET start_at=%s,end_at=%s,reason=%s WHERE id=%s",
                        (*args, record))
    return {"id": str(record), "status": "PLANNED"}


def cancel(lab, record):
    with transaction() as db, db.cursor() as cur:
        lock_parent(cur, lab, record, incident=False)
        cur.execute("UPDATE maintenance SET status='CANCELLED' WHERE id=%s", (record,))
    return {"id": str(record), "status": "CANCELLED"}


def report(lab, data):
    object_data(data)
    device = positive(data.get("instrument_id"))
    description = content(data.get("description"))
    reported = local_time(data["reported_at"]) if data.get("reported_at") else None
    booking = positive(data["reservation_id"]) if data.get("reservation_id") else None
    with transaction() as db, db.cursor() as cur:
        lock_instrument(cur, lab, device)
        if booking:
            cur.execute("SELECT id FROM reservation WHERE instrument_id=%s AND id=%s FOR SHARE",
                        (device, booking))
            if not cur.fetchone():
                missing()
        cur.execute("""INSERT INTO incident (instrument_id,reservation_id,reported_at,description)
                       VALUES (%s,%s,COALESCE(%s,NOW()),%s)""", (device, booking, reported, description))
        return {"id": str(cur.lastrowid), "status": "OPEN"}


def resolve(lab, record, data):
    resolution = content(object_data(data).get("resolution"))
    with transaction() as db, db.cursor() as cur:
        lock_parent(cur, lab, record, incident=True)
        cur.execute("UPDATE incident SET status='RESOLVED',resolution=%s WHERE id=%s",
                    (resolution, record))
    return {"id": str(record), "status": "RESOLVED"}
