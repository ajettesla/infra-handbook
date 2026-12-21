# Registry, files, shares and removable devices

Use a dedicated member server. Verify the [host's effective policy](01-log-types.md) and preserve existing audit entries. A permission entry authorizes use. An auditing entry selects activity to record. A selected event can record an attempted use even when the application reports an error later.

## Registry values and keys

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

## NTFS, shares and ownership

Select the local subcategories individually as needed. File System is for local access on the file server. File Share and Detailed File Share observe network access at the share. Handle Manipulation can add significant volume.

```powershell
auditpol.exe /set /subcategory:"File System" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Handle Manipulation" /success:enable /failure:enable
auditpol.exe /set /subcategory:"File Share" /success:enable /failure:enable
auditpol.exe /set /subcategory:"Detailed File Share" /success:enable /failure:enable
Get-WinEvent -ListLog '*SMBServer*','*SMBClient*' -Force |
    Select-Object LogName,IsEnabled,RecordCount
```

1. Create a new C:\LabAudit on the disposable file server. Allow the test operator to modify test files only. On Properties → Security → Advanced → Auditing select that operator, Success and this folder, subfolders and files. Choose Read data, Write data, Append data and Delete. Choose Change permissions or Take ownership only for a separate approved test. A read rule can be triggered by ordinary tools and scanners.
2. Verify the file inherited the intended SACL. If testing a Global Object Access Auditing policy, examine **Advanced Audit Policy Configuration → Global Object Access Auditing → File System or Registry**. It adds a machine-wide audit rule to applicable local rules. Review `auditpol.exe /resourceSACL /type:File /view` and `auditpol.exe /resourceSACL /type:Key /view`. Restrict testing to a clean VM with the related subcategory enabled.
3. Read, append and compare hashes [file content fingerprints] in the lab. Record the time of each action. An updated hash shows a content difference. It does not establish the author.

```powershell
$path = 'C:\LabAudit\note.txt'
if (Test-Path $path) { throw 'Choose a fresh test file.' }
$since = Get-Date
New-Item -ItemType File -Path $path -ErrorAction Stop
(Get-Acl -LiteralPath $path -Audit).Audit
Get-Content -LiteralPath $path
Get-FileHash $path -Algorithm SHA256
Add-Content -LiteralPath $path -Value 'LAB-FILE-042'
Get-FileHash $path -Algorithm SHA256
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4656,4658,4660,4663,4670;StartTime=$since} |
    Select-Object TimeCreated,Id,RecordId,Message
```

For the deletion exercise record the path and handle before removing only the disposable note file with confirmation. Compare 4656 request, 4663 exercised right, 4658 handle closure where enabled, 4660 deletion and 4670 permissions. A permission change and ownership change require comparing before and after security descriptors. For continuous integrity monitoring keep an independently protected baseline, schedule an authorized comparison, validate expected updates and alert on unexplained changes. Hashes alone miss permission changes.

On CL01 read an allowed test document via [the lab share](../../storage/docs/06-storage-and-shares.md). On FS01 check Security 5140 initial share access per session, 5145 per-object access checks, and NTFS outcomes separately. Share creation, modification and deletion can generate 5142–5144. A successful share check can precede an NTFS denial. Enable the selected installed SMBServer/Security or Operational channel and SMBClient/Connectivity only on the relevant side with `wevtutil.exe sl "Microsoft-Windows-SMBClient/Connectivity" /e:true` or the discovered server name. Confirm the channel was present first.

## Removable storage

Under Detailed Tracking select Audit PNP Activity, Success. Under Object Access select Audit Removable Storage for both outcomes. An approved benign device test does not require broad SACL changes across all removable volumes.

```powershell
auditpol.exe /set /subcategory:"Plug and Play Events" /success:enable
auditpol.exe /set /subcategory:"Removable Storage" /success:enable /failure:enable
Get-WinEvent -FilterHashtable @{LogName='Security';Id=6416,4656,4663;StartTime=(Get-Date).AddMinutes(-10)} |
    Select-Object TimeCreated,Id,RecordId,Message
```

Confirm the installed subcategory spelling with `auditpol /list /subcategory:*`. Compare attachment 6416 with a permitted read of a test file on the device. Attachment does not prove a copy. Compare device identifier, mount point, process, access rights and actual file activity. Restrict collection of names and personal data. Restore any temporary policy, channel and test SACL after capturing results.

## References

[Registry 4657](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4657) · [4663](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4663) · [5145](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145) · [Handle auditing](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-handle-manipulation) · [Global audit rules](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-resourcesacl) · [Logging index](README.md)

