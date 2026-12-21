# Choose a Sysmon test configuration

**How-to** · Intermediate · Sysinternals Sysmon lab  
[Course home](README.md) · [Lab status](README.md#test-status) · [Glossary](glossary.md)

Sysmon [System Monitor] adds process and object evidence independently of Windows Security auditing.

## Prerequisites

Use an isolated member with permission to manage the service. Start with [signed installation and the small sample](../../collection/docs/16-sysmon-and-forwarding.md).

Record the [starting settings](01-log-types.md) before any change. Use only your own isolated lab. Follow the domain policy owner for managed computers.

## Steps

| File | Purpose | First check |
|---|---|---|
| [sysmon-lab.xml](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/collection/config/sysmon-lab.xml) | Small process filter | Start `cmd.exe` and find Sysmon 1 |
| [sysmon-visibility.xml](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/sysmon-visibility.xml) | Broader lab coverage | Match a file created under `C:\LabAudit\` and a request for a lab DNS name |

Run `cmd.exe /d /c "echo LAB-SYSMON-042"` once. Compare the provider and event time to 4688. The next block changes the active configuration. Only use it after saving a known-good source XML and checking the supported schema. A new XML replaces the previous choice. Do not apply it to a managed installation.

Sysmon requires installation and a configuration. The [existing sample](../../collection/docs/16-sysmon-and-forwarding.md) selects a limited process example. For additional practice use [the separate visibility sample](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/sysmon-visibility.xml). Check the schema supported by your signed Microsoft binary with `Sysmon64.exe -s`. Review the complete configuration with the host owner. Applying a file replaces existing selection rules. Use only a dedicated test host with a known previous configuration file.

```powershell
.\Sysmon64.exe -c
.\Sysmon64.exe -c .\02-windows\logging\config\sysmon-visibility.xml
Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-Sysmon/Operational'
    Id=1,11,12,13,14,16,19,20,21,22
    StartTime=(Get-Date).AddMinutes(-10)
} | Select-Object TimeCreated,Id,RecordId,Message
```

Confirm configuration change 16 where supported. Run the Registry and file lab against C:\LabAudit and HKLM\SOFTWARE\HandbookAudit. Query a lab name with powershell.exe. The sample includes selected shell processes, file creation, Registry, WMI registration and DNS events. It cannot reconstruct historical changes. Restore the previous reviewed file, check service state and repeat an approved control. Watch event volume. Avoid feeding full command or script contents to unrestricted indexes.

## What you should see

Expect a matching process in Sysmon Operational. Check ProcessGuid and image. Use the [30-event reference](../../collection/docs/17-sysmon-and-defender.md) to identify what the active filter selects.

## If it goes wrong

Compare installed version, active configuration, exclude rules and channel name. A missing network event is expected if that family is disabled.

## Restore and verify

Reapply the known-good XML with the supported Sysmon configuration command. Read the active configuration again and repeat the marker. Keep managed protection in place.

## References

[Sysmon event definitions](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon)

---

**Next** · [3.9 · Use an analytic or debug trace briefly](traces.md)
