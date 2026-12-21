# Service installation and state

**How-to** · Advanced · Server 2022 lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Service installation, a start and a configuration change have different evidence. Use existing history first.

## Prerequisites

Use an approved lab member. Open [the service identity exercise](../../services/docs/01-service-identity.md). Record the correct service name. Do not install a service just to produce a record.

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

1. Check **Advanced Audit Policy → System → Audit Security System Extension → Success** on the machine hosting the service. The local equivalent is `auditpol.exe /set /subcategory:"Security System Extension" /success:enable`. Apply only on a locally controlled lab member.
2. Compare a recent approved installation or use the existing application deployment schedule. The System channel is separate.
3. Inspect one window on the target.

```powershell
$since = (Get-Date).AddDays(-1)
auditpol.exe /get /subcategory:"Security System Extension"
Get-WinEvent -FilterHashtable @{LogName='System';ProviderName='Service Control Manager';Id=7045,7040,7036;StartTime=$since} -MaxEvents 30 |
    Select-Object TimeCreated,Id,RecordId,Message
Get-WinEvent -FilterHashtable @{LogName='Security';Id=4697;StartTime=$since} -MaxEvents 10 |
    Select-Object TimeCreated,Id,RecordId,Message
```

## What you should see

Compare 4697 subject with 7045 service name, image and service account. A 7040 describes startup type and a 7036 can describe a state change. The service account alone cannot identify the installer.

## If it goes wrong

No recent installation can mean no 7045 or 4697. Check the change window, System provider, audit activation time and oldest available record.

## Restore and verify

Restore only the trial audit choice. No service changes are required. Keep the deployment record and matching times.

## References

[4697](https://learn.microsoft.com/en-us/windows/security/threat-protection/auditing/event-4697) · [Test the limits of a 7045 match](../../detections/docs/02-event-sequences.md)

---

**Next** · [6.20 · Scheduled task changes and execution](tasks.md)
