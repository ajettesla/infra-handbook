# Defender Antivirus activity

**How-to** · Advanced · Defender Antivirus on Windows  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Protection state, a scan and an actual detection are three different observations. Verify normal operation first.

## Prerequisites

Use an endpoint running Microsoft Defender Antivirus. Identify centrally managed settings before inspecting status.

Start with read access. Keep the service settings and any exports private. Only run optional changes in an isolated practice environment.

## Steps

| Component | Enable or inspect | Exercise and interpretation |
|---|---|---|
| Microsoft Defender Antivirus | Check `Get-MpComputerStatus` and **Microsoft-Windows-Windows Defender/Operational**. Verify the active antivirus provider and managed policy | Run a permitted quick scan with `Start-MpScan -ScanType QuickScan`. Look for scan start/completion 1000/1001. Review an existing 1116 detection and 1117 action together. Read action and result. 5007 reports changed configuration, including normal managed changes |

### Inspect the local product

```powershell
Get-MpComputerStatus | Select-Object AMRunningMode,AntivirusEnabled,RealTimeProtectionEnabled,AntivirusSignatureLastUpdated
$channel = 'Microsoft-Windows-Windows Defender/Operational'
Get-WinEvent -ListLog $channel
Get-WinEvent -FilterHashtable @{LogName=$channel;Id=1000,1001,1116,1117,5007;StartTime=(Get-Date).AddDays(-7)} -MaxEvents 30 |
    Select-Object TimeCreated,Id,RecordId,Message
```

Use a scheduled quick scan already planned on this machine. Compare start and end times. A healthy machine need not have threat detections. [Defender for Endpoint](../../collection/docs/17-sysmon-and-defender.md) has separate cloud records.

## What you should see

1000 and 1001 can describe scan start and finish. Review 1116 detection, 1117 action and 5007 settings changes independently.

## If it goes wrong

Check product mode, channel status and the previous scan window. A missing local event is different from a delayed cloud report.

## Restore and verify

The inspection is read-only. Preserve protection settings. Store only necessary results in a private report.

## References

- [Defender Antivirus events](https://learn.microsoft.com/en-us/defender-endpoint/troubleshoot-microsoft-defender-antivirus), [AppLocker logs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/app-control-for-business/applocker/using-event-viewer-with-applocker), [App Control event IDs](https://learn.microsoft.com/en-us/windows/security/application-security/application-control/windows-defender-application-control/operations/event-id-explanations)

---

**Next** · [6.24 · AppLocker and App Control decisions](app-control.md)
