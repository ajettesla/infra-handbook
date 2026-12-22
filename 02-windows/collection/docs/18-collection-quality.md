# Forwarding reliability and parser checks

> **Status:** draft · **Last tested:** pending Windows lab · **Applies to:** Windows Server 2022 and Windows 11

## Goal

Compare source, forwarded and parsed copies, timing and event counts. Save the query, expected fields, actual positive and negative results and known exceptions.

## Prerequisites

- One Windows member server or workstation with a collector or agent installed.
- [Windows lab overview](../../overview/docs/00-index.md) and [Sysmon, forwarding and SIEM](16-sysmon-and-forwarding.md).
- [Prove delivery from source to detection](../../logging/docs/README.md#56-prove-delivery-from-source-to-detection).

## Steps

Start with one known source event and an independent count at the source. Test one agent path at a time or use separate destination indexes. Keep local, forwarded and parsed records distinct.

### 1. Choose a forwarding model

| Model | Where the selection lives | Operational check |
|---|---|---|
| Source-initiated WEF | Collector authorizes computer groups. Clients discover the Subscription Manager through policy | Inspect policy, source plugin status and per-source runtime state |
| Collector-initiated WEF | Collector enumerates named sources and connects with authorized credentials | Verify reachability from collector, credential scope and list maintenance |
| Local Windows agent | Bindplane or Splunk UF reads the local channel directly | Check service read access, query, state storage and effective configuration |
| Agent on WEC | Reads ForwardedEvents and possibly separate collector health logs | Preserve original Computer and provider. A local Security selector addresses a different channel |

In a trusted domain use the approved Kerberos service name and scoped WinRM listeners. HTTPS designs require matching names, trust, certificate usage, listener and any client certificate mapping. Check time and revocation access. A successful TCP connection does not prove the subscription identity can read Security.

Use `wecutil.exe es`, `wecutil.exe gs LabDC /f:xml` and `wecutil.exe gr LabDC`. Inspect filter, transport, enabled state, read-existing-events setting, delivery mode, batch size, maximum latency and heartbeat. Normal delivery balances overhead and latency. Minimize Latency can increase traffic. Minimize Bandwidth increases batching. A heartbeat indicates communication, even when the selected activity is absent.

### 2. Test the failure boundary

1. Record the oldest retained event and latest record number, subscription runtime, source and destination UTC clocks. Send a unique lab marker after activation. On first use confirm whether older records are intentionally skipped.

2. Compare one raw event with its forwarded copy, including source computer, provider, channel where preserved, ID, version, original event time and marker. A collector-local ID can differ. An XPath filter that omits the marker is a configuration result.

3. On a disposable collector path only, use an approved short maintenance interruption with the source log still recording. Generate distinct before, during and after markers. Restore the path, allow queues to drain and check recovery of the middle marker. Do not interrupt real monitoring.

4. Check whether bookmark persistence survives restart. A bookmark remembers a position. It cannot recover a source record overwritten before reading. A persistent export queue can hold data already read if configured, sized and supported. It cannot help when local access failed.

5. For higher availability split computer groups across collectors or deliberately duplicate specific subscriptions and deduplicate downstream. Two collectors need separate capacity, state and failure monitoring. Record source coverage and reconcile host moves. Test restoration after one collector returns.

A Bindplane Windows Events configuration wraps a collector implementation. In a standalone OpenTelemetry Collector verify the installed distribution includes the Windows event log receiver, the receiver is attached to a logs pipeline, its channel is the internal name, and storage extensions are active. Compare raw XML against structured output and rendered text. File inputs require independent multiline, timestamp and rotation rules. Use [the Windows filter](../../logging/docs/README.md#52-forward-windows-events-to-a-collector) and [Splunk examples](../../logging/docs/README.md#54-configure-one-splunk-forwarder-input) as a starting point.

### 3. Measure resource cost fairly

Use the same VM allocation, source query, markers, time interval, network path and retention period. Compare CPU seconds, working set, private bytes, process read/write rates, disk latency, queue size and agent errors over a quiet period and a burst. PID and process start time matter when an agent has several workers. See [the counter exercise](../../recovery/docs/02-performance.md).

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

### 4. Verify Google SecOps by payload

| Input | Inspect before building the rule |
|---|---|
| AD DS or AD FS | For WINEVTLOG validate provider, product event type, actor, affected identity, action, nested data and target application. Separate agent host from original computer |
| Sysmon | Confirm provider and event type. Look for process and parent paths, command line, network fields, hash and identifiers. A Security 1 is not a Sysmon 1 |
| DNS and DHCP | Separate Windows event XML, DNS packet debug and DHCP server text. Confirm parser format, query answer or lease interval and client identifier |
| IIS | Match W3C header, selected fields, timestamp, trusted client address, URL, method and response |
| Defender | Distinguish Antivirus Operational, endpoint events, alerts and incidents. Check supported parser input and export schema |

UDM [Unified Data Model] roles depend on event semantics. Principal commonly represents the initiator, target the affected resource, observer an intermediate witness and source the originating entity for applicable event types. A collector host is not automatically the initiating workstation. Check security_result, authentication fields and object types. Entity records describe context and have a different lifecycle from events.

In a test feed compare raw and parsed records. Start with a time window and confirmed log type. Add the product event type, then one mapped field at a time. For missing fields check original presence, XML rendering, truncation and parser support. Test any parser extension against a representative positive and negative set, preserve the original mapping and compare error counts before promotion. Track devices missing expected logs and last successful arrival separately from parser failure rates. Review the [AD FS search and rule](../../logging/docs/README.md#55-check-the-google-secops-parser).

## Verify

- The forwarding model is chosen and the subscription or agent configuration is recorded.
- A unique lab marker appears in the source, forwarded and parsed copies.
- Source computer, provider, channel, ID, version and original event time are preserved.
- A short maintenance interruption does not cause permanent loss of the middle marker.
- Bookmark persistence survives a collector restart where configured.
- Resource cost is measured fairly with the same workload and time interval.
- Parser output matches the expected UDM fields for the payload type.

## Troubleshooting

| Symptom | Likely cause | First check |
|---|---|---|
| ForwardedEvents empty | Subscription or reader authorization failed | Inspect subscription runtime, source forwarding events and Security log access |
| Raw record present but detection empty | Parser or field mapping differs | Compare original XML with the normalized record |
| Delay is negative | Clock skew or timestamp precision | Inspect source and destination clocks, check fractional seconds |
| Duplicates after failover | Deliberate duplication without deduplication | Compare source keys, check deduplication logic downstream |
| Agent healthy but no logs | Query filter, channel name, or read access | Verify the channel internal name, query scope and service identity |
| Parser extension fails | Missing field, wrong type, or unsupported payload | Test against a representative positive and negative set, compare error counts |

## References

- [Forwarding performance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/admin-development/configure-eventlog-forwarding-performance) · Microsoft
- [WEF design](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection) · Microsoft
- [Supported Google SecOps parsers](https://docs.cloud.google.com/chronicle/docs/ingestion/parser-list/supported-default-parsers) · Google Cloud
- [DHCP parser](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/windows-dhcp) · Google Cloud
- [Defender parser](https://docs.cloud.google.com/chronicle/docs/ingestion/default-parsers/msdefender-atp) · Google Cloud
- [Parser extension examples](https://docs.cloud.google.com/chronicle/docs/event-processing/parser-extension-examples) · Google Cloud
- Continue with [94 detection ideas and false-positive checks](../detections/docs/01-catalogue.md).
- [Windows course map](../../overview/docs/01-course-map.md) · [Windows logging book](../../logging/docs/README.md)