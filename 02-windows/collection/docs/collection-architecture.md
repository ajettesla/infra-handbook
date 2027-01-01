# From an event to a collector: Windows collection architecture

**Chapter 18 · Further study 18.01**

[Main book](collection-complete.md) · [← 17 Logging](../../logging/docs/logging.md) · [Next → WinRM and trust](wef-transport-security.md)

> Windows Server 2022/2025 and Windows 11. On-premises lab; live validation pending. Read [17.03 provider/channel architecture](../../logging/docs/event-log-architecture.md) and [17.04 native queries](../../logging/docs/event-query-tools.md).

## 1. Follow Priya's five records

Priya signs into CL01, starts cmd.exe, reads a share on FS01, and authenticates through DC01. Each host may produce different records. WEF cannot make those events exist: audit policy and provider settings do that. A source means the machine and channel that generated a record, not the agent that last transported it.

```mermaid
flowchart TD
    DC["DC01: Kerberos / account events"] --> D["DC01 Security.evtx"]
    CL["CL01: process and logon"] --> C["CL01 Security / Sysmon"]
    FS["FS01: share and file access"] --> F["FS01 Security and IIS files"]
    D --> W["WEF: selected local events over WS-Man"]
    C --> W
    F --> W
    W --> E["WEC01: ForwardedEvents channel"]
    E --> R["Agent: Event Log API reader"]
    C -.->|Alternative direct route| A["Endpoint reader"]
    FS --> B["File tail reader"]
    R --> Q["Processor / queue / exporter"]
    A --> Q
    B --> Q
    Q --> P["Receiver / parser / index"]
```

Only choose one logical primary route for each channel and source unless intentional redundancy is designed. WEC is the receiving service, WEF is the forwarding functionality. WEC does not accept generic UDP syslog, OTLP or arbitrary JSON. Windows Event Log persists locally; WEC creates an additional copy. An agent can collect Windows channels without WEF. WEF cannot tail IIS W3C or DHCP weekday text files.

| Layer | Example Windows component | State or evidence |
|---|---|---|
| Producer | LSASS, Sysmon, SCM, IIS | Policy, role, operation |
| Storage | EventLog service, EVTX; application files | Original record, oldest time |
| Selection | XPath/QueryList, input stanza, file glob | Selected IDs and channel scope |
| Reader | Event Log API subscription or polling | Identity, bookmark, errors |
| Transport | WS-Man, OTLP, Splunk forwarding, syslog | Connection, TLS, retries |
| Receiver | Wecsvc, collector receiver, indexer | Receipt, queue, storage |
| Processor | Field mapping, filtering, batching | Input/output counts, dropped records |
| Search | SIEM parser/index and rule | Raw record, normalized fields, receipt and event times |

## 2. Collection is not remote interactive login

```mermaid
sequenceDiagram
    participant P as Event provider
    participant E as Event Log service
    participant R as Authorized reader
    participant Q as Durable queue if configured
    participant T as Receiving application
    P->>E: Emit event
    E->>E: Persist to enabled channel
    R->>E: Query or subscribe
    E-->>R: Record XML and metadata
    R->>Q: Enqueue record
    Q->>T: Transport batch
    T-->>Q: Acknowledgment at supported boundary
    R->>R: Persist bookmark per implementation
```

The ordering of bookmark commits and acknowledgments is implementation-specific. If a reader advances before durable receipt, a crash can lose data. If it advances after receipt, a crash before bookmarking can repeat data. A transport acknowledgment is not proof the SIEM indexed the record. TCP acknowledgment only confirms bytes reached a peer's network stack, whereas application acknowledgment may confirm an application-specific stage.

| Route | Initiator and port | What runs on source | Suitable use |
|---|---|---|---|
| WEF source initiated | Source connects to collector WS-Man TCP 5985 or 5986 | Built-in forwarding plugin, WinRM, EventLog | Domain fleets, central WEC |
| WEF collector initiated | Collector contacts named sources WS-Man TCP 5985/5986 | WinRM listener and EventLog | Small stable lists |
| Event Log remote query | Administrative client contacts source using Event Log RPC, typically TCP 135 + negotiated RPC ports | EventLog RPC service | Bounded investigations, not durable streaming |
| Agent | Source agent to destination's configured listener | Agent service with channel/file permissions | Local events plus application text |
| Syslog relay | Sender to receiver UDP/TCP configured port; commonly 514 or TLS 6514 | Explicit emitter/agent | Devices and applications with syslog interfaces |
| EVTX export | Explicit file transfer | Export command | Evidence import, not continuous delivery |

Do not open every example port. WinRM and Event Log RPC are separate; PowerShell remoting is an optional administration route, not required for forwarding. A port can be reachable while subscription authorization or reader ACL fails.

## 3. Inventory before installing

```powershell
Get-Service EventLog,WinRM,Wecsvc -ErrorAction Continue
Get-WinEvent -ListLog Security,System,Application |
    Select LogName,IsEnabled,RecordCount,OldestRecordNumber,MaximumSizeInBytes
Get-WinEvent -ListLog '*Sysmon*' -Force
Get-CimInstance Win32_Service | Where-Object {
    $_.Name -match 'Wecsvc|WinRM|Sysmon|splunk|otel|bindplane'
} | Select Name,StartName,State,ProcessId
Get-NetTCPConnection -State Listen | Select LocalAddress,LocalPort,OwningProcess
```

Record source host, exact internal channel name, provider, recent event ID and sample count, source storage window, reader service identity, input type, destination, route owner and privacy requirements. Avoid logging command lines, file contents, identities or full certificate records outside approved storage.

| Source type | Where to read | Next study |
|---|---|---|
| AD DS / local account | Security on authority and target host | [17.07](../../logging/docs/event-field-correlation.md) |
| Task Scheduler | Operational and Security if configured | [06](../../scheduled-tasks/docs/scheduled-tasks-complete.md) |
| PowerShell | Windows PowerShell / PowerShell (modern) channels depending on host | [03](../../powershell/docs/powershell-complete.md) |
| Sysmon | Microsoft-Windows-Sysmon/Operational | [18.05](sysmon-implementation.md) |
| DNS, DHCP, IIS | Role event channels plus text/debug files where enabled | [18.07](file-log-collection.md) |
| AD FS | AD FS Admin and Security provider AD FS Auditing | [13](../../ad-fs/docs/ad-fs-complete.md) |

Test one source before increasing volume. Continue with [18.02 transport and identity](wef-transport-security.md).

References: [Windows Event Collector](https://learn.microsoft.com/en-us/windows/win32/wec/windows-event-collector) · [Consuming events](https://learn.microsoft.com/en-us/windows/win32/wes/consuming-events) · [WEF design](https://learn.microsoft.com/en-us/windows/security/operating-system-security/device-management/use-windows-event-forwarding-to-assist-in-intrusion-detection).
