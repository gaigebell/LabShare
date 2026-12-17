import pytest
from mysql.connector import IntegrityError


@pytest.mark.integration
def test_maintenance_rejects_unknown_instrument(mysql_db):
    with mysql_db.cursor() as cursor:
        cursor.execute("SELECT COALESCE(MAX(id), 0) + 1 FROM instrument")
        missing_id = cursor.fetchone()[0]
        with pytest.raises(IntegrityError) as rejected:
            cursor.execute(
                "INSERT INTO maintenance (instrument_id, start_at, end_at, reason) "
                "VALUES (%s, %s, %s, %s)",
                (missing_id, "2027-01-02 09:00:00", "2027-01-02 10:00:00", "测试"),
            )
        assert rejected.value.errno == 1452
