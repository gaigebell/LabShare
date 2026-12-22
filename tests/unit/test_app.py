# 实现责任人：钟启隽
import pytest
from mysql.connector import Error

from app import create_app, database
from app.config import ConfigurationError, database_options


def test_home(client):
    response = client.get("/")
    assert response.status_code == 200
    assert "LabShare" in response.text


def test_liveness(client):
    assert client.get("/health").json == {
        "ok": True, "data": {"service": "labshare", "status": "ok"}, "error": None
    }


def test_db_down(client, monkeypatch):
    def offline():
        raise Error("secret-trace")

    monkeypatch.setattr(database, "ping_database", offline)
    response = client.get("/health/db")
    assert response.status_code == 503
    assert response.json["error"]["code"] == "DATABASE_UNAVAILABLE"
    assert "secret-trace" not in response.text
    assert client.get("/health").status_code == 200


def test_http_errors(client):
    assert client.get("/unknown").json["error"]["code"] == "HTTP_404"
    response = client.post("/health")
    assert response.status_code == 405
    assert "GET" in response.headers["Allow"]


def test_internal_error():
    app = create_app({"TESTING": True})

    @app.get("/fail")
    def fail():
        raise RuntimeError("secret-trace")

    response = app.test_client().get("/fail")
    assert response.status_code == 500
    assert "secret-trace" not in response.text


def test_missing_configuration(monkeypatch):
    monkeypatch.setenv("MYSQL_PASSWORD", "")
    with pytest.raises(ConfigurationError, match="MYSQL_PASSWORD"):
        database_options()
