# Windows application text logs, file offsets, parsing and syslog forwarding

**Chapter 18 · Further study 18.07**

[Main book](collection-complete.md) · [← Agents](agent-pipeline.md) · [Next → Reliability](collection-reliability.md)

> Windows domain/member lab with authorized file access. Live validation pending. Read [17.01 log lifecycle](../../logging/docs/log-lifecycle.md), [15 Server roles](../../server-roles/docs/server-roles-complete.md) and [Linux logging](../../../01-linux/logging/docs/linux-logging.md).

## 1. Why Event Log reader cannot read every log

```mermaid
flowchart LR
    A["IIS request"] --> F["W3C access file"]
    B["DHCP lease"] --> G["DHCP weekday CSV-like file"]
    C["Application failure"] --> H["text/JSON stack trace"]
    F --> T["File input: glob, identity, offset"]
    G --> T
    H --> T
    T --> P["Framing + encoding + format parser"]
    P --> D["Agent queue and transport"]
    D --> S["Receiver and SIEM"]
    E["EventLog API / EVTX"] --> R["Separate Windows event receiver"]
    R --> D
```

A file producer opens a handle and writes bytes. Windows file sharing mode, write buffering, rotation and encoding matter. Reader records a byte offset against file identity/fingerprint (not pathname alone). EVTX must be read through supported Event Log APIs or offline export, not by tailing binary. File name pattern does not tell record boundary. Lines may be incomplete until next flush; a multiline stack trace spans many physical lines. Tailing reads new records after start position; reading beginning may replay retained history. Persistent offsets are separate from export queue. The file producer controls retention; if a rotated file disappears before agent reads it, offset state cannot recover data.

| Source | Typical path, confirm actual configured path | Format and concern |
|---|---|---|
| IIS W3C | %SystemDrive%\inetpub\logs\LogFiles\W3SVCn | #Fields header and UTC date/time; site ID, dynamic fields |
| DHCPv4 audit | %SystemRoot%\System32\dhcp\DhcpSrvLog-*.log | weekday reuse, CSV-like header, local timestamp, roles and actual schema |
| DHCPv6 | role configured DhcpV6SrvLog-*.log where present | different schema/events |
| DNS debug | configured path, optional feature | high-volume packet/debug text; not standard DNS Operational |
| Windows firewall text | %SystemRoot%\System32\LogFiles\Firewall\pfirewall.log if enabled | direction, action/ports, header, size-based rollover |
| HTTP.sys errors | %SystemRoot%\System32\LogFiles\HTTPERR | HTTP stack errors, separate from IIS request logging |
| Application JSON lines | developer-owned path | record per UTF-8 line; embedded newlines escaped |

Check role before command; example installed IIS/DHCP/firewall on authorized lab.
```powershell
# IIS configuration (role installed):
Import-Module WebAdministration
Get-Website | Select Name,Id,State
Get-ItemProperty 'IIS:\Sites\Default Web Site' -Name logFile
# DHCP server (role module available):
Get-DhcpServerAuditLog
# Firewall:
Get-NetFirewallProfile | Select Name,LogFileName,LogMaxSizeKilobytes,LogAllowed,LogBlocked
# Locate actual file (use exact approved path, not recursive entire drive):
Get-Item -LiteralPath 'C:\HB-Collection\logs\marker.jsonl' |
    Select FullName,Length,CreationTimeUtc,LastWriteTimeUtc
Get-Content -LiteralPath 'C:\HB-Collection\logs\marker.jsonl' -Tail 5
```

Do not edit a role's file or permissions to force collection; grant approved service read/list for precise directory and files, not write/delete or domain admin. Preserve headers and original timezone, important for DHCP/IIS parsing. Get-Content -Wait is a troubleshooting tail, not durable ingestion; it has no persistent offsets or reliable rollover handling.

## 2. File rotation behaviors

```mermaid
sequenceDiagram
    participant W as Writer
    participant F as Active file A
    participant R as Reader
    W->>F: Append records
    R->>F: Read through offset 1200
    W->>F: Close / rotate
    W->>W: Rename A, create new A
    R->>R: Identify old file vs new fingerprint
    R->>F: Finish old file if still retained and supported
    R->>W: Read new file from correct initial position
```

Rename-and-create retains old content under another name; copy-and-truncate copies current content then truncates original, with race window for bytes written during copy. Weekday reuse overwrites file; same path and similar header may confuse identity detection. Windows file share modes may block rename or writer access. Rotation-safe reader must detect truncation/replacement, handle duplicate/replay policy, include retained rotated names where appropriate, avoid reading compressed archives unless explicitly configured. Verify actual installed collector behavior; Windows can close file handles between polls, so a rotated file excluded from glob may be lost. Do not rotate by deleting an actively written log. Prefer producer-owned rollover, retain enough source files.

## 3. Reproducible JSON-lines exercise

Use [otel-file-input.lab.yaml](../config/otel-file-input.lab.yaml) with fresh restricted C:\HB-Collection\logs and fileoffsets (if root exists from 18.06, confirm ownership; otherwise create root/ACL). Create only lab directories, use existing file_storage extension and debug exporter. The input selects marker*.jsonl, starts at beginning on no saved state, JSON parser extracts object fields from each record, stores file offsets. It does not assign a source timestamp automatically from utc field: verify raw event time and configure timestamp parser for chosen format before real deployment. Do not confuse observed/received time versus payload UTC.

