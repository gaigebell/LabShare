# 实现责任人：钟启隽
"""Install schema and programmable objects. Seed only an isolated new demo DB."""
import argparse
from secrets import token_urlsafe

from mysql.connector import Error
from werkzeug.security import generate_password_hash

from app.config import ROOT, ConfigurationError
from app.database import connection

SQL = ROOT / "database"
STRUCTURE = ("schema", "views", "procedures", "triggers", "indexes")


def run_file(cursor, path):
    sql = path.read_text(encoding="utf-8")
    if any(line.strip() and not line.lstrip().startswith("--") for line in sql.splitlines()):
        cursor.execute(sql)
        while cursor.nextset():
            pass
        print(f"Applied {path.name}")


def seed(cursor):
    cursor.execute("SELECT COUNT(*) FROM center")
    if cursor.fetchone()[0]:
        raise SystemExit("已有数据请去掉 --demo。")
    for path in sorted((SQL / "seed").glob("*.sql")):
        run_file(cursor, path)
    for name, supervisor, tech in [('manager',1,None),('tech1',None,1),
                                   ('tech2',None,2),('manager2',2,None)]:
        password = token_urlsafe(15)
        with (ROOT / ".env").open("a", encoding="utf-8") as env:
            env.write(f"\nDEMO_{name.upper()}={password}\n")
        cursor.execute("INSERT INTO system_user(username,password_hash,role_code,supervisor_id,technician_id)"
                       " VALUES(%s,%s,%s,%s,%s)", (name, generate_password_hash(password),
                       'SUPERVISOR' if supervisor else 'TECHNICIAN',supervisor,tech))


def initialize(demo=False):
    with connection() as db, db.cursor() as cursor:
        for directory in STRUCTURE:
            for path in sorted((SQL / directory).glob("*.sql")):
                run_file(cursor, path)
        if demo:
            seed(cursor)
        db.commit()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--demo", action="store_true")
    try:
        initialize(parser.parse_args().demo)
    except ConfigurationError as error:
        raise SystemExit(str(error)) from None
    except Error as error:
        raise SystemExit(f"MySQL {error.errno}: {error.msg}") from None
