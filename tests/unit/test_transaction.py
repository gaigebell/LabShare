# 实现责任人：钟启隽
from unittest.mock import MagicMock, Mock, call

import pytest

from app import database


@pytest.fixture
def fake_db(monkeypatch):
    db = Mock()
    db.cursor.return_value = MagicMock()
    monkeypatch.setattr(database, "database_options", lambda: {})
    monkeypatch.setattr(database.mysql.connector, "connect", lambda: db)
    return db


def test_commit_and_close(fake_db):
    with database.transaction() as db:
        assert db is fake_db
        db.commit.assert_not_called()
    assert fake_db.method_calls == [call.cursor(), call.start_transaction(), call.commit(), call.close()]


def test_failed_commit_rolls_back_and_propagates(fake_db):
    fake_db.commit.side_effect = RuntimeError("commit failed")
    with pytest.raises(RuntimeError, match="commit failed"):
        with database.transaction():
            pass
    assert fake_db.method_calls == [
        call.cursor(), call.start_transaction(), call.commit(), call.rollback(), call.close()
    ]
