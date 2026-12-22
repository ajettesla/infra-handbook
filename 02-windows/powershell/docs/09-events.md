# 09 · Parse Windows events by field name

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Query Security events by field name using a helper script. Compare 4624 logon sessions with 4688 process creation. Inspect 5136 directory changes and AD FS federation events.

## Prerequisites

- One Windows member server or workstation with authorized log access.
- [Windows lab overview](../../overview/docs/00-index.md) and [08 · Remote work, sessions and the second hop](08-remoting.md).
- [Audit policy matrix](../../logging/docs/README.md#75-audit-settings-by-role) to create evidence first.

## Steps

Use the [audit policy matrix](../../logging/docs/README.md#75-audit-settings-by-role) to create evidence first. Generate a lab sign-in and a harmless process. On the DC, Directory Service Changes also needs an appropriate object SACL [audit entries describing which access to record]. On the federation node verify the [AD FS service rights, checkboxes and audit level](../../ad-fs/docs/13-ad-fs.md). Query each host separately with authorized log access.

### 1. Load the helper script

```powershell
. .\02-windows\powershell\scripts\ConvertFrom-AuditXml.ps1
```

The helper script `ConvertFrom-AuditXml.ps1` converts audit XML into structured rows. Dot-source it to load the function into the current session.

### 2. Query events by field

```powershell
$f = @{LogName='Security'; Id=4624,4688,5136,1200,1201,1202,1203; StartTime=(Get-Date).AddHours(-1)}
$e = @(Get-WinEvent -FilterHashtable $f -MaxEvents 200 -ErrorAction Stop)
$rows = $e | ForEach-Object { ConvertFrom-AuditXml -Document ([xml]$_.ToXml()) }
$rows | Group-Object Provider,Id,Version | Select-Object Count,Name
$rows | Select-Object -First 8 TimeUtc,HostName,Provider,Id,Actor,Target,Session,ActorSession,NewProcess,Attribute,ActivityId
```

`Get-WinEvent -FilterHashtable` queries events by log name, event ID and start time. `ConvertFrom-AuditXml` converts the XML payload into structured rows. `Group-Object` shows the count by provider, ID and version. `Select-Object` shows the first 8 rows with key fields.

### 3. Compare 4624 with 4688

4624 describes the new session. Compare `TargetLogonId` with 4688 `SubjectLogonId` on the same machine and boot within a bounded time. Check explicit target identities when the process runs under a different token.

### 4. Inspect 5136 directory changes

For 5136 inspect the attribute and paired value operations. Compare `AttributeValue` with the old and new values. Check `OperationType` to distinguish create, modify and delete operations.

### 5. Inspect AD FS events

AD FS events can use another payload structure. Check the provider and XML locally. The reader marks `UserData` without inventing a target. Preserve the original XML securely.

### 6. Handle high-volume events

High-volume process events can crowd out rare events in a 200-record sample. Repeat with one provider and ID before concluding a source was silent. Record IDs are local to a log. See [the session workbook](../../logging/docs/README.md#81-read-xml-and-follow-a-session).

## Verify

- The helper script loads without error.
- `Get-WinEvent` returns events for the specified IDs and time range.
- `ConvertFrom-AuditXml` converts XML into structured rows.
- `Group-Object` shows the count by provider, ID and version.
- 4624 `TargetLogonId` matches 4688 `SubjectLogonId` on the same machine.
- 5136 shows attribute and paired value operations.
- AD FS events are inspected with the correct payload structure.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| Helper script not found | Wrong path or script not downloaded | Check the script path and permissions |
| `Get-WinEvent` returns nothing | Wrong log name, ID, or time range | Compare `FilterHashtable` with the expected log and IDs |
| `ConvertFrom-AuditXml` fails | XML payload not in expected format | Check the provider and XML structure locally |
| 4624 and 4688 don't match | Different machine, boot, or time range | Compare `MachineName`, `BootId`, and `TimeCreated` |
| 5136 missing attributes | SACL not configured or wrong object | Check the audit policy matrix and object SACL |
| AD FS events empty | Service rights, checkboxes, or audit level wrong | Check [AD FS configuration](../../ad-fs/docs/13-ad-fs.md) |

## References

- [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent) · Microsoft
- [Windows Security Event Log](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/events) · Microsoft
- [AD FS events](https://learn.microsoft.com/en-us/windows-server/identity/ad-fs/operations/audit-message-reference) · Microsoft
- Continue with [10 · Schedule a report and detect stale output](10-automation.md).
- [Course index](00-index.md)