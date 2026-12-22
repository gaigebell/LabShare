# 实现责任人：钟启隽
"""Provision local development secrets once, without printing them."""

from pathlib import Path
from secrets import token_hex

ROOT = Path(__file__).resolve().parents[1]


def create_env():
    lines = (ROOT / ".env.example").read_text(encoding="utf-8").splitlines()
    for index, line in enumerate(lines):
        if line in ("MYSQL_PASSWORD=", "MYSQL_ROOT_PASSWORD="):
            lines[index] = line + token_hex(24)
    try:
        with (ROOT / ".env").open("x", encoding="utf-8") as stream:
            stream.write("\n".join(lines) + "\n")
    except FileExistsError:
        print("Existing .env preserved.")
    else:
        print("Created .env with local credentials.")


if __name__ == "__main__":
    create_env()
