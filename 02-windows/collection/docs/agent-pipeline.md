# Windows log agents, OpenTelemetry, Bindplane and Splunk forwarding

**Chapter 18 · Further study 18.06**

[Main book](collection-complete.md) · [← Sysmon](sysmon-implementation.md) · [Next → File logs](file-log-collection.md)

> On-premises first; vendor SIEM details remain linked to separate guides. Live tests pending; check installed binary version and supported schema. The examples use stable concepts and an isolated local OTLP demonstration, not a managed agent configuration replacement.

## 1. Agent vs gateway vs control plane

```mermaid
flowchart TD
    M["Management service / deployment owner"] -.->|Config / status / updates| A["Endpoint collector agent"]
    M -.->|Separate gateway config| G["Gateway collector"]
    A -->|OTLP logs| G
    W["WEC01 ForwardedEvents"] --> B["Collector agent on WEC"]
    B -->|OTLP logs| G
    G -->|Next exporter| S["Receiver, parser, SIEM"]
    A --> L["Local bookmark and queue state"]
    G --> H["Gateway metrics and queue state"]
```

An agent reads data locally or receives it from another source. A gateway listens on network endpoint and may batch, transform, route and export; it needs its own receiver config. The management server (e.g. supervisor/control plane) handles configuration, status, version upgrades and inventory; a management connection does not transport arbitrary Windows events by default. OpAMP management protocol is distinct from OTLP event data. A healthy managed agent can still have no readable channels or failed exporters. A gateway listening on 4317 does not imply a client exporter is configured. In a managed platform publish the agent profile to agents and the receiving profile to gateways, not just one diagram.

| Receiver | Typical data | Port or source |
|---|---|---|
| windowseventlog | local WinEvent API XML or structured body | Internal channel name |
| filelog | text file records | Include glob, offsets |
| otlp | OTLP logs, metrics or traces per declared pipeline | gRPC 4317 or HTTP 4318 by common convention |
| syslog | syslog frames and parsed attributes | Explicit configured socket |
| Splunk WinEventLog input | Local Windows Event Log | inputs.conf stanza |
| Splunk monitor input | File records | File path/glob |

## 2. Discover installed service and its actual config

```powershell
Get-CimInstance Win32_Service | Where-Object Name -match 'splunk|otel|bindplane' |
    Select Name,State,StartName,ProcessId,PathName
Get-Process -Name '*otel*','*splunk*','*bindplane*' -ErrorAction Continue |
    Select Id,ProcessName,CPU,WorkingSet64,PrivateMemorySize64
Get-NetTCPConnection -State Established,Listen | Select LocalAddress,LocalPort,RemoteAddress,RemotePort,OwningProcess
```

PathName can contain secrets, so inspect locally and redact before sharing. Determine actual binary, service identity, config source, state directory, profile/version, owner and reload behavior. If a supervisor writes configuration, editing generated YAML may be overwritten. Use supported control-plane/export workflow. A service can start worker and supervisor processes; measure each and their combined usage. Use [16 Diagnostic tools](../../tools/docs/system-and-performance.md) and [14 session management](../../remote-management/docs/remote-management.md).

## 3. Two separate, working-shape configs in one isolated host

```mermaid
flowchart LR
    E["Application ID 901"] --> R["windowseventlog/application"]
    R --> M["memory_limiter"]
    M --> B["batch"]
    B --> Q["otlp/local persistent queue"]
    Q -->|127.0.0.1:4317| O["Gateway otlp receiver"]
    O --> D["debug exporter: synthetic output"]
    R --> C["file_storage/bookmarks"]
    Q --> P["file_storage/queue"]
```

