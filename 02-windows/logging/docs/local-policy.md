# Preview, apply and undo a local change

**How-to** · Intermediate · Server 2022 and Windows 11  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A local experiment shows which setting produces an event without changing a domain policy.

## Prerequisites

Use an elevated Windows PowerShell session on an unmanaged practice computer. Complete [the backup](01-log-types.md) in this session. Stop if a domain policy controls the setting.

## Understand the preview

A **marker** [unique harmless text used to find your test] helps distinguish the new run. `cmd.exe` is the Windows command interpreter. `/d` skips its automatic startup commands. `/c` runs one command and exits. `echo` prints your text.

For this helper, `-Plan` prints proposed commands. Running without `-Apply` reads policy. `-WhatIf` previews a proposed change. The later `-Apply` example writes settings. A preview alone cannot produce the promised event.

The local graphical policy editor is available only on supported editions. A managed computer belongs in the domain procedure. A command-line field may still be empty after a successful 4688. The process exercise explains that separate option.

## Steps

**Local lab alternative.** Use `secpol.msc` → Advanced Audit Policy Configuration → System Audit Policies, or the local `auditpol.exe /set` commands in each lesson. A managed refresh can overwrite them. Use one owner for each setting. On a non-English installation find the local name or GUID [unique setting identifier] with the list command. The sample helper uses English names and stops if a selected name cannot be read.

### Preview, apply and check one area

These are alternatives to entering the role's individual local commands. Use the previous `$out` and `$tools` values. The first example works on a member computer. Use a separate preview for a DC or federation node.

```powershell
& "$tools\Set-LabAuditPolicy.ps1" -Area Process -Plan | Format-List Command
& "$tools\Set-LabAuditPolicy.ps1" -Area Process
& "$tools\Set-LabAuditPolicy.ps1" -Area Process -Apply -BackupDirectory $out -WhatIf
```

Only after reviewing the proposed commands on a lab host with locally controlled settings, use the following.

```powershell
& "$tools\Set-LabAuditPolicy.ps1" -Area Process -Apply -BackupDirectory $out
auditpol.exe /get /subcategory:"Process Creation"
$since = Get-Date
cmd.exe /d /c "echo AUDIT-LAB-042"
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4688; StartTime=$since} |
    Where-Object { $_.ToXml() -match 'cmd\.exe' } |
    Select-Object TimeCreated,MachineName,ProviderName,Id,RecordId
```

Expect a new process record when the policy is active. The marker text requires [separate command-line capture](process-creation.md). `-Plan` only lists commands. `-WhatIf` previews the write. `-Apply` asks for confirmation, backs up policy, enables the selected flags and rereads them. A multi-setting change can stop partway. Compare every row with the backup after any error.

| Area | Where to use it | Separate setup |
|---|---|---|
| DCAccounts, DCTickets | DC | [Account operations](02-domain-controller.md) or [new ticket requests](06-authentication.md) |
| DCChanges, DCAccess | DC | [Matching audit entries](03-directory-objects.md) |
| Federation | AD FS node | [Service right and farm settings](05-adfs-auditing.md) |
| Logon, Process, Services, Tasks, Policy | Receiving or executing host | Select only the area needed. Task history and command-line fields have their own settings |
| Files, Registry, Shares, CA | File server, endpoint or certification authority | [Object rules and shares](files-shares.md), [CA audit filter](12-certificates.md) |

## What you should see

The preview prints `auditpol.exe /set /subcategory:"Process Creation" /success:enable`. The next read shows the existing state. Only the confirmed apply step changes it. A subsequent 4688 should identify the new process.

## If it goes wrong

Confirm installed subcategory names with `auditpol.exe /list /subcategory:* /v`. The helper expects English. If a change stops halfway, compare every affected flag with the original report.

## Restore and verify

Open `secpol.msc` → Advanced Audit Policy Configuration → System Audit Policies → Detailed Tracking → Audit Process Creation. Restore the saved success and failure selections and the original configured state. For a local command test restore only the flag you added, using the same method. Recheck with `auditpol.exe /get /subcategory:"Process Creation"`. Keep existing monitoring enabled.

A full `auditpol /restore` replaces more than one flag. Avoid using it to undo one small experiment.

## References

[Advanced audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · [Policy backup](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-backup) · [Restore scope](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/auditpol-restore)

---

**Next** · [3.5 · File and Registry audit rules](object-auditing.md)
