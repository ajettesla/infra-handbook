# Back up and restore MySQL and MariaDB

Use a disposable local instance. This lab uses only InnoDB tables with no external dependencies. The dump is a sequence of SQL statements. Inspect it before execution, especially definitions of routines, triggers, scheduled events and security definers [accounts whose permissions the object may use].

## Prepare the exercise

From the checkout root, run the commands in one Bash session with a local administrator authorized for this lab. Each -p requests a password interactively. For MariaDB change the two program names to mariadb and mariadb-dump. For approved socket authentication, adjust the account and omit -p. Stop if either database name is already in use. The subshell exits at the first error.

```bash
(
  set -eu
  umask 077
  client=mysql
  dump=mysqldump
  args=(--protocol=SOCKET -u lab_admin -p)
  output=$(mktemp -d)
  echo "Private dump directory: $output"
  "$client" "${args[@]}" -e "CREATE DATABASE telemetry"
  for part in 01-schema 02-fixtures; do
    "$client" "${args[@]}" telemetry < "12-databases/labs/config/$part.sql"
  done
  "$client" "${args[@]}" telemetry -e 'SHOW TABLE STATUS'
  "$dump" "${args[@]}" --single-transaction --routines --events \
    --triggers --skip-add-drop-table telemetry > "$output/telemetry.sql"
  test -s "$output/telemetry.sql"
)
```

Confirm InnoDB in SHOW TABLE STATUS. A consistent transaction covers transactional rows. Concurrent changes to table definitions and nontransactional engines need separate planning. If the dump failed, never import its partial output. This class assumes ordinary defaults in a fresh instance. For GTID [global transaction ID] replication, review whether a dump should carry server-wide GTID state before taking or applying it.

## Recover into an empty target

Inspect the private dump for object names, target changes and unexpected statements. Substitute the printed path. Use the matching client version, especially for MariaDB dump headers. Do not continue after an error.

```bash
(
  set -eu
  file=/replace/with/printed/path/telemetry.sql
  test -s "$file"
  client=mysql
  args=(--protocol=SOCKET -u lab_admin -p)
  "$client" "${args[@]}" -e "CREATE DATABASE telemetry_restore"
  "$client" "${args[@]}" telemetry_restore < "$file"
  "$client" "${args[@]}" telemetry_restore -e 'SELECT COUNT(*) FROM auth_events'
  "$client" "${args[@]}" telemetry_restore < 12-databases/labs/config/05-sequence.sql
)
```

Expect nine events and a single match at 104. Check keys, notes and permissions. A grant on telemetry.auth_events does not follow a renamed table into another database. A database dump is also insufficient to recreate server accounts. Rehearse on another host to verify independent recovery and protect or remove the private dump when finished.

## Recover beyond the dump

For point-in-time recovery, arrange a consistent baseline with recorded binary log coordinates or supported GTID metadata and retain the complete logs in advance. The two commands above only prove a logical restore. Find the last desired transaction, inspect decoded events with the product's binlog utility and replay from the recorded boundary on a separate isolated server. Row-based events may span multiple lines. Stop at a transaction boundary before the unwanted change. Use timestamps with explicit time zones to narrow the search, then confirm positions and validate affected rows. Document any missing log range and the latest reachable recovery point.

## References

[MySQL dump](https://dev.mysql.com/doc/refman/8.4/en/mysqldump.html) · [Point-in-time recovery](https://dev.mysql.com/doc/refman/8.4/en/point-in-time-recovery.html) · [MariaDB dump](https://mariadb.com/docs/server/clients-and-utilities/backup-restore-and-import-clients/mariadb-dump)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Trace errors, slow SQL and account activity](02-logs.md) · [Next · SQL Server on Windows and Active Directory access](../../sql-server/docs/01-access.md)
