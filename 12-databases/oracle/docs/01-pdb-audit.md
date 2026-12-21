# Oracle services, pluggable databases and Unified Auditing

Use an authorized Oracle Database 19c lab with a pluggable database (PDB) and Unified Auditing available. A container database (CDB) has a root for shared administration and can host multiple PDBs. Each PDB has its own local objects and users. An instance supplies memory and processes. A listener routes new connections using the requested service. A service can point to the wrong PDB even when authentication succeeds.

## Confirm the session

Connect with the assigned test service through SQLcl or SQL*Plus using an interactive prompt, for example `sqlplus course_reader@//db01.lab.test:1521/trainingpdb`. The port and service must match your installation. Do not include the password in the connection string.

```sql
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS container_name,
       SYS_CONTEXT('USERENV','SERVICE_NAME') AS service_name,
       SYS_CONTEXT('USERENV','SESSION_USER') AS user_name,
       SYS_CONTEXT('USERENV','CURRENT_SCHEMA') AS active_schema
FROM dual;
```

Stop if connected to CDB$ROOT or the wrong PDB. Use separate local lab accounts. An administrator provisions COURSE_OWNER with CREATE SESSION, CREATE TABLE and a small quota on an approved tablespace, and COURSE_READER with CREATE SESSION only. Changing CURRENT_SCHEMA changes name resolution and does not grant access.

## Produce a named action

As COURSE_OWNER in the practice PDB, create the following objects once.

```sql
CREATE TABLE probe (id NUMBER PRIMARY KEY, label VARCHAR2(50) NOT NULL);
INSERT INTO probe VALUES (1,'baseline');
COMMIT;
GRANT SELECT ON probe TO course_reader;
```

As a local audit administrator with AUDIT_ADMIN, create a policy in the same PDB. First verify the name is unused. Creating and enabling are separate steps.

```sql
CREATE AUDIT POLICY hb_probe_read ACTIONS SELECT ON course_owner.probe;
AUDIT POLICY hb_probe_read BY course_reader;
SELECT policy_name, enabled_option, entity_name, success, failure
FROM audit_unified_enabled_policies WHERE policy_name='HB_PROBE_READ';
```

Reconnect as COURSE_READER. Run `SELECT label FROM course_owner.probe WHERE id=1;`. Verify baseline, then use an authorized AUDIT_VIEWER session in the same PDB.

```sql
SELECT event_timestamp, dbusername, action_name, object_schema,
       object_name, return_code, unified_audit_policies
FROM unified_audit_trail
WHERE dbusername='COURSE_READER' AND object_name='PROBE'
  AND unified_audit_policies LIKE '%HB_PROBE_READ%'
ORDER BY event_timestamp DESC FETCH FIRST 10 ROWS ONLY;
```

Expect SELECT with return code zero. Check current PDB, policy scope, enabled entity and delivery delay if absent. The listener log can help explain connection routing. The alert log helps with database health. Redo records support recovery. Use RMAN [Recovery Manager] for a tested backup and restore plan including archived redo where required.

End the exercise as the audit administrator with `NOAUDIT POLICY hb_probe_read BY course_reader;` and then `DROP AUDIT POLICY hb_probe_read;` after checking the enabled list. Have the owner revoke the lab grant. Preserve evidence according to the lab retention plan.

## References

[Oracle multitenant architecture](https://docs.oracle.com/en/database/oracle/oracle-database/19/multi/introduction-to-the-multitenant-architecture.html) · [Audit policy setup](https://docs.oracle.com/en/database/oracle/oracle-database/19/dbseg/configuring-audit-policies.html) · [Unified trail columns](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/UNIFIED_AUDIT_TRAIL.html) · [RMAN](https://docs.oracle.com/en/database/oracle/oracle-database/19/bradv/introduction-backup-recovery.html)

---

**Course** · [All database guides](../../overview/docs/00-index.md) · [Previous · SQL Server performance and recovery](../../sql-server/docs/03-recovery.md) · [Next · Secure database clients, roles and connection pools](../../security/docs/01-clients.md)
