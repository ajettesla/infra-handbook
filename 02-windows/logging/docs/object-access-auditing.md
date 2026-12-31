# Object access auditing: DACL, SACL, rights, handles and exact audit generation

**Chapter 17 · Further study 17.06 — Windows logging and auditing**

[Main book](logging.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](audit-policy-implementation.md) · [Next →](event-field-correlation.md)

> Draft · disposable Windows VM; no production ACL changes. Read [04 accounts and permissions](../../accounts/docs/accounts-complete.md), [07 registry](../../registry/docs/registry-complete.md), [08 storage](../../storage/docs/storage-complete.md).

## 1. Why auditpol alone does not record file or Registry access

```mermaid
flowchart TD
    A["Process requests access mask on object"] --> T["Token SID, groups, privileges"]
    T --> D["DACL and mandatory/access checks"]
    D -->|allow| H["Handle with granted rights"]
    D -->|deny| F["Access request failed"]
    H --> U["Actual operation using granted right"]
    S["Object SACL + global SACL where configured"] --> R{"Matching actor, access right, outcome and policy?"}
    P["Effective audit policy: File System / Registry / relevant subcategory"] --> R
    U --> R
    F --> R
    D --> R
    R -->|matches| E["Security audit event"]
```

Security descriptor contains owner, group, DACL (allow/deny), SACL (audit and other system ACEs e.g. integrity labels). ACL entry describes principal SID, rights mask, flags, inheritance and outcome type. Audit ACE identifies attempts to record; does not grant access. DACL decides access; privileges/mandatory policy and object manager also matter. SACL match depends on actual identity, requested/exercised right, inheritance/propagation, audit success/failure and subcategory. Global SACL combines where configured. Existing open handle keeps granted rights; additional use may not trigger fresh access check the same way as opening new handle. Many operations yield more than one or no event, and cache/application design changes observations.

| File/Directory access bit | Meaning (file and directory interpretations differ) |
|---|---|
| 0x1 | ReadData / ListDirectory |
| 0x2 | WriteData / AddFile |
| 0x4 | AppendData / AddSubdirectory |
| 0x20 | Execute / Traverse |
| 0x40 | DeleteChild (directory) |
| 0x10000 | DELETE |
| 0x20000 | READ_CONTROL |
| 0x40000 | WRITE_DAC |
| 0x80000 | WRITE_OWNER |
| 0x1000000 | ACCESS_SYSTEM_SECURITY (SACL access with privilege) |

Registry key mask differs: 0x1 Query Value, 0x2 Set Value, 0x4 Create Sub Key, 0x8 Enumerate Sub Keys. AD access mask 0x10 Read Property, 0x20 Write Property, 0x100 Control Access; rights GUID in Properties/ObjectType identifies property/class/extended right, resolve through schema/extended rights. Do not reuse filesystem mask decoding across object types.

## 2. IDs and stages

| Event | What it means / additional condition |
|---|---|
| 4656 | handle requested, actual audited requested access; may be failure |
| 4663 | right exercised; success only, not entire file contents or user intent |
| 4657 | Registry value modified (matching Set Value audit, includes operation/value fields where recorded) |
| 4660 | object deleted, often lacks object name; correlate handle/process/time |
| 4658 | handle closed, Handle Manipulation and other prerequisites; noisy |
| 4690 | handle duplicate attempt, Handle Manipulation |
| 4670 | permissions on object changed, DACL/owner etc. where applicable |
| 4907 | auditing settings on object changed; SACL change, Audit Policy Change |
| 5140 | share accessed; typically first share access per session |
| 5145 | detailed share access check; network target path; not proof NTFS read completed |
| 4662 | directory service operation with matching AD object SACL |
| 5136 | directory attribute change, DS Changes and matching SACL; values may be sensitive |

A denied NTFS attempt can yield 4656 failure but not 4663 failure. Do not equate 4656 success with actual use, or 5145 with file read. HandleId scoped to process and lifetime; logon ID host and boot. ProcessId payload often hex. Use same machine, process lifetime, logon ID, handle ID, time and object. Handle close not universally enabled; absence isn't proof still open.

## 3. Targeted file lab

