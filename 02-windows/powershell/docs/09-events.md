# 09 · Parse Windows events by field name

> **Draft lab** · Windows 11 or Server 2022 · Run from the checkout root · Live test pending

Use the [audit policy matrix](../../logging/docs/README.md#75-audit-settings-by-role) to create evidence first. Generate a lab sign-in and a harmless process. On the DC, Directory Service Changes also needs an appropriate object SACL [audit entries describing which access to record]. On the federation node verify the [AD FS service rights, checkboxes and audit level](../../ad-fs/docs/13-ad-fs.md). Query each host separately with authorized log access.

## Lab

```powershell
. .\02-windows\powershell\scripts\ConvertFrom-AuditXml.ps1
$f = @{LogName='Security'; Id=4624,4688,5136,1200,1201,1202,1203; StartTime=(Get-Date).AddHours(-1)}
$e = @(Get-WinEvent -FilterHashtable $f -MaxEvents 200 -ErrorAction Stop)
$rows = $e | ForEach-Object { ConvertFrom-AuditXml -Document ([xml]$_.ToXml()) }
$rows | Group-Object Provider,Id,Version | Select-Object Count,Name
$rows | Select-Object -First 8 TimeUtc,HostName,Provider,Id,Actor,Target,Session,ActorSession,NewProcess,Attribute,ActivityId
```

## Read the result and recover

4624 describes the new session. Compare TargetLogonId with 4688 SubjectLogonId on the same machine and boot within a bounded time. Check explicit target identities when the process runs under a different token. For 5136 inspect the attribute and paired value operations. AD FS events can use another payload structure. Check the provider and XML locally. The reader marks UserData without inventing a target. Preserve the original XML securely.

High-volume process events can crowd out rare events in a 200-record sample. Repeat with one provider and ID before concluding a source was silent. Record IDs are local to a log. See [the session workbook](../../logging/docs/README.md#81-read-xml-and-follow-a-session).

## Reference

[Technical documentation](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent)

[Course index](00-index.md) · [08 · Remote work, sessions and the second hop](08-remoting.md) · [10 · Schedule a report and detect stale output](10-automation.md)
