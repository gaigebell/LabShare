# 实现责任人：陈思睿
"""DB02, DB03, F04–F08 use seeded MySQL. Changes are rolled back by mysql_db."""

from datetime import datetime, time, timedelta
from uuid import uuid4

import pytest
from mysql.connector import Error, IntegrityError

from app.database import connection
from app.services.operations.analytics import RESOURCE_SQL, read_workload

pytestmark = pytest.mark.integration


@pytest.fixture
def cur(mysql_db):
    with mysql_db.cursor() as cursor:
        cursor.execute("SET @actor_id=1")
        cursor.execute("SELECT id FROM instrument WHERE id=3 FOR UPDATE")
        assert cursor.fetchone() == (3,)
        cursor.execute("SELECT id FROM technician WHERE id=2 FOR UPDATE")
        assert cursor.fetchone() == (2,)
        yield cursor


@pytest.fixture
def slot(cur):
    cur.execute("SELECT CURDATE() + INTERVAL 90 DAY")
    return datetime.combine(cur.fetchone()[0], time(9))


def plan(cur, start):
    cur.execute("""INSERT INTO maintenance (instrument_id,start_at,end_at,reason)
                   VALUES (3,%s,%s,'检查')""", (start, start + timedelta(hours=1)))
    return cur.lastrowid


def booking(cur, start):
    cur.execute("""INSERT INTO reservation
                   (booking_no,applicant_id,group_id,instrument_id,start_at,end_at,sample_count)
                   VALUES (%s,1,1,3,%s,%s,10)""",
                (uuid4().hex, start, start + timedelta(hours=1)))
    ref = cur.lastrowid
    cur.execute("UPDATE reservation SET status='ASSIGNED',technician_id=2 WHERE id=%s", (ref,))
    return ref


def test_maintenance_rejects_unknown_instrument(cur, slot):
    cur.execute("SELECT COALESCE(MAX(id), 0) + 1 FROM instrument")
    missing_id = cur.fetchone()[0]
    with pytest.raises(IntegrityError) as rejected:
        cur.execute(
            "INSERT INTO maintenance (instrument_id, start_at, end_at, reason) "
            "VALUES (%s, %s, %s, %s)",
            (missing_id, slot, slot + timedelta(hours=1), "测试"),
        )
    assert rejected.value.errno == 1452


def test_overlap(cur, slot):
    booking(cur, slot)
    with pytest.raises(Error, match="预约冲突"):
        plan(cur, slot + timedelta(minutes=59))
    existing = plan(cur, slot + timedelta(hours=1))
    with pytest.raises(Error, match="维护计划冲突"):
        plan(cur, slot + timedelta(minutes=119))
    with pytest.raises(Error, match="预约冲突"):
        cur.execute("UPDATE maintenance SET start_at=%s WHERE id=%s", (slot, existing))
    cur.execute("UPDATE maintenance SET reason='保养' WHERE id=%s", (existing,))
    cur.execute("SELECT start_at,reason,phase FROM v_maintenance WHERE id=%s", (existing,))
    assert cur.fetchone() == (slot + timedelta(hours=1), "保养", "PLANNED")
    cur.execute("UPDATE maintenance SET status='CANCELLED' WHERE id=%s", (existing,))
    assert plan(cur, slot + timedelta(hours=1)) != existing
    with pytest.raises(Error, match="维护计划冲突"):
        booking(cur, slot + timedelta(hours=1))


def test_past(cur):
    cur.execute("SELECT NOW() - INTERVAL 1 HOUR")
    with pytest.raises(Error, match="将来"):
        plan(cur, cur.fetchone()[0])


def test_capacity(cur, slot):
    booking(cur, slot)
    plan(cur, slot + timedelta(hours=2))

    def capacity(minutes, samples=1):
        start = slot + timedelta(minutes=minutes)
        cur.execute(RESOURCE_SQL, (start, start + timedelta(hours=1), samples, 1, 1, 1))
        data = {row[0]: row for row in cur.fetchall()}
        assert 5 not in data
        return data[3][5:]

    assert capacity(60) == (25200, 90, "", 1)
    assert capacity(60, 91)[-2:] == ("当日样品额度不足", 0)
    assert capacity(59)[-2:] == ("预约冲突", 0)
    assert capacity(120)[-2:] == ("维护冲突", 0)


def test_history(cur, slot):
    ref = booking(cur, slot)
    with pytest.raises(Error, match="预约单与仪器不符"):
        cur.execute("""INSERT INTO incident (instrument_id,reservation_id,description)
                       VALUES (2,%s,'错误关联')""", (ref,))

    def status():
        cur.execute("SELECT status FROM instrument WHERE id=3")
        return cur.fetchone()[0]

    def event(description):
        cur.execute("""INSERT INTO incident (instrument_id,reservation_id,description)
                       VALUES (3,%s,%s)""", (ref, description))
        return cur.lastrowid

    first = event("过热")
    second = event("漏水")
    assert status() == "FAULT"
    for record, expected in [(first, "FAULT"), (second, "AVAILABLE")]:
        cur.execute("UPDATE incident SET status='RESOLVED',resolution='已排查' WHERE id=%s", (record,))
        assert status() == expected
    cur.execute("""SELECT actor_id,old_data->>'$.description',old_data->>'$.status' FROM history_log
                   WHERE source_type='INCIDENT' AND source_id=%s""", (first,))
    assert cur.fetchone() == (1, "过热", "OPEN")
    with pytest.raises(Error, match="尚未结案"):
        cur.execute("UPDATE incident SET resolution='重写' WHERE id=%s", (first,))


