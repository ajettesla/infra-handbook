# BitLocker protection history

**How-to** · Advanced · BitLocker-enabled Windows  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

An encrypted volume and an actively protected volume describe different states. Inspect both without exposing a recovery password.

## Prerequisites

Use an authorized host with BitLocker tools. Keep recovery keys out of screenshots and exports.

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

## Steps

BitLocker encrypts volumes. Inspect `Get-BitLockerVolume | Select-Object MountPoint,VolumeStatus,ProtectionStatus,EncryptionPercentage` and compare with the installed BitLocker-API Management and Operational channels. Match volume, boot time and message to an authorized maintenance record. On supported hosts use `Get-WinEvent -ListLog '*BitLocker*' -Force` before selecting a channel. Use history to investigate unexpected suspension or recovery. Do not suspend protection or collect recovery passwords for a logging exercise.

```powershell
Get-BitLockerVolume | Select-Object MountPoint,VolumeStatus,ProtectionStatus,EncryptionPercentage
$logs = Get-WinEvent -ListLog '*BitLocker*' -Force
$logs | Select-Object LogName,IsEnabled,RecordCount
foreach ($log in $logs | Where-Object { $_.IsEnabled -and $_.RecordCount -gt 0 }) {
    Get-WinEvent -LogName $log.LogName -MaxEvents 3 |
        Select-Object TimeCreated,ProviderName,LogName,Id,RecordId
}
```

Choose an existing maintenance event. Compare its volume and time privately with the approved maintenance record. Avoid forcing a recovery or suspending protection.

## What you should see

Record VolumeStatus and ProtectionStatus together. A fully encrypted volume can have protection suspended during maintenance.

## If it goes wrong

Check the role or feature, current volume, command rights and exact channel on that build. A disk on another VM has its own event history.

## Restore and verify

No setting changes are required. Retain only the minimal state and timestamps. Escalate an unexplained protection change to the device owner.

## References

- [BitLocker troubleshooting](https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/bitlocker-issues-troubleshooting), [Windows LAPS events](https://learn.microsoft.com/en-us/windows-server/identity/laps/laps-management-event-log), [Set-LapsADAuditing](https://learn.microsoft.com/en-us/powershell/module/laps/set-lapsadauditing)

---

**Next** · [6.26 · Windows LAPS backup and read audits](laps.md)
