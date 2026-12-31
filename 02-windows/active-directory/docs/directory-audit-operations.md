# 10.04 — Directory audit evidence, LDAP diagnostics and health operations

[← 10.03 Replication and topology](replication-topology.md) · [Chapter guide](../../10-active-directory/README.md) · [10.05 Group Policy →](group-policy.md)

**Lab:** private lab.example, DC01 and DC02, approved management account and bounded queries. [17.02 Audit policy](../../logging/docs/audit-policy-reference.md) maps all subcategories and event IDs; this lesson shows how to produce and correlate AD evidence. Live validation pending.

## 1. Four independent evidence paths

A DC is not an appliance that produces a single log file. AD DS, authentication, DNS, DFSR and the Windows audit subsystem are different producers. A request can succeed in one subsystem while failing in another.

```mermaid
flowchart TB
    A["AD account / LDAP modification"] --> B["Directory engine authorizes and commits"]
    B --> C["Security account management event"]
    B --> D["DS Changes / Access if policy + SACL"]
    B --> E["Replication metadata"]
    B --> F["DRS replication to partner DC"]
    G["LDAP bind / performance issue"] --> H["Directory Service diagnostics"]
    I["Client logon / resource access"] --> J["Client or target Security"]
    I --> K["KDC / credential validation on DC"]
    L["SYSVOL file change"] --> M["DFSR / SYSVOL evidence"]
    C --> N["Event collector / SIEM"]
    D --> N
    H --> N
    J --> N
    K --> N
    M --> N
```

| Evidence | Where | Requirement |
|---|---|---|
| Account changes | Security on DC accepting write | Account Management subcategory |
| Object create/modify/delete/move | Security on write DC | Directory Service Changes + applicable SACL |
| Directory access | Security on DC serving operation | Directory Service Access + applicable SACL |
| Replication health | Directory Service / metadata | Directory engine diagnostic state, separate from security policy |
| LDAP signing/bind/expensive query | Directory Service | Applicable diagnostic level, server policy/build and operation |
| Kerberos | Security on KDC | Account Logon subcategory |
| NTLM validation | Security on authoritative validator | Credential Validation |
| Group policy processing | GroupPolicy Operational on client | Client attempted processing |
| SYSVOL replication | DFS Replication on DC | DFSR operational state |
| File access | Security on resource server | File/share audit and appropriate SACL |

Inspect available channels locally; path defaults are not guarantees.

```powershell
Get-WinEvent -ListLog 'Security','Directory Service','DFS Replication' |
    Select LogName,IsEnabled,RecordCount,LogFilePath,MaximumSizeInBytes,LogMode
Get-WinEvent -ListLog '*DNS*','*GroupPolicy*','*Netlogon*' -ErrorAction SilentlyContinue |
    Select LogName,IsEnabled,RecordCount
auditpol.exe /get /category:*
```

The Event Log service persists EVTX; ESE transaction logs and Netlogon debug text are separate. See [log lifecycle](../../logging/docs/log-lifecycle.md) for retention, overwrite, archive, collection lag and file rollover.

## 2. From audit policy to event record

Configure advanced audit policy on the DC actually handling the operation. The Domain Controllers OU GPO is a normal way to govern DC-wide audit configuration; use a dedicated approved GPO rather than modifying default policy without review. In GPMC: Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies. Use [17.02](../../logging/docs/audit-policy-reference.md) for names, GUIDs, success/failure, and backup/restore. Group Policy can override local test policy.

```powershell
auditpol.exe /list /subcategory:*
auditpol.exe /get /subcategory:"User Account Management"
auditpol.exe /get /subcategory:"Security Group Management"
auditpol.exe /get /subcategory:"Directory Service Changes"
auditpol.exe /get /subcategory:"Directory Service Access"
auditpol.exe /get /subcategory:"Directory Service Replication"
auditpol.exe /get /subcategory:"Detailed Directory Service Replication"
```

English display names may be localized. Change only the required subcategory for a specific isolated exercise, record both success and failure states and restore the exact original values after. Do not enable broad success auditing across the whole directory indiscriminately; SACL scope and event rate matter.

