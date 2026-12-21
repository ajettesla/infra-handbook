# Device attachment and removable files

**How-to** · Advanced · Windows 11 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Connecting a device does not show that anybody copied a file. Compare device recognition with actual file access.

## Prerequisites

Use an approved device holding only a harmless test file. Keep existing device restrictions in place.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

Under Detailed Tracking select Audit PNP Activity, Success. Under Object Access select Audit Removable Storage for both outcomes. An approved benign device test does not require broad SACL changes across all removable volumes.

```powershell
auditpol.exe /set /subcategory:"Plug and Play Events" /success:enable
auditpol.exe /set /subcategory:"Removable Storage" /success:enable /failure:enable
Get-WinEvent -FilterHashtable @{LogName='Security';Id=6416,4656,4663;StartTime=(Get-Date).AddMinutes(-10)} |
    Select-Object TimeCreated,Id,RecordId,Message
```

Confirm the installed subcategory spelling with `auditpol /list /subcategory:*`. Compare attachment 6416 with a permitted read of a test file on the device. Attachment does not prove a copy. Compare device identifier, mount point, process, access rights and actual file activity. Restrict collection of names and personal data. Restore any temporary policy, channel and test SACL after capturing results.

## What you should see

Record the device identity from 6416 and match a separate file operation with the operator and path. An attachment alone does not prove transfer.

## If it goes wrong

Check whether the device was newly recognized, whether file access was allowed and which subcategory names exist on the build.

## Restore and verify

Safely eject the device and restore the selected flags. Confirm that existing device controls remain active.

## References

[Advanced audit policy settings](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/advanced-security-audit-policy-settings) · [Microsoft device recognition](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-6416)

---

**Next** · [6.17 · DNS changes, queries and debug files](17-dns-dhcp.md)