Use signed/trusted official Windows distribution of otelcol-contrib that includes windowseventlog, file_storage, otlp, memory_limiter, batch and debug. Core builds may omit Windows receiver; vendor distributions differ. Read installed --help, version, component inventory if supported; validate each config with installed binary. The sample [agent YAML](../config/otel-windows-agent.lab.yaml) uses exact Application provider HB-WEF-Lab 901; [gateway YAML](../config/otel-loopback-gateway.lab.yaml) listens **only on loopback**, no TLS because lab same host only. Debug prints potentially sensitive data; filter limits this demo to synthetic data. Do not deploy it to read Security or network-exposed listener. Close other test collectors using same port; check ownership before starting. State locations must be new/owned by lab and ACL-restricted.

```powershell
# On disposable Windows source. Create only fresh private lab directories;
# use previous chapter's eventcreate marker on same machine.
$root = 'C:\HB-Collection'
if (Test-Path $root) { throw 'Existing path; use fresh lab or review owner' }
New-Item -ItemType Directory -Path $root -ErrorAction Stop | Out-Null
New-Item -ItemType Directory -Path "$root\bookmarks","$root\queue" -ErrorAction Stop | Out-Null
# Restrict access to approved lab identity and SYSTEM as appropriate before start.
.\otelcol-contrib.exe --version
.\otelcol-contrib.exe validate --config=.\config\otel-loopback-gateway.lab.yaml
.\otelcol-contrib.exe validate --config=.\config\otel-windows-agent.lab.yaml
# If both accepted, in terminal A:
# .\otelcol-contrib.exe --config=.\config\otel-loopback-gateway.lab.yaml
# In terminal B:
# .\otelcol-contrib.exe --config=.\config\otel-windows-agent.lab.yaml
```

Confirm 4317 binds to 127.0.0.1, no extra listener collisions (agent internal telemetry may use its own local endpoint; review installed defaults). Start gateway first, agent second. start_at end means new records on first startup; after receiver ready, emit one positive event (18.03). Check agent error and gateway debug record with unique marker. Stop both foreground sessions with Ctrl+C, do not stop unrelated service. Persist bookmark and queue between controlled restarts. Record actual output and if not accepted by version, adapt from official documented schema and validate again. Do not assume a config syntactically valid means a receiver can open Security.

### Configuration syntax from first principles

YAML top-level receivers, processors, exporters, extensions are named dictionaries. type/name names optional instance, exact reference in service pipelines enables it. Extensions require service.extensions. One receiver can feed appropriate pipelines, but duplicating the same source creates duplicate risk. Processors run in configured order. A receiver entry alone does not start it; exporter definitions without a connected pipeline deliver nothing.

| Field in sample | Purpose |
|---|---|
| channel | Exact local channel; change to ForwardedEvents only on WEC and review query against its actually stored records |
| query | Structured Event Log XML selector; local query before transport |
| raw | Preserve original XML string in body rather than structured body |
| start_at | Initial position in absence of saved state; end or beginning |
| storage | Bookmark extension; persistent across supported restarts |
| retry_on_failure | Reader retry to downstream components; finite elapsed limit can discard |
| memory_limiter | Bounded memory pressure, may refuse data; configure measurement and retry |
| batch | Send after threshold/time, can add non-durable in-memory window |
| sending_queue / storage | Exporter backlog storage distinct from bookmark |
| queue_size | Size unit depends on implementation/sizer (often requests/batches, NOT events) |
| exporter retry | Retry transient send errors; non-retryable rejection may drop immediately |

Use raw XML or supported structured format as expected by destination. If using structured body and supported version, include_log_record_original can preserve original; check provider content and privacy cost. Never enable all channels by wildcard without explicit coverage, ACL and volume approval. Source filters before collection cannot be recovered from destination.

## 4. Move from loopback to secure network

The demo's insecure loopback settings MUST NOT be copied to remote deployment. On separate gateway configure only approved interface and firewall, DNS and server certificate with matching SAN, CA trust, restricted client authentication (mTLS for controlled service identities if supported). Example **fragments** for owner-reviewed configuration (substitute authorized paths, not secrets):

