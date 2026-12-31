# Diagnostic workflow and automation: build evidence before changing Windows

**Chapter 16 · Further study 16.13 — Diagnostic tools**

[Main lesson](system-and-performance.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](crash-dump-debugging.md) · [17 Windows logging and auditing →](../../logging/docs/logging.md)

> Draft · local authorized lab; no live Windows test yet. This chapter connects the tools to a reproducible investigation. Read [PowerShell](../../powershell/docs/powershell-complete.md) and [role auditing](../../server-roles/docs/role-audit-operations.md).

## 1. Begin with the symptom, not the tool

Priya opens an internal web page that now takes 20 seconds. At the same time the telemetry gateway shows CPU spikes. A slow response could come from DNS, handshake, proxy, authentication, application work, storage, scheduling, downstream service or collector back pressure. A CPU spike can be consequence rather than cause. Preserve time, client, host, intended service, expected behavior and actual result. Compare normal baseline to incident period.

```mermaid
flowchart TD
    A["Record symptom, host, time and expected result"] --> B["Read-only snapshots: processes, services, sockets, disks"]
    B --> C["Reproduce one approved request"]
    C --> D{"Which boundary fails?"}
    D -->|Name, route or TCP| N["Netsh / NetTCPIP / TCPView / Pktmon"]
    D -->|CPU, disk, RAM| P["PerfMon / Resource Monitor / RAMMap"]
    D -->|File / registry / permissions| F["Handle / Procmon"]
    D -->|Timing / wait / driver| W["WPR / WPA / Device Manager"]
    D -->|Crash / hang| K["Application events / authorized mini dump"]
    N --> E["Correlate provider logs and time"]
    P --> E
    F --> E
    W --> E
    K --> E
    E --> R["Propose minimal approved change and rollback"]
    R --> T["Repeat same measurement; compare outcomes"]
```

## 2. First 5 minutes: native CLI

```powershell
Get-Date -Format o
Get-ComputerInfo -Property WindowsProductName,OsBuildNumber
Get-CimInstance Win32_OperatingSystem | Select LastBootUpTime
Get-Process | Sort CPU -Descending | Select -First 10 Id,ProcessName,StartTime,CPU,WorkingSet64
Get-Service | Where Status -eq Running | Select -First 20 Name,Status
Get-NetTCPConnection -State Listen | Select -First 30 LocalAddress,LocalPort,OwningProcess
Get-NetIPConfiguration
Get-Volume | Select DriveLetter,Size,SizeRemaining
Get-WinEvent -FilterHashtable @{LogName='System';Level=1,2,3;StartTime=(Get-Date).AddMinutes(-15)} -MaxEvents 30 |
    Select TimeCreated,ProviderName,Id,Level,RecordId
```

CPU sorted above is historical accumulated CPU seconds, not hottest now. Repeat sample with counters; StartTime can be inaccessible. Limit outputs and distinguish no result from permission errors. Avoid printing raw command lines, secrets, complete environment or unfiltered logs. In Server Core many GUI tools absent; command and approved remote views still work. Don't run broad traces or change firewall/services before narrowing symptom.

## 3. Evidence matrix

| Question | Tool(s) | What to record | Independent corroboration |
|---|---|---|---|
| What is running? | tasklist, Get-Process, Process Explorer | host/PID/start, owner where approved, path | 4688/4689 or Sysmon 1/5 |
| Which service? | sc query, Get-CimInstance Win32_Service | service/PID/state | SCM System 7036/7040/7045; 4697 if audited |
| File in use or denied? | Handle, Procmon | exact path, operation, result, time | ACL, Security 4656/4663 when configured |
| Registry changed? | reg query, Procmon | key/value, operation | 4657 with matching SACL, Sysmon 12–14 |
| Which connection? | netstat, TCPView, Get-NetTCPConnection | 5-tuple, PID, state | 5156/5157 if audited, packet evidence |
| Network path? | ipconfig, route, Resolve-DnsName, pktmon | DNS, chosen interface, component, timestamps | DNS, firewall, app response |
| Resource bottleneck? | PerfMon, WPR/WPA | rate, unit, sample interval, instance, lost events | host/guest and app timing |
| Startup configuration? | Autoruns, Sigcheck | entry, file hash/signature, signed timestamp | task/service/registry audit and actual runtime |
| Device malfunction? | Device Manager, PnPUtil | instance, problem code, driver/INF | SetupAPI, System provider |
| Crash or hang? | WER, ProcDump/WinDbg | exception/context, target version, artifact hash | Application Error, WER, app trace |

