# Windows LAPS backup and read audits

**How-to** · Advanced · Windows LAPS  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

A local administrator password backup and a directory read are separate actions. Check both without displaying any password.

## Prerequisites

Use a supported managed endpoint and a test OU containing only lab machines. For AD use delegated rights and the installed LAPS and ActiveDirectory modules.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

Windows LAPS [Local Administrator Password Solution] manages a local account password. Use an updated Windows build with Windows LAPS installed. Separate successful password **backup** on the endpoint from audited **read access** to AD.

1. On the endpoint check **Computer Configuration → Administrative Templates → System → LAPS → Configure password backup directory** and the actual managed policy. A directory backup requires the correct platform setup and permissions. Avoid changing the destination for testing.
2. Open **Microsoft-Windows-LAPS/Operational**. Run `Invoke-LapsPolicyProcessing` on an approved lab endpoint. Check 10003 processing start, 10004 success or 10005 failure. A successful cycle can leave the password unchanged. On a real update, 10018 reports AD backup and 10029 reports Entra ID backup.
3. For AD only, check [Directory Service Access and object scope](03-directory-objects.md) on the DC. Record the previous OU audit entries. Preview the following with delegated directory audit rights. Select only the lab OU and the group whose access is in scope.

```powershell
$ou = 'OU=Workstations,OU=Lab,DC=lab,DC=example'
(Get-Acl -Path "AD:\$ou" -Audit).Audit | Format-List *
Set-LapsADAuditing -Identity $ou -AuditedPrincipals 'LAB\LabLapsReaders' -AuditType Success -WhatIf
```

After review, remove `-WhatIf` once. Confirm the relevant inherited entries on the lab computer object. Review 4662 during an already authorized password retrieval, checking actor, property or control right, scope and object. Avoid storing any secret in transcripts or exporting a password. A directory access check does not prove that a secret was decrypted or used for logon. Remove only lab audit entries after comparison. For cloud retrieval inspect the tenant audit trail separately.

## What you should see

Distinguish cycle success from a new password backup. A qualifying audited AD read can separately produce 4662.

## If it goes wrong

Check the selected backup directory and actual computer location. An Entra ID backup does not imply an AD DS read event.

## Restore and verify

Remove only the audit entry introduced for the lab. Confirm inheritance and original directory policy. Keep credentials and raw sensitive attributes out of the results.

## References

- [BitLocker troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/bitlocker-issues-troubleshooting), [Windows LAPS events](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-event-log), [Set-LapsADAuditing](https://learn.microsoft.com/en-us/powershell/module/laps/set-lapsadauditing)

---

**Next** · [6.27 · Print jobs and queues](print.md)
