# Databases

Follow a sign-in from a collector into a database, query it accurately, decide who can read it and recover it after a mistake. The same four fictional hosts appear in the SQL, administration and monitoring lessons.

## Choose a starting point

| Goal | Route |
|---|---|
| Learn from scratch | Read [DBMS basics](../../fundamentals/docs/01-dbms-basics.md), open the [offline lab](../../labs/docs/01-event-lab.md) and work through the SQL lessons in order |
| Administer an application database | Follow [PostgreSQL](../../postgresql/docs/01-install.md) or [MySQL and MariaDB](../../mysql/docs/01-install-users.md) through access, logging and restore |
| Use Windows and AD | Map an [AD group to a SQL Server role](../../sql-server/docs/01-access.md), then verify a table read through [SQL Server Audit](../../sql-server/docs/02-audit.md) |
| Investigate security events | Study [arrival gaps](../../sql/docs/06-windows.md), [enable selected audit records](../../logging/docs/01-audit-pipeline.md) and [test a sign-in sequence](../../labs/docs/02-investigation.md) |

Start at the repository root with Python 3.11+ and SQLite 3.25+ included in Python. No server installation, cloud account or database password is needed for this route. On Windows substitute `py -3` for python3.

```bash
python3 12-databases/labs/scripts/event-lab.py check
python3 12-databases/labs/scripts/event-lab.py reports
python3 12-databases/labs/scripts/event-lab.py shell
```

Predict which host never reported, which arrival was late and which success followed three failures. Compare your answers with the [lab results](../../labs/docs/01-event-lab.md). Type `.quit` to discard the temporary database. Use a separate practice environment for each server track.

## Guides

### Start here

| Lesson | Practice | Focus |
|---|---|---|
| 01. [DBMS Basics](../../fundamentals/docs/01-dbms-basics.md) | Concepts | Follow one write through a database and understand SQL statement families. |
| 02. [Start the offline SQLite database lab](../../labs/docs/01-event-lab.md) | SQLite | Create a disposable database with four hosts, nine sign-ins and three notes. |
| 03. [Design tables, keys and constraints](../../fundamentals/docs/02-design.md) | SQLite | Model hosts, events and notes. Check keys, types and normalization. |

### SQL and query plans

| Lesson | Practice | Focus |
|---|---|---|
| 04. [Filter, sort and summarize rows](../../sql/docs/03-read.md) | SQLite | Use NULL, CASE, grouping, HAVING and stable pagination. |
| 05. [Join tables without losing or double-counting records](../../sql/docs/04-joins.md) | SQLite | Find quiet hosts and prove how a one-to-many join changes the total. |
| 06. [Build reports with subqueries, CTEs and set operations](../../sql/docs/05-ctes.md) | SQLite | Compute a baseline, create a complete time grid and preserve duplicate evidence. |
| 07. [Window functions and ingestion delay](../../sql/docs/06-windows.md) | SQLite | Use LAG, ROW_NUMBER and running totals while keeping individual events. |
| 08. [Make safe changes and handle retries](../../sql/docs/07-changes.md) | SQLite | Practice parameters, INSERT, UPDATE, DELETE, savepoints and duplicate deliveries. |
| 09. [Views, functions, procedures and triggers](../../sql/docs/08-reusable-logic.md) | SQLite | Build a reporting view and verify that a trigger rolls back with the original write. |
| 10. [Transactions, isolation and lock waits](../../transactions/docs/01-isolation.md) | SQLite | Reproduce a blocked writer and explain snapshots, deadlocks and retries. |
| 11. [Read query plans and design indexes](../../performance/docs/01-indexes.md) | SQLite | Compare the same query with and without a useful index and measure the cost of writes. |

### PostgreSQL

| Lesson | Practice | Focus |
|---|---|---|
| 12. [Install PostgreSQL and trace a connection](../../postgresql/docs/01-install.md) | PostgreSQL 16 | Identify the cluster, client, service, database, schema and authentication rule. |
| 13. [Create a PostgreSQL database and delegate access](../../postgresql/docs/02-roles.md) | PostgreSQL 16 | Separate owner, login, reader and writer privileges. Test a denial and future objects. |
| 14. [Enable PostgreSQL logs and investigate slow sessions](../../postgresql/docs/03-observability.md) | PostgreSQL 16 | Find the real destination, test a log event and identify the session blocking progress. |
| 15. [Restore a PostgreSQL database and plan point-in-time recovery](../../postgresql/docs/04-recovery.md) | PostgreSQL 16 | Test a logical dump, preserve grants and distinguish restoring rows from replaying WAL. |

### MySQL and MariaDB

| Lesson | Practice | Focus |
|---|---|---|
| 16. [Install MySQL or MariaDB and create a reader](../../mysql/docs/01-install-users.md) | Manual | Trace a socket connection, identify the account actually selected and test a grant. |
| 17. [SQL Basics — CREATE, INSERT, UPDATE, SELECT](../../sql/docs/02-sql-basics.md) | MySQL / MariaDB | Create the student table, check eight rows and roll back a delete on MySQL or MariaDB. |
| 18. [Trace errors, slow SQL and account activity](../../mysql/docs/02-logs.md) | Manual | Enable a short slow-query test, distinguish audit products and verify log delivery. |
| 19. [Back up and restore MySQL and MariaDB](../../mysql/docs/03-recovery.md) | Manual | Load shared records, restore into a second database and plan binary log replay. |

### SQL Server and Oracle

