# Enable SQL Server Audit and prove a table read

Start with [HandbookLab](01-access.md). SQL Server Audit needs a destination and active specifications [lists of events to record]. An enabled destination alone says little about coverage. The SQL Server error log helps with startup and login problems. Query Store records query performance over time. Neither substitutes for an explicit object access policy.

## Configure a bounded file target

In a disposable Windows instance, create a new local directory `C:\HandbookAudit\` on the **server**. Give the engine service account the required create, write and rollover rights. Limit read access to authorized reviewers. Allow free space beyond the example allocation and ensure copies are collected before old files roll off. Run as a lab administrator in SSMS one batch at a time.

```sql
USE master;
GO
CREATE SERVER AUDIT HandbookFile
TO FILE (FILEPATH = 'C:\HandbookAudit\', MAXSIZE = 50 MB, MAX_ROLLOVER_FILES = 4)
WITH (QUEUE_DELAY = 1000, ON_FAILURE = CONTINUE);
GO
ALTER SERVER AUDIT HandbookFile WITH (STATE = ON);
GO
CREATE SERVER AUDIT SPECIFICATION HandbookSessions
FOR SERVER AUDIT HandbookFile
ADD (FAILED_LOGIN_GROUP), ADD (SUCCESSFUL_LOGIN_GROUP),
ADD (SERVER_ROLE_MEMBER_CHANGE_GROUP)
WITH (STATE = ON);
GO
USE HandbookLab;
GO
CREATE DATABASE AUDIT SPECIFICATION HandbookReads
FOR SERVER AUDIT HandbookFile
ADD (SELECT ON OBJECT::dbo.Probe BY public),
ADD (DATABASE_ROLE_MEMBER_CHANGE_GROUP)
WITH (STATE = ON);
GO
```

BY public covers database users including the reader. The SELECT action is limited to the lab object. CONTINUE allows work to proceed on target failure, which can create evidence gaps. Review availability, compliance and alerting requirements before making that choice in a real environment. Failed login records can occur before any database is selected.

## Validate all three switches

```sql
USE HandbookLab;
SELECT name, status_desc, audit_file_path FROM sys.dm_server_audit_status;
SELECT name, is_state_enabled FROM sys.server_audit_specifications;
SELECT name, is_state_enabled FROM sys.database_audit_specifications;
```

Expect a started audit and both specifications enabled. Open a new Windows session as the reader and run `SELECT label FROM HandbookLab.dbo.Probe WHERE id=1;`. Wait for delivery. Return to the authorized review session and inspect only the dedicated lab directory.

```sql
SELECT TOP (30) event_time, action_id, succeeded, session_id,
       session_server_principal_name, server_principal_name,
       database_name, schema_name, object_name
FROM sys.fn_get_audit_file(N'C:\HandbookAudit\*.sqlaudit', DEFAULT, DEFAULT)
WHERE database_name=N'HandbookLab' OR action_id IN ('LGIS','LGIF')
ORDER BY event_time DESC;
```

Find the login and a SELECT on Probe. Check UTC time, session and identity. For many actions succeeded reports the permission check, so also verify statement outcome or row changes where necessary. A reused connection may produce no fresh login. If the read is missing, confirm the server, current database, object ID, time window, audit status and service account rights.

## Windows and collection choices

The binary audit files need a supported reader such as SSMS View Audit Logs or the function above. Do not send them to a text tailer. For Windows Security logging use the documented service account right to generate security audits, effective **Application Generated** audit policy and a corresponding audit target. Verify on the source before adding a Windows forwarding subscription. A file target does not copy events to Security automatically.

After the test, save evidence in an approved location. In HandbookLab disable HandbookReads with `ALTER DATABASE AUDIT SPECIFICATION HandbookReads WITH (STATE = OFF);`. In master disable HandbookSessions with ALTER SERVER AUDIT SPECIFICATION, then disable HandbookFile with ALTER SERVER AUDIT using the same STATE clause. Only change the test objects.

## References

[SQL Server Audit](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/sql-server-audit-database-engine) · [Database specifications](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/create-a-server-audit-and-database-audit-specification) · [Read files](https://learn.microsoft.com/en-us/sql/relational-databases/system-functions/sys-fn-get-audit-file-transact-sql) · [Windows Security requirements](https://learn.microsoft.com/en-us/sql/relational-databases/security/auditing/write-sql-server-audit-events-to-the-security-log)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · SQL Server on Windows and Active Directory access](01-access.md) · [Next · SQL Server performance and recovery](03-recovery.md)
