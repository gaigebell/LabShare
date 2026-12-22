"""Directory mutations scoped to the authenticated laboratory."""
import re
from datetime import datetime, time
from app.api import ApiError
from app.database import connection, transaction


def require(test, message="请检查必填项和输入格式"):
    if not test:
        raise ApiError(400, "INVALID_INPUT", message)


def field(data, key, size=100):
    require(isinstance(data, dict))
    value = data.get(key)
    require(isinstance(value, str) and 0 < len(value.strip()) <= size)
    return value.strip()


def number(data, key, limit=2**63-1):
    require(isinstance(data, dict))
    value = str(data.get(key))
    require(re.fullmatch("[0-9]{1,19}", value) and 0 < int(value) <= limit)
    return int(value)


def window(data, first, last, cls):
    try:
        start, end = [cls.fromisoformat(field(data, k)) for k in (first, last)]
        require(not start.tzinfo and not end.tzinfo and start < end,
                "请使用本地时间，结束必须晚于开始")
        return start, end
    except ValueError:
        raise ApiError(400, "INVALID_INPUT", "时间格式错误") from None


def directory(lab):
    with connection() as db, db.cursor(dictionary=True) as cur:
        cur.execute("SELECT * FROM technician WHERE laboratory_id=%s ORDER BY id", (lab,))
        staff = cur.fetchall()
        cur.execute("SELECT id,name FROM instrument_category WHERE is_active ORDER BY id")
        categories = cur.fetchall()
        cur.execute("""SELECT id,name,category_id,asset_no,current_status AS status,
            TIME_FORMAT(open_time,'%H:%i:%s') open_time,TIME_FORMAT(close_time,'%H:%i:%s') close_time,
            daily_limit_seconds,daily_sample_limit FROM v_instrument_state
            WHERE laboratory_id=%s ORDER BY id""", (lab,))
        return dict(technicians=staff, categories=categories, instruments=cur.fetchall())


def lock_local(cur, kind, key, lab):
    sql = {
        "technicians": "SELECT * FROM technician WHERE id=%s AND laboratory_id=%s FOR UPDATE",
        "instruments": "SELECT * FROM instrument WHERE id=%s AND laboratory_id=%s FOR UPDATE"
    }
    cur.execute(sql[kind], (key, lab))
    row = cur.fetchone()
    if not row:
        raise ApiError(404, "NOT_FOUND", "本室无该记录")
    return row


def save(lab, kind, data, key=None, retire=False):
    require(kind in ("instruments", "technicians"))
    with transaction() as db, db.cursor(dictionary=True) as cur:
        device = kind == "instruments"
        if key:
            old = lock_local(cur, kind, key, lab)
            require(old["status"] == "AVAILABLE" if device else old["is_active"],
                    "仅可变更空闲仪器或在岗技术员")
            if device or retire:
                col = "instrument_id" if device else "technician_id"
                cur.execute(f"""SELECT id FROM reservation WHERE {col}=%s
                    AND status IN ('PENDING','ASSIGNED','RUNNING') LIMIT 1 FOR SHARE""", (key,))
                require(not cur.fetchone(), "尚有未结束的预约，请先处理")
            if device:
                cur.execute("""SELECT id FROM maintenance WHERE instrument_id=%s
                    AND end_at>NOW() AND status<>'CANCELLED' LIMIT 1 FOR UPDATE""", (key,))
                require(not cur.fetchone(), "尚有未结束的维护")
            if retire:
                cur.execute("UPDATE instrument SET status='RETIRED' WHERE id=%s" if device else
                            "UPDATE technician SET is_active=0 WHERE id=%s", (key,))
                return key
        name = field(data, "name")
        if device:
            code = field(data, "asset_no", 40)
            require(re.fullmatch("[A-Z]{2}-[0-9]{4}", code), "仪器编号示例 EM-0001")
            start, end = window(data, "open_time", "close_time", time)
            category = number(data, "category_id")
            require(not key or category == old["category_id"], "已入档仪器不可换类别")
            values = (name, code, category, start, end, number(data, "daily_limit_seconds", 86400),
                      number(data, "daily_sample_limit", 2**32-1))
            if key:
                cur.execute("""UPDATE instrument SET name=%s,asset_no=%s,category_id=%s,
                    open_time=%s,close_time=%s,daily_limit_seconds=%s,daily_sample_limit=%s
                    WHERE id=%s""", (*values, key))
            else:
                cur.execute("""INSERT INTO instrument(name,asset_no,category_id,open_time,close_time,
                    daily_limit_seconds,daily_sample_limit,laboratory_id)
                    VALUES(%s,%s,%s,%s,%s,%s,%s,%s)""", (*values, lab))
        else:
            values = (name, field(data, "staff_no", 32), field(data, "contact"))
            if key:
                cur.execute("UPDATE technician SET name=%s,staff_no=%s,contact=%s WHERE id=%s",
                            (*values, key))
            else:
                cur.execute("INSERT INTO technician(name,staff_no,contact,laboratory_id) VALUES(%s,%s,%s,%s)",
                            (*values, lab))
        return key or cur.lastrowid


def qualify(lab, data, key=None):
    technician = number(data, "technician_id")
    category = number(data, "category_id")
    grade = field(data, "grade")
    require(grade in ("初级", "中级", "高级"))
    start, end = window(data, "valid_from", "valid_until", datetime)
    with transaction() as db, db.cursor(dictionary=True) as cur:
        require(lock_local(cur, "technicians", technician, lab)["is_active"], "人员已停用")
        if key:
            cur.execute("""SELECT * FROM qualification WHERE id=%s AND technician_id=%s
                        AND category_id=%s FOR UPDATE""", (key, technician, category))
            old = cur.fetchone()
            require(old and old["valid_until"] < end, "续期需延长原资质的到期时间")
            cur.execute("""SELECT r.id FROM reservation r JOIN instrument i ON i.id=r.instrument_id
                WHERE r.technician_id=%s AND i.category_id=%s AND r.status IN ('ASSIGNED','RUNNING')
                AND r.start_at<%s LIMIT 1""", (technician, category, start))
            require(not cur.fetchone(), "续期不能使已有任务失去资质")
            cur.execute("UPDATE qualification SET grade=%s,valid_from=%s,valid_until=%s WHERE id=%s",
                        (grade, start, end, key))
        else:
            cur.execute("""INSERT INTO qualification(technician_id,category_id,grade,valid_from,valid_until)
                        VALUES(%s,%s,%s,%s,%s)""", (technician, category, grade, start, end))
        return key or cur.lastrowid


def qualifications(lab):
    with connection() as db, db.cursor(dictionary=True) as cur:
        cur.execute("""SELECT q.*,t.name,c.name category,e.id IS NOT NULL AS expiring,
            q.valid_until<NOW() AS expired FROM qualification q
            JOIN technician t ON t.id=q.technician_id JOIN instrument_category c ON c.id=q.category_id
            LEFT JOIN v_expiring e ON e.id=q.id WHERE t.laboratory_id=%s ORDER BY q.valid_until""", (lab,))
        items = cur.fetchall()
        for item in items:
            for k in ("valid_from", "valid_until"):
                item[k] = item[k].isoformat()
        cur.execute("""SELECT t.name,c.name category,h.old_data,h.changed_at FROM history_log h
            JOIN qualification q ON h.source_type='QUALIFICATION' AND q.id=h.source_id
            JOIN technician t ON t.id=q.technician_id JOIN instrument_category c ON c.id=q.category_id
            WHERE t.laboratory_id=%s ORDER BY h.id DESC LIMIT 20""", (lab,))
        return dict(items=items, history=cur.fetchall())
