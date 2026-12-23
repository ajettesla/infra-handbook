# Windows Log Collection and Forwarding: Complete Guide

**Status:** draft · **Applies to:** Windows Server 2022 and Windows 11

This chapter provides a complete guide to Windows log collection and forwarding, from Sysmon installation to measuring delivery quality across multiple collectors. Learn how to confirm source access and subscription health, then compare local and forwarded fields. Use one selected route per copy and measure delay, duplicates and field loss.

## 1. Sysmon, Forwarding and SIEM

### Goal

Compare source XML with received data in Windows Event Collector, Bindplane, Splunk or Google SecOps. Prove delivery from source to detection by tracing one event through the complete chain: source generation → reader permission → transport delivery → parser preservation.

### Prerequisites

- A monitored Windows member and one chosen collector or test destination.
- [Windows lab overview](../../overview/docs/00-index.md) and [read XML and follow a session](../../logging/docs/README.md#81-read-xml-and-follow-a-session).
- [Sysmon IDs and Defender](../../collection/docs/17-sysmon-and-defender.md) for event ID reference.

### Sysmon as an Additional Provider

Sysmon [System Monitor] adds a service and driver for detailed endpoint events. It does not enable Security audit policy. Use one supported installation method for the host version. The following exercise assumes the standalone Sysinternals package on a clean Server 2022 lab member. Check existing installations and central policy first. Do not replace a managed configuration.

#### Installation Steps

1. Obtain the signed package from Microsoft Sysinternals. Inspect `Get-AuthenticodeSignature .\Sysmon64.exe` and the signer. Read the license. Use `.\Sysmon64.exe -s` to inspect the supported configuration schema and `.\Sysmon64.exe -?` for installed-version syntax.
2. Save the configuration file as `C:\LabScripts\sysmon-lab.xml`. The example selects only creation of cmd.exe in its ProcessCreate rule. Other event families retain version-specific behavior unless configured. Verify the schema version is supported before proceeding. Never use this small example as a production policy.
3. From an elevated prompt in the package folder install with `.\Sysmon64.exe -i C:\LabScripts\sysmon-lab.xml`. Read the current configuration with `.\Sysmon64.exe -c`. Use `-c` followed by a reviewed XML file to update an existing **lab** installation after saving the source configuration.

Use `02-windows/collection/config/sysmon-lab.xml` for the test. Its ProcessCreate include rule matches images ending in `\cmd.exe` and selects SHA256 for hashes.

#### Sysmon ID Reference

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

### 2. Choose One Collection Route per Source

There are four independent collection decisions. The source must generate the event, a reader must have permission, the transport must deliver it and a parser must preserve the fields. A successful connection to a collector proves only part of this chain.

#### Agent Route

Bindplane or Splunk Universal Forwarder reads the endpoint's channels locally. This permits endpoint filtering and local file collection. Check per-agent CPU, memory, checkpoint [saved reading position], queue capacity and destination connectivity.

#### WEF Route

Windows Event Forwarding sends selected records to a Windows Event Collector (WEC). An agent reads ForwardedEvents on WEC01. This reduces endpoint agent requirements but concentrates throughput and changes the record wrapper. Do not count the direct and forwarded copies twice. WEF does not activate source auditing.

##### Source-Initiated WEF in the Lab Domain

1. Join WEC01 to LAB. Create a domain security group containing only CL01$ and FS01$. Refresh machine membership. Verify DNS, time and domain trust. On WEC01 run elevated `wecutil.exe qc` and confirm the Windows Event Collector service and destination channel. Configure the required domain-scoped WinRM path. Limit collector inbound access to the lab.
2. In Event Viewer on WEC01 → Subscriptions → Create Subscription. Name it LabProcess. Destination Forwarded Events. Select Source computer initiated. Choose the lab computer group and remove broader default authorization for this private test.
3. Select Events → XML → Edit query manually. Paste the subscription query from the WEF configuration file. For a short test choose an appropriate low-latency delivery mode. Record whether existing events are included. Always generate a new marker after the source activates.
4. On source computers ensure WinRM is available and the forwarding service identity can read the selected channel. For Security check NETWORK SERVICE's effective access and the local Event Log Readers group where required. Use a scoped policy preserving existing membership. Never solve a read failure by granting Domain Admin.
5. In the source computer GPO → Administrative Templates → Windows Components → Event Forwarding → Configure target Subscription Manager → Enabled → Show. In a trusted Kerberos domain lab use `Server=http://WEC01.lab.example:5985/wsman/SubscriptionManager/WEC,Refresh=60`. Refresh is a subscription check interval in seconds, not guaranteed event delivery time. HTTPS across separate trust boundaries needs certificate enrollment, listener, identity mapping and appropriate issuer configuration.

Refresh policy. On sources check Eventlog-ForwardingPlugin/Operational for subscription manager and subscription activity. On WEC01 use `wecutil.exe es`, `wecutil.exe gs LabProcess` and `wecutil.exe gr LabProcess`. Check individual machine runtime status before checking the SIEM.

Use `02-windows/collection/config/wef-process.xml` as the subscription query. It selects Security 4688 from the Windows auditing provider. AD FS uses a different provider and needs a separate filter.

On CL01 confirm 4688 and command-line auditing, then create `LAB-WEF-042` with the cmd marker method. On WEC01 run the query below. If absent, compare subscription authorization, service log access, transport, source policy and delivery delay. Check WEC channel size before adding more machines.

```powershell
Get-WinEvent -FilterHashtable @{LogName='ForwardedEvents';Id=4688;StartTime=(Get-Date).AddMinutes(-15)} |
    Where-Object { $_.ToXml() -match 'LAB-WEF-042' } |
    Select-Object MachineName, TimeCreated, ProviderName, Id, RecordId
```

RenderedText includes readable descriptions and can be larger. Events format can depend on provider message resources at the consumer. Compare XML plus displayed message after forwarding. Do not overwrite the source computer with WEC01 in the SIEM. Preserve collector identity as a separate field.

### 3. Bindplane and Splunk

#### Bindplane Lab Configuration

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

#### Splunk Input Configuration

Review `02-windows/collection/config/inputs.conf` and copy the required input stanzas into the test app. Each stanza selects a channel, enables XML output and sends events to the lab index.

```conf
# Example inputs.conf stanzas
[monitor://var/log/windows-event-logs]
index = winlab
start_at_earliest = true
```

```spl
index=winlab "LAB-WEF-042"
| eval delay_sec=_indextime-_time
| table _time _indextime delay_sec host source sourcetype _raw
```

#### Google SecOps Validation

Choose the supported feed and parser matching the **actual payload**, such as WINEVTLOG or the documented Windows XML integration. Check the installed parser for Sysmon separately. Verify raw event, UDM [Unified Data Model] record and rule outcome in sequence. A starting UDM Search filter for a confirmed WINEVTLOG feed is below.

```text
metadata.log_type = "WINEVTLOG"
metadata.product_event_type = "4624"
```

First inspect one event. If the product event type is different, start with log type and time alone. Search the raw source if required. Record how SubjectUserName, TargetUserName, IpAddress, Computer, LogonType and AuthenticationPackageName map into the parsed record. Do not assume the subject always maps to principal across IDs. Extracted additional fields and parser versions can change. Use a matching raw sample and tenant results for every rule.

#### Acceptance Test

Generate five distinct marker processes. Count the five verified source records. Count their distinct copies at the collector, then at each destination. Investigate zero copies, duplicates, missing command lines and high latency separately. Only then evaluate alerts. Cross-product arrival delay and the gap between two consecutive arrivals measure different things.

### 4. Continue with SIEM Guides

Review the [Bindplane field guide](../../../08-security/siem/bindplane/docs/01-bindplane-field-guide.md), [YARA-L](../../../08-security/siem/yara-l/docs/02-yara-l.md) and [Splunk](../../../08-security/siem/splunk/docs/03-splunk.md) for the destination you use.

## 2. Distinguish Sysmon, Security and Defender for Endpoint

### Configuration Check

Use a Windows 11 or Server 2022 lab host and [the signed Sysinternals installation exercise](../../collection/docs/16-sysmon-and-forwarding.md). Sysmon runs a driver and service. Advanced Audit Policy controls Windows Security events separately. Defender for Endpoint (MDE) is a managed endpoint detection and response product with a separate portal, data model and delivery path.

#### Built-in Implementation Check

Some updated Windows 11 and Server 2025 builds offer an optional built-in implementation. Confirm feature support on the installed build. Use one supported implementation at a time. Do not run a second installer over an existing managed service.

```powershell
Get-Service '*Sysmon*' -ErrorAction Continue
Get-WinEvent -ListLog '*Sysmon*' -Force
$provider = Get-WinEvent -ListProvider 'Microsoft-Windows-Sysmon'
$provider.Events | Sort-Object Id,Version | Select-Object Id,Version
```

On the standalone Sysinternals edition inspect `.\Sysmon64.exe -s` for its schema and `.\Sysmon64.exe -c` for its configuration. Keep a restorable copy of the original managed XML.

#### Event Reference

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

#### Test a Single Marker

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

#### Defender for Endpoint

In an authorized tenant use **Settings → Endpoints → Onboarding** to choose the supported OS and deployment method. Keep onboarding material private. Assign an isolated device group through the owning management tool. Verify sensor health with `Get-Service Sense` where applicable, device inventory, last seen and the device timeline. Local Defender Antivirus status alone cannot establish MDE enrollment. Confirm license, role and data access. Never isolate a server or open a Live Response session merely to create an alert.

#### Advanced Hunting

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

## 3. Measure Windows Log Delivery and Field Quality

### Choose a Forwarding Model

| Model | Where the selection lives | Operational check |
|---|---|---|
| Source-initiated WEF | Collector authorizes computer groups. Clients discover the Subscription Manager through policy | Inspect policy, source plugin status and per-source runtime state |
| Collector-initiated WEF | Collector enumerates named sources and connects with authorized credentials | Verify reachability from collector, credential scope and list maintenance |
| Local Windows agent | Bindplane or Splunk UF reads the local channel directly | Check service read access, query, state storage and effective configuration |
| Agent on WEC | Reads ForwardedEvents and possibly separate collector health logs | Preserve original Computer and provider. A local Security selector addresses a different channel |

In a trusted domain use the approved Kerberos service name and scoped WinRM listeners. HTTPS designs require matching names, trust, certificate usage, listener and any client certificate mapping. Check time and revocation access. A successful TCP connection does not prove the subscription identity can read Security.

Use `wecutil.exe es`, `wecutil.exe gs LabDC /f:xml` and `wecutil.exe gr LabDC`. Inspect filter, transport, enabled state, read-existing-events setting, delivery mode, batch size, maximum latency and heartbeat. Normal delivery balances overhead and latency. Minimize Latency can increase traffic. Minimize Bandwidth increases batching. A heartbeat indicates communication, even when the selected activity is absent.

### Test the Failure Boundary

1. Record the oldest retained event and latest record number, subscription runtime, source and destination UTC clocks. Send a unique lab marker after activation. On first use confirm whether older records are intentionally skipped.
2. Compare one raw event with its forwarded copy, including source computer, provider, channel where preserved, ID, version, original event time and marker. A collector-local ID can differ. An XPath filter that omits the marker is a configuration result.
3. On a disposable collector path only, use an approved short maintenance interruption with the source log still recording. Generate distinct before, during and after markers. Restore the path, allow queues to drain and check recovery of the middle marker. Do not interrupt real monitoring.
4. Check whether bookmark persistence survives restart. A bookmark remembers a position. It cannot recover a source record overwritten before reading. A persistent export queue can hold data already read if configured, sized and supported. It cannot help when local access failed.
5. For higher availability split computer groups across collectors or deliberately duplicate specific subscriptions and deduplicate downstream. Two collectors need separate capacity, state and failure monitoring. Record source coverage and reconcile host moves. Test restoration after one collector returns.

A Bindplane Windows Events configuration wraps a collector implementation. In a standalone OpenTelemetry Collector verify the installed distribution includes the Windows event log receiver, the receiver is attached to a logs pipeline, its channel is the internal name, and storage extensions are active. Compare raw XML against structured output and rendered text. File inputs require independent multiline, timestamp and rotation rules. Use [the Windows filter](../../logging/docs/README.md#52-forward-windows-events-to-a-collector) and [Splunk examples](../../logging/docs/README.md#54-configure-one-splunk-forwarder-input) as a starting point.

### Measure Resource Cost Fairly

Use the same VM allocation, source query, markers, time interval, network path and retention period. Compare CPU seconds, working set, private bytes, process read/write rates, disk latency, queue size and agent errors over a quiet period and a burst. PID and process start time matter when an agent has several workers.

| Measure | Calculation | Failure mode |
|---|---|---|
| EPS [events per second] | Selected source records divided by actual elapsed seconds | A burst can exceed an hourly average |
| Raw daily volume | Mean bytes per event × representative EPS × 86,400 | XML, rendering, compression and billing units differ |
| Bandwidth | Actual wire bytes × 8 divided by seconds | Measure transport overhead separately |
| Arrival gap | Current receipt time minus previous receipt for the same source, ordered by receipt time | A quiet source and a failed agent can look alike. Compare heartbeat and expected activity |
| Delay | Receipt time minus original event time for the same event | Preserve fractional seconds. Inspect clock skew and delayed replay before dropping negative samples |

For a test workload of 50 EPS at 1,200 raw bytes per event, the estimate is 5.184 GB/day in decimal units and 480 kbit/s before transport overhead. A one-hour interruption represents 216 MB before headroom. Size for bursts and recovery throughput greater than live arrival rate.

```spl
index=winlab earliest=-30m
| eval delay_s=_indextime-_time
| stats count as samples min(delay_s) as min_s avg(delay_s) as avg_s perc95(delay_s) as p95_s max(delay_s) as max_s by host source
```

Splunk index time has second-level precision. For Google SecOps calculate `(ingested.seconds - event.seconds) + (ingested.nanos - event.nanos) / 1000000000` using the actual metadata timestamps available in the search or export tool. Distinguish a per-event delay from a gap between arrivals. Keep a stable tie-breaker for equally timed records.

### Verify Google SecOps by Payload

| Input | Inspect before building the rule |
|---|---|
| AD DS or AD FS | For WINEVTLOG validate provider, product event type, actor, affected identity, action, nested data and target application. Separate agent host from original computer |
| Sysmon | Confirm provider and event type. Look for process and parent paths, command line, network fields, hash and identifiers. A Security 1 is not a Sysmon 1 |
| DNS and DHCP | Separate Windows event XML, DNS packet debug and DHCP server text. Confirm parser format, query answer or lease interval and client identifier |
| IIS | Match W3C header, selected fields, timestamp, trusted client address, URL, method and response |
| Defender | Distinguish Antivirus Operational, endpoint events, alerts and incidents. Check supported parser input and export schema |

UDM [Unified Data Model] roles depend on event semantics. Principal commonly represents the initiator, target the affected resource, observer an intermediate witness and source the originating entity for applicable event types. A collector host is not automatically the initiating workstation. Check security_result, authentication fields and object types. Entity records describe context and have a different lifecycle from events.

In a test feed compare raw and parsed records. Start with a time window and confirmed log type. Add the product event type, then one mapped field at a time. For missing fields check original presence, XML rendering, truncation and parser support. Test any parser extension against a representative positive and negative set, preserve the original mapping and compare error counts before promotion. Track devices missing expected logs and last successful arrival separately from parser failure rates. Review the [AD FS search and rule](../../logging/docs/README.md#55-check-the-google-secops-parser).

## Sources and Next Steps

- [Forwarding performance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/admin-development/configure-eventlog-forwarding-performance)
- [WEF design](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection)
- [Supported Google SecOps parsers](https://docs.cloud.google.com/chronicle/docs/ingestion/parser-list/supported-default-parsers)
- [DHCP parser](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/windows-dhcp)
- [Defender parser](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/msdefender-atp)
- [Parser extension examples](https://docs.cloud.google.com/chronicle/docs/event-processing/parser-extension-examples)
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md]
