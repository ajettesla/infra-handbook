# SQL Server performance and recovery

Use the [Windows lab](01-access.md). SQL Server stores data and indexes in data files, records changes in a transaction log and uses tempdb for temporary objects and internal work. Audit files, transaction log files and diagnostic logs have separate retention and recovery requirements.

## Check before changing settings

```sql
SELECT name, recovery_model_desc, state_desc, log_reuse_wait_desc
FROM sys.databases WHERE name = N'HandbookLab';
USE HandbookLab;
SELECT name, type_desc, physical_name, size * 8.0 / 1024 AS size_mib
FROM sys.database_files;
SELECT actual_state_desc, desired_state_desc, readonly_reason,
       current_storage_size_mb, max_storage_size_mb
FROM sys.database_query_store_options;
```

For an application slowdown compare time windows in SSMS Query Store reports. Separate increased execution count from higher cost per execution. Check blocking, disk latency and changes in execution plans before forcing a plan. If Query Store is off, historical plans were not collected there. Inspect the engine error log in SSMS under Management for disk and recovery failures.

| Recovery model | Planning consequence |
|---|---|
| Simple | Restore from data backups. Transaction log backups are unavailable |
| Full | Establish a data backup base and schedule log backups. An intact chain can support a target time |
| Bulk-logged | Certain operations can use minimal logging. A log backup containing bulk-logged changes restricts point-in-time restore within it |

A full transaction log can come from an open transaction, missing log backups or a delayed replica. Check log_reuse_wait_desc. Deleting the log file can destroy recoverability.

## Test a copy-only full backup

In this fresh VM create a protected server-side backup directory accessible to the service. Use a new filename. A copy-only full backup leaves an existing differential base unchanged. Differential backups contain changes since their compatible full base.

```sql
BACKUP DATABASE HandbookLab TO DISK = N'C:\HandbookBackups\lab01.bak'
WITH COPY_ONLY, CHECKSUM, STATS = 10;
RESTORE VERIFYONLY FROM DISK = N'C:\HandbookBackups\lab01.bak' WITH CHECKSUM;
RESTORE FILELISTONLY FROM DISK = N'C:\HandbookBackups\lab01.bak';
```

VERIFYONLY cannot prove that the restored application works. Check every logical file name. In SSMS choose Restore Database, Device, the new backup, and **HandbookRestore** as a fresh destination. On Files relocate every data and log file to unique unused paths. On Options keep overwrite disabled. Inspect the generated script for destination, MOVE paths and absence of REPLACE before executing. Refuse any conflict.

```sql
DBCC CHECKDB (N'HandbookRestore') WITH NO_INFOMSGS;
SELECT id, label FROM HandbookRestore.dbo.Probe;
```

Confirm one baseline row, no consistency errors and expected access through a reader session. A login on another server may need remapping. Back up required encryption certificates and keys separately before depending on encrypted restores. For a target-time drill restore a matching full, optional differential and all required log backups in order, leaving intermediate states in NORECOVERY. Recover at the chosen supported point only after verifying the sequence.

## References

[Query Store](https://learn.microsoft.com/en-us/sql/relational-databases/performance/monitoring-performance-by-using-the-query-store) · [Recovery models](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/recovery-models-sql-server) · [Backup overview](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/backup-overview-sql-server) · [Restore to a new location](https://learn.microsoft.com/en-us/sql/relational-databases/backup-restore/restore-a-database-to-a-new-location-sql-server)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · Enable SQL Server Audit and prove a table read](02-audit.md) · [Next · Oracle services, pluggable databases and Unified Auditing](../../oracle/docs/01-pdb-audit.md)