def test_monthly(cur, mysql_db):
    cur.execute("SET @labshare_history=1")
    try:
        cur.execute("""INSERT INTO reservation
                       (booking_no,applicant_id,group_id,instrument_id,start_at,end_at,sample_count,
                        technician_id,status,actual_start,actual_end,actual_samples)
                       VALUES (%s,1,1,3,'2020-02-01 09:00','2020-02-01 11:00',5,2,'COMPLETED',
                               '2020-02-01 09:00','2020-02-01 11:00',5)""", (uuid4().hex,))
        ref = cur.lastrowid
    finally:
        cur.execute("SET @labshare_history=0")
    for message in ("故障", "样品损坏"):
        cur.execute("""INSERT INTO incident (instrument_id,reservation_id,description,reported_at)
                       VALUES (3,%s,%s,'2020-02-01 10:00')""", (ref, message))
    cur.execute("CALL monthly_report(1,'2020-02-01')")
    devices = {row[0]: row for row in cur.fetchall()}
    while cur.nextset():
        cur.fetchall()
    assert devices[3][3:8] == (1, 7200, 29 * 28800, 2, 0)
    assert float(devices[3][8]) == pytest.approx(0.8621)
    assert devices[4][3] == 0
    assert 5 not in devices


    with mysql_db.cursor(dictionary=True) as reader:
        result = read_workload(reader, 1, 2, "2020-02-01", "2020-02-02")
        assert result["summary"] == {"completed_count": 1, "used_seconds": 7200, "samples": 5}
        assert {e["description"] for e in result["items"]} == {"故障", "样品损坏"}


def test_running_restore(cur, slot):
    ref = booking(cur, slot)
    cur.execute("SET timestamp=UNIX_TIMESTAMP(%s)", (slot + timedelta(minutes=1),))
    try:
        cur.execute("UPDATE reservation SET status='RUNNING',actual_start=NOW() WHERE id=%s", (ref,))
        cur.execute("""INSERT INTO incident (instrument_id,reservation_id,description)
                       VALUES (3,%s,'停机')""", (ref,))
        issue = cur.lastrowid
        with pytest.raises(Error, match="处理异常"):
            cur.execute("""UPDATE reservation SET status='COMPLETED',actual_end=NOW(),actual_samples=8
                           WHERE id=%s""", (ref,))
        cur.execute("UPDATE incident SET status='RESOLVED',resolution='已恢复' WHERE id=%s", (issue,))
        cur.execute("SELECT status FROM instrument WHERE id=3")
        assert cur.fetchone() == ("IN_USE",)
    finally:
        cur.execute("SET timestamp=0")


def test_active_plan(cur, slot):
    plan(cur, slot)
    try:
        for minutes, state in [(0, "MAINTENANCE"), (60, "AVAILABLE")]:
            cur.execute("SET timestamp=UNIX_TIMESTAMP(%s)", (slot + timedelta(minutes=minutes),))
            cur.execute("SELECT current_status FROM v_instrument_state WHERE id=3")
            assert cur.fetchone() == (state,)
    finally:
        cur.execute("SET timestamp=0")


def test_http(client, slot):
    with client.session_transaction() as session:
        session["user_id"] = 1
    for path in ("maintenance", "incidents", "reports", "reports/monthly?month=2026-11",
                 "reports/workload?technician_id=1&start_at=2025-01-01&end_at=2025-01-02"):
        response = client.get("/api/v1/" + path)
        assert response.status_code == 200, (path, response.json)
    assert client.get("/api/v1/reports/monthly?month=2027-13").status_code == 400
    assert client.get("/api/v1/reports/workload?technician_id=4&start_at=2025-01-01&end_at=2025-01-02").status_code == 404
    args = {"start_at": slot.isoformat(), "end_at": (slot + timedelta(hours=1)).isoformat()}
    response = client.get("/api/v1/resources", query_string=args)
    assert response.status_code == 200
    assert all(item["id"] != "5" for item in response.json["data"]["items"])
    assert client.post("/api/v1/maintenance", json={
        **args, "instrument_id": 5, "reason": "跨实验室"
    }).status_code == 404
    assert client.post("/api/v1/incidents", json={"instrument_id": 5, "description": "跨实验室"}).status_code == 404


def test_audit_actor_is_connection_local():
    # MySQL may cache a trigger after first use by a signed-in session. A fresh
    # background connection has no actor and must not inherit an ID or write 0.
    for actor in (1, None, 4, None):
        instrument = 5 if actor == 4 else 4
        with connection() as db, db.cursor() as cursor:
            if actor:
                cursor.execute("SET @actor_id=%s", (actor,))
            cursor.execute("SELECT status FROM instrument WHERE id=%s FOR UPDATE", (instrument,))
            assert cursor.fetchone() == ("AVAILABLE",)
            cursor.execute("UPDATE instrument SET status='FAULT' WHERE id=%s", (instrument,))
            cursor.execute("""SELECT actor_id FROM history_log WHERE instrument_id=%s
                              ORDER BY id DESC LIMIT 1""", (instrument,))
            assert cursor.fetchone() == (actor,)
            db.rollback()