Security channels are audit, not diagnostic history of every operation. Sysmon needs installed service/driver and filter configuration. See [17 Windows logging](../../logging/docs/logging.md), [18 collection](../../collection/docs/collection-complete.md) and [21 forensics](../../forensics/docs/forensics-complete.md). Preserve event provider, channel, ID/version, record ID, UTC time, hostname; a PID isn't globally unique. File/packet/dump contents can be sensitive. Capture only necessary observations.

## 4. Read-only local diagnostic snapshot

[Get-DiagnosticSnapshot.ps1](../scripts/Get-DiagnosticSnapshot.ps1) produces bounded local JSON-friendly object inventory (host/boot, processes, services, TCP listeners, UDP endpoints, disk space, recent System/Application event metadata). Optional counter sample needs actual English/localized counter names. It creates no files, installs nothing, does not enable tracing, does not collect raw messages, command lines, account secrets, packet payload or memory.

```powershell
.\Get-DiagnosticSnapshot.ps1 -MaxRows 40 -Minutes 15
.\Get-DiagnosticSnapshot.ps1 -MaxRows 40 -Minutes 15 -CounterPath '\Memory\Available MBytes','\Processor(_Total)\% Processor Time' |
    ConvertTo-Json -Depth 7
```

Run in script directory or use verified full path. Local only, no collector connection. Output still includes network topology, process identity and host; protect access if saving. Status OK / NoRows / NoEvents / QueryFailed / PossiblyTruncated distinguish actual failure from absence/cap. Returned rows sorted only as specified, not exhaustive. CPU time cumulative. Counter samples bounded to 3, check status of each; choose paths with Get-Counter -ListSet. No raw event message returned. A disabled/unavailable channel is QueryFailed or ChannelDisabled. NoRows doesn't prove absence across entire machine. Tool can run from an approved scheduled task using explicit script path, service identity, bounded interval and private retention directory. Don't schedule continuous full enumerations; [06 Task Scheduler](../../scheduled-tasks/docs/scheduled-tasks-complete.md) and [03 PowerShell](../../powershell/docs/powershell-complete.md) cover ACL and background automation.

## 5. Investigate a missing SIEM event

Generate a harmless approved marker (e.g. lab process launch, expected file read, local TCP probe). Identify whether operation is even auditable, and expected event provider/channel. Check local effective policy, channel enabled, SACL for objects, time span, retention and event provider. A Procmon/ETW record is not automatically in EVTX. Query source event metadata, then collector subscription/receiver, queue, checkpoint, channel/file permissions, transport and SIEM raw record. Check parser type/field, event and ingestion clocks, ID and version. If source absent, address generation not parser. If raw present but normalized missing, parser/mapping issue. Do not clear logs while diagnosing. If volume dropped/rates spiked, align source EPS, bytes, collector PerfMon CPU/memory/disk and upstream/backlog. Distinguish successful process creation from process result.

## 6. Record and close the lab

| Artifact | Retention and limitation |
|---|---|
| snapshot JSON/CSV | bounded point-in-time, private ownership |
| BLG | sample interval, counter path, coverage, units |
| PML | selected/full operation trace, filters and duration |
| ETL | session, provider/profile, lost events, timebase |
| PCAPNG | observation point, filter, truncation, duplicate components, payload restrictions |
| DMP | highly sensitive; minimum approved type, target and capture time |
| EVTX | persisted channel, provider/ID/record ID, overwrite/collection state |

For any approved output hash with Get-FileHash -Algorithm SHA256, record exact source host and UTC times, protect access and preserve original. Hash proves integrity relative to known digest, not authenticity alone. Stop only your diagnostic sessions, remove only lab-created configuration, restore previous settings and verify normal operation. Never silently modify production to "fix" a measurement. The acceptance test is one reproducible symptom, at least two corroborating sources, explicit limitations, and verified rollback. Move to [Chapter 17](../../logging/docs/logging.md) for persistent auditing.

For source-channel diagnosis, see [17.10 Missing-event investigation](../../logging/docs/logging-investigation.md).
