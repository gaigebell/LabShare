# 实现责任人：钟启隽
import pytest

from app.database import transaction

pytestmark = pytest.mark.integration


def test_tables(mysql_db):
    expected = {
        "center", "laboratory", "supervisor", "technician", "instrument_category",
        "instrument", "qualification", "qualification_audit", "system_user",
        "research_group", "applicant", "applicant_group", "reservation",
        "maintenance", "incident", "history_log",
    }
    with mysql_db.cursor() as cursor:
        cursor.execute(
            "SELECT table_name, engine, table_collation FROM information_schema.tables "
            "WHERE table_schema = DATABASE() AND table_type = %s", ("BASE TABLE",)
        )
        tables = {name: (engine, collation) for name, engine, collation in cursor}
    assert expected <= tables.keys()
    for name in expected:
        engine, collation = tables[name]
        assert engine == "InnoDB"
        assert collation.startswith("utf8mb4_")


def test_rollback_on_failure(mysql_db):
    from uuid import uuid4

    code = uuid4().hex
    with pytest.raises(RuntimeError, match="abort"):
        with transaction() as db, db.cursor() as cursor:
            cursor.execute("INSERT INTO center (code, name) VALUES (%s, %s)", (code, "回滚"))
            raise RuntimeError("abort")
    with mysql_db.cursor() as cursor:
        cursor.execute("SELECT COUNT(*) FROM center WHERE code = %s", (code,))
        assert cursor.fetchone() == (0,)
