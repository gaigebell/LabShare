# 实现责任人：陈思睿
import pytest

from scripts.benchmark_indexes import benchmark


@pytest.mark.performance
def test_plans(mysql_db):
    with mysql_db.cursor() as cur:
        cur.execute("SELECT COUNT(*) FROM reservation")
        if cur.fetchone()[0] < 10_000:
            pytest.skip("Run python -m scripts.generate_test_data for DB05")
    data = benchmark()
    assert data["rows"] >= 10_000
    assert data["matches"] > 0
    assert "ix_reservation_slot_c" not in data["before_plan"]
    assert "ix_reservation_slot_c" in data["after_plan"]
    assert data["before_ms"] > 0 and data["after_ms"] > 0