| Subcategory | Candidate events (not exhaustive) | Meaning |
|---|---|---|
| User Account Management | 4720/4722/4725/4726/4738 | Created/enabled/disabled/deleted/changed user |
| User Account Management | 4723/4724/4740/4767 | Password change/reset attempts, locked/unlocked |
| Computer Account Management | 4741/4742/4743 | Computer created/changed/deleted |
| Security Group Management | 4728/4729, 4732/4733, 4756/4757 | Group member add/remove by group scope |
| Directory Service Changes | 5136/5137/5139/5141 | Object modify/create/move/delete |
| Directory Service Changes | 5138 | Object undeleted |
| Directory Service Access | 4662 | Audited access operation on an object |
| Directory Service Replication | 4932/4933 | Synchronization begin/end |
| Detailed Directory Service Replication | 4928/4929, 4930/4931 | Source NC established/removed, source/destination NC modified |
| Kerberos Authentication Service | 4768/4771 | TGT request/pre-auth failure |
| Kerberos Service Ticket Operations | 4769/4770 | Service ticket request/renewal |
| Credential Validation | 4776 | Credential validation (NTLM context) |

Events are provider-specific, version-dependent; check XML and configured policy instead of assuming all listed IDs appear. Replication of an original write does not necessarily generate a corresponding identical administrative write event on every replica.

### 2.1 Lab — scope one attribute SACL and produce 5136

