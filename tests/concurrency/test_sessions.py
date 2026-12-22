# 实现责任人：唐林
"""Transport check only. Reservation contention is covered in test_contention.py."""

import pytest

from app.database import connection


@pytest.mark.concurrency
def test_two_active_sessions(mysql_db):
    with connection() as other, mysql_db.cursor() as first, other.cursor() as second:
        first.execute("SELECT CONNECTION_ID()")
        second.execute("SELECT CONNECTION_ID()")
        assert first.fetchone() != second.fetchone()
