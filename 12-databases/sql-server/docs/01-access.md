# SQL Server on Windows and Active Directory access

Use a dedicated Windows VM and a supported SQL Server developer edition for nonproduction practice. Install the Database Engine through Setup, choose a named instance such as HANDBOOK, select Windows authentication and name an authorized administrator. Keep the database engine service identity separate from the administrator. Install SQL Server Management Studio (SSMS) as a client.

## Prove the local connection

Connect to `localhost\HANDBOOK` with Windows authentication. Check the selected instance, certificate trust and account before changing anything. The instance is a running database engine which can host many databases. The default instance usually connects by machine name. A named instance can use a different port. SQL Server Agent is a separate job service where available.

```sql
SELECT @@SERVERNAME AS server_name, SERVERPROPERTY('Edition') AS edition,
       SERVERPROPERTY('ProductVersion') AS version,
       ORIGINAL_LOGIN() AS connected_as, SUSER_SNAME() AS login_name,
       DB_NAME() AS database_name, USER_NAME() AS database_user;
SELECT net_transport, auth_scheme, encrypt_option, local_tcp_port
FROM sys.dm_exec_connections WHERE session_id = @@SPID;
```

A local connection can use shared memory. It cannot validate the remote firewall path. For a remote lab, enable TCP/IP for this instance in SQL Server Configuration Manager, assign the intended fixed port and restart the engine in a planned window. Limit the firewall to the authorized client. Connect with `tcp:db01.lab.test,14330` if that is the actual certificate name and configured port. Validate the certificate chain and rerun the query. A successful Windows login can still use NTLM. Check auth_scheme on the remote connection, DNS and the service principal name registration if Kerberos was expected.

## Assign read access to an AD group

Use a real lab domain and group in place of LAB\ReportReaders. Confirm that a dedicated test user belongs only to the expected groups and refresh the user's Windows sign-in after group changes. In SSMS enable stop-on-error using SQLCMD mode with `:ON ERROR EXIT` or run each batch separately, stopping on every error. GO separates client batches. Use an unused database name and a new group login.

```sql
USE master;
GO
CREATE DATABASE HandbookLab;
GO
CREATE LOGIN [LAB\ReportReaders] FROM WINDOWS;
GO
USE HandbookLab;
GO
CREATE TABLE dbo.Probe (id int PRIMARY KEY, label nvarchar(50) NOT NULL);
INSERT dbo.Probe VALUES (1, N'baseline');
CREATE USER [LAB\ReportReaders] FOR LOGIN [LAB\ReportReaders];
CREATE ROLE probe_reader;
GRANT SELECT ON OBJECT::dbo.Probe TO probe_reader;
ALTER ROLE probe_reader ADD MEMBER [LAB\ReportReaders];
GO
```

The login gets into the instance. The user represents that login within HandbookLab. The role groups database permissions. A contained database user is a separate model. A database owner or sysadmin makes a poor negative test because of broader rights.

In a new session under the test user select HandbookLab. Run these statements individually.

```sql
SELECT ORIGINAL_LOGIN(), USER_NAME(), IS_ROLEMEMBER('probe_reader');
SELECT * FROM dbo.Probe;
SELECT HAS_PERMS_BY_NAME('dbo.Probe','OBJECT','UPDATE') AS can_update;
```

Expect one baseline row and zero for UPDATE. If access differs, check database context, Windows group membership, other grants, DENY entries and server roles. Continue to [SQL Server Audit](02-audit.md). To end access later, remove just the membership with `ALTER ROLE probe_reader DROP MEMBER [LAB\ReportReaders];` in HandbookLab and recheck from a new session. Retire the lab VM when finished.

## References

[Setup wizard](https://learn.microsoft.com/en-us/sql/database-engine/install-windows/install-sql-server-from-the-installation-wizard-setup) · [Database permissions](https://learn.microsoft.com/en-us/sql/relational-databases/security/authentication-access/getting-started-with-database-engine-permissions) · [Fixed TCP port](https://learn.microsoft.com/en-us/sql/database-engine/configure-windows/configure-a-server-to-listen-on-a-specific-tcp-port) · [Service accounts](https://learn.microsoft.com/en-us/sql/database-engine/configure-windows/configure-windows-service-accounts-and-permissions)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Back up and restore MySQL and MariaDB](../../mysql/docs/03-recovery.md) · [Next · Enable SQL Server Audit and prove a table read](02-audit.md)
