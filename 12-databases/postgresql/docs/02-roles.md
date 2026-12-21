# Create a PostgreSQL database and delegate access

PostgreSQL roles exist across a cluster. A role with LOGIN can authenticate. A role without LOGIN is useful for ownership or grouping grants. Database CONNECT, schema USAGE, object privileges and role membership solve different problems. A database-specific application generally does not need cluster-wide superuser access.

## Load a fresh practice environment

Use a new dedicated cluster with no existing practice database or lab roles. The [role script](https://github.com/ajettesla/infra-handbook/blob/main/12-databases/postgresql/config/01-roles.sql) changes access in the practice database. It uses psql relative includes for the common schema and fixtures. Run as an authorized database administrator from a readable checkout, using the correct socket and port. Check `\conninfo` and `\du` first. The automated helper in the previous lesson is the simplest alternative.

```bash
createdb practice
psql -X -v ON_ERROR_STOP=1 -d practice -f 12-databases/postgresql/config/01-roles.sql
psql -X -d practice
```

| Identity | Intended authority |
|---|---|
| lab_owner | Owns the telemetry schema and creates its tables |
| lab_reader | USAGE on the schema and SELECT through the owner's default grants |
| lab_writer | USAGE and INSERT on named event columns only |
| lab_app | Inherits the reader role. It has no direct login in this lab |

## Prove the access boundary

```postgresql
\dn+ telemetry
\dp telemetry.*
\ddp
SET ROLE lab_app;
SELECT session_user, current_user;
SELECT count(*) FROM telemetry.auth_events;
SELECT has_table_privilege(current_user,'telemetry.auth_events','DELETE');
BEGIN;
DELETE FROM telemetry.auth_events WHERE event_id=101;
ROLLBACK;
RESET ROLE;
```

Run the statements individually. Begin with no transaction open and always issue ROLLBACK after the delete attempt. Expect nine records and false, followed by permission denied. If a script stops on error, reconnect as the lab administrator before continuing. A successful SET ROLE proves what the selected role can do. It does not test a separate password, certificate or application connection.

```postgresql
BEGIN;
SET LOCAL ROLE lab_writer;
INSERT INTO telemetry.auth_events
VALUES (110,1,8,'test','192.0.2.44','OK',100,101);
ROLLBACK;
SELECT count(*) FROM telemetry.auth_events;
```

The insert should succeed and the final count should remain nine. A writer using an automatically generated sequence may also need sequence privileges. RETURNING can need additional SELECT privileges. Check the actual statements the application sends.

## Existing tables, future tables and service logins

An explicit grant on existing tables does not automatically cover future ones. Defaults depend on **which role creates the object**. The lab sets the defaults for lab_owner before creating the tables as that role.

```postgresql
GRANT SELECT ON ALL TABLES IN SCHEMA telemetry TO lab_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE lab_owner IN SCHEMA telemetry
  GRANT SELECT ON TABLES TO lab_reader;
SET ROLE lab_owner;
CREATE TABLE telemetry.future_probe(id integer);
RESET ROLE;
SELECT has_table_privilege('lab_reader','telemetry.future_probe','SELECT');
```

Expect true. A migration run by another creator may need different defaults. For a service in an isolated deployment, create an individual LOGIN role with no elevated attributes, provision its credential through a protected prompt such as `\password ingest_login`, and grant only the required group role. Review CONNECT granted to PUBLIC before relying on an explicit restriction. Test a genuine new connection from the intended client.

For a Bindplane deployment, check its exact version's schema creation, migration, ownership and extension requirements first. The sample reader and writer are for the event lab. Treat migration and everyday application access separately where the product supports it. Review inherited grants and ownership before removing roles. Dispose of the practice cluster after backup testing.

## References

[Privileges](https://www.postgresql.org/docs/16/ddl-priv.html) · [Role creation](https://www.postgresql.org/docs/16/sql-createrole.html) · [Grant](https://www.postgresql.org/docs/16/sql-grant.html) · [Default privileges](https://www.postgresql.org/docs/16/sql-alterdefaultprivileges.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Install PostgreSQL and trace a connection](01-install.md) · [Next · Enable PostgreSQL logs and investigate slow sessions](03-observability.md)