```powershell
# Dedicated disposable lab; root must already be approved private directory.
$root = 'C:\HB-Collection'
$log = Join-Path $root 'logs'
$state = Join-Path $root 'fileoffsets'
if ((Test-Path $log) -or (Test-Path $state)) { throw 'Need fresh lab subdirectories' }
New-Item -ItemType Directory -Path $log,$state -ErrorAction Stop | Out-Null
$run = [guid]::NewGuid().ToString('N')
$file = Join-Path $log 'marker.jsonl'
function Write-HBRecord([int]$sequence) {
    $record = [ordered]@{ utc=(Get-Date).ToUniversalTime().ToString('o'); run=$run; seq=$sequence; message="HB file marker $sequence" }
    $json = $record | ConvertTo-Json -Compress
    # Explicit UTF-8 without BOM, one line
    [IO.File]::AppendAllText($file,$json+[Environment]::NewLine,[Text.UTF8Encoding]::new($false))
}
Write-HBRecord 1
# Separate console, validate then run collector:
# .\otelcol-contrib.exe validate --config=.\config\otel-file-input.lab.yaml
# .\otelcol-contrib.exe --config=.\config\otel-file-input.lab.yaml
```

Wait until marker 1 observed; append marker 2, wait and record receipt. Stop only foreground collector (Ctrl+C) and append 3 while down; restart using same exact state directory. Expect 3, check whether 1/2 replay; record observed results rather than assuming exact once. With collector running, simulate rotation only on this file:

```powershell
Write-HBRecord 4
# Rename after the writer's handle closed (AppendAllText closes each call).
# Confirm new path absent.
$rotated = Join-Path $log 'marker-rotated.jsonl'
if (Test-Path $rotated) { throw 'Rotation target exists' }
Move-Item -LiteralPath $file -Destination $rotated -ErrorAction Stop
Write-HBRecord 5
Get-Content -LiteralPath $rotated,$file | ConvertFrom-Json | Select run,seq,utc
```

Both filenames match glob; collect all five unique run+seq keys, note repeated copies and compare actual timestamps. If Move-Item fails, inspect sharing and stop only the test reader if appropriate; record that online rotation not proven. In real systems a tailer tracks fingerprint using initial bytes, offsets and file generations, with explicit behavior in receiver docs. A filelog first header can be identical in many files; evaluate fingerprint settings per version instead of blindly changing/resetting state. Keep synthetic records and state until evidence captured; stop collector, clean only own lab data, never reset production offsets.

## 4. Framing and parser problems

| Example | Required handling |
|---|---|
| JSONL | one JSON object per line, preserve escaped newline and Unicode |
| Java/.NET exception | multiline aggregation with initial record pattern and bounded timeout/size |
| IIS W3C | capture #Fields, split space-separated according to header; dash often unavailable, URL encoded |
| DHCP | actual header/delimiter and quoting, weekday local time; avoid naive comma split if quoted |
| UTF-16LE vs UTF-8 | explicit encoding, BOM handling; incorrect encoding damages parser |
| Oversize events | max record size/truncation; count rejected/partial records |

Raw path, original event timestamp, full original line (where permitted), source computer, collector receipt must remain distinct. A parser field omission can result from original writer selection. If adding a json_parser to filelog, check output after parse; unsupported fields or parse errors may route/drop depending configuration. Use positive and negative parser samples, no private file contents. Test multiline bounds, rotate/rename, restart, invalid record and truncation before deploying. Do not parse a new schema based on one example.

## 5. Windows to syslog or Linux relay

Windows doesn't have one built-in universal syslog forwarding daemon for all EVTX/text. WEF is WS-Man, not RFC syslog. If downstream requires syslog, choose explicitly supported exporter/relay that serializes Windows event data (XML/JSON) into syslog framing. A UDP packet cannot guarantee delivery, TCP provides ordered byte-stream transport but framing required; TLS authenticates peer and protects bytes, not application storage. RFC 5424 fields PRI (facility/severity), VERSION, timestamp, hostname, app-name, procid, msgid and structured-data/msg must not be confused with Windows Event ID/user. Facility/severity added by exporter is a mapping decision. Preserve original source Computer, provider, ID, version, original timestamp, record ID where available inside payload; avoid replacing with gateway hostname or using PRI as Event ID.

```mermaid
flowchart LR
    W["Windows EVTX / file reader"] --> J["Serialize event as XML or JSON"]
    J --> S["Supported syslog exporter / RFC framing"]
    S -->|"TCP/TLS with scoped listener"| L["Linux rsyslog listener"]
    L --> R["Ruleset: filter by trusted route / app"]
    R --> F["Dedicated file or onward destination"]
```

On Linux use [logging handbook](../../../01-linux/logging/docs/linux-logging.md) for rsyslog listener/modules, TLS, rules and local file rotation. A deployment must agree on RFC3164/5424, framing (octet-counted or delimiter), maximum size, TLS certificate validation, source allowlist and payload schema; multiline XML needs correct framing so it doesn't split into multiple records. Do not merely point a WEF URL at 514. Inspect actual received raw and source key. A gateway receives OTLP or syslog only if corresponding receiver configured; protocols not interchangeable.

References: [Filelog receiver](https://github.com/open-telemetry/opentelemetry-collector-contrib/tree/main/receiver/filelogreceiver) · [IIS logFile](https://learn.microsoft.com/en-us/iis/configuration/system.applicationhost/sites/site/logfile/) · [RFC 5424](https://www.rfc-editor.org/rfc/rfc5424) · [RFC 6587 TCP framing](https://www.rfc-editor.org/rfc/rfc6587).
