# Trace errors, slow SQL and account activity

A slow query can finish successfully. A denied login may never reach query execution. Choose the record that can answer the question before changing any settings.

| Evidence | Useful for | Limitation |
|---|---|---|
| Error log and service journal | Startup, crashes, access or plugin problems | Coverage depends on settings and release |
| Slow query log | Completed statements meeting configured criteria | Does not count all requests |
| Performance Schema | Instrumented waits, sessions and statement summaries | History can roll over or reset |
| General query log | Connections and statements received in a short controlled test | High volume, sensitive text and no reliable proof of commit |
| Binary log | Replication and recovery of changes | Ordinary reads are missing |
| Audit plugin | Selected connection, access or administration events | Requires installation, policy and a working output |

## Reproduce a slow query on MySQL 8.4

Use one isolated lab instance with an administrator session. Check the running configuration, permissions and free space. Save the original output separately. A path relative to the server data directory is on the server, even if the client runs elsewhere.

```sql
SHOW GLOBAL VARIABLES WHERE Variable_name IN
 ('log_error','general_log','slow_query_log','slow_query_log_file',
  'log_output','long_query_time','min_examined_row_limit','log_bin');
SELECT @@SESSION.long_query_time, @@SESSION.min_examined_row_limit;
SHOW PLUGINS;
```

Proceed only when log_output includes FILE and excludes NONE and the file destination is approved. Keep the administrator session open. A global enable affects the whole instance, even if the time threshold below changes for one connection only.

```sql
SET @prior_slow = @@GLOBAL.slow_query_log;
SET @prior_time = @@SESSION.long_query_time;
SET @prior_rows = @@SESSION.min_examined_row_limit;
SET GLOBAL slow_query_log = ON;
SET SESSION long_query_time = 0.1;
SET SESSION min_examined_row_limit = 0;
SELECT SLEEP(0.3) AS handbook_timing_probe;
SET SESSION min_examined_row_limit = @prior_rows;
SET SESSION long_query_time = @prior_time;
SET GLOBAL slow_query_log = @prior_slow;
SELECT @@GLOBAL.slow_query_log, @@SESSION.long_query_time;
```

Check the server file for handbook_timing_probe and inspect elapsed time, rows examined and connection identity. An interrupted session loses the saved variables. Restore the recorded global value explicitly if that happens. Runtime SET GLOBAL changes and persistent server configuration are separate. Do not enable full statement logging to troubleshoot missing slow entries.

## Check audit coverage by product

For MySQL Enterprise Audit, confirm availability and installation for the edition. Inspect the active filter assigned to the test account, destination and file format. For the MariaDB Audit Plugin inspect `SHOW GLOBAL VARIABLES LIKE 'server_audit%';` and `SHOW GLOBAL STATUS LIKE 'server_audit%';`. On an isolated MariaDB server with the plugin installed and a protected output configured, record the existing settings, select only CONNECT with `SET GLOBAL server_audit_events='CONNECT';` and enable `SET GLOBAL server_audit_logging=ON;`. Use a new test login and logout, locate both records, then restore the original values. Do not replace an existing audit policy on a shared instance.

Connection-only auditing cannot prove that a sensitive table was read. For object coverage select supported event types, exercise the granted read and [denied write](01-install-users.md), then inspect the actual account, object, status and SQL retention. Confirm downstream delivery after file rotation. Verify exact variables for the selected MariaDB release before using MySQL settings.

## References

[MySQL server logs](https://dev.mysql.com/doc/refman/8.4/en/server-logs.html) · [Slow query log](https://dev.mysql.com/doc/refman/8.4/en/slow-query-log.html) · [MySQL Enterprise Audit](https://dev.mysql.com/doc/refman/8.4/en/audit-log.html) · [MariaDB Audit Plugin](https://mariadb.com/docs/server/reference/plugins/mariadb-audit-plugin) · [Plugin variables](https://mariadb.com/docs/server/reference/plugins/mariadb-audit-plugin/mariadb-audit-plugin-options-and-system-variables)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · SQL Basics — CREATE, INSERT, UPDATE, SELECT](../../sql/docs/02-sql-basics.md) · [Next · Back up and restore MySQL and MariaDB](03-recovery.md)
