# NTFS files and network shares

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A successful share check can still be followed by denied file access. Measure both on the computer holding the file.

## Prerequisites

Use a new test directory on FS01 and an approved client. Review [permission and audit entries](object-auditing.md). Run local audit commands individually only when needed.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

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

## What you should see

Compare 5140 for the share, 5145 for the requested relative path and 4663 for a right actually used on an audited file.

## If it goes wrong

Check the real file server after referrals, inherited entries, test user, desired right and outcome. A local file read never needs the network share.

## Restore and verify

Remove the disposable file and temporary audit entries after preserving the comparison. Restore the selected subcategories and inspect the parent folder.

## References

[4663](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4663) · [5145](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-5145) · [Handle auditing](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/audit-handle-manipulation) · [Global audit rules](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-resourcesacl)

---

**Next** · [6.16 · Device attachment and removable files](removable.md)
