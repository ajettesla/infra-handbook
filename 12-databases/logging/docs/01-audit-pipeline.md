# Enable database auditing and verify collection

Begin with one claim you want to test, such as “the reporting role read the sign-in table at 09:15 UTC.” A connection log can show a session. A table audit entry can identify a statement and object. Additional application evidence may be needed for the human identity, number of returned rows or completed export.

## Select the actual source

| Platform | Start here | Verify before forwarding |
|---|---|---|
| PostgreSQL | [Server logging](../../postgresql/docs/03-observability.md) plus pgAudit when required | Effective settings on a new connection, selected classes, user, database and log location |
| MySQL / MariaDB | [Server and audit plugins](../../mysql/docs/02-logs.md) | Edition, plugin, filter, result code and rotation |
| SQL Server | [Enabled server audit and matching specifications](../../sql-server/docs/02-audit.md) | Source table read, file reader or chosen Windows event channel and target failures |
| Oracle | [Unified Auditing](../../oracle/docs/01-pdb-audit.md) | PDB, enabled policy, user, action, object and return code |
| MongoDB | [Supported audit facility](../../nosql/docs/01-mongodb.md) | Authentication versus authorization, filter, edition and output format |
| SQLite | Application access logs and approved OS file auditing | Application identity and operation. Filesystem access alone cannot reconstruct SQL reads |
| Managed services | Provider database exports plus cloud control-plane audit | Engine data access, administrative changes, region, destination and service identity |

## Run a small pgAudit pilot

Start with the [PostgreSQL practice database](../../postgresql/docs/02-roles.md) on a private self-managed host. The automated PostgreSQL test uses built-in server logging. This extension exercise requires additional packages and a planned restart.

1. Check `SHOW server_version;`, `SHOW shared_preload_libraries;` and `SELECT name, default_version, installed_version FROM pg_available_extensions WHERE name='pgaudit';`. Obtain the matching pgAudit build for the server's major version from an approved package source. Avoid modifying a shared cluster.
2. Record the active configuration and restore path. Add pgaudit to the existing shared_preload_libraries list without removing other entries. Check pg_file_settings for errors and restart the correct instance. Verify the active list and startup log. If startup fails, restore the previous list and service.
3. As the authorized practice administrator in practice, create the extension once if absent with `CREATE EXTENSION pgaudit;`. Load it before defining audit classes. For a small session test, use synthetic data and the following settings as the administrator.

```postgresql
SET pgaudit.log = 'read';
SET pgaudit.log_relation = on;
SET pgaudit.log_parameter = off;
SET application_name = 'handbook-audit';
SELECT pg_backend_pid(), session_user, current_database();
SET ROLE lab_app;
SELECT event_id FROM telemetry.auth_events WHERE event_id=104;
RESET ROLE;
RESET pgaudit.log;
RESET pgaudit.log_relation;
RESET pgaudit.log_parameter;
```

Expect row 104. In the [active PostgreSQL destination](../../postgresql/docs/03-observability.md), find the audit entry for the same backend PID, READ, SELECT and telemetry.auth_events. There may be multiple audit entries per statement. Session settings apply to this connection. SET ROLE changes effective permissions and does not apply a new login's pgAudit defaults. To validate a real application identity, scope an approved policy to its login or database and open a new connection. Disabling parameter logging still leaves literal values in SQL text. Protect the output.

Close the session. If the VM is retained, undo only the lab changes. Before removing the extension verify that its audit settings are unset and that no other policy depends on it. Restore the previous preload list and restart only under the agreed plan.

## Prove delivery

1. Record a UTC start time and a known action on a dedicated test object. Preserve its original event and the result seen by the client. Capture a denied operation separately.
2. Use the supported file, journal, API or event reader for the actual format. For a collector such as Bindplane or a Splunk forwarder, grant the service read-only access to the chosen input. Confirm access after rollover. Use a structured parser or a real CSV reader for quoted fields and line breaks.
3. Keep source timestamp, collector receipt and destination ingestion time separately. Map the database server, instance, database, client address, login, effective role, session, action, object, policy and result. Keep missing values missing. Sender host and collector host can differ.
4. In Splunk or Google SecOps find the test event by a short time range and source identifier first. Compare raw and parsed fields using the installed parser. Confirm one selected action, one denial and a later control event after a collector restart. Check whether one statement legitimately produced multiple records before removing duplicates.
5. Monitor delivery age, source counts, queue depth, read failures, parsing errors, dropped records and disk space. Simulate a log rotation in the disposable lab. Confirm recovery from the saved file position without loss. Restrict raw statement access, apply retention to copies and document gaps.

## References

[pgAudit installation and settings](https://github.com/pgaudit/pgaudit) · [PostgreSQL destinations](https://www.postgresql.org/docs/16/runtime-config-logging.html) · [SQL Server audit files](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/view-a-sql-server-audit-log) · [MariaDB audit settings](https://mariadb.com/docs/server/reference/plugins/mariadb-audit-plugin/mariadb-audit-plugin-options-and-system-variables)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · From operational tables to log analytics](../../analytics/docs/01-warehouse.md) · [Next · Investigate database activity and missing logs](02-detections.md)