| Lesson | Practice | Focus |
|---|---|---|
| 20. [SQL Server on Windows and Active Directory access](../../sql-server/docs/01-access.md) | Manual | Map a Windows group to a login, database user and role. Test both access paths. |
| 21. [Enable SQL Server Audit and prove a table read](../../sql-server/docs/02-audit.md) | Manual | Connect an audit target to server and database policies, then find the action in the file. |
| 22. [SQL Server performance and recovery](../../sql-server/docs/03-recovery.md) | Manual | Compare recovery models, inspect a backup and restore the sample with new file paths. |
| 23. [Oracle services, pluggable databases and Unified Auditing](../../oracle/docs/01-pdb-audit.md) | Manual | Identify the current Oracle container and verify a local audit policy against one table. |

### Operations and security

| Lesson | Practice | Focus |
|---|---|---|
| 24. [Secure database clients, roles and connection pools](../../security/docs/01-clients.md) | Manual | Verify transport and effective rights, budget connections and recover from ambiguous writes. |
| 25. [Capacity, maintenance and safe schema changes](../../operations/docs/01-maintenance.md) | PostgreSQL 16 | Measure table growth, diagnose dead rows and rehearse a change without losing writes. |
| 26. [Replication, failover and disaster recovery](../../operations/docs/02-availability.md) | Manual | Measure replica delay, choose a safe writer and test a recovery objective. |

### Documents, caching and analytics

| Lesson | Practice | Focus |
|---|---|---|
| 27. [Model documents and inspect a MongoDB query](../../nosql/docs/01-mongodb.md) | Manual | Choose embedding or references, test a compound index and separate diagnostics from auditing. |
| 28. [Use Redis keys, expiry and persistence](../../nosql/docs/02-redis.md) | Manual | Test a temporary cache entry, interpret missing keys and compare recovery options. |
| 29. [From operational tables to log analytics](../../analytics/docs/01-warehouse.md) | Manual | Choose event and arrival partitions, control query cost and explain a late event in BigQuery. |

### Logs and investigations

| Lesson | Practice | Focus |
|---|---|---|
| 30. [Enable database auditing and verify collection](../../logging/docs/01-audit-pipeline.md) | Manual | Choose the correct source, run a PostgreSQL audit pilot and follow a record into a SIEM. |
| 31. [Investigate database activity and missing logs](../../logging/docs/02-detections.md) | SQLite | Design testable detections, resolve identity changes and separate late events from silence. |
| 32. [Final lab — prove a sign-in sequence](../../labs/docs/02-investigation.md) | SQLite | Find one success after three failures, then challenge the match with changes to time and identity. |

## Files in this category

| Topic | Files | Purpose |
|---|---|---|
| Offline lab | [Runner](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/labs/scripts/event-lab.py), [lesson checks](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/labs/scripts/check-lessons.py) and [SQL files](https://github.com/ajettesla/infra-handbook/tree/main/12-databases/labs/config) | Schema, sample rows, coverage, delay and sign-in reports |
| Student lab | [Loader](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/sql/scripts/load-demo.sh), [schema](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/sql/config/01-schema.sql), [records](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/sql/config/02-seed.sql), [queries](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/sql/config/03-queries.sql) | Create a new local database and verify eight records |
| PostgreSQL | [Roles](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/postgresql/config/01-roles.sql), [status](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/postgresql/config/02-status.sql), [logging](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/postgresql/config/logging-16.conf), [checks](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/postgresql/scripts/check-postgres.sh) | Permissions, activity, denial evidence and logical restore |
| MySQL and MariaDB | [Container checks](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/mysql/scripts/check-mysql.sh) | Load, rerun protection, reports, grants and logical restore |

## Test coverage

The [checks](https://github.com/ajettesla/infra-handbook/blob/main/.github/workflows/docs.yml) run an offline SQLite lab and use isolated Linux containers for the server tests. Each server uses temporary storage with no network and a private Unix socket. View [workflow results](https://github.com/ajettesla/infra-handbook/actions/workflows/docs.yml) for the revision you study.

| Automated environment | What the checks exercise |
|---|---|
| Python and SQLite | Row counts, missing actors, late arrivals, time boundaries, uniqueness, rollback, two simultaneous clients and independent restore |
| PostgreSQL 16 | Reader and writer rights, new table defaults, denial, slow statement logging, three reports and a logical database restore |
| MySQL 8.4 and MariaDB 11.4 | Original student loader, existing-data protection, reports, allowed read, denied delete, dump and restore to another database |

The checks do not change an installed server. Package installation, external authentication, TLS, audit plugins, Windows, Oracle, MongoDB, Redis, BigQuery, forwarding, replication and full disaster recovery require the stated lab environments. Server examples are specific to the named product. Read the prerequisites before copying commands.

To repeat the container checks on a Linux host with Docker, use a trusted checkout and an authorized Docker account. Run from the repository root. The first run can download the official images. Review image versions and local Docker permissions before running.

```bash
(
  set -eu
  for image in postgres:16 mysql:8.4 mariadb:11.4; do
    account=mysql
    script=mysql/scripts/check-mysql.sh
    if [ "$image" = postgres:16 ]; then
      account=postgres
      script=postgresql/scripts/check-postgres.sh
    fi
    docker run --rm --network none --user "$account" \
      --mount "type=bind,src=$PWD/12-databases,dst=/labs,readonly" \
      --entrypoint /bin/bash "$image" "/labs/$script" --isolated-container
  done
)
```

## Related

- [Windows audit settings](../../../02-windows/logging/docs/logging.md#75-audit-settings-by-role)
- [Linux administration](../../../01-linux/overview/docs/00-index.md)
- [Scripting](../../../11-scripting/overview/docs/00-index.md)
- [Security and SIEM](../../../08-security/overview/docs/00-index.md)
- [Reference](../../../99-reference/overview/docs/00-index.md)
