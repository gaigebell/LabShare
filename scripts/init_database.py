"""Bootstrap an empty development database. Never drop or migrate tables."""

from mysql.connector import Error

from app.config import ROOT, ConfigurationError
from app.database import connection

SCHEMA = ROOT / "database" / "schema"
FILES = ("01_core.sql", "02_reservation.sql", "03_maintenance_incident.sql")


def initialize():
    # Connector/Python >= 9.2 accepts a complete multi-statement SQL script.
    # These files contain trusted DDL only. MySQL commits DDL implicitly.
    with connection() as db, db.cursor() as cursor:
        for filename in FILES:
            sql = (SCHEMA / filename).read_text(encoding="utf-8")
            cursor.execute(sql)
            while cursor.nextset():
                pass
            print(f"Applied {filename}")


if __name__ == "__main__":
    try:
        initialize()
    except ConfigurationError as error:
        raise SystemExit(str(error)) from None
    except Error as error:
        raise SystemExit(f"MySQL {error.errno}: {error.msg}") from None
