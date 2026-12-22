# 实现责任人：钟启隽
"""One connection per unit of work. Pass the connection into nested services."""

from contextlib import contextmanager

import os
import mysql.connector
from flask import g, has_request_context, request

from .config import ConfigurationError, database_options


@contextmanager
def connection(*, identity=None):
    options = database_options()
    if identity is not None:
        if identity not in {"tech1", "tech2", "manager", "manager2"}:
            raise ValueError("Unknown demo identity")
        options.update(user=identity, password=os.environ["DB_" + identity.upper()])
    elif has_request_context() and request.path.startswith("/api/v1/"):
        if not os.getenv("DB_LABSHARE_WEB"):
            raise ConfigurationError("请先为独立实验库安装角色")
        options.update(user="labshare_web", password=os.environ["DB_LABSHARE_WEB"])
    db = mysql.connector.connect(**options)
    try:
        with db.cursor() as cur:
            cur.execute("SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED")
            actor = g.user["id"] if has_request_context() and g.get("user") else None
            cur.execute("SET @actor_id=%s", (actor,))
        yield db
    finally:
        db.close()


@contextmanager
def transaction():
    """The outermost service owns commit and rollback. Do not nest."""
    with connection() as db:
        db.start_transaction()
        try:
            yield db
            db.commit()
        except Exception:
            db.rollback()
            raise


def ping_database():
    with connection() as db, db.cursor() as cursor:
        cursor.execute("SELECT %s", (1,))
        return cursor.fetchone() == (1,)
