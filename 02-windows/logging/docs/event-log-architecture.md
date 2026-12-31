# Windows Event Log architecture: provider, channel, payload and EVTX

**Chapter 17 · Further study 17.03 — Windows logging and auditing**

[Main book](logging.md) · [Course map](../../overview/docs/overview-complete.md#reading-order) · [← Previous](audit-policy-reference.md) · [Next →](event-query-tools.md)

> Windows 11 / Server 2022/2025 · Draft; live validation pending. Read [16.09 ETW](../../tools/docs/etw-wpr-wpa.md). Use an isolated VM for write labs.

## 1. Follow the record into storage

```mermaid
flowchart TD
    A["Application, service or kernel/LSA operation"] --> D{"Producer implementation"}
    D --> L["Classic Event Logging API: RegisterEventSource / ReportEvent"]
    D --> M["Manifest-based ETW: EventRegister / EventWrite"]
    D --> T["TraceLogging, WPP or other ETW instrumentation"]
    D --> F["Application text, JSON, database"]
    L --> W["Windows Event Log service"]
    M --> C["Enabled event channel and provider metadata"]
    C --> W
    M --> S["Separately enabled ETW session"]
    T --> S
    S --> E["ETL or live consumer"]
    W --> V["EVTX channel records"]
    V --> Q["EvtQuery / EvtSubscribe / .NET EventLogReader"]
    Q --> U["Event Viewer, wevtutil, Get-WinEvent, agent or WEF"]
    F --> R["Application-specific file or database reader"]
```

Windows Event Log service (service name EventLog, normally hosted by svchost) manages channels, access, event persistence and query/subscription APIs. It is not the application performing the operation, nor the component deciding whether security auditing is required. Modern event producers use ETW infrastructure; a provider can target an Event Log channel and/or enabled diagnostic sessions. ETW session buffers, ETL and EVTX are different persistence paths. Security audit generation is handled by Windows security subsystem with audit policy and other operation conditions; Event Log stores emitted Security records. A file writer like IIS W3C does not need to write every request to EVTX.

| Layer | Owns | Does not own |
|---|---|---|
| Provider | Event meaning, ID, version, payload and emission logic | All other providers' events |
| Audit policy | Which audited security outcomes qualify | Application diagnostic logging |
| Channel | Destination, type, read access, enabled state and retention | Entire producer |
| Service | Local event store and reader APIs | SIEM parser/destination retention |
| Collector | Selection, durable progress, transport | Original event generation |

```powershell
Get-Service EventLog
Get-CimInstance Win32_Service -Filter "Name='EventLog'" | Select Name,State,ProcessId,StartMode
Get-WinEvent -ListLog Application,System,Security,Setup,ForwardedEvents |
    Select LogName,LogType,IsEnabled,LogMode,RecordCount,LogFilePath
wevtutil.exe el
wevtutil.exe ep
```

Do not stop or restart EventLog as a practice exercise. Some channels may not exist or be enabled on a given installation. A managed service PID is not the event actor.

## 2. Provider registration and metadata

Classic providers register a source under HKLM\SYSTEM\CurrentControlSet\Services\EventLog\<log>\<source>. A source can refer to message/category/parameter resource DLLs. Classic ReportEvent writes event identifier, insertion strings, optional binary data and source. Define a unique source rather than impersonating a real Windows component.

Modern instrumentation manifest (.man XML) defines provider name and GUID, channels, events, templates (typed payload), levels, tasks, opcodes, keywords and localized messages. Resource DLL contains compiled manifest/message resources; provider registration identifies resources used for rendering. Provider can publish data even if viewer cannot render localized Message. Application/service must actually execute emission logic.

```powershell
$p = Get-WinEvent -ListProvider 'Microsoft-Windows-TaskScheduler'
$p | Select Name,Id,MessageFilePath,ResourceFilePath,ParameterFilePath,LogLinks
$p.Events | Where-Object Id -in 100,102,200,201 |
    Select Id,Version,Level,Task,Opcode,Keywords,Template
wevtutil.exe gp Microsoft-Windows-TaskScheduler /ge:true /gm:true /f:xml
Get-ChildItem 'HKLM:\SYSTEM\CurrentControlSet\Services\EventLog\Application'
```

Inspect installed metadata, not just web event ID list. Winlogon, Security-Auditing, SCM, Task Scheduler, Sysmon and app providers are distinct. Message resources and templates vary by build/version. Export raw XML as evidence. A provider GUID identifies provider; event identity is provider + ID + version, plus channel for observed provenance [source history].

### Modern producer design (development reference)

A minimal design has provider GUID unique to your actual app, event template with fields RequestId (UnicodeString), Result (UInt32), optionally elapsed time (UInt64), Operational channel, event descriptor (ID 1, version 0, level Informational, task and keyword as defined). In an approved SDK build environment:

1. Author manifest with provider resourceFileName/messageFileName pointing to a controlled absolute installed DLL path; define channel, template and event mapping. See Microsoft manifest schema and provider examples.
2. Compile manifest with SDK Message Compiler (mc.exe); generated header gives descriptors/write helpers, resource script and binary resources. Compile resources with rc.exe and link into app or resource DLL; preserve matching version.
3. Installer registers only the app manifest with wevtutil im <manifest> (approved admin, optionally explicit resource/message file overrides per help). Verify wevtutil gp <provider> /ge:true and gl <channel>.
4. Application calls EventRegister for provider GUID, EventWrite or generated helper with fields matching template encoding, then EventUnregister at shutdown. A disabled event can be skipped; check return codes and trace configuration. No arbitrary writes to Security.
5. Consumer uses event XML names, not localized Message. Coordinate manifest upgrades (new version on changed layout), schema/parser updates, and resource availability. Export evidence before unregistration; wevtutil um <own manifest> removes provider/channel registration and may affect access. Never unregister OS manifests.

TraceLogging self-describing ETW and WPP have different metadata mechanisms; do not assume EventSource/ETW provider automatically has Event Viewer channel. Use [ETW lab](../../tools/docs/etw-wpr-wpa.md) for session capture.

## 3. Channel types and permissions

| Type | Purpose | Typical use |
|---|---|---|
| Classic | compatibility logs such as System/Application/Security | broad mixed-provider stores |
| Admin | actionable administrative events | investigate service error |
| Operational | lifecycle/activity information | role operation |
| Analytic | detailed high-volume diagnostic events | bounded authorized test |
| Debug | diagnostic developer detail | bounded troubleshooting |

Admin/Operational usually support normal read/subscribe. Analytic/Debug can be disabled, use different ETL-backed direct channels and need special read procedure (often stop/disable capture and chronological read); consult current channel and provider, avoid altering a shared session. Event Viewer View → Show Analytic and Debug Logs merely reveals them; it doesn't enable them.

```powershell
wevtutil.exe gl 'Microsoft-Windows-TaskScheduler/Operational' /f:xml
wevtutil.exe gli 'Microsoft-Windows-TaskScheduler/Operational'
Get-WinEvent -ListLog 'Microsoft-Windows-TaskScheduler/Operational' | Format-List *
```

ChannelAccess is a security descriptor in SDDL [security descriptor definition language]. It controls channel access, distinct from NTFS file ACL and object-audit SACL. Event Log Readers group may grant access to selected logs, not every protected log or Security everywhere. Do not copy universal SDDL from the internet; record existing descriptor, use supported GPO and delegated permission review. Channel ACL changes can disrupt readers and leak sensitive information. Never edit active EVTX file permissions to bypass the service.

## 4. EVTX on disk versus rendered view

EVTX is binary container, not text: file header, chunks (commonly 64 KiB), event records, binary XML templates and values, checks and allocation bookkeeping. The service manages active file writes and circular reuse. Exported EVTX and active channel are distinct. A forensic parser may recover remnants from unallocated/reused areas, but live supported query result doesn't guarantee deleted history or complete medium. Use supported export, preserve hash and source/time, inspect offline copy. Default path is %SystemRoot%\System32\winevt\Logs; inspect actual LogFilePath, including encoded channel names. Do not read/write live EVTX as plain file or manually repair chunks.

```mermaid
flowchart LR
    H["EVTX file header"] --> C1["Chunk: header + records / templates"]
    C1 --> C2["Next chunk"]
    C2 --> C3["More allocated chunks"]
    C1 --> R["Record values + binary XML"]
    R --> X["EvtRender: XML"]
    R --> M["EvtFormatMessage + provider resources"]
```

The diagram is not a byte-offset specification. Use [21 Forensics](../../forensics/docs/forensics-complete.md) for offline evidence. RecordId is not event type or universal sequence; clearing/recreating logs or replay/export can complicate identity. Record count may change while querying, and filtered IDs naturally have gaps.

## 5. Producer lab: a private classic event channel

On disposable VM, Windows PowerShell 5.1 elevated; New-EventLog / Write-EventLog target classic logs, not new manifest providers. Build a unique log/source and one marker. First eight characters should be unique (classic compatibility). Check nonexistence. This registers local source/log; do not run against normal Application/System/Security.

```powershell
$nonce = [guid]::NewGuid().ToString('N')
$labLog = 'HB' + $nonce.Substring(0,6) + 'Lab'
$source = 'Handbook-Lab-' + $nonce
if ([Diagnostics.EventLog]::Exists($labLog) -or [Diagnostics.EventLog]::SourceExists($source)) {
    throw 'Name collision; stop'
}
New-EventLog -LogName $labLog -Source $source
$marker = 'HB-EVENT-' + $nonce
Write-EventLog -LogName $labLog -Source $source -EventId 901 -EntryType Information -Message $marker
$entry = Get-WinEvent -FilterHashtable @{LogName=$labLog;ProviderName=$source;Id=901} -MaxEvents 1 -ErrorAction Stop
$entry | Select MachineName,LogName,ProviderName,RecordId,Id,TimeCreated,Message
$entry.ToXml()
wevtutil.exe gl $labLog
```

Expected marker from your source, not real security audit. The source is installed per machine; a process may need time for cache refresh. A message-resource warning doesn't invalidate raw XML. In the same shell save exact names for [17.09 lifecycle lab](channel-retention-lab.md) or, after all associated tests and authorized export, remove **only** newly created private log via Remove-EventLog -LogName $labLog. This deletes that private log's records and source registration; do not use against existing channels. No need to clear other logs.

References: [Windows Event Log API](https://learn.microsoft.com/en-us/windows/win32/wes/windows-event-log) · [Manifest schema](https://learn.microsoft.com/en-us/windows/win32/wes/eventmanifestschema-schema) · [Defining channels](https://learn.microsoft.com/en-us/windows/win32/wes/defining-channels) · [Event metadata](https://learn.microsoft.com/en-us/windows/win32/etw/event-metadata-overview) · [Windows Event Log tools](https://learn.microsoft.com/en-us/windows/win32/wes/windows-event-log-tools).
