"""One connection per unit of work. Pass the connection into nested services."""

from contextlib import contextmanager

import mysql.connector

from .config import database_options


@contextmanager
def connection():
    db = mysql.connector.connect(**database_options())
    try:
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
