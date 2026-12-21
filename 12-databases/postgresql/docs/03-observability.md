# Enable PostgreSQL logs and investigate slow sessions

Start in an isolated PostgreSQL 16 cluster with administrator access. Server diagnostic logs, activity statistics, audit records and WAL serve different readers. WAL supports durability and recovery. It is unsuitable as a general record of which analyst read a table.

## Locate the effective settings

```postgresql
SHOW log_destination;
SHOW logging_collector;
SHOW log_directory;
SHOW log_filename;
SHOW log_min_duration_statement;
SHOW log_line_prefix;
SELECT pg_current_logfile();
SELECT name,setting,unit,context,source,sourcefile,pending_restart
FROM pg_settings
WHERE name IN ('log_connections','log_disconnections','log_lock_waits',
               'log_statement','log_min_duration_statement','logging_collector');
```

A NULL current logfile can mean PostgreSQL is sending stderr to the service manager or an external process. On Ubuntu inspect pg_lsclusters, the matching cluster log and journal. In a container inspect the service's configured log destination. Relative log_directory paths resolve against the data directory. Restrict access to logs and record original values and their source before making changes.

## Enable a bounded logging pilot

Review the [PostgreSQL 16 example](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/postgresql/config/logging-16.conf). On a disposable self-managed host add its chosen entries to an included configuration file. Confirm it is included by the active postgresql.conf. Use the platform parameter interface on managed services. Check configuration errors and pending restarts before applying.

```postgresql
SELECT sourcefile,sourceline,name,error
FROM pg_file_settings WHERE error IS NOT NULL;
SELECT pg_reload_conf();
SHOW log_lock_waits;
SHOW log_min_duration_statement;
```

Only reload after the first query is clean. Use a new session for connection logging. Changing logging_collector requires a restart. The sample keeps the existing destination and collector. A 500 ms threshold is a lab value. Statement text may contain sensitive literals even with log_statement set to none. Use only synthetic data, plan storage and restore the prior settings after measurement.

```postgresql
SET application_name='handbook-monitor';
SELECT pg_sleep(0.65);
SET ROLE lab_app;
SELECT has_table_privilege(current_user,'telemetry.auth_events','DELETE');
BEGIN;
DELETE FROM telemetry.auth_events WHERE event_id=101;
ROLLBACK;
RESET ROLE;
```

Expect a timed statement and a permission error. The transaction protects the test row if the role was accidentally over-granted. Run the commands individually and always issue ROLLBACK. Close the session to produce disconnection evidence. Correlate timestamp, backend PID, user, database and application. The connection event precedes the later SET and can have a different application name.

## Check real-time activity

Run [the status file](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/postgresql/config/02-status.sql) with `psql -X -d practice -f 12-databases/postgresql/config/02-status.sql` during the [two-session lock lab](../../transactions/docs/01-isolation.md). A nonempty blocked_by list points to other backend processes. An idle-in-transaction client may hold locks despite running no query. Confirm the owner, transaction age and business impact before arranging a rollback. Query cancellation and connection termination have different effects.

Use pg_stat_statements for aggregated query cost after following the extension's preload, restart and per-database installation requirements. It cannot reconstruct every execution. For object or role audit requirements, evaluate a supported pgAudit version, its preload setup and audit classes. Test one selected action, check actual audit output and quantify volume before extending coverage. Restore the prior logging file, reload or restart as required and verify the final values.

## References

[PostgreSQL 16 logging](https://www.postgresql.org/docs/16/runtime-config-logging.html) · [Activity statistics](https://www.postgresql.org/docs/16/monitoring-stats.html) · [pg_stat_statements](https://www.postgresql.org/docs/16/pgstatstatements.html) · [pgAudit](https://www.pgaudit.org/)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Create a PostgreSQL database and delegate access](02-roles.md) · [Next · Restore a PostgreSQL database and plan point-in-time recovery](04-recovery.md)
