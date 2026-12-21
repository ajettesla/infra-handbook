#!/usr/bin/env python3
"""Practice on fresh, fictional SQLite data. No host credentials or network."""
import argparse
from contextlib import closing
from pathlib import Path
import sqlite3
import tempfile

SAMPLES = Path(__file__).resolve().parents[1] / "config"


def sql(name):
    return (SAMPLES / (name + ".sql")).read_text(encoding="utf-8")


def connect(path):
    db = sqlite3.connect(path, timeout=0, isolation_level=None)
    db.execute("PRAGMA foreign_keys = ON")
    if db.execute("PRAGMA foreign_keys").fetchone() != (1,):
        db.close()
        raise RuntimeError("Foreign key enforcement required")
    return db


def load(db):
    db.executescript("BEGIN;\n" + sql("01-schema") + sql("02-fixtures") + "\nCOMMIT;")


def expect(actual, expected):
    if actual != expected:
        raise RuntimeError(f"Expected {expected!r}, got {actual!r}")


def check(db, path):
    expect(db.execute(sql("03-coverage")).fetchall(), [
        ("dc01", 4, 4, 3), ("fs01", 2, 1, 1), ("db01", 3, 3, 1), ("idle01", 0, 0, 0)
    ])
    expect(db.execute(sql("04-delay")).fetchall(), [
        (1, 101, 2, None, None), (1, 102, 3, 10, 11), (1, 103, 5, 10, 12),
        (1, 104, 1, 25, 21), (2, 105, 10, None, None), (2, 106, -1, 65, 54),
        (3, 107, 90, None, 70), (3, 109, 20, 0, 0), (3, 108, 0, 20, None)
    ])
    expect(db.execute(sql("05-sequence")).fetchall(), [(104, 1, "alex", "192.0.2.10", 3)])
    print("PASS coverage, NULLs, delay, gaps and sign-in sequence")
    for statement in (
        "UPDATE auth_events SET host_id=99 WHERE event_id=101",
        "UPDATE auth_events SET outcome='BAD' WHERE event_id=101",
        "UPDATE auth_events SET source_record=1 WHERE event_id=102",
        "DELETE FROM hosts WHERE host_id=1",
    ):
        try:
            db.execute(statement)
        except sqlite3.IntegrityError:
            continue
        raise RuntimeError("Expected a constraint violation")
    db.execute("BEGIN")
    db.execute("UPDATE hosts SET zone=? WHERE host_id=?", ("lab", 4))
    db.execute("SAVEPOINT nested")
    db.execute("DELETE FROM hosts WHERE host_id=4")
    db.execute("ROLLBACK TO nested")
    expect(db.execute("SELECT zone FROM hosts WHERE host_id=4").fetchone(), ("lab",))
    db.rollback()
    expect(db.execute("SELECT zone FROM hosts WHERE host_id=4").fetchone(), ("data",))
    print("PASS constraints, parameter binding, savepoint and rollback")
    expect(db.execute("PRAGMA journal_mode=WAL").fetchone(), ("wal",))
    with closing(connect(path)) as other:
        db.execute("BEGIN IMMEDIATE")
        db.execute("UPDATE hosts SET zone='test' WHERE host_id=4")
        expect(other.execute("SELECT zone FROM hosts WHERE host_id=4").fetchone(), ("data",))
        try:
            other.execute("BEGIN IMMEDIATE")
        except sqlite3.OperationalError as err:
            if getattr(err, "sqlite_errorcode", sqlite3.SQLITE_BUSY) != sqlite3.SQLITE_BUSY:
                raise
        else:
            raise RuntimeError("Second writer unexpectedly succeeded")
        finally:
            db.rollback()
        other.execute("BEGIN IMMEDIATE")
        other.rollback()
    print("PASS concurrent reader, blocked second writer and retry")
    backup = path.with_name("backup.sqlite")
    with closing(connect(backup)) as target:
        db.backup(target)
    db.execute("DELETE FROM hosts WHERE host_id=4")
    with closing(connect(backup)) as source, closing(connect(path.with_name("restore.sqlite"))) as restored:
        source.backup(restored)
        expect(restored.execute("PRAGMA integrity_check").fetchall(), [("ok",)])
        expect(restored.execute("PRAGMA foreign_key_check").fetchall(), [])
        expect(restored.execute("SELECT COUNT(*) FROM hosts").fetchone(), (4,))
        expect(restored.execute("SELECT COUNT(*) FROM auth_events").fetchone(), (9,))
        expect(restored.execute(sql("05-sequence")).fetchall(), [(104, 1, "alex", "192.0.2.10", 3)])
    print("PASS online backup, independent restore, integrity and application checks")


def shell(db):
    print("One SQL statement at a time. End with a semicolon. Use .quit to leave.")
    pending = ""
    while True:
        try:
            line = input("sql> " if not pending else "...> ")
        except EOFError:
            break
        if line.strip() == ".quit":
            break
        if line.strip() == ".clear":
            pending = ""
            continue
        pending += line + "\n"
        if not sqlite3.complete_statement(pending):
            continue
        try:
            result = db.execute(pending)
            if result.description:
                print(" | ".join(col[0] for col in result.description))
                for row in result:
                    print(" | ".join("NULL" if value is None else str(value) for value in row))
            else:
                print("Transaction open" if db.in_transaction else "Statement complete")
        except sqlite3.Error as err:
            print(f"SQLite: {err}")
        pending = ""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("check", "shell", "reports"), nargs="?", default="check")
    args = parser.parse_args()
    if sqlite3.sqlite_version_info < (3, 25, 0):
        parser.error("SQLite 3.25+ required for window functions")
    print("SQLite", sqlite3.sqlite_version)
    with tempfile.TemporaryDirectory(prefix="handbook-db-") as folder:
        path = Path(folder) / "events.sqlite"
        with closing(connect(path)) as db:
            load(db)
            if args.mode == "check":
                check(db, path)
            elif args.mode == "shell":
                shell(db)
            else:
                for name in ("03-coverage", "04-delay", "05-sequence"):
                    print(name)
                    for record in db.execute(sql(name)):
                        print(*record)


if __name__ == "__main__":
    main()