Use the disposable user from [10.02](identity-lifecycle.md), or create another disabled uniquely named lab user. Before the test audit its exact DN in ADUC → View → Advanced Features → object Properties → Security → Advanced → Auditing. Record existing entries. Add **one** auditing entry for the approved test admin, Applies to this object only, Success, Write Description (specific property) if offered. On the designated lab DC, ensure Directory Service Changes Success is enabled as instructed in [logging 6.3](../../logging/docs/logging.md#63-ad-object-changes-and-access). Do not edit the DACL or add broad all-object audit entries to the domain root.

```powershell
$dc = 'DC01.lab.example'
$u = Get-ADUser -Identity (Read-Host 'GUID of your disposable disabled account') -Server $dc -Properties Description
if ($u.Enabled -or $u.SamAccountName -notlike 'lab-*') { throw 'Dedicated disabled test identity required' }
$old = $u.Description
$start = Get-Date
$marker = 'AuditLab-' + [guid]::NewGuid().ToString('N')
try {
    Set-ADUser -Identity $u.ObjectGUID -Server $dc -Description $marker -ErrorAction Stop
    Get-ADUser -Identity $u.ObjectGUID -Server $dc -Properties Description
    Get-WinEvent -ComputerName $dc -FilterHashtable @{LogName='Security';Id=5136;StartTime=$start} -MaxEvents 100 |
        Where-Object { $_.ToXml() -match [regex]::Escape($marker) } |
        Select TimeCreated,Id,RecordId,MachineName
} finally {
    if ([string]::IsNullOrEmpty($old)) { Set-ADUser -Identity $u.ObjectGUID -Server $dc -Clear Description }
    else { Set-ADUser -Identity $u.ObjectGUID -Server $dc -Description $old }
}
```

Remote event-log RPC/access may be restricted; if necessary query directly at DC01. Do not weaken firewall or grant broad permissions. Expected: Value Added for the new marker, typically a separate Value Deleted for the old value if present. Restore the original SACL by removing only the entry you added, restore only audit states changed, then delete the unique disposable account when done. If no 5136, check correct DC, success policy, write auditing on exact attribute, time, access and log retention.

### 2.2 Parse XML by field name, not rendered sentence

Example read-only bounded query on DC01:

```powershell
$since = (Get-Date).AddMinutes(-15)
Get-WinEvent -FilterHashtable @{LogName='Security';Id=5136;StartTime=$since} -MaxEvents 200 |
    ForEach-Object {
        $xml = [xml]$_.ToXml()
        $fields = @{}
        foreach ($v in $xml.Event.EventData.Data) { $fields[[string]$v.Name] = [string]$v.'#text' }
        [pscustomobject]@{
            DC = $_.MachineName
            RecordId = $_.RecordId
            TimeUtc = $_.TimeCreated.ToUniversalTime().ToString('o')
            SubjectSID = $fields.SubjectUserSid
            SubjectLogonId = $fields.SubjectLogonId
            ObjectGUID = $fields.ObjectGUID
            ObjectDN = $fields.ObjectDN
            Attribute = $fields.AttributeLDAPDisplayName
            Operation = $fields.OperationType
            Correlation = $fields.OpCorrelationID
        }
    }
```

Do not export all attribute values blindly: 5136 can contain sensitive directory configuration and data. For approved diagnosis examine original XML and specific non-sensitive marker values. 5136 commonly contains Value Added (`%%14674`) or Value Deleted (`%%14675`); match related events by operation correlation ID plus DC, object GUID, attribute and timeframe. Same record ID on another DC is unrelated. Subject Logon ID is only meaningful in its originating system/logon context. Correlate with 4624 on that DC cautiously.

4662 records an audited operation, access mask and property/control-access GUIDs. It does not necessarily mean an attribute was changed. A GUID can refer to a schema attribute/class or a control access right. Resolve against schema `schemaIDGUID` (binary GUID) or Configuration NC `CN=Extended-Rights`, where rightsGuid is stored as text. For an observed authorized control-access GUID:

```powershell
$guid = [guid](Read-Host 'Observed control-access GUID, from approved event')
$r = Get-ADRootDSE
Get-ADObject -SearchBase ("CN=Extended-Rights," + $r.configurationNamingContext) -Filter "rightsGuid -eq '$guid'" -Properties displayName,rightsGuid,validAccesses |
    Select Name,displayName,rightsGuid,validAccesses
```

An unmapped GUID may be schema object or property set; inspect the schema with the correct binary representation and verified field. Do not assume "Control Access" proves unauthorized behavior; legitimate replication and service operations may use it. For anomalous changes assess subject identity, target, expected admin workflow, host and approved change record.

## 3. Directory Service diagnostics (not Security audit)

AD diagnostic categories are registry values under `HKLM\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics` (on DCs). AD LDS uses its instance-specific service Diagnostics key. Levels range from 0 (default/minimal) through 5 (very detailed); intermediate categories and levels differ. Microsoft warns about resource use at high levels.

```powershell
$key = 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics'
Get-ItemProperty -LiteralPath $key
Get-WinEvent -FilterHashtable @{
    LogName='Directory Service'
    Id=2886,2887,2888,2889,3039,3040,3041,3074,3075,1644
    StartTime=(Get-Date).AddHours(-24)
} -MaxEvents 100 | Select TimeCreated,Id,LevelDisplayName,RecordId
```

| Event | Meaning and limits |
|---|---|
| 2886 | Reminder to require LDAP signing |
| 2887 | Periodic summary of accepted unsigned/cleartext binds where applicable |
| 2888 | Periodic summary of rejected unsigned/cleartext binds where applicable |
| 2889 | Per-client bind diagnostic when LDAP interface logging is configured; identity/source |
| 3039 | Failed LDAP channel binding validation, requires appropriate settings |
| 3040 / 3041 | Channel binding summary / enforcement reminder, depending on state |
| 3074 / 3075 | Additional channel-binding audit on supported patched builds and applicable policy |
| 1644 | Selected expensive, inefficient or slow LDAP queries |

### 3.1 Temporary LDAP interface diagnostic (level 2)

Only on a private DC with console access. This is a diagnostic-level change, not a weakening of signing. Record exact original value and require it to exist before changing. A safe lab query using protected authentication may produce **no** 2889; that is an expected negative result. Never deliberately submit real credentials unprotected to generate logs.

```powershell
$key = 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Diagnostics'
$name = '16 LDAP Interface Events'
$old = Get-ItemPropertyValue -LiteralPath $key -Name $name -ErrorAction Stop
if ((Read-Host 'Confirm isolated DC diagnostic window (type LAB)') -ne 'LAB') { throw 'Cancelled' }
try {
    Set-ItemProperty -LiteralPath $key -Name $name -Value 2 -ErrorAction Stop
    $start = Get-Date
    Read-Host 'Run approved protected LDAP query from 10.01, then Enter'
    Get-WinEvent -FilterHashtable @{LogName='Directory Service';Id=2889;StartTime=$start} -MaxEvents 50 -ErrorAction SilentlyContinue
} finally {
    Set-ItemProperty -LiteralPath $key -Name $name -Value $old
}
Get-ItemPropertyValue -LiteralPath $key -Name $name
```

Verify existing policy, volume and retention before collection. For 1644, Microsoft documents `15 Field Engineering` level 5 and optional expensive/inefficient/search time thresholds under NTDS Parameters. High verbosity may impact the DC; do not enable continuously or generate high-load searches. If authorized in a dedicated performance diagnostic window, record original levels/thresholds (including absence), set documented thresholds, collect selected events, restore exact values or absence, and verify rate. Compare entries visited/returned, filter, base, scope, index use, duration and client; optimize scope/filter rather than disabling policy. [Event1644Reader](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/event1644reader-analyze-ldap-query-performance) is Microsoft's analysis workflow.

LDAP signing and channel binding are enforced by separate policies under Security Options; newer builds can have additional enforcement controls. Check effective GPO and LDAP diagnostics in lab first; never lower settings merely to reproduce a log.

## 4. Netlogon diagnostic text, time and DNS

The Netlogon debug facility is separate from Security/Directory Service. When explicitly enabled, its text output is typically `%SystemRoot%\debug\netlogon.log` and rotated backup netlogon.bak. Verbose flags affect volume and sensitive host/identity details. Inspect current settings:

```powershell
Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters' |
    Select DBFlag,MaximumLogFileSize
Get-Item "$env:SystemRoot\debug\netlogon.log","$env:SystemRoot\debug\netlogon.bak" -ErrorAction SilentlyContinue |
    Select Name,Length,LastWriteTimeUtc
w32tm.exe /query /status
nltest.exe /dsgetdc:lab.example
```

See [Microsoft Netlogon debug guidance](https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/enable-debug-logging-netlogon-service) for flags/retention. In an approved diagnostic window record old DBFlag including absence and use supported nltest /dbflag to apply approved flags; restore prior setting, not automatically zero unless originally zero. Never leave verbose diagnostics running unbounded. Logs are not proof every domain login succeeded. DNS audit/analytical channels and DHCP audit text require separate collection, as in [networking](../../networking/docs/dns-dhcp-implementation.md).

## 5. Reusable health inventory and operational checklist

Run [Get-DirectoryHealthSnapshot.ps1](../scripts/Get-DirectoryHealthSnapshot.ps1) from the chapter scripts directory with AD RSAT and approved access. It queries selected non-secret configuration and partner status, retains per-query status and does not mutate the directory. Results contain internal hostnames and topology; protect files.

```powershell
.\Get-DirectoryHealthSnapshot.ps1 -Server DC01.lab.example |
    ConvertTo-Json -Depth 8 |
    Set-Content -LiteralPath .\ad-health.json -Encoding UTF8
```

| Cadence/trigger | What to inspect |
|---|---|
| Regularly | Replication failures/last success, DC reachability, DNS and SYSVOL, time |
| Before DC upgrade/demotion | Owners, partner/GC/DNS placement, role dependencies, tested backups |
| After account/policy change | Write DC, replica convergence, token or client result |
| After alert | Original Security XML, relevant directory diagnostic, identity and resource evidence |
| After backup | Restore verification, recoverable protected DSRM/keys and isolated forest recovery plan |
| Suspected compromise | Preserve evidence, coordinate containment and authorized recovery; don't blindly reset or force replication |

Replication is not disaster recovery. For object recovery distinguish reanimation of tombstones from AD Recycle Bin recovery; latter requires feature enabled before deletion and retention not expired. System-state backup and supported authoritative/nonauthoritative restore serve different goals. Forest recovery requires a staged isolated supported procedure and trusted backups, not reverting arbitrary DC snapshots. Read [backup, bare metal and forest recovery](../../recovery/docs/backup-bare-metal-forest.md).

**Check yourself:** why can 4720 be present while 5136 is missing? Why is 4662 access not equal to a write? Why doesn't LDAP diagnostic logging replace audit policy? Which DC and endpoint would you collect for a failed SMB sign-in?

**References:** [5136 event](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5136) · [4662 event](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4662) · [AD/LDS logging](https://learn.microsoft.com/en-us/troubleshoot/windows-server/active-directory/configure-ad-and-lds-event-logging) · [LDAP signing](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-signing) · [Channel binding](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/ldap-channel-binding)

[← 10.03 Replication and topology](replication-topology.md) · [10.05 Group Policy →](group-policy.md)

For the complete audit policy catalogue and scoped SACL implementation, see [17.02 Audit policy reference](../../logging/docs/audit-policy-reference.md) and [17.06 Object access auditing](../../logging/docs/object-access-auditing.md).
