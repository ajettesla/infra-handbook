# Secure database clients, roles and connection pools

An application request may cross several identities. The analyst signs into a dashboard, the dashboard checks a business permission and a pooled database session executes as a service role. A database audit record may only identify that role. Use a request ID and approved application audit source to recover the human context.

## Separate rights and verify each layer

| Layer | Decision | Evidence to collect |
|---|---|---|
| Network | Which clients can reach this private service? | Approved routes, firewall logs and actual listening address |
| TLS [encrypted transport] | Is this the intended server? | Trusted issuing authority, matching host name and validated certificate lifetime |
| Authentication | Which login was accepted? | Server connection record and session identity |
| Authorization | What can that login do? | Effective role membership, schema, table, column and where applicable row rules |
| Application | Which human requested which operation? | Request ID, approved user ID, operation and outcome |

For a preconfigured PostgreSQL TLS lab, substitute your real private endpoint, database, issuer file and restricted login. Keep secrets out of arguments and source control. The earlier lab_app role has NOLOGIN and cannot be used directly.

```bash
psql -X "host=db01.lab.test dbname=practice user=ingest_login sslmode=verify-full sslrootcert=/approved/ca.pem connect_timeout=5"
```

```postgresql
SELECT session_user, current_user, current_database(), inet_server_addr();
SELECT ssl, version, cipher FROM pg_stat_ssl WHERE pid=pg_backend_pid();
SELECT has_schema_privilege(current_user,'telemetry','USAGE'),
       has_table_privilege(current_user,'telemetry.auth_events','DELETE'),
       has_column_privilege(current_user,'telemetry.auth_events','event_id','INSERT');
```

For a writer with the [lab grants](../../postgresql/docs/02-roles.md), expect true, false and true. The server can report an encrypted connection. The client's verification settings establish whether it checked the name. On the test client a wrong trusted-authority file should fail. Restore the correct chain or address instead of weakening validation.

## Plan for real application traffic

Use parameterized queries for values and choose identifiers from fixed application mappings. Keep owners, release jobs, application writers, readers and backup operators separate. Grant only the needed actions, including future objects. Limit access to backups, connection strings and log files. Change an application credential through the secret store, refresh connections, prove the new identity works and retire the old credential in a controlled window.

A connection pool reuses authenticated sessions. Six service instances with a maximum of 15 each can hold 90 database connections. If a 100-connection plan reserves 20 for operations and other clients, the application is already 10 over budget. Include deployment overlap, background jobs and other pools. Limit acquisition time, statement duration and idle transaction time independently.

Return a clean session to the pool. Roll back failed transactions, reset temporary role and schema changes, clear request-specific state and discard broken connections. Test one request after another using different authorized users. The second should never see the first user's data or uncommitted changes. If a client disconnects during commit, look up a unique request ID before resubmitting. See [safe retries](../../sql/docs/07-changes.md).

## References

[OWASP database security](https://cheatsheetseries.owasp.org/cheatsheets/Database_Security_Cheat_Sheet.html) · [PostgreSQL TLS](https://www.postgresql.org/docs/16/libpq-ssl.html) · [Session monitoring](https://www.postgresql.org/docs/16/monitoring-stats.html) · [Python parameters](https://docs.python.org/3/library/sqlite3.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Oracle services, pluggable databases and Unified Auditing](../../oracle/docs/01-pdb-audit.md) · [Next · Capacity, maintenance and safe schema changes](../../operations/docs/01-maintenance.md)
