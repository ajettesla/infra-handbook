# Registry value auditing

<span id="registry-files-shares-and-removable-devices"></span>

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A Registry value can change silently when the matching object rule is missing. Capture a test write to a disposable key.

## Prerequisites

Use a dedicated member server. Verify the [host's effective policy](01-log-types.md) and preserve existing audit entries. A permission entry authorizes use. An auditing entry selects activity to record. A selected event can record an attempted use even when the application reports an error later. See [files and shares](files-shares.md) and [removable storage](removable.md) for other object types.

## Steps

### Registry values and keys

In **Object Access → Audit Registry**, choose both outcomes on the host that owns the key. The local test alternative follows. Create only a fresh lab key.

```powershell
auditpol.exe /set /subcategory:"Registry" /success:enable /failure:enable
auditpol.exe /get /subcategory:"Registry"
$testKey = 'HKLM:\SOFTWARE\HandbookAudit'
if (Test-Path $testKey) { throw 'Lab key already exists. Preserve it.' }
New-Item -Path $testKey -ErrorAction Stop
whoami.exe /user
```

In 64-bit regedit select **HKEY_LOCAL_MACHINE\SOFTWARE\HandbookAudit → Permissions → Advanced → Auditing → Add**. Select the operator identified above, Success, this key and subkeys, Set Value, Create Subkey and Delete. Add Change permissions and Take ownership only when testing those operations. The service must access the same Registry view. Check the actual resulting audit rule on a child. For a denied-access test choose Failure only for a right an ordinary test user already lacks. Do not give that user more rights.

```powershell
(Get-Acl -LiteralPath $testKey -Audit).Audit | Format-List *
$since = Get-Date
New-ItemProperty -LiteralPath $testKey -Name Marker -PropertyType String -Value 'LAB-ONE'
Set-ItemProperty -LiteralPath $testKey -Name Marker -Value 'LAB-TWO'
New-Item -Path "$testKey\Child" -ErrorAction Stop
Remove-Item -LiteralPath "$testKey\Child" -Confirm
Remove-ItemProperty -LiteralPath $testKey -Name Marker -Confirm
Get-WinEvent -FilterHashtable @{
    LogName='Security';Id=4656,4657,4663,4660,4670;StartTime=$since
} | Where-Object { $_.ToXml() -match 'HandbookAudit' } |
    Select-Object TimeCreated,Id,RecordId,Message
```

Security 4657 records an audited **value** operation. Examine ObjectName, ObjectValueName, OperationType, old/new data and ProcessName. The object path can begin with \REGISTRY\MACHINE. Audit key creation/deletion separately via the parent Create Subkey and child Delete rights. Look for 4656, 4663 and 4660 as applicable. A path filter can miss a 4660 lacking a path. Correlate the same host, subject, process, handle and time. Security 4670 can identify changed permissions. Verify the security descriptor and authorized change record. Sysmon 12 covers key/value creation or deletion, 13 value set, 14 rename, subject to filters.

For a GPO-managed design use **Computer Configuration → Policies → Windows Settings → Security Settings → Registry** in a test policy. Review current permissions, choose only the exact key and check Advanced → Auditing and propagation. Applying Registry security templates can also replace permissions. Verify a spare computer first. For production consider narrowly selected service configuration, remote access, log settings and application startup paths. Avoid recursively auditing HKLM. Remove the test key only after confirming it has no other values or children and save the evidence.

## What you should see

4657 should identify the operator, value name, path and process for the selected change. An unrelated key should not match the test rule.

## If it goes wrong

Check the exact key, the 32-bit or 64-bit view, Set Value permission in the audit entry and the operator performing the write.

## Restore and verify

Remove the specific test entry and only the newly created lab value or key. Restore the Registry subcategory and verify pre-existing settings.

## Related lessons

- <span id="ntfs-shares-and-ownership"></span> [6.15 · NTFS files and network shares](files-shares.md).
- <span id="removable-storage"></span> [6.16 · Device attachment and removable files](removable.md).

## References

[Registry 4657](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4657) · [Global audit rules](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-resourcesacl)

---

**Next** · [6.15 · NTFS files and network shares](files-shares.md)
