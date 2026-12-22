# 实现责任人：钟启隽
"""Load local development defaults without overriding shell variables."""

import os
from pathlib import Path

from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parents[1]


class ConfigurationError(RuntimeError):
    pass


def database_options():
    load_dotenv(ROOT / ".env", interpolate=False)
    names = ("HOST", "PORT", "DATABASE", "USER", "PASSWORD", "CONNECT_TIMEOUT")
    values = {key: os.getenv("MYSQL_" + key) for key in names}
    missing = ["MYSQL_" + key for key, value in values.items() if not value]
    if missing:
        raise ConfigurationError("缺少配置 " + ", ".join(missing))
    try:
        port = int(values["PORT"])
        timeout = int(values["CONNECT_TIMEOUT"])
        if not 1 <= port <= 65535 or timeout < 1:
            raise ValueError
    except ValueError as exc:
        raise ConfigurationError("请检查 MYSQL_PORT 和 MYSQL_CONNECT_TIMEOUT") from exc
    return {
        "host": values["HOST"],
        "port": port,
        "user": values["USER"],
        "password": values["PASSWORD"],
        "database": values["DATABASE"],
        "connection_timeout": timeout,
        "charset": "utf8mb4",
        "autocommit": False,
    }
