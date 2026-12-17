"""Transport check only. Reservation contention is a separate M4 test."""

import pytest

from app.database import connection


@pytest.mark.concurrency
def test_two_active_sessions(mysql_db):
    with connection() as other, mysql_db.cursor() as first, other.cursor() as second:
        first.execute("SELECT CONNECTION_ID()")
        second.execute("SELECT CONNECTION_ID()")
        assert first.fetchone() != second.fetchone()
