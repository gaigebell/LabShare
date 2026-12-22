# 实现责任人：唐林
from uuid import uuid4

import pytest
from mysql.connector import Error


@pytest.mark.integration
def test_cross_day_rejected(mysql_db):
    # Use a session-local copy to isolate the CHECK from unrelated parent FKs.
    with mysql_db.cursor() as cursor:
        cursor.execute("CREATE TEMPORARY TABLE interval_probe LIKE reservation")
        statement = (
            "INSERT INTO interval_probe "
            "(booking_no, applicant_id, group_id, instrument_id, start_at, end_at, sample_count) "
            "VALUES (%s, %s, %s, %s, %s, %s, %s)"
        )
        start = "2027-01-02 22:00:00"
        cursor.execute(statement, (uuid4().hex, 1, 1, 1, start, "2027-01-02 23:00:00", 1))
        with pytest.raises(Error) as rejected:
            cursor.execute(statement, (uuid4().hex, 1, 1, 1, start, "2027-01-03 01:00:00", 1))
        assert rejected.value.errno == 3819
