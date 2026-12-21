# Start the offline SQLite database lab

You receive nine fictional sign-in records from a collector. An administrator says four hosts are enrolled. Check how many reported, whether one sent data late and which successful sign-in followed three failed attempts. No real identities or credentials are needed.

<a id="start-the-offline-database-lab"></a>

## Run it

From the handbook checkout, use Python 3.11 or newer with its standard sqlite3 module. On Windows use `py -3` in place of python3. The script does not install packages or start a service. It creates a private temporary SQLite database with foreign keys enabled for each connection.

```bash
python3 12-databases/labs/scripts/event-lab.py check
python3 12-databases/labs/scripts/event-lab.py reports
python3 12-databases/labs/scripts/event-lab.py shell
```

The first command checks the data, constraints, transactions, two simultaneous connections and a real backup restore. The second prints the three reports. The third opens a simple SQL prompt for your own queries. Enter **one statement at a time**, ending in a semicolon. Use `.clear` to cancel an unfinished statement and `.quit` to exit. Restart shell mode to reset the dataset. Changes made outside an explicit transaction commit immediately in this exercise but the temporary files are removed when the program exits.

The prompt executes SQL with your operating-system permissions. Use only reviewed lab statements. Use only your own lab examples. The prompt cannot isolate untrusted SQL.

## Know the rows before writing a query

| Table | One row represents | Key and expected count |
|---|---|---|
| hosts | One enrolled source | host_id, 4 rows |
| auth_events | One accepted sign-in event | event_id, 9 rows. The pair host_id and source_record must be unique |
| case_notes | One review note attached to an event | note_id, 3 rows. Two notes refer to event 101 |

The fixture uses UTC Unix seconds [seconds since the beginning of 1970 UTC]. occurred_s is the source event time. received_s is arrival at the collector. An actor can be unknown. The record numbers deliberately repeat on different hosts. An actual logging system may also need a channel, tenant and log generation to handle resets.

```sql
SELECT host_id, hostname, zone FROM hosts ORDER BY host_id;
SELECT event_id, actor, outcome, received_s - occurred_s AS delay_s
FROM auth_events ORDER BY event_id;
SELECT note_id, event_id, note_text FROM case_notes ORDER BY note_id;
```

## Write your first SQL statements

Start with the hosts query above. SELECT lists the columns you want, FROM identifies the table, WHERE keeps matching rows and ORDER BY controls the result order. A semicolon ends the statement in this prompt. Single quotes mark text. Try `SELECT hostname FROM hosts WHERE host_id=1;` and expect dc01.

Make a small practice table of your own. Run one statement at a time in the same shell.

```sql
BEGIN;
CREATE TABLE checklist (id INTEGER PRIMARY KEY, task TEXT NOT NULL, done INTEGER DEFAULT 0);
INSERT INTO checklist (id, task) VALUES (1, 'Review dc01');
SELECT id, task, done FROM checklist;
UPDATE checklist SET done=1 WHERE id=1;
SELECT id, task, done FROM checklist;
DELETE FROM checklist WHERE id=1;
SELECT COUNT(*) FROM checklist;
ROLLBACK;
```

CREATE defines the columns. The primary key keeps IDs unique. INSERT adds the row and the default provides a zero. UPDATE changes its last value to one. DELETE removes the selected row and the count becomes zero. Without WHERE an update or delete can affect every row. BEGIN and ROLLBACK let SQLite undo this whole practice change, including table creation. The original three tables remain ready for the investigations. Other engines can commit table definitions separately.


## Check your answers

| Observation | Expected evidence |
|---|---|
| Coverage | dc01 has four records, fs01 two, db01 three and idle01 none |
| Missing identity | Event 106 has NULL actor and a delay of −1 second |
| Late delivery | Event 107 arrives 90 seconds after its recorded source time |
| Equal source times | Events 107 and 109 have different outcomes but the same timestamp |
| Sign-in sequence | Success 104 follows three failures for alex from 192.0.2.10 on dc01 within 60 seconds |
| Recovery | A separate restored copy still contains the fourth host after the live copy loses it |

If the prompt appears to hang, check the final semicolon or close a quoted string. If an unexpected second writer is allowed, confirm both clients opened the same database file. A missing sqlite3 module requires a Python distribution that includes SQLite. Use a writable local temporary directory for the concurrency exercise.

## Inspect the files

[Schema](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/labs/config/01-schema.sql) · [Fictional records](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/labs/config/02-fixtures.sql) · [Report queries](https://github.com/ajettesla/infra-handbook/tree/main/12-databases/labs/config) · [Python runner](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/labs/scripts/event-lab.py)

## References

[Python sqlite3](https://docs.python.org/3/library/sqlite3.html) · [SQLite backup](https://www.sqlite.org/backup.html) · [Database index](../../overview/docs/00-index.md)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · DBMS Basics](../../fundamentals/docs/01-dbms-basics.md) · [Next · Design tables, keys and constraints](../../fundamentals/docs/02-design.md)
