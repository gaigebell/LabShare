# 实现责任人：唐林
"""Real MySQL reservation tests. Each non-HTTP scenario rolls back as a unit."""

from datetime import datetime, time, timedelta

import pytest
from mysql.connector import Error

from app.database import transaction
from app.services.reservation.bookings import apply_action, insert_booking

pytestmark = pytest.mark.integration


def slot(c):
    c.execute("SELECT CURRENT_DATE()")
    return datetime.combine(c.fetchone()[0] + timedelta(days=90), time(9))


def request_slot(c, start, minutes=60, samples=3, instrument=2):
    return insert_booking(c, 1, instrument, 1, 1, start, start+timedelta(minutes=minutes), samples)


def rejection(c, booking, message, technician=1):
    with pytest.raises(Error, match=message) as failure:
        apply_action(c, 1, booking, "assign", technician)
    assert failure.value.errno == 1644
    c.execute("SELECT status,technician_id FROM reservation WHERE id=%s", (booking,))
    assert c.fetchone() == ("PENDING", None)


def test_assign_limits(mysql_db):
    with mysql_db.cursor() as c:
        start = slot(c)
        one = request_slot(c, start)
        apply_action(c, 1, one, "assign", 1)
        rejection(c, request_slot(c, start+timedelta(minutes=59)), "预约时段冲突", 2)
        rejection(c, request_slot(c, start, instrument=3), "技术员排班冲突")
        adjacent = start + timedelta(hours=1)
        rejection(c, request_slot(c, adjacent, 421, 97), "超出单日最大机时")
        rejection(c, request_slot(c, adjacent, 420, 98), "超出单日最大样品数")
        exact = request_slot(c, adjacent, 420, 97)
        apply_action(c, 1, exact, "assign", 1)
        apply_action(c, 1, exact, "cancel")
        replacement = request_slot(c, adjacent, 420, 97)
        apply_action(c, 1, replacement, "assign", 1)
        with pytest.raises(Error, match="状态变更"):
            apply_action(c, 1, exact, "assign", 1)
        with pytest.raises(Error, match="状态变更"):
            apply_action(c, 1, replacement, "complete", samples=7)


def test_qualification_and_scope(mysql_db):
    with mysql_db.cursor() as c:
        start = slot(c)
        booking = request_slot(c, start)
        rejection(c, booking, "不属于本实验室", 4)
        rejection(c, booking, "资质覆盖", 3)
        with pytest.raises(Error, match="不属于本实验室"):
            apply_action(c, 2, booking, "cancel")
        c.execute("SET @actor_id=1")
        c.execute("SELECT id FROM technician WHERE id=1 FOR UPDATE")
        c.fetchone()
        for minutes in (59, 60):
            c.execute("UPDATE qualification SET valid_until=%s WHERE technician_id=1 AND category_id=1",
                      (start+timedelta(minutes=minutes),))
            if minutes < 60:
                rejection(c, booking, "资质覆盖")
            else:
                apply_action(c, 1, booking, "assign", 1)


def test_maintenance_both_directions(mysql_db):
    with mysql_db.cursor() as c:
        start = slot(c)
        booking = request_slot(c, start)
        plan = "INSERT INTO maintenance(instrument_id,start_at,end_at,reason) VALUES (2,%s,%s,%s)"
        values = (start, start+timedelta(hours=1), "B 联调")
        c.execute(plan, values)
        maintenance = c.lastrowid
        rejection(c, booking, "维护计划冲突")
        c.execute("UPDATE maintenance SET status='CANCELLED' WHERE id=%s", (maintenance,))
        apply_action(c, 1, booking, "assign", 1)
        with pytest.raises(Error, match="已有预约冲突"):
            c.execute(plan, values)


def test_time_rules(mysql_db):
    with mysql_db.cursor() as c:
        start = slot(c)
        with pytest.raises(Error, match="早于当前时间"):
            request_slot(c, start-timedelta(days=100))
        with pytest.raises(Error, match="同一天"):
            request_slot(c, start, 950)
        c.execute("UPDATE instrument SET open_time='10:00:00' WHERE id=2")
        with pytest.raises(Error, match="超出开放时间"):
            request_slot(c, start)
        with pytest.raises(Error, match="关系无效"):
            insert_booking(c, 1, 2, 1, 2, start+timedelta(hours=1),
                           start+timedelta(hours=2), 5)


