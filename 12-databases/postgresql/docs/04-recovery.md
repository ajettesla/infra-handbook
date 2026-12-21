# Restore a PostgreSQL database and plan point-in-time recovery

Start with practice from the role lesson. A logical dump describes database objects and rows. It is useful for selective restores or moving between compatible versions. A physical base backup plus the required sequence of archived WAL records is a different recovery path. A database dump alone cannot replay arbitrary changes up to 10:42.

## Restore into a different database

Use an authorized local account with read access to all required objects and the ability to create the restore target. Check the server, pg_dump and pg_restore versions. Use a compatible client. Keep the directory private. Choose an unused restore target on the practice cluster.

```bash
umask 077
backup_dir=$(mktemp -d)
pg_dump --version
pg_dump -Fc -d practice -f "$backup_dir/practice.dump"
pg_restore --list "$backup_dir/practice.dump" | head -30
createdb --template=template0 practice_restore
pg_restore --exit-on-error --single-transaction \
  -d practice_restore "$backup_dir/practice.dump"
psql -X -v ON_ERROR_STOP=1 -d practice_restore \
  -c 'SELECT COUNT(*) FROM telemetry.auth_events' \
  -c "SELECT has_table_privilege('lab_app','telemetry.auth_events','DELETE')" \
  -c 'SET ROLE lab_app; SET search_path TO telemetry,pg_catalog' \
  -f 12-databases/labs/config/05-sequence.sql
```

Stop on any error. Expect nine events, false for DELETE and a single match at 104. Verify the latest accepted record, permissions and a representative application query. A row count alone cannot detect a changed value. Record restore duration. Do not restore an untrusted archive into a privileged server. A restore can execute database code.

A single-database dump excludes cluster-wide role definitions. The test deliberately reuses the same cluster's roles. On an independent cluster plan role and tablespace provisioning, extensions, locale, collation and ownership mapping. Options that discard owners or ACLs [access grants] change security semantics. Test those consequences explicitly.

## Design a recovery drill

1. Pick a recovery point objective (RPO), the maximum acceptable data loss, and recovery time objective (RTO), the maximum acceptable recovery duration. Record a known good row, then a later accidental change in the disposable environment.
2. Prepare a verified physical base backup and continuous WAL archive before the incident. Confirm archive health and absence of gaps. Ensure configuration, encryption keys and restore tooling are recoverable independently.
3. On a separate compatible server restore the base backup into an empty data directory. Configure a tested restore_command and a recovery target including an explicit time zone. Follow PostgreSQL's recovery.signal procedure for that version. Isolate clients while recovering.
4. Observe replay and pause at the target where supported. Confirm that the good change exists and the unwanted one is absent. If WAL is missing, stop and document the last reachable point. Do not promote an unverified copy.
5. Record observed loss and elapsed time against the objectives. Keep the old primary isolated during any cutover. Retire the practice restore only after recording validation evidence.

## References

[pg_dump](https://www.postgresql.org/docs/16/app-pgdump.html) · [pg_restore](https://www.postgresql.org/docs/16/app-pgrestore.html) · [Continuous archiving and recovery](https://www.postgresql.org/docs/16/continuous-archiving.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Enable PostgreSQL logs and investigate slow sessions](03-observability.md) · [Next · Install MySQL or MariaDB and create a reader](../../mysql/docs/01-install-users.md)
