# 实现责任人：钟启隽
"""Generate numbered course SQL and a schema-only installation bundle."""
from pathlib import Path

from scripts.init_database import ROOT, SQL, STRUCTURE

EXPORT = ROOT / "artifacts" / "sql"
NAMES = ("create_tables", "create_views", "create_procedures", "create_triggers",
         "create_indexes", "insert_test_data", "create_roles")


def assemble(folder: Path):
    sections = []
    for file in sorted(folder.glob("*.sql")):
        text = file.read_text(encoding="utf-8").strip()
        sections.append(f"-- {file.relative_to(SQL).as_posix()}\n{text}\n")
    if not sections:
        raise ValueError(f"Missing SQL for {folder.name}")
    return "\n".join(sections)


def export():
    EXPORT.mkdir(parents=True, exist_ok=True)
    groups = []
    for index, (name, directory) in enumerate(
        zip(NAMES, (*STRUCTURE, "seed", "permissions"), strict=True), start=1
    ):
        script = assemble(SQL / directory)
        filename = f"{index:02}_{name}.sql"
        (EXPORT / filename).write_text(script, encoding="utf-8", newline="\n")
        if directory in STRUCTURE:
            groups.append(f"-- {filename}\n{script}")
    (EXPORT / "labshare_all.sql").write_text(
        "-- Empty database only. Equivalent to 01 through 05.\n" + "\n".join(groups),
        encoding="utf-8", newline="\n"
    )
    (EXPORT / "README.md").write_text(
        (ROOT / "docs" / "sql_delivery.md").read_text(encoding="utf-8"), encoding="utf-8"
    )


if __name__ == "__main__":
    export()
