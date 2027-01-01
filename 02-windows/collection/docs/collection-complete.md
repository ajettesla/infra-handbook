# Sysmon, forwarding and SIEM

**Chapter 18 — Log collection**

[← 17 Windows logging and auditing](../../logging/docs/logging.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [19 Host and domain protection →](../../security/docs/security-complete.md)

[Sysmon IDs and Defender](#distinguish-sysmon-security-and-defender-for-endpoint) · [Collection checks](#forwarding-reliability-and-parser-checks)

**Implementation lessons (read in order):**

- [18.01 Collection architecture: source, reader, transport and receiver](collection-architecture.md)
- [18.02 WinRM, WS-Man, Kerberos and HTTPS identity](wef-transport-security.md)
- [18.03 WEF implementation: source and collector initiated subscriptions](wef-subscriptions.md)
- [18.04 WEF subscription XML, filters, delivery and runtime](wef-subscription-operations.md)
- [18.05 Sysmon internals, configuration and event generation](sysmon-implementation.md)
- [18.06 Agent and gateway pipelines: OpenTelemetry, Bindplane and Splunk](agent-pipeline.md)
- [18.07 Windows file input, rotation, parsers and syslog relay](file-log-collection.md)
- [18.08 Collection reliability, queues, capacity and high availability](collection-reliability.md)
- [18.09 End-to-end validation, parser fields and troubleshooting automation](collection-validation.md)

This book is the overview and reference. The new lessons teach the Windows on-premises path first; destination-specific integrations below remain optional boundary references.

[Verify source generation](../../logging/docs/logging.md) and [test a detection against raw and parsed events](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection).

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11
>
> **Files:** [`02-windows/collection/config/sysmon-lab.xml`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/collection/config/sysmon-lab.xml), [`02-windows/collection/config/wef-process.xml`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/collection/config/wef-process.xml), [`02-windows/collection/config/inputs.conf`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/collection/config/inputs.conf)

## Goal

Compare source XML with received data in Windows Event Collector, Bindplane, Splunk or Google SecOps.

## Prerequisites

- A monitored Windows member and one chosen collector or test destination.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Read XML and follow a session](../../logging/docs/logging.md#81-read-xml-and-follow-a-session).

## Steps

There are four independent decisions. The source must generate the event, a reader must have permission, the transport must deliver it and a parser must preserve the fields. A successful connection to a collector proves only part of this chain.

### 1. Sysmon as an additional provider

Sysmon [System Monitor] adds a service and driver for detailed endpoint events. It does not enable Security audit policy. Use one supported installation method for the host version. The following exercise assumes the standalone Sysinternals package on a clean Server 2022 lab member. Check existing installations and central policy first. Do not replace a managed configuration.

1. Obtain the signed package from Microsoft Sysinternals. Inspect `Get-AuthenticodeSignature .\Sysmon64.exe` and the signer. Read the license. Use `.\Sysmon64.exe -s` to inspect the supported configuration schema and `.\Sysmon64.exe -?` for installed-version syntax.
2. Save the configuration file as `C:\LabScripts\sysmon-lab.xml`. The example selects only creation of cmd.exe in its ProcessCreate rule. Other event families retain version-specific behavior unless configured. Verify the schema version is supported before proceeding. Never use this small example as a production policy.
3. From an elevated prompt in the package folder install with `.\Sysmon64.exe -i C:\LabScripts\sysmon-lab.xml`. Read the current configuration with `.\Sysmon64.exe -c`. Use `-c` followed by a reviewed XML file to update an existing **lab** installation after saving the source configuration.
4. Run `cmd.exe /d /c "echo LAB-SYSMON-042"` and compare Sysmon Operational event 1 with Security 4688. Compare process paths, creation times, parent and command line. Preserve the lab configuration separately from event evidence.

Use `02-windows/collection/config/sysmon-lab.xml` for the test. Its ProcessCreate include rule matches images ending in `\cmd.exe` and selects SHA256 for hashes.

| Sysmon ID | Evidence and limits |
|---|---|
| 1, 5 | Process creation and termination. Prefer ProcessGuid over PID for joining Sysmon events within a source. |
| 2, 11, 15 | File creation time change, file creation or overwrite, named stream. Legitimate installers can generate all three. |
| 3, 22 | Network connections and DNS queries. Configure independently. A DNS query does not guarantee a connection. |
| 4, 16, 255 | Service status, configuration changes and internal errors. Monitor the sensor itself. |
| 6, 7 | Driver and module loading. Module loads can dominate volume. |
| 8, 9, 10 | Remote thread, raw disk access and process access. Identify both processes and access rights. |
| 12–14 | Registry create/delete, value set and rename. Compare targeted 4657 auditing. |
| 17, 18 | Named pipe creation and connection, a form of interprocess communication |
| 19–21 | Permanent WMI filter, consumer and binding activity |
| 23, 26 | Deletion with archival versus deletion recorded without archival. Archived data can include secrets and consume disk. |
| 24, 25 | Clipboard changes and process tampering indications. Consider privacy and context. |
| 27–29 | Configured block events for executable creation or shredding and executable-file detection. Availability depends on version and configuration. |

Test each rule with a positive and an outside-scope action. Confirm exclude and include interactions against the supported schema. Begin with a short window before adding connection, image load or process access logging.

### 2. Choose one collection route per source

**Agent route.** Bindplane or Splunk Universal Forwarder reads the endpoint's channels locally. This permits endpoint filtering and local file collection. Check per-agent CPU, memory, checkpoint [saved reading position], queue capacity and destination connectivity.

**WEF route.** Windows Event Forwarding uses WS-Management to send selected records to a Windows Event Collector (WEC). An agent reads ForwardedEvents on WEC01. This reduces endpoint agent requirements but concentrates throughput and changes the record wrapper. Do not count the direct and forwarded copies twice. WEF does not activate source auditing.

#### Source-initiated WEF in the lab domain

1. Join WEC01 to LAB. Create a domain security group containing only CL01$ and FS01$. Refresh machine membership. Verify DNS, time and domain trust. On WEC01 run elevated `wecutil.exe qc` and confirm the Windows Event Collector service and destination channel. Configure the required domain-scoped WinRM path. Limit collector inbound access to the lab.
2. In Event Viewer on WEC01 → Subscriptions → Create Subscription. Name it LabProcess. Destination Forwarded Events. Select Source computer initiated. Choose the lab computer group and remove broader default authorization for this private test.
3. Select Events → XML → Edit query manually. Paste the subscription query from the WEF configuration file. For a short test choose an appropriate low-latency delivery mode. Record whether existing events are included. Always generate a new marker after the source activates.
4. On source computers ensure WinRM is available and the forwarding service identity can read the selected channel. For Security check NETWORK SERVICE's effective access and the local Event Log Readers group where required. Use a scoped policy preserving existing membership. Never solve a read failure by granting Domain Admin.
5. In the source computer GPO → Administrative Templates → Windows Components → Event Forwarding → Configure target Subscription Manager → Enabled → Show. In a trusted Kerberos domain lab use `Server=http://WEC01.lab.example:5985/wsman/SubscriptionManager/WEC,Refresh=60`. Refresh is a subscription check interval in seconds, not guaranteed event delivery time. HTTPS across separate trust boundaries needs certificate enrollment, listener, identity mapping and appropriate issuer configuration.
6. Refresh policy. On sources check Eventlog-ForwardingPlugin/Operational for subscription manager and subscription activity. On WEC01 use `wecutil.exe es`, `wecutil.exe gs LabProcess` and `wecutil.exe gr LabProcess`. Check individual machine runtime status before checking the SIEM.

Use [wef-process.xml](../config/wef-process.xml) as the subscription query. For a fresh lab first complete [18.03](wef-subscriptions.md) with safe Application 901/902 controls. It selects Security 4688 from the Windows auditing provider. AD FS uses a different provider and needs a separate filter.

On CL01 confirm 4688 and command-line auditing, then create `LAB-WEF-042` with the cmd marker method. On WEC01 run the query below. If absent, compare subscription authorization, service log access, transport, source policy and delivery delay. Check WEC channel size before adding more machines.

```powershell
Get-WinEvent -FilterHashtable @{LogName='ForwardedEvents';Id=4688;StartTime=(Get-Date).AddMinutes(-15)} |
    Where-Object { $_.ToXml() -match 'LAB-WEF-042' } |
    Select-Object MachineName, TimeCreated, ProviderName, Id, RecordId
```

RenderedText includes readable descriptions and can be larger. Events format can depend on provider message resources at the consumer. Compare XML plus displayed message after forwarding. Do not overwrite the source computer with WEC01 in the SIEM. Preserve collector identity as a separate field.

### 3. Bindplane and Splunk

In Bindplane create a lab configuration with a Windows Events source. Select Security, System and Application deliberately. Add exact channel names, for example `Microsoft-Windows-Sysmon/Operational` and `Microsoft-Windows-PowerShell/Operational`, or ForwardedEvents on WEC01. Check receiver version, start position, rendering information, XML preservation, event filters and service identity. Add a file source separately for DHCP and IIS. Send to an isolated destination, roll out to one machine, verify a fresh marker and restart the collector once under controlled conditions to check continuity. The control plane showing Healthy does not establish that a destination accepted each record.

On a test Universal Forwarder check existing Windows input apps before changing settings. Use the app-local example linked below. Replace the index with an existing authorized test index and configure forwarding independently. Test volume on a new endpoint before enabling all Security history.

Review `02-windows/collection/config/inputs.conf` and copy the required input stanzas into the test app. Each stanza selects a channel, enables XML output and sends events to the lab index.

Use `splunk.exe btool inputs list --debug` from the forwarder's bin directory to identify the winning configuration. Follow the installed version's restart procedure. Search first without assuming the add-on's extracted field names.

```spl
index=winlab "LAB-WEF-042"
| eval delay_sec=_indextime-_time
| table _time _indextime delay_sec host source sourcetype _raw
```

When comparing systems, Splunk's `_indextime` is second resolution. A fractional negative below one second can come from timestamp precision. Large negative values require clock and parsing checks. Include the source time zone, replay history and backlog. Compare identical source records, time ranges and filters before computing percentiles.

### 4. Google SecOps validation

Choose the supported feed and parser matching the **actual payload**, such as WINEVTLOG or the documented Windows XML integration. Check the installed parser for Sysmon separately. Verify raw event, UDM [Unified Data Model] record and rule outcome in sequence. A starting UDM Search filter for a confirmed WINEVTLOG feed is below.

```text
metadata.log_type = "WINEVTLOG"
metadata.product_event_type = "4624"
```

First inspect one event. If the product event type is different, start with log type and time alone. Search the raw source if required. Record how SubjectUserName, TargetUserName, IpAddress, Computer, LogonType and AuthenticationPackageName map into the parsed record. Do not assume the subject always maps to principal across IDs. Extracted additional fields and parser versions can change. Use a matching raw sample and tenant results for every rule.

For ingestion delay use `(ingested_seconds - event_seconds) + (ingested_nanos - event_nanos) / 1000000000` with sufficient numeric precision. Use both timestamp components only if present. `metadata.id` identifies an ingested event, not a shared identifier between Splunk and Google. Compare host, original provider, channel, source record ID where preserved, timestamp, payload and unique lab marker. A different wrapper can change a raw hash.

**Acceptance test.** Generate five distinct marker processes. Count the five verified source records. Count their distinct copies at the collector, then at each destination. Investigate zero copies, duplicates, missing command lines and high latency separately. Only then evaluate alerts. Cross-product arrival delay and the gap between two consecutive arrivals measure different things.

### 5. Continue with the SIEM guides

Review the [Bindplane field guide](../../../08-security/siem/bindplane/docs/01-bindplane-field-guide.md), [YARA-L](../../../08-security/siem/yara-l/docs/02-yara-l.md) and [Splunk](../../../08-security/siem/splunk/docs/03-splunk.md) for the destination you use.

## Verify

Trace five distinct marker commands, reconcile duplicates and compare event and arrival times.

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| ForwardedEvents empty | Subscription or reader authorization failed | Inspect subscription runtime, source forwarding events and Security log access. |
| Raw record present but detection empty | Parser or field mapping differs | Compare original XML with the normalized record. |

## References

- Continue with [Host protection and recovery](../../security/docs/security-complete.md).
- [Use Windows Event Forwarding to help with intrusion detection](https://learn.microsoft.com/en-us/windows/security/threat-protection/use-windows-event-forwarding-to-assist-in-intrusion-detection) · Microsoft
- [Setting up a Source Initiated Subscription - Win32 apps](https://learn.microsoft.com/en-us/windows/win32/wec/setting-up-a-source-initiated-subscription) · Microsoft
- [Sysmon events](https://learn.microsoft.com/en-us/windows/security/operating-system-security/sysmon/sysmon-events) · Microsoft
- [Sysmon in Windows](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/sysmon) · Microsoft
- [Sysmon - Sysinternals](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon) · Microsoft
- [Sysmon configuration files](https://learn.microsoft.com/en-us/windows/security/operating-system-security/sysmon/sysmon-configuration-files) · Microsoft
- [Collect Microsoft Windows Event logs | Google Security Operations | Google Cloud Documentation](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog) · docs.cloud.google.com
- [Collect Windows Event logs (XML format) | Google Security Operations | Google Cloud Documentation](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/winevtlog-xml) · docs.cloud.google.com
- [Windows Events | Bindplane Docs](https://docs.bindplane.com/integrations/sources/windows-events) · docs.bindplane.com
- [inputs.conf | Platform (last updated 2026-12-16T22:55:55.036Z)](https://help.splunk.com/en/data-management/splunk-enterprise-admin-manual/10.9/configuration-file-reference/10.9.0-configuration-file-reference/inputs.conf) · help.splunk.com
## Distinguish Sysmon, Security and Defender for Endpoint

Use a Windows 11 or Server 2022 lab host and [the signed Sysinternals installation exercise](#sysmon-forwarding-and-siem). Sysmon runs a driver and service. Advanced Audit Policy controls Windows Security events separately. Defender for Endpoint (MDE) is a managed endpoint detection and response product with a separate portal, data model and delivery path.

### Check the configuration before using an ID

Some updated Windows 11 and Server 2025 builds offer an optional built-in implementation. Confirm feature support on the installed build. Use one supported implementation at a time. Do not run a second installer over an existing managed service.

```powershell
Get-Service '*Sysmon*' -ErrorAction Continue
Get-WinEvent -ListLog '*Sysmon*' -Force
$provider = Get-WinEvent -ListProvider 'Microsoft-Windows-Sysmon'
$provider.Events | Sort-Object Id,Version | Select-Object Id,Version
```

On the standalone Sysinternals edition inspect `.\Sysmon64.exe -s` for its schema and `.\Sysmon64.exe -c` for its configuration. Keep a restorable copy of the original managed XML. The [scoped sample](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/logging/config/sysmon-visibility.xml) selects specific shells, a test directory, a Registry branch, permanent WMI registrations and a DNS suffix. Check compatibility before applying the [configuration exercise](../../logging/docs/logging.md#38-choose-a-sysmon-test-configuration). A configuration update replaces the active filter set.

An include rule selects matches. Exclude rules remove matches and take priority where both match. Set groupRelation deliberately. With no child conditions an exclude list excludes nothing for that event type. Test one included and one outside-scope object. Check hashes configured for the use case. A hash can identify a file version. It cannot establish trust on its own. High-rate image loads and network events deserve a separate volume test.

### Event reference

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

### Test a single marker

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

### Defender for Endpoint

> Optional product boundary: this chapter focuses on on-premises collection. The following pre-existing overview is not required for the WEF/agent labs.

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

### Sources and next steps

- [Sysinternals Sysmon events](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon)
- [Built-in Sysmon support](https://learn.microsoft.com/en-us/windows/security/operating-system-security/sysmon/overview)
- [Configuration files](https://learn.microsoft.com/en-us/windows/security/operating-system-security/sysmon/sysmon-configuration-files)
- [Advanced Hunting schema](https://learn.microsoft.com/en-us/defender-xdr/advanced-hunting-schema-tables)
- [DeviceProcessEvents](https://learn.microsoft.com/en-us/microsoft-365/security/defender/advanced-hunting-deviceprocessevents-table)
- [Stream to Event Hubs](https://learn.microsoft.com/en-us/defender-xdr/streaming-api-event-hub)
- [Stream to storage](https://learn.microsoft.com/en-us/defender-xdr/streaming-api-storage)
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)

## Forwarding reliability and parser checks

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

### Goal

Compare source, forwarded and parsed copies, timing and event counts. Save the query, expected fields, actual positive and negative results and known exceptions.

### Prerequisites

- One Windows member server or workstation with a collector or agent installed.
- [Windows lab overview](../../overview/docs/overview-complete.md) and [Sysmon, forwarding and SIEM](#sysmon-forwarding-and-siem).
- [Prove delivery from source to detection](../../logging/docs/logging.md#56-prove-delivery-from-source-to-detection).

### Steps

Start with one known source event and an independent count at the source. Test one agent path at a time or use separate destination indexes. Keep local, forwarded and parsed records distinct.

#### 1. Choose a forwarding model

| Model | Where the selection lives | Operational check |
|---|---|---|
| Source-initiated WEF | Collector authorizes computer groups. Clients discover the Subscription Manager through policy | Inspect policy, source plugin status and per-source runtime state |
| Collector-initiated WEF | Collector enumerates named sources and connects with authorized credentials | Verify reachability from collector, credential scope and list maintenance |
| Local Windows agent | Bindplane or Splunk UF reads the local channel directly | Check service read access, query, state storage and effective configuration |
| Agent on WEC | Reads ForwardedEvents and possibly separate collector health logs | Preserve original Computer and provider. A local Security selector addresses a different channel |

In a trusted domain use the approved Kerberos service name and scoped WinRM listeners. HTTPS designs require matching names, trust, certificate usage, listener and any client certificate mapping. Check time and revocation access. A successful TCP connection does not prove the subscription identity can read Security.

Use `wecutil.exe es`, `wecutil.exe gs LabDC /f:xml` and `wecutil.exe gr LabDC`. Inspect filter, transport, enabled state, read-existing-events setting, delivery mode, batch size, maximum latency and heartbeat. Normal delivery balances overhead and latency. Minimize Latency can increase traffic. Minimize Bandwidth increases batching. A heartbeat indicates communication, even when the selected activity is absent. Source enrollment (who discovers whom) and push/pull delivery mode are different settings; see [18.04](wef-subscription-operations.md).

#### 2. Test the failure boundary

1. Record the oldest retained event and latest record number, subscription runtime, source and destination UTC clocks. Send a unique lab marker after activation. On first use confirm whether older records are intentionally skipped.

2. Compare one raw event with its forwarded copy, including source computer, provider, channel where preserved, ID, version, original event time and marker. A collector-local ID can differ. An XPath filter that omits the marker is a configuration result.

3. On a disposable collector path only, use an approved short maintenance interruption with the source log still recording. Generate distinct before, during and after markers. Restore the path, allow queues to drain and check recovery of the middle marker. Do not interrupt real monitoring.

4. Check whether bookmark persistence survives restart. A bookmark remembers a position. It cannot recover a source record overwritten before reading. A persistent export queue can hold data already read if configured, sized and supported. It cannot help when local access failed.

5. For higher availability split computer groups across collectors or deliberately duplicate specific subscriptions and deduplicate downstream. Two collectors need separate capacity, state and failure monitoring. Record source coverage and reconcile host moves. Test restoration after one collector returns.

A Bindplane Windows Events configuration wraps a collector implementation. In a standalone OpenTelemetry Collector verify the installed distribution includes the Windows event log receiver, the receiver is attached to a logs pipeline, its channel is the internal name, and storage extensions are active. Compare raw XML against structured output and rendered text. File inputs require independent multiline, timestamp and rotation rules. Use [the Windows filter](../../logging/docs/logging.md#52-forward-windows-events-to-a-collector) and [Splunk examples](../../logging/docs/logging.md#54-configure-one-splunk-forwarder-input) as a starting point.

#### 3. Measure resource cost fairly

Use the same VM allocation, source query, markers, time interval, network path and retention period. Compare CPU seconds, working set, private bytes, process read/write rates, disk latency, queue size and agent errors over a quiet period and a burst. PID and process start time matter when an agent has several workers. See [the counter exercise](../../recovery/docs/recovery-complete.md).

| Measure | Calculation | Failure mode |
|---|---|---|
| EPS [events per second] | Selected source records divided by actual elapsed seconds | A burst can exceed an hourly average |
| Raw daily volume | Mean bytes per event × representative EPS × 86,400 | XML, rendering, compression and billing units differ |
| Bandwidth | Actual wire bytes × 8 divided by seconds | Measure transport overhead separately |
| Arrival gap | Current receipt time minus previous receipt for the same source, ordered by receipt time | A quiet source and a failed agent can look alike. Compare heartbeat and expected activity |
| Delay | Receipt time minus original event time for the same event | Preserve fractional seconds. Inspect clock skew and delayed replay before dropping negative samples |
| Loss and duplicates | Count distinct expected source keys absent after drain, then repeated copies per key | Record number alone is not globally unique |

For a test workload of 50 EPS at 1,200 raw bytes per event, the estimate is 5.184 GB/day in decimal units and 480 kbit/s before transport overhead. A one-hour interruption represents 216 MB before headroom. Size for bursts and recovery throughput greater than live arrival rate.

```spl
index=winlab earliest=-30m
| eval delay_s=_indextime-_time
| stats count as samples min(delay_s) as min_s avg(delay_s) as avg_s perc95(delay_s) as p95_s max(delay_s) as max_s by host source
```

Splunk index time has second-level precision. For Google SecOps calculate `(ingested.seconds - event.seconds) + (ingested.nanos - event.nanos) / 1000000000` using the actual metadata timestamps available in the search or export tool. Distinguish a per-event delay from a gap between arrivals. Keep a stable tie-breaker for equally timed records.

#### 4. Verify Google SecOps by payload

| Input | Inspect before building the rule |
|---|---|
| AD DS or AD FS | For WINEVTLOG validate provider, product event type, actor, affected identity, action, nested data and target application. Separate agent host from original computer |
| Sysmon | Confirm provider and event type. Look for process and parent paths, command line, network fields, hash and identifiers. A Security 1 is not a Sysmon 1 |
| DNS and DHCP | Separate Windows event XML, DNS packet debug and DHCP server text. Confirm parser format, query answer or lease interval and client identifier |
| IIS | Match W3C header, selected fields, timestamp, trusted client address, URL, method and response |
| Defender | Distinguish Antivirus Operational, endpoint events, alerts and incidents. Check supported parser input and export schema |

UDM [Unified Data Model] roles depend on event semantics. Principal commonly represents the initiator, target the affected resource, observer an intermediate witness and source the originating entity for applicable event types. A collector host is not automatically the initiating workstation. Check security_result, authentication fields and object types. Entity records describe context and have a different lifecycle from events.

In a test feed compare raw and parsed records. Start with a time window and confirmed log type. Add the product event type, then one mapped field at a time. For missing fields check original presence, XML rendering, truncation and parser support. Test any parser extension against a representative positive and negative set, preserve the original mapping and compare error counts before promotion. Track devices missing expected logs and last successful arrival separately from parser failure rates. Review the [AD FS search and rule](../../logging/docs/logging.md#55-check-the-google-secops-parser).

### Verify

- The forwarding model is chosen and the subscription or agent configuration is recorded.
- A unique lab marker appears in the source, forwarded and parsed copies.
- Source computer, provider, channel, ID, version and original event time are preserved.
- A short maintenance interruption does not cause permanent loss of the middle marker.
- Bookmark persistence survives a collector restart where configured.
- Resource cost is measured fairly with the same workload and time interval.
- Parser output matches the expected UDM fields for the payload type.

### Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| ForwardedEvents empty | Subscription or reader authorization failed | Inspect subscription runtime, source forwarding events and Security log access |
| Raw record present but detection empty | Parser or field mapping differs | Compare original XML with the normalized record |
| Delay is negative | Clock skew or timestamp precision | Inspect source and destination clocks, check fractional seconds |
| Duplicates after failover | Deliberate duplication without deduplication | Compare source keys, check deduplication logic downstream |
| Agent healthy but no logs | Query filter, channel name, or read access | Verify the channel internal name, query scope and service identity |
| Parser extension fails | Missing field, wrong type, or unsupported payload | Test against a representative positive and negative set, compare error counts |

### References

- [Forwarding performance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/admin-development/configure-eventlog-forwarding-performance) · Microsoft
- [WEF design](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection) · Microsoft
- [Supported Google SecOps parsers](https://docs.cloud.google.com/chronicle/docs/ingestion/parser-list/supported-default-parsers) · Google Cloud
- [DHCP parser](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/windows-dhcp) · Google Cloud
- [Defender parser](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/msdefender-atp) · Google Cloud
- [Parser extension examples](https://docs.cloud.google.com/chronicle/docs/event-processing/parser-extension-examples) · Google Cloud
- Related lesson: [94 detection ideas and false-positive checks](../../detections/docs/detections-complete.md).
- [Windows course map](../../overview/docs/overview-complete.md#windows-course-map) · [Windows logging book](../../logging/docs/logging.md)

---

## Collection lifecycle, checkpoints and safe gap tests

**From source channels to search-ready records.**

```mermaid
flowchart TD
    A["Windows Security and System providers"] --> E["Local EVTX channel"]
    S["Sysmon provider"] --> Y["Sysmon Operational channel"]
    E --> W["Source forwarding subscription"]
    Y --> W
    W --> C["WEC collector and ForwardedEvents"]
    C --> G["Authorized collection agent"]
    E -.->|"Alternative direct collection"| G
    Y -.->|"Alternative direct collection"| G
    G --> P["Parser and field extraction"]
    P --> I["SIEM storage and search"]
    G --> K["Checkpoint, queue and delivery evidence"]
```

WEF uses subscriptions and Windows Event Collector (WEC); source-initiated and collector-initiated subscriptions differ in who enrolls/contacts whom. An event input typically remembers source/channel position; a file input tracks file identity/offset; a downstream queue carries in-flight records and acknowledgment behavior. Receiver storage separately indexes and retains data. WEF is not the same as a raw text-file agent; a text reader must handle renamed/reused filenames and headers. Do not assume a collector's bookmark survives arbitrary reinstall or channel clear.

```powershell
# On designated WEC01, read-only:
Get-Service Wecsvc
wecutil.exe es
# Replace with an actual subscription name:
# wecutil.exe gs 'LabSubscription'
# wecutil.exe gr 'LabSubscription'
Get-WinEvent -ListLog ForwardedEvents | Select LogName,RecordCount,LogMode,MaximumSizeInBytes
Get-WinEvent -LogName ForwardedEvents -MaxEvents 3 | Select MachineName,TimeCreated,ProviderName,Id,RecordId
```

A fresh ForwardedEvents record does not prove every source is healthy. Use a known marker per source/role and compare original XML, source host, source event ID, source time versus arrival, parser and destination. Query receiver status before changing subscription. Security permissions, WinRM/WEF configuration, delivery latency and source oldest-record windows matter. Test a controlled collector interruption only on isolated lab; generate a known marker before/during/after, reconnect and check drift, duplicate/loss and source retained window. Do not power off production or clear source logs to force a gap. Use [log lifecycle](../../logging/docs/log-lifecycle.md) for capacity and archival; repeated EVTX snapshots are not automatically lossless forwarding. Build an alert for stale marker, queue growth, parser rejection, receiver disk and source capacity; verify actual delivery, not just running service.