On standalone disposable VM enable File System Success and optionally Failure after policy backup (17.05). Create unique folder and file as owner; no sensitive data. Note current account SID (whoami /user). GUI file Properties → Security → Advanced → Auditing → Continue (requires Manage auditing and security log). Add exact lab user SID, Success, Applies to This file only, advanced rights Read data and Write data (or specific rights). Leave DACL unchanged for success test. Record original SACL. Do not apply to entire C:\ or inherited production tree. For denial test use separate standard account and a dedicated file deliberately inaccessible by DACL; do not deny service/admin. Add matching Failure audit entry on that file and test once. Restore only test objects.

```powershell
$lab = Join-Path $env:TEMP ('HB-SACL-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory $lab | Out-Null
$file = Join-Path $lab 'proof.txt'
Set-Content -LiteralPath $file -Value 'Lab start'
whoami.exe /user
Get-Acl -LiteralPath $file -Audit | Select Owner,Access,Audit
# Add audit ACE in GUI as above, then:
$start = Get-Date
Get-Content -LiteralPath $file
Add-Content -LiteralPath $file -Value 'Changed'
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4656,4663,4660;StartTime=$start} -MaxEvents 100 |
    Where-Object {$_.ToXml().Contains($lab)} |
    Select TimeCreated,Id,RecordId,ProviderName
```

Bounded query may miss result if volume exceeds cap; narrow exact named ObjectName/UTC and rerun. Deletion or share audit may not carry same path; inspect XML fields. Don't use a broad audit ACE. To script ACE construction use .NET FileSystemAuditRule(identity, rights, inheritance, propagation, AuditFlags), Get-Acl -Audit, AddAuditRule and Set-Acl only on unique test file; review descriptor before/after, use RemoveAuditRuleSpecific for exact lab-added ACE if retaining file. Set-Acl can affect more than SACL if supplied descriptor is stale; do not apply copied full ACL to other objects. Prefer GUI for lab so audit-only change is visible. Remove only own file/folder after evidence, then restore exact policy flags.

## 4. Registry lab

Enable Registry subcategory Success on same disposable VM with approved backup. Create unique key HKCU:\Software\HB-Audit-<GUID> under test user (or approved HKLM lab path); initial value before setting SACL. Registry Editor → select that exact key → Permissions → Advanced → Auditing add test identity, Success, This key only, Set Value. Avoid system keys. Use Get-Acl -Audit and RegistryAuditRule where supported under appropriate privileges. Then Set-ItemProperty on test key, query provider XML. Key path in event may be native \REGISTRY\USER\SID\Software\... or \REGISTRY\MACHINE\..., not HKCU/HKLM alias.

```powershell
$key = 'HKCU:\Software\HB-Audit-'+[guid]::NewGuid().ToString('N')
New-Item -Path $key | Out-Null
New-ItemProperty -Path $key -Name Marker -PropertyType String -Value 'Before' | Out-Null
# Configure exact SACL in GUI then:
$start = Get-Date
Set-ItemProperty -LiteralPath $key -Name Marker -Value 'After'
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4657;StartTime=$start} -MaxEvents 30 |
    Select TimeCreated,RecordId,ProviderName,Id
```

Inspect ObjectName, ObjectValueName, OldValue/NewValue and operation type; values may expose secrets. Delete only created key after evidence, revert exact audit setting. Registry key deletion does not prove 4657 (value modification). Compare with Sysmon RegistryEvent where configured and Procmon live tracing.

## 5. AD and SMB boundaries

DS Access/DS Changes applies on DC hosting AD operation. Enable relevant subcategory and add audit ACE in ADUC Advanced Features → test OU → Security → Advanced → Auditing, scoped to lab object class and attribute/operation. Use distinguished name, object GUID, actor SID and OperationCorrelationID where present. 5136 may emit paired Value Deleted and Value Added, not two unrelated changes; inspect correlation ID. 4662 can describe extended right (GUID) without modified value; don't attempt credential access to reproduce sensitive operations. Follow [10 directory auditing](../../active-directory/docs/directory-audit-operations.md). SMB File Share/Detailed File Share don't require file SACL in same way, whereas NTFS audit does. Query file server, not client or DC alone.

References: [4663](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/auditing/event-4663) · [4656](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4656) · [4657](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4657) · [Global File System SACL](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/file-system-global-object-access-auditing).
