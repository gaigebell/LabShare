# 实现责任人：钟启隽
"""Install database identities in the dedicated local Compose demo only."""
import os
from secrets import token_urlsafe
import mysql.connector

from app.config import ROOT, database_options
from scripts.init_database import SQL, run_file


def install():
    options = database_options()
    if options["database"] != "labshare" or options["host"] != "127.0.0.1":
        raise SystemExit("仅支持本地独立 labshare 实例")
    options.update(user="root", password=os.environ["MYSQL_ROOT_PASSWORD"])
    with mysql.connector.connect(**options) as db, db.cursor() as cur:
        cur.execute("SELECT COUNT(*) FROM system_user WHERE username IN ('manager','manager2','tech1','tech2')")
        if cur.fetchone()[0] != 4:
            raise SystemExit("请先在新库安装 --demo 数据")
        for user in ("manager", "manager2", "tech1", "tech2", "labshare_web"):
            key = "DB_" + user.upper()
            secret = os.getenv(key)
            if not secret:
                cur.execute("SELECT COUNT(*) FROM mysql.user WHERE user=%s", (user,))
                if cur.fetchone()[0]:
                    raise SystemExit("已有同名数据库账号，保留原授权并停止")
                secret = token_urlsafe(26)
                with (ROOT / ".env").open("a", encoding="utf-8") as f:
                    f.write(f"\n{key}={secret}\n")
            cur.execute("CREATE USER IF NOT EXISTS %s@'%' IDENTIFIED BY %s", (user, secret))
        run_file(cur, SQL / "permissions" / "roles.sql")


if __name__ == "__main__":
    install()