def test_lifecycle(mysql_db):
    with mysql_db.cursor() as c:
        start = slot(c)
        booking = request_slot(c, start)
        apply_action(c, 1, booking, "assign", 1)
        with pytest.raises(Error, match="预约时段内"):
            apply_action(c, 1, booking, "start")
        # A connection-local clock keeps this test independent of wall time.
        c.execute("SET TIMESTAMP=UNIX_TIMESTAMP(%s)", (start,))
        apply_action(c, 1, booking, "start")
        c.execute("SELECT status FROM instrument WHERE id=2")
        assert c.fetchone() == ("IN_USE",)
        c.execute("INSERT INTO incident(instrument_id,reservation_id,description) "
                  "VALUES(2,%s,'B 联调')", (booking,))
        event = c.lastrowid
        c.execute("SET TIMESTAMP=UNIX_TIMESTAMP(%s)", (start+timedelta(minutes=50),))
        with pytest.raises(Error, match="异常"):
            apply_action(c, 1, booking, "complete", samples=2)
        c.execute("UPDATE incident SET status='RESOLVED',resolution='已核查' WHERE id=%s", (event,))
        with pytest.raises(Error, match="样品数"):
            apply_action(c, 1, booking, "complete", samples=0)
        apply_action(c, 1, booking, "complete", samples=2)
        c.execute("""
            SELECT r.status,i.status,TIMESTAMPDIFF(SECOND,actual_start,actual_end),actual_samples
              FROM reservation r JOIN instrument i ON i.id=r.instrument_id WHERE r.id=%s
        """, (booking,))
        assert c.fetchone() == ("COMPLETED", "AVAILABLE", 3000, 2)
        with pytest.raises(Error, match="状态变更"):
            apply_action(c, 1, booking, "cancel")
        # Released slot, but the entire booked hour still contributes to the daily quota.
        following = request_slot(c, start+timedelta(minutes=55), 421)
        rejection(c, following, "超出单日最大机时")


def test_atomic_failure(mysql_db):
    with mysql_db.cursor() as c:
        start = slot(c)
        c.execute("SELECT COUNT(*) FROM history_log WHERE instrument_id=2")
        before = c.fetchone()
    with pytest.raises(RuntimeError, match="强制失败"):
        with transaction() as db, db.cursor() as c:
            booking = request_slot(c, start)
            apply_action(c, 1, booking, "assign", 1)
            c.execute("SET TIMESTAMP=UNIX_TIMESTAMP(%s)", (start,))
            apply_action(c, 1, booking, "start")
            c.execute("SET TIMESTAMP=UNIX_TIMESTAMP(%s)", (start+timedelta(minutes=40),))
            apply_action(c, 1, booking, "complete", samples=3)
            c.execute("SELECT COUNT(*) FROM history_log WHERE instrument_id=2")
            assert c.fetchone() == (before[0]+2,)
            raise RuntimeError("完成登记后、提交前强制失败")
    with mysql_db.cursor() as c:
        c.execute("SELECT COUNT(*) FROM reservation WHERE id=%s", (booking,))
        assert c.fetchone() == (0,)
        c.execute("SELECT status FROM instrument WHERE id=2")
        assert c.fetchone() == ("AVAILABLE",)
        c.execute("SELECT COUNT(*) FROM history_log WHERE instrument_id=2")
        assert c.fetchone() == before
        print("完成登记后强制失败并回滚，独立连接复查新增预约 0，仪器 AVAILABLE，新增状态日志 0。")


def test_api_workflow(client, mysql_db):
    with client.session_transaction() as session:
        session["user_id"] = 1
    with mysql_db.cursor() as c:
        start = slot(c) + timedelta(days=5)
    root = "/api/v1/reservations"
    assert client.get(root).json["data"]["applicants"]
    body = dict(applicant_id=1, group_id=1, start_at=start.isoformat(),
                end_at=(start+timedelta(hours=1)).isoformat(), sample_count=3)
    assert client.post(root, json=dict(body, instrument_id=5)).status_code == 404
    response = client.post(root, json=dict(body, instrument_id=2))
    assert response.status_code == 201
    booking = response.json["data"]["id"]
    path = root+"/"+booking
    try:
        listed = client.get(root).json["data"]["items"]
        assert listed[0]["booking_no"] == response.json["data"]["booking_no"]
        people = client.get(path+"/candidates").json["data"]["items"]
        assert {"1", "2"} <= {p["id"] for p in people}
        assert {"3", "4"}.isdisjoint(p["id"] for p in people)
        rejected = client.post(path+"/assign", json={"technician_id": 3})
        assert rejected.status_code == 409
        assert "资质" in rejected.json["error"]["message"]
        assigned = client.post(path+"/assign", json={"technician_id": 1})
        assert assigned.json["data"]["status"] == "ASSIGNED"
        assert booking in {r["id"] for r in client.get("/api/v1/experiments").json["data"]["items"]}
        assert client.post("/api/v1/experiments/"+booking+"/start").status_code == 409
    finally:
        assert client.post(path+"/cancel").json["data"]["status"] == "CANCELLED"
