# SQL Server audit and diagnostic files

**How-to** · Advanced · SQL Server on Windows  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

The audit records a selected database operation. Extended Events helps diagnose the query separately.

## Prerequisites

Use a test database, management tooling and permission to inspect only the approved audit target.

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

## Steps

Use the [SQL Server Audit lab](../../../12-databases/sql-server/docs/02-audit.md) to create a bounded file target, enable both the audit and database specification, perform a permitted table read and query the resulting audit record. Verify the instance and service account's file access. Files ending in `.sqlaudit` require an audit reader. For a Windows Security target separately verify Application Generated, service rights and the target configuration.

For short performance investigations use **SSMS → Management → Extended Events → Sessions → New Session**. Choose a new lab name, leave start at server startup off, add `sql_batch_completed` and filter on the dedicated lab database ID. Add the database name and client application actions. Use a protected `event_file` target with a small size and rollover count. Even a short trace can capture query text.

Start the session, execute `SELECT 1 AS HandbookCheck` in a new batch connected to that database and open **Watch Live Data** or **View Target Data**. Verify the database, time and completion record. A query against another database is the negative control. Stop and remove only the lab session. A stopped session can leave files. Apply the agreed retention policy. Use an Extended Events reader for `.xel`. Keep the independent security audit enabled.

## What you should see

Compare the database, user, operation, UTC time and result in the audit file. A completed batch belongs to the separate diagnostic session.

## If it goes wrong

Check the audit destination, database specification, action group, enabled state and file permissions of the SQL Server service.

## Restore and verify

End the temporary session and confirm automatic startup remains off. Follow the database exercise cleanup. Retain approved audit files securely.

## References

- [SQL Server Audit](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-database-engine), [Extended Events](https://learn.microsoft.com/en-us/sql/relational-databases/extended-events/quick-start-extended-events-in-sql-server)

---

**Next** · [7.1 · Read 74 Windows Security and System event IDs](21-event-catalogue.md)
