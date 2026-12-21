# DBMS Basics

A database is an organized collection of data. A database management system (DBMS) is the software that stores records, answers requests, controls access and helps recover after a failure. The SQL language describes many of those requests.

## Goal

Follow one sign-in record from a log collector to a report. Decide where to enforce uniqueness, when to acknowledge a write, and which copy to restore if something goes wrong.

## Prerequisites

No previous SQL experience is needed. Use [the offline event lab](../../labs/docs/01-event-lab.md) to follow the examples on a laptop. All sample identities are fictional.

## Steps

### 1. What a DBMS does

Imagine two collectors submitting a copy of the same sign-in at almost the same time. Two text files can each show one successful write, yet a combined report counts two events. A database can check a unique rule while accepting concurrent writes. The application still has to recognize a duplicate and decide whether to retry, reject it or investigate conflicting content.

| Component | Job during a write | Signal to inspect |
|---|---|---|
| Client or driver | Connect, authenticate and send typed parameters | Login result, timeout and server address |
| Session | Hold the current identity, settings and transaction state | User, connection ID, database and application name |
| Parser and planner | Resolve names and choose a way to reach rows | Query plan and estimated row counts |
| Executor | Read or change rows while applying constraints and concurrency rules | Returned rows, errors and lock waits |
| Buffer and storage manager | Cache frequently used pages and write persistent changes | Reads, writes, free space and latency |
| Recovery mechanism | Record changes so a crash can be recovered under configured durability settings | Journal, redo or write-ahead log and recovery status |

For example, the collector can send a parameterized insert, the server can validate the host and save the event, and the client can receive a successful commit. If the connection fails just after the commit, the application may never receive the confirmation. A stable unique event key makes a retry safe to evaluate. Commit behavior depends on the engine and durability settings.

### 2. Two main types of databases

A relational database represents facts in tables joined by keys. Non-relational systems include several different designs. A product can support more than one model.

| Workload | Useful starting point | Trade-off to test |
|---|---|---|
| Local practice, embedded app or offline inventory | SQLite | File access and one simultaneous writer |
| Shared business records, roles and joins | PostgreSQL, MySQL, MariaDB, SQL Server or Oracle Database | Service administration, concurrency and recovery requirements |
| Nested records usually read together | A document store such as MongoDB | Validation and duplication across documents |
| Fast lookups or short-lived counters | Redis | Expiry, memory limits, persistence and failure behavior |
| Large scans over historical events | A column-oriented analytical system | Scan cost, freshness and late data |

Choose using the actual queries, write rate, retention period, isolation requirements, recovery target and operational skills. SQL support alone does not decide whether a system suits the workload.

### 3. RDBMS and SQL

A relational DBMS uses a schema [description of data structures and rules]. A table has named columns and rows. A primary key identifies one row. A foreign key requires the referenced row to exist when a non-null reference is supplied and enforced. An index [additional lookup structure] can shorten a search at the cost of space and extra writes.

In the event lab, one host has many events and an event can have several notes. Store the hostname once in hosts. Link events using host_id. Adding a second note must not create a second sign-in. The row being counted is called the grain [what one row represents].

<a id="4-sql-is-a-hybrid-language-4-in-1"></a>

### 4. SQL statement families

The old four-group shorthand omitted transaction control. These are useful teaching categories. Vendors sometimes classify SELECT as part of data manipulation.

| Family | Meaning | Examples |
|---|---|---|
| DQL | Read and summarize | SELECT |
| DDL | Define structures | CREATE, ALTER, DROP |
| DML | Modify records | INSERT, UPDATE, DELETE |
| DCL | Manage permissions | GRANT, REVOKE |
| TCL | Choose which changes become permanent | BEGIN or START TRANSACTION, SAVEPOINT, COMMIT, ROLLBACK |

CRUD [create, read, update and delete records] describes common application behavior. Creating a row uses INSERT. Creating the table itself uses CREATE TABLE. Backups, service installation and file permissions often need a separate tool or operating-system action.

## Verify

Run only the row matching your database. Identify your engine and active destination before making any change.

| Platform | Read-only check |
|---|---|
| SQLite | `SELECT sqlite_version();` and `PRAGMA database_list;` |
| PostgreSQL | `SELECT version(), current_database(), current_user;` |
| MySQL or MariaDB | `SELECT VERSION(), DATABASE(), CURRENT_USER();` |
| SQL Server | `SELECT @@VERSION, DB_NAME(), SUSER_SNAME();` |
| Oracle Database | `SELECT SYS_CONTEXT('USERENV','CON_NAME'), USER FROM dual;` |

In the event lab, `SELECT COUNT(*) FROM hosts;` returns 4. The event table has 9 rows. Predict whether counting events alone could reveal the fourth host, which sent no events.

## Troubleshooting

A table can be absent from the current database, outside the active schema or hidden by permissions. Check all three before creating a replacement. A connection error occurs before your query can execute. Investigate the endpoint, service and login first. If an object already exists, inspect its definition and ownership. Recreating an unknown table can destroy data.

## References

[PostgreSQL concepts](https://www.postgresql.org/docs/16/tutorial-concepts.html) · [SQLite architecture](https://www.sqlite.org/arch.html) · [MySQL introduction](https://dev.mysql.com/doc/refman/8.4/en/introduction.html) · [SQL basics](../../sql/docs/02-sql-basics.md)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Next · Start the offline SQLite database lab](../../labs/docs/01-event-lab.md)
