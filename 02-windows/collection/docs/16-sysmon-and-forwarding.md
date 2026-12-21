# Sysmon, forwarding and SIEM

[Sysmon IDs and Defender](17-sysmon-and-defender.md) · [Collection checks](18-collection-quality.md)

[Verify source generation](../../logging/docs/README.md) and [test a detection against raw and parsed events](../../logging/docs/README.md#56-prove-delivery-from-source-to-detection).

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11
>
> **Files:** [`02-windows/collection/config/sysmon-lab.xml`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/collection/config/sysmon-lab.xml), [`02-windows/collection/config/wef-process.xml`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/collection/config/wef-process.xml), [`02-windows/collection/config/inputs.conf`](https://github.com/ajettesla/infra-handbook/blob/main/02-windows/collection/config/inputs.conf)

## Goal

Compare source XML with received data in Windows Event Collector, Bindplane, Splunk or Google SecOps.

## Prerequisites

- A monitored Windows member and one chosen collector or test destination.
- [Windows lab overview](../../overview/docs/00-index.md) and [Read XML and follow a session](../../logging/docs/README.md#81-read-xml-and-follow-a-session).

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

**WEF route.** Windows Event Forwarding sends selected records to a Windows Event Collector (WEC). An agent reads ForwardedEvents on WEC01. This reduces endpoint agent requirements but concentrates throughput and changes the record wrapper. Do not count the direct and forwarded copies twice. WEF does not activate source auditing.

#### Source-initiated WEF in the lab domain

1. Join WEC01 to LAB. Create a domain security group containing only CL01$ and FS01$. Refresh machine membership. Verify DNS, time and domain trust. On WEC01 run elevated `wecutil.exe qc` and confirm the Windows Event Collector service and destination channel. Configure the required domain-scoped WinRM path. Limit collector inbound access to the lab.
2. In Event Viewer on WEC01 → Subscriptions → Create Subscription. Name it LabProcess. Destination Forwarded Events. Select Source computer initiated. Choose the lab computer group and remove broader default authorization for this private test.
3. Select Events → XML → Edit query manually. Paste the subscription query from the WEF configuration file. For a short test choose an appropriate low-latency delivery mode. Record whether existing events are included. Always generate a new marker after the source activates.
4. On source computers ensure WinRM is available and the forwarding service identity can read the selected channel. For Security check NETWORK SERVICE's effective access and the local Event Log Readers group where required. Use a scoped policy preserving existing membership. Never solve a read failure by granting Domain Admin.
5. In the source computer GPO → Administrative Templates → Windows Components → Event Forwarding → Configure target Subscription Manager → Enabled → Show. In a trusted Kerberos domain lab use `Server=http://WEC01.lab.example:5985/wsman/SubscriptionManager/WEC,Refresh=60`. Refresh is a subscription check interval in seconds, not guaranteed event delivery time. HTTPS across separate trust boundaries needs certificate enrollment, listener, identity mapping and appropriate issuer configuration.
6. Refresh policy. On sources check Eventlog-ForwardingPlugin/Operational for subscription manager and subscription activity. On WEC01 use `wecutil.exe es`, `wecutil.exe gs LabProcess` and `wecutil.exe gr LabProcess`. Check individual machine runtime status before checking the SIEM.

Use `02-windows/collection/config/wef-process.xml` as the subscription query. It selects Security 4688 from the Windows auditing provider. AD FS uses a different provider and needs a separate filter.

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

- Continue with [Host protection and recovery](../../security/docs/17-protection-and-recovery.md).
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