```yaml
# Gateway receiver fragment (on gateway, not agent):
receivers:
  otlp:
    protocols:
      grpc:
        endpoint: 10.10.20.15:4317
        tls:
          cert_file: 'C:\PKI\gateway.pem'
          key_file: 'C:\PKI\gateway-key.pem'
          client_ca_file: 'C:\PKI\client-ca.pem'
```

```yaml
# Agent exporter fragment (on source):
exporters:
  otlp/gateway:
    endpoint: wecgateway.lab.example:4317
    tls:
      ca_file: 'C:\PKI\server-ca.pem'
      cert_file: 'C:\PKI\agent.pem'
      key_file: 'C:\PKI\agent-key.pem'
```

Use secret management and file permissions for private keys; do not embed passwords or keys into source repository. Name verification, CA chain and client authorization are separate from TCP reachability. The certificate path and format are collector-specific; PEM private keys differ from Windows cert store. Enable receiver/exporter in corresponding service pipeline, remove debug for real data, implement durable approved destination and auth, validate both configs; test certificate renewal and rejection safely. A successful Test-NetConnection doesn't prove TLS or authenticated delivery.

## 5. Bindplane (managed collector) and Splunk UF

For Bindplane create endpoint config → Windows Events source (exact channel, starting position, raw/rendered data, filters) → processors (optional) → authorized destination (gateway OTLP). Create separate gateway config → OTLP source/listener → processors → authorized destination. Configuration attached to endpoint/gateway independently. Verify effective generated config, version and state store via management owner; a healthy supervisor/OpAMP status only demonstrates control connection, not data receipt. Check actual agent version, collector own metrics, export failures, queues and receiver counters. A gateway or management server can host roles on one VM, but roles remain separate. See [Bindplane field guide](../../../08-security/siem/bindplane/docs/01-bindplane-field-guide.md).

For Splunk UF choose existing test index/receiver. On test collector create a new app local inputs.conf (e.g. %SPLUNK_HOME%\etc\apps\HBWinLab\local\inputs.conf); do not edit default files or conflicting managed app. Start with one test source. [Existing sample](../config/inputs.conf) enables Security and PowerShell only for prepared test environment; do not deploy as default. For initial test use Application with exact event ID and ensure no other app already owns channel. Illustrative stanza:

```ini
[WinEventLog://Application]
disabled = 0
renderXml = true
start_from = oldest
current_only = 1
checkpointInterval = 5
whitelist = 901
index = winlab
```

current_only=1 selects newly arriving events at first initialization; current_only=0 permits backlog according to starting mode/retained data. start_from=oldest provides chronological reading; avoid newest with current_only=false which can duplicate. checkpointInterval is persisted read progress, not index acknowledgment. Whitelist syntax and apply-to-XML behavior vary: inspect installed inputs.conf spec; after reading confirm marker/provider from raw. XML field filters may use $XmlRegex in supported versions; do not assume regex on rendered Message works under XML. More restrictive actual upstream query may be preferable. Splunk forwarding outputs.conf settings separate (receiver, encryption, indexer acknowledgment if supported). Verify effective config using bin\splunk.exe btool inputs list --debug and outputs list --debug; output may contain credentials, retain privately. Confirm installed service identity, test index exists, forwarder target configured, use approved restart/deploy. Roll back only test app changes; don't reset checkpoints casually or enable all history. See [Splunk guide](../../../08-security/siem/splunk/docs/03-splunk.md).

References: [Collector configuration](https://opentelemetry.io/docs/collector/configuration/) · [Windows Event Log receiver](https://github.com/open-telemetry/opentelemetry-collector-contrib/tree/main/receiver/windowseventlogreceiver) · [Exporter helper](https://github.com/open-telemetry/opentelemetry-collector/tree/main/exporter/exporterhelper) · [Bindplane Windows Events](https://docs.bindplane.com/integrations/sources/windows-events) · [Splunk Windows event input](https://help.splunk.com/en/data-management/get-data-in/get-started-with-getting-data-in/10.0/get-windows-data/monitor-windows-event-log-data).
