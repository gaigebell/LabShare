# 实现责任人：钟启隽
import pytest

pytestmark = pytest.mark.integration


def test_mysql_settings(mysql_db):
    with mysql_db.cursor() as cursor:
        cursor.execute("SELECT VERSION(), @@default_storage_engine, @@character_set_database")
        version, engine, charset = cursor.fetchone()
        assert version.startswith("8.4.")
        assert engine == "InnoDB"
        assert charset == "utf8mb4"


def test_database_health(client):
    response = client.get("/health/db")
    assert response.status_code == 200
    assert response.json["data"] == {"database": "ok"}
