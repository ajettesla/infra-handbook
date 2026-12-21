#!/usr/bin/env python3
"""Run SQL fences from reviewed SQLite lessons only, each on a fresh copy."""
from contextlib import closing
from pathlib import Path
import re
import runpy
import sqlite3

BASE = Path(__file__).resolve().parents[2]
lab = runpy.run_path(str(Path(__file__).with_name("event-lab.py")))
expect = lab["expect"]


def exercise(page):
    # Server dialects and inline examples with intentional errors are excluded.
    source = (BASE / page).read_text(encoding="utf-8")
    blocks = re.findall(r"^```sql\n(.*?)^```", source, re.MULTILINE | re.DOTALL)
    if not blocks:
        raise RuntimeError(f"No SQL examples in {page}")
    with closing(lab["connect"](":memory:")) as db:
        lab["load"](db)
        db.setlimit(sqlite3.SQLITE_LIMIT_ATTACHED, 0)
        results = []
        statements = 0
        for block in blocks:
            pending = ""
            for line in block.splitlines(keepends=True):
                pending += line
                if sqlite3.complete_statement(pending):
                    cur = db.execute(pending)
                    statements += 1
                    if cur.description:
                        results.append(cur.fetchall())
                    pending = ""
            if pending.strip():
                raise RuntimeError(f"Incomplete SQL in {page}")
        expect(db.in_transaction, False)
    print(f"{page}: {statements} SQL statements checked")
    return results


def main():
    start = exercise("labs/docs/01-event-lab.md")
    expect([len(result) for result in start[:3]], [4, 9, 3])
    expect(start[3:], [[(1, "Review dc01", 0)], [(1, "Review dc01", 1)], [(0,)]])
    design = exercise("fundamentals/docs/02-design.md")
    expect(sorted(design[-1]), [(1, 3), (2, 3), (3, 2)])
    reads = exercise("sql/docs/03-read.md")
    expect(reads[1], [(9, 8, 3, 5)])
    expect((reads[-2][-1][1], reads[-1][0][1]), (107, 109))
    joins = exercise("sql/docs/04-joins.md")
    expect(joins[1], [("idle01",)])
    expect(joins[2], [(10, 9, 3)])
    expect(sum(row[1] for row in joins[-1]), 9)
    sets = exercise("sql/docs/05-ctes.md")
    expect([row[1] for row in sets[1]], [7, 2, 0])
    expect(sets[2:], [[("alex",)], [(4,)]])
    windows = exercise("sql/docs/06-windows.md")
    expect(windows[0][6], (3, 107, 90, None, 70))
    expect(windows[1], [(1, 104, 3), (2, 106, 1), (3, 107, 1)])
    changes = exercise("sql/docs/07-changes.md")
    expect(changes[-5:], [[(3,)], [("maintenance",)], [("data",)], [(0,)], [(9,)]])
    trigger = exercise("sql/docs/08-reusable-logic.md")
    expect(trigger[-2:], [[(4, "data", "maintenance")], [(0,)]])
    plans = exercise("performance/docs/01-indexes.md")
    expect(plans[-1], [(102,), (103,), (104,)])
    health = exercise("logging/docs/02-detections.md")
    expect(health[0], [("dc01", 0, 94, "quiet"), ("fs01", 0, 61, "quiet"),
                       ("db01", 1, 10, "arriving"), ("idle01", 0, None, "never seen")])
    investigation = exercise("labs/docs/02-investigation.md")
    expect(investigation[0], [(104, 1, "alex", "192.0.2.10", 3)])
    expect([rows[0][0] for rows in investigation[2:]], [1, 0, 0, 0, 1])
    print("PASS SQLite lesson results, detection boundaries and rollback")


if __name__ == "__main__":
    main()

