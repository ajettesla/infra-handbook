# Distinguish Sysmon, Security and Defender for Endpoint

Use a Windows 11 or Server 2022 lab host and [the signed Sysinternals installation exercise](16-sysmon-and-forwarding.md). Sysmon runs a driver and service. Advanced Audit Policy controls Windows Security events separately. Defender for Endpoint (MDE) is a managed endpoint detection and response product with a separate portal, data model and delivery path.

## Check the configuration before using an ID

Some updated Windows 11 and Server 2025 builds offer an optional built-in implementation. Confirm feature support on the installed build. Use one supported implementation at a time. Do not run a second installer over an existing managed service.

```powershell
Get-Service '*Sysmon*' -ErrorAction Continue
Get-WinEvent -ListLog '*Sysmon*' -Force
$provider = Get-WinEvent -ListProvider 'Microsoft-Windows-Sysmon'
$provider.Events | Sort-Object Id,Version | Select-Object Id,Version
```

On the standalone Sysinternals edition inspect `.\Sysmon64.exe -s` for its schema and `.\Sysmon64.exe -c` for its configuration. Keep a restorable copy of the original managed XML. The [scoped sample](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/sysmon-visibility.xml) selects specific shells, a test directory, a Registry branch, permanent WMI registrations and a DNS suffix. Check compatibility before applying the [configuration exercise](../../logging/docs/README.md#38-choose-a-sysmon-test-configuration). A configuration update replaces the active filter set.

An include rule selects matches. Exclude rules remove matches and take priority where both match. Set groupRelation deliberately. With no child conditions an exclude list excludes nothing for that event type. Test one included and one outside-scope object. Check hashes configured for the use case. A hash can identify a file version. It cannot establish trust on its own. High-rate image loads and network events deserve a separate volume test.

## Event reference

These are event definitions, not a claim that the supplied XML enables every one. Use the local manifest and configuration to check support.

| ID | Signal | Investigation check |
|---|---|---|
| 1 | Process created | Join ProcessGuid, ParentProcessGuid, Image, user and start time. Compare 4688 |
| 2 | File creation time changed | Compare old/new times and installer or restore jobs |
| 3 | Network connection | Verify Initiated, endpoints, protocol and originating ProcessGuid. Requires network collection |
| 4 | Service state | Compare starts/stops with reboot and update history |
| 5 | Process terminated | Join by ProcessGuid. Do not match solely on PID |
| 6 | Driver loaded | Check path, signature, hash and approved driver change |
| 7 | Image loaded | Check host process and DLL path. Can be expensive |
| 8 | Remote thread creation | Compare source and target process, expected debugger and security tools |
| 9 | Raw disk read | Look for authorized backup and storage utilities |
| 10 | Process access | Review source, target, access mask and approved monitoring software |
| 11 | File creation or overwrite | Identify process and target path. Compare with NTFS auditing |
| 12 | Registry key or value created or deleted | Check EventType and TargetObject |
| 13 | Registry value set | Check new details and compare 4657 for additional values |
| 14 | Registry key or value renamed | Compare source and new name |
| 15 | Named stream created | Check stream name, file type, hash and download context |
| 16 | Sysmon configuration changed | Match maintenance approval and expected rule set |
| 17 | Named pipe created | Identify hosting process and pipe name |
| 18 | Named pipe connection | Compare client process, time and corresponding server evidence |
| 19 | WMI event filter registration | Record namespace and filter identity |
| 20 | WMI consumer registration | Compare owner, name and approved software |
| 21 | WMI binding | Join actual filter and consumer references. These events need not share a process |
| 22 | DNS query | Compare query status, result, process and resolver path |
| 23 | Deletion with archival | Protect retained content and enforce disk limits. Avoid broad archival |
| 24 | Clipboard change | Potentially sensitive. Check authorization before enabling or retaining material |
| 25 | Process image tampering indication | Compare signer, process tree and endpoint security findings |
| 26 | Deletion logged without archival | Check process, path and rate against maintenance |
| 27 | Executable creation blocked | A prevention decision. Verify configuration and operation result |
| 28 | File shredding blocked | Review protected file and calling application |
| 29 | Executable file creation detected | Creation alone cannot establish that it ran |
| 255 | Sysmon internal error | Investigate provider health, load and potential collection gaps |

## Test a single marker

```powershell
$since = Get-Date
cmd.exe /d /c "echo LAB-SYSMON-042"
$hits = Get-WinEvent -FilterHashtable @{
    LogName='Microsoft-Windows-Sysmon/Operational';Id=1;StartTime=$since
} | Where-Object { $_.ToXml().Contains('LAB-SYSMON-042') }
foreach ($hit in $hits) {
    [xml]$data = $hit.ToXml()
    $data.Event.EventData.Data |
        Where-Object Name -in 'Image','ProcessGuid','ParentProcessGuid','ProcessId','UtcTime' |
        Select-Object Name,InnerText
}
```

Expect a new cmd.exe record with the scoped configuration. Compare Security 4688 where enabled, then inspect the forwarded event and the portal separately. PID may be hexadecimal in Security and decimal elsewhere. Confirm host, executable and creation time. A missing command line in 4688 requires a separate setting. Restore the previous XML via the owning deployment mechanism and repeat a known control.

## Defender for Endpoint

In an authorized tenant use **Settings → Endpoints → Onboarding** to choose the supported OS and deployment method. Keep onboarding material private. Assign an isolated device group through the owning management tool. Verify sensor health with `Get-Service Sense` where applicable, device inventory, last seen and the device timeline. Local Defender Antivirus status alone cannot establish MDE enrollment. Confirm license, role and data access. Never isolate a server or open a Live Response session merely to create an alert.

| Hunting table | Use it for | Useful key or limit |
|---|---|---|
| DeviceInfo, DeviceNetworkInfo | Device state, interfaces, addresses | DeviceId and observation time. An address can change |
| DeviceProcessEvents, DeviceImageLoadEvents | Process and module load | DeviceId, process unique identifier where populated, otherwise PID plus start time |
| DeviceNetworkEvents | Remote endpoint and initiating process | Direction, host, time and process. Not a complete packet capture |
| DeviceFileEvents, DeviceFileCertificateInfo | File actions and signer context | Compare supported hash and device. Missing signer data is inconclusive |
| DeviceRegistryEvents | Key operations, current and previous values where available | Check action and user. Some data can be omitted |
| DeviceLogonEvents, DeviceEvents | Logon results and miscellaneous endpoint actions | Inspect ActionType locally and compare with source logs |
| AlertInfo, AlertEvidence | Alert details and affected entities | Join on AlertId. An alert can have multiple evidence rows |
| IdentityLogonEvents, IdentityDirectoryEvents, IdentityQueryEvents | Identity source activity | Requires applicable connected services. Confirm identity and device coverage |
| CloudAppEvents | Application activity | Check application, account and object. Requires appropriate connected cloud services |

In Advanced Hunting select the lab device and time range. Use KQL [Kusto Query Language]. Keep Timestamp, DeviceId and ReportId from the same event when preparing an endpoint custom detection.

```kusto
DeviceProcessEvents
| where Timestamp > ago(1h)
| where DeviceName startswith "CL01." or DeviceName =~ "CL01"
| where FileName =~ "cmd.exe" and ProcessCommandLine contains "LAB-SYSMON-042"
| project Timestamp, DeviceId, DeviceName, ReportId, FileName, InitiatingProcessFileName, ProcessCommandLine
```

For a detection test compare the marker with a normal command without it. Review query results, data latency and expected frequency before saving a scoped rule. Keep automated actions off for the exercise. In an investigation separate manual response, automated investigation status and approval of remediation. Check action history and confirm actual outcome before closing.

For export choose a supported event streaming configuration and select only required event types. Event Hubs supports consumers and checkpoints [saved read positions]. Blob Storage uses objects organized by the configured export. Confirm a recent event at both ends, consumer permissions and duplicate handling. An API for alerts, incidents or hunting queries has its own permissions, retention, throttling and pagination. A table visible in the hunting UI is not necessarily an available streaming category.

## Sources and next steps

- [Sysinternals Sysmon events](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon)
- [Built-in Sysmon support](https://learn.microsoft.com/en-us/windows/security/operating-system-security/sysmon/overview)
- [Configuration files](https://learn.microsoft.com/en-us/windows/security/operating-system-security/sysmon/sysmon-configuration-files)
- [Advanced Hunting schema](https://learn.microsoft.com/en-us/defender-xdr/advanced-hunting-schema-tables)
- [DeviceProcessEvents](https://learn.microsoft.com/en-us/microsoft-365/security/defender/advanced-hunting-deviceprocessevents-table)
- [Stream to Event Hubs](https://learn.microsoft.com/en-us/defender-xdr/streaming-api-event-hub)
- [Stream to storage](https://learn.microsoft.com/en-us/defender-xdr/streaming-api-storage)
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)

