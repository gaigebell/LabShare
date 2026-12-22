# 实现责任人：钟启隽
import os
from datetime import datetime, timedelta
from uuid import uuid4

import pytest
from mysql.connector import Error

from app.database import connection

pytestmark = pytest.mark.integration


def sign_in(client, name):
    with connection():
        response = client.post("/api/v1/auth/login", json={
            "username": name, "password": os.environ["DEMO_" + name.upper()]})
        assert response.status_code == 200


def test_staff_visibility(client):
    sign_in(client, "tech1")
    result = client.get("/api/v1/auth/profile")
    assert result.status_code == 200
    assert {x["id"] for x in result.json["data"]["items"]} == {1}
    assert client.get("/api/v1/master-data").status_code == 403
    assert client.post("/api/v1/auth/logout").status_code == 200
    assert client.get("/api/v1/auth").status_code == 401


@pytest.mark.parametrize("name,expected", [("tech1",1),("tech2",2)])
def test_db_roles(name, expected):
    with connection(identity=name) as db, db.cursor() as cur:
        cur.execute("SELECT DISTINCT id FROM v_my_profile")
        assert cur.fetchall() == [(expected,)]
        for sql in ["SELECT * FROM technician", "UPDATE technician SET name=name WHERE id=1"]:
            with pytest.raises(Error) as err:
                cur.execute(sql)
            assert err.value.errno == 1142
    with connection(identity="manager") as db, db.cursor() as cur:
        cur.execute("SELECT DISTINCT laboratory_id FROM v_lab_roster")
        assert cur.fetchall() == [(1,)]


def test_renew_and_scope(client, mysql_db):
    sign_in(client, "manager")
    base = "/api/v1/master-data/technicians"
    staff = dict(name="回归测试",staff_no=uuid4().hex,contact="分机 120")
    r = client.post(base, json=staff)
    assert r.status_code == 201
    uid = r.json["data"]["id"]
    assert client.post(base, json=staff).status_code == 409
    assert client.patch(base + "/4", json=staff).status_code == 404
    today = datetime.now().date()
    q = dict(technician_id=uid,category_id=1,grade="初级",
             valid_from=str(today),valid_until=str(today + timedelta(days=10)))
    url = "/api/v1/qualifications"
    result = client.post(url, json=q)
    assert result.status_code == 201
    key = result.json["data"]["id"]
    rows = client.get(url).json["data"]["items"]
    assert any(row["id"] == key and row["expiring"] for row in rows)
    assert client.patch(f"{url}/{key}",json=q).status_code == 400
    q.update(grade="高级",valid_until=str(today+timedelta(days=365)))
    assert client.patch(f"{url}/{key}",json=q).status_code == 200
    with mysql_db.cursor() as cur:
        cur.execute("""SELECT old_data->>'$.grade',actor_id FROM history_log
            WHERE source_type='QUALIFICATION' AND source_id=%s""",(key,))
        assert cur.fetchall() == [("初级",1)]
    assert client.post(f"{base}/{uid}/retire").status_code == 200


def test_assets(client):
    sign_in(client, "manager")
    listing = client.get("/api/v1/master-data")
    assert listing.status_code == 200
    devices = listing.json["data"]["instruments"]
    assert any(d["asset_no"] == "EM-0001" and d["open_time"] == "00:00:00" for d in devices)
    url = "/api/v1/master-data/instruments"
    payload = dict(name="测试仪器",asset_no="BAD",category_id=1,open_time="08:00",
                   close_time="22:00",daily_limit_seconds=28800,daily_sample_limit=80)
    assert client.post(url,json=payload).status_code == 400
    suffix = uuid4().int
    payload["asset_no"] = "Z" + chr(65+suffix%26) + "-" + str(suffix)[-4:]
    result = client.post(url,json=payload)
    assert result.status_code == 201
    key = result.json["data"]["id"]
    assert client.patch(f"{url}/{key}",json=payload).status_code == 200
    assert client.post(f"{url}/{key}/retire").status_code == 200
    assert client.patch(f"{url}/{key}",json=payload).status_code == 400
