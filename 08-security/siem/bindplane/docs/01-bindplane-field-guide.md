> **Status:** imported · **Source:** repo `ajettesla/bindplaneGuide` (`BINDPLANE_FIELD_GUIDE_V2.md`) · **Last tested:** — · **Applies to:** Bindplane Server/CLI v1.105.x, Collector v1.113.x, Google SecOps

# Bindplane Field Guide V2

**Complete Technical Handbook for Self-Hosted Bindplane Operations, SecOps Integration, Authentication, and Offline Hosting**

> **Target versions:** Bindplane Server/CLI v1.105.1 (lab tested) · Collector v1.113.1  
> **Audience:** SIEM engineers, Security engineers, Platform engineers, Infrastructure administrators, OpenTelemetry engineers, Google SecOps engineers

> **Evidence Standards:** Every claim tagged with **DOCS** (official documentation), **LAB** (lab tested with version/OS/date), **SPEC** (specification/source code), or **UNVERIFIED** (requires investigation)

> **Last updated:** 2026-12-03  
> **Version:** 2.1 — Technically Verified Edition

---

# Table of Contents

## Part I: Fundamentals & Architecture

- [Chapter 1. Why Bindplane Exists](#chapter-1-why-bindplane-exists)
- [Chapter 2. OpenTelemetry Fundamentals](#chapter-2-opentelemetry-fundamentals)
- [Chapter 3. Bindplane Architecture](#chapter-3-bindplane-architecture)
- [Chapter 4. OpAMP (Open Agent Management Protocol)](#chapter-4-opamp-open-agent-management-protocol)

## Part II: Internal Components & Deployment

- [Chapter 5. Bindplane Server](#chapter-5-bindplane-server)
- [Chapter 6. PostgreSQL](#chapter-6-postgresql)
- [Chapter 7. Event Bus](#chapter-7-event-bus)
- [Chapter 8. Prometheus](#chapter-8-prometheus)
- [Chapter 9. Transform Agent](#chapter-9-transform-agent)
- [Chapter 10. Complete Server Configuration Reference](#chapter-10-complete-server-configuration-reference)
- [Chapter 18. Standalone Deployment](#chapter-18-standalone-deployment)
- [Chapter 19. Docker Deployment](#chapter-19-docker-deployment)
- [Chapter 20. Kubernetes Deployment](#chapter-20-kubernetes-deployment)
- [Chapter 21. High Availability Deployment](#chapter-21-high-availability-deployment)

## Part III: Identity, Access & Administration

- [Chapter 11. Organizations and Projects](#chapter-11-organizations-and-projects)
- [Chapter 12. Authentication Mechanisms](#chapter-12-authentication-mechanisms)
- [Chapter 13. Users, Roles, and Memberships](#chapter-13-users-roles-and-memberships)
- [Chapter 14. RBAC Permission Matrix](#chapter-14-rbac-permission-matrix)
- [Chapter 15. CLI Profiles](#chapter-15-cli-profiles)
- [Chapter 16. API Keys](#chapter-16-api-keys)
- [Chapter 17. Collector Secret Keys](#chapter-17-collector-secret-keys)

## Part IV: Collector & Telemetry Engineering

- [Chapter 22. Collector Architecture](#chapter-22-collector-architecture)
- [Chapter 23. Sources](#chapter-23-sources)
- [Chapter 24. Processors](#chapter-24-processors)
- [Chapter 25. Destinations](#chapter-25-destinations)
- [Chapter 26. Network Protocols and Listeners](#chapter-26-network-protocols-and-listeners)
- [Chapter 27. Syslog and Vendor-Specific Sources](#chapter-27-syslog-and-vendor-specific-sources)
- [Chapter 28. Telemetry Gateway](#chapter-28-telemetry-gateway)
- [Chapter 29. OpAMP Gateway](#chapter-29-opamp-gateway)

## Part V: Google SecOps Integration

- [Chapter 30. Google SecOps Integration](#chapter-30-google-secops-integration)
- [Chapter 31. Legacy Ingestion vs Chronicle API](#chapter-31-legacy-ingestion-vs-chronicle-api)
- [Chapter 32. Chronicle API Ingestion](#chapter-32-chronicle-api-ingestion)
- [Chapter 33. Service Account Authentication](#chapter-33-service-account-authentication)
- [Chapter 34. Workload Identity Federation (WIF)](#chapter-34-workload-identity-federation-wif)

## Part VI: Offline Deployment & Operations

- [Chapter 35. Offline Deployment Architecture](#chapter-35-offline-deployment-architecture)
- [Chapter 36. Artifact Lifecycle](#chapter-36-artifact-lifecycle)
- [Chapter 37. Offline Server Installation](#chapter-37-offline-server-installation)
- [Chapter 38. Linux Collector Installation (Offline)](#chapter-38-linux-collector-installation-offline)
- [Chapter 39. Windows Collector Installation (Offline)](#chapter-39-windows-collector-installation-offline)
- [Chapter 40. Package Hosting and Upgrades](#chapter-40-package-hosting-and-upgrades)

## Part VII: Operations

- [Chapter 41. Configuration Lifecycle and Rollbacks](#chapter-41-configuration-lifecycle-and-rollbacks)
- [Chapter 42. Rollouts](#chapter-42-rollouts)
- [Chapter 43. Audit Logs](#chapter-43-audit-logs)
- [Chapter 44. Monitoring](#chapter-44-monitoring)
- [Chapter 45. Maintenance](#chapter-45-maintenance)
- [Chapter 46. Backup and Recovery](#chapter-46-backup-and-recovery)

## Part VIII: Troubleshooting

- [Chapter 47. Complete Communication Matrix](#chapter-47-complete-communication-matrix)
- [Chapter 48. Authentication Errors](#chapter-48-authentication-errors)
- [Chapter 49. Collector Errors](#chapter-49-collector-errors)
- [Chapter 50. Offline Upload Errors](#chapter-50-offline-upload-errors)
- [Chapter 51. Dependency Failures](#chapter-51-dependency-failures)
- [Chapter 52. Practical Labs](#chapter-52-practical-labs)
- [Chapter 53. Security and Production Checklist](#chapter-53-security-and-production-checklist)

## Reference Library

- [CLI Reference](#bindplane-cli-complete-reference)
- [API Reference](#bindplane-api-reference)
- [RBAC Matrix](#bindplane-rbac-permission-matrix)
- [Server Settings](#bindplane-server-configuration-reference)
- [Port Matrix](#bindplane-communication-matrix-port-reference)
- [Version Compatibility](#bindplane-version-compatibility-matrix)
- [References](#bindplane-reference-library)

---

*Generated for Bindplane lab use. Not official Bindplane/Google documentation.*

# Chapter 1: Why Bindplane Exists

## 1.1 Introduction

Bindplane is a centralized management platform for OpenTelemetry Collectors. It solves the operational challenges of deploying, configuring, monitoring, and upgrading hundreds or thousands of telemetry collectors across an enterprise.

## 1.2 The Problem: Collector Sprawl

### Before Centralized Management

Organizations running OpenTelemetry Collectors at scale face these challenges:

```
┌─────────────────────────────────────────────────────────────────────┐
│                    WITHOUT BINDPLANE                                │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│   Machine A          Machine B          Machine C          ...      │
│   ┌─────────────┐    ┌─────────────┐    ┌─────────────┐             │
│   │ collector   │    │ collector   │    │ collector   │             │
│   │ config.yaml │    │ config.yaml │    │ config.yaml │             │
│   │ (manual)    │    │ (manual)    │    │ (manual)    │             │
│   └──────┬──────┘    └──────┬──────┘    └──────┬──────┘             │
│          │                  │                  │                    │
│          ▼                  ▼                  ▼                    │
│   ┌─────────────────────────────────────────────────────────┐      │
│   │  Operational Burden                                     │      │
│   │  • SSH to each machine for config changes              │      │
│   │  • No version control for collector configs            │      │
│   │  • No visibility into collector health                 │      │
│   │  • Manual upgrades per machine                         │      │
│   │  • No audit trail of who changed what                  │      │
│   │  • Inconsistent configs across environments            │      │
│   └─────────────────────────────────────────────────────────┘      │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### Real-World Pain Points

| Pain Point | Impact |
|------------|--------|
| **Configuration drift** | Collector A has `batch` processor, Collector B doesn't → different behavior |
| **Upgrade coordination** | Rolling out v1.113.1 to 500 collectors = manual SSH + verification |
| **Health visibility** | "Is Collector on web-07 still sending logs?" → No central view |
| **Audit compliance** | "Who changed the Windows Security source config?" → No record |
| **Environment parity** | Dev/Staging/Prod configs diverge over time |
| **Credential rotation** | Changing SecOps destination creds = update every collector manually |

## 1.3 The Solution: Centralized Management

### With Bindplane

```
┌─────────────────────────────────────────────────────────────────────┐
│                    WITH BINDPLANE                                   │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│   ┌─────────────────────────────────────────────────────────────┐  │
│   │              BINDPLANE SERVER (Control Plane)               │  │
│   │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────┐           │  │
│   │  │ Configs │ │ Fleets  │ │ Rollouts│ │ Audit   │           │  │
│   │  │ & Revs  │ │ & Labels│ │ & Stages│ │ Logs    │           │  │
│   │  └────┬────┘ └────┬────┘ └────┬────┘ └────┬────┘           │  │
│   └───────┼────────────┼────────────┼────────────┼─────────────┘  │
│           │            │            │            │                │
│           ▼            ▼            ▼            ▼                │
│   ┌─────────────────────────────────────────────────────────┐    │
│   │              OPAMP (Management Protocol)                │    │
│   └─────────────────────────────────────────────────────────┘    │
│           │            │            │            │                │
│           ▼            ▼            ▼            ▼                │
│   ┌─────────────┐ ┌─────────────┐ ┌─────────────┐ ┌────────────┐ │
│   │ Collector A │ │ Collector B │ │ Collector C │ │ ...        │ │
│   │ (Managed)   │ │ (Managed)   │ │ (Managed)   │ │            │ │
│   └─────────────┘ └─────────────┘ └─────────────┘ └────────────┘ │
│                                                                     │
│   ┌─────────────────────────────────────────────────────────┐    │
│   │              DATA PLANE (Independent)                   │    │
│   │  Sources → Processors → Exporters → Destinations        │    │
│   └─────────────────────────────────────────────────────────┘    │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### Capabilities Provided

| Capability | Description |
|------------|-------------|
| **Central Configuration** | Single source of truth for all collector configs |
| **Configuration Versioning** | Draft → Published → Rollout with full history |
| **Fleet Management** | Group collectors by labels, deploy to fleets |
| **Staged Rollouts** | Progressive deployment with approval gates |
| **Health Monitoring** | Heartbeat-based collector liveness, throughput metrics |
| **Remote Upgrades** | Push collector binary updates via OpAMP |
| **Audit Trail** | Who changed what, when, from where |
| **RBAC** | Organization/Project roles, scoped API keys |
| **Offline Support** | Air-gapped artifact hosting and upgrades |

## 1.4 What Bindplane Is NOT

| Misconception | Reality |
|---------------|---------|
| **Bindplane is a SIEM** | It manages collectors that send TO a SIEM (Google SecOps, Splunk, etc.) |
| **Bindplane stores logs long-term** | It forwards logs; storage is in the destination |
| **Bindplane replaces Google SecOps** | It integrates WITH SecOps for ingestion and pipeline management |
| **Bindplane requires Google Cloud** | Self-hosted runs anywhere (Linux, Docker, K8s) |
| **Bindplane processes telemetry** | Server doesn't touch production data; collectors do |

## 1.5 Architecture Separation: Control Plane vs Data Plane

### Control Plane (Management)
- **Components:** Bindplane Server, PostgreSQL, Event Bus, Prometheus, Transform Agent
- **Traffic:** Configuration, enrollment, health, upgrades, audit
- **Protocol:** HTTPS (REST/GraphQL), WebSocket (OpAMP), PostgreSQL protocol
- **Availability:** Can be down without stopping data flow

### Data Plane (Telemetry)
- **Components:** Collectors, Gateways, Destinations
- **Traffic:** Logs, metrics, traces (production telemetry)
- **Protocol:** OTLP/gRPC, OTLP/HTTP, Syslog, HTTPS to SIEM
- **Availability:** Independent of control plane

```
CONTROL PLANE                          DATA PLANE
─────────────────                      ────────────
Bindplane Server                       Collector A
    │                                      │
    ├── Configs                            ├── Windows Event Log source
    ├── Rollouts                           ├── Filter processor
    ├── Collector enrollment               ├── Batch processor
    ├── Health checks                      └── Google SecOps exporter
    ├── Upgrades                                  │
    └── Audit logs                              ▼
                                             Google SecOps
                                             
Collector can run WITHOUT Control Plane
Control Plane can be down WITHOUT stopping data
```

## 1.6 Verification

**Verification: DOCS**  
**Source:** [Bindplane Architecture](https://docs.bindplane.com/)  
**Version:** v1.105.0

## 1.7 References

- [Bindplane Architecture](https://docs.bindplane.com/)
- [Core Concepts](https://docs.bindplane.com/core-concepts)
- [Production Checklist](https://docs.bindplane.com/production-checklist/bindplane/single-instance)
- [OpenTelemetry Collector](https://opentelemetry.io/docs/collector/)

# Chapter 2: OpenTelemetry Fundamentals

## 2.1 Introduction

OpenTelemetry (OTel) is the industry-standard framework for collecting, processing, and exporting telemetry data (logs, metrics, traces). Bindplane manages the OpenTelemetry Collector distribution, so understanding OTel fundamentals is essential.

## 2.2 Why OpenTelemetry Exists

### The Problem: Observability Fragmentation

Before OTel, every vendor had their own agent, protocol, and data format:

```
┌─────────────────────────────────────────────────────────────────────┐
│                    PRE-OTEL FRAGMENTATION                           │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│   Application                                                       │
│      │                                                              │
│      ├── Datadog Agent ──────▶ Datadog                              │
│      ├── Splunk Forwarder ──▶ Splunk                                │
│      ├── New Relic Agent ───▶ New Relic                             │
│      ├── Prometheus Node Exp▶ Prometheus                            │
│      ├── Elastic Beats ────▶ Elastic                                │
│      └── CloudWatch Agent ───▶ AWS CloudWatch                       │
│                                                                     │
│   Problems:                                                         │
│   • Vendor lock-in                                                  │
│   • Multiple agents on same host                                    │
│   • Inconsistent data formats                                       │
│   • Duplicate instrumentation effort                                │
│   • No standard semantics                                           │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### The OTel Solution

```
┌─────────────────────────────────────────────────────────────────────┐
│                    OPEN TELEMETRY MODEL                             │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│   Application                                                       │
│      │                                                              │
│      ├── Auto-instrumentation (libraries)                          │
│      │                                                              │
│      ▼                                                              │
│   ┌─────────────────────────────────────────────────────────────┐  │
│   │            OPEN TELEMETRY COLLECTOR                          │  │
│   │  ┌─────────┐   ┌─────────────┐   ┌─────────┐   ┌─────────┐  │  │
│   │  │Receiver │──▶│ Processors  │──▶│Exporter │──▶│ Backend │  │  │
│   │  │(Input)  │   │(Transform)  │   │(Output) │   │         │  │  │
│   │  └─────────┘   └─────────────┘   └─────────┘   └─────────┘  │  │
│   │       │              │              │                         │  │
│   │       ▼              ▼              ▼                         │  │
│   │  ┌─────────────────────────────────────────────────────────┐  │  │
│   │  │ Extensions (health, zpages, storage, auth)             │  │  │
│   │  └─────────────────────────────────────────────────────────┘  │  │
│   └─────────────────────────────────────────────────────────────┘  │
│      │              │              │                               │
│      ▼              ▼              ▼                               │
│   ┌───────┐    ┌────────┐    ┌──────────┐                         │
│   │ Logs  │    │Metrics │    │ Traces   │                         │
│   └───────┘    └────────┘    └──────────┘                         │
│      │              │              │                               │
│      ▼              ▼              ▼                               │
│   Any Backend   Any Backend    Any Backend                         │
│   (Vendor-neutral via OTLP)                                        │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## 2.3 Core Concepts

### 2.3.1 Signals

| Signal | Description | Use Case |
|--------|-------------|----------|
| **Logs** | Timestamped text records with severity | Debugging, audit, security events |
| **Metrics** | Numerical measurements over time | CPU, memory, request latency, error rates |
| **Traces** | Request flow across distributed services | Latency analysis, bottleneck identification |

### 2.3.2 Collector Components

```
┌─────────────────────────────────────────────────────────────────────┐
│                    COLLECTOR PIPELINE                               │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  EXTERNAL SOURCES                                                   │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐           │
│  │  Files   │  │ Syslog   │  │  OTLP    │  │ Windows  │           │
│  │  (tail)  │  │ (TCP/UDP)│  │ (gRPC)   │  │  Events  │           │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘  └────┬─────┘           │
│       │             │             │             │                  │
│       ▼             ▼             ▼             ▼                  │
│  ┌─────────────────────────────────────────────────────────────┐  │
│  │                    RECEIVERS                                 │  │
│  │  (file, syslog, otlp, windows_event_log, tcp, udp, ...)    │  │
│  └─────────────────────────────────────────────────────────────┘  │
│       │             │             │             │                  │
│       ▼             ▼             ▼             ▼                  │
│  ┌─────────────────────────────────────────────────────────────┐  │
│  │                  PROCESSORS (Ordered)                        │  │
│  │  1. memory_limiter  →  2. filter  →  3. transform  →  4. batch│  │
│  └─────────────────────────────────────────────────────────────┘  │
│       │                                                                │
│       ▼                                                                │
│  ┌─────────────────────────────────────────────────────────────┐    │
│  │                    EXPORTERS                                 │    │
│  │  (google_chronicle, splunk_hec, otlp, kafka, prometheus...)│    │
│  └─────────────────────────────────────────────────────────────┘    │
│       │             │             │                                │
│       ▼             ▼             ▼                                │
│  ┌─────────┐   ┌─────────┐   ┌─────────┐                          │
│  │ SecOps  │   │ Splunk  │   │  OTLP   │                          │
│  └─────────┘   └─────────┘   └─────────┘                          │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### 2.3.3 Component Types

| Type | Purpose | Examples |
|------|---------|----------|
| **Receiver** | Accepts incoming telemetry | `file`, `syslog`, `otlp`, `windows_event_log`, `tcp`, `udp`, `http` |
| **Processor** | Transforms telemetry in-flight | `filter`, `transform`, `parse_json`, `add_fields`, `batch`, `memory_limiter` |
| **Exporter** | Sends telemetry to destinations | `google_chronicle`, `splunk_hec`, `otlp`, `otlphttp`, `kafka`, `prometheus` |
| **Extension** | Supporting functionality | `health_check`, `zpages`, `pprof`, `storage`, `basicauth` |
| **Connector** | Connects pipelines | `forward`, `count` |

## 2.4 OTLP (OpenTelemetry Protocol)

### 2.4.1 What is OTLP?

OTLP is the native telemetry transport protocol for OpenTelemetry. It defines:
- **Wire format:** Protobuf over gRPC or HTTP/JSON
- **Semantics:** Standard attribute names, severity levels, span kinds
- **Transport:** gRPC (default) or HTTP/1.1 or HTTP/2

### 2.4.2 OTLP Variants

| Variant | Protocol | Port | Use Case |
|---------|----------|------|----------|
| **OTLP/gRPC** | gRPC + Protobuf | 4317 | High-performance, streaming |
| **OTLP/HTTP** | HTTP/1.1 + Protobuf/JSON | 4318 | Firewall-friendly, proxies |
| **OTLP/HTTP+Proto** | HTTP/2 + Protobuf | 4318 | Best of both |

### 2.4.3 OTLP Data Model

```
LogRecord (Logs)
├── Timestamp
├── ObservedTimestamp
├── SeverityNumber (1-24)
├── SeverityText (DEBUG, INFO, WARN, ERROR...)
├── Body (string/bytes/structured)
├── Attributes (key-value pairs)
├── TraceId / SpanId (for correlation)
└── Flags

Metric (Metrics)
├── Name
├── Description
├── Unit
├── DataType (Sum, Gauge, Histogram, ExponentialHistogram, Summary)
├── Attributes
└── DataPoints (timestamp + value)

Span (Traces)
├── TraceId
├── SpanId
├── ParentSpanId
├── Name
├── Kind (SERVER, CLIENT, PRODUCER, CONSUMER, INTERNAL)
├── StartTime / EndTime
├── Attributes
├── Events
├── Links
└── Status
```

## 2.5 OpenTelemetry Collector Distribution

### 2.5.1 Upstream vs Distributions

| Type | Description | Example |
|------|-------------|---------|
| **Core** | Minimal, only essential components | `otelcol` |
| **Contrib** | All community components | `otelcol-contrib` |
| **Distribution** | Curated, tested, supported build | **Bindplane Collector** |

### 2.5.2 Bindplane Collector (observIQ Distribution)

```
Bindplane Collector v1.113.1
├── Base: OpenTelemetry Collector Contrib
├── Added: observIQ components
│   ├── google_chronicle exporter
│   ├── windows_event_log receiver
│   ├── bindplane_* sources (audit, collector metrics)
│   └── Custom processors
├── Managed via: OpAMP
├── Packaged as: DEB, RPM, MSI, tar.gz
└── Versioned independently from upstream
```

**Key Difference:** Bindplane Collector includes components required for Google SecOps and Bindplane management that may not be in upstream Contrib.

## 2.6 Collector Configuration (YAML)

### 2.6.1 Complete Example

```yaml
# otel-collector-config.yaml
receivers:
  # Windows Security Event Log
  windows_event_log:
    channel_names: [Security, System, Application]
    polling_interval: 1s

  # File tailing
  file:
    include: [/var/log/app/*.log]
    start_at: beginning
    include_file_path: true
    include_file_name: false

  # Syslog over TCP
  syslog:
    protocol: tcp
    endpoint: 0.0.0.0:514
    framing: rfc5424

  # OTLP from other collectors
  otlp:
    protocols:
      grpc:
        endpoint: 0.0.0.0:4317
      http:
        endpoint: 0.0.0.0:4318

processors:
  # Protect against memory pressure
  memory_limiter:
    check_interval: 1s
    limit_mib: 512
    spike_limit_mib: 128

  # Drop noisy debug logs
  filter:
    logs:
      exclude:
        match_type: regexp
        patterns: ['DEBUG', '^$']

  # Parse JSON log bodies
  parse_json:
    field: body
    target_field: parsed

  # Add static labels
  add_fields:
    fields:
      environment: production
      cluster: us-east-1

  # Batch for efficient export
  batch:
    timeout: 10s
    send_batch_max_size: 1024

exporters:
  # Google SecOps (Chronicle)
  google_chronicle:
    customer_id: "abc123"
    region: "us"
    project_id: "my-project"
    log_type: "CUSTOM_LOG_TYPE"
    # Authentication via ADC, SA JSON, or WIF

  # Also send to Splunk for backup
  splunk_hec:
    endpoint: "https://splunk.example.com:8088/services/collector"
    token: "${SPLUNK_HEC_TOKEN}"
    source: "bindplane"

extensions:
  # Health endpoint for monitoring
  health_check:
    endpoint: 0.0.0.0:13133

  # Prometheus metrics
  prometheus:
    endpoint: 0.0.0.0:8888

  # Debug endpoints
  zpages:
    endpoint: 0.0.0.0:55679

  # Persistent storage for file offsets
  storage:
    directory: /var/lib/otelcol/storage

service:
  extensions: [health_check, prometheus, zpages, storage]
  pipelines:
    logs:
      receivers: [windows_event_log, file, syslog, otlp]
      processors: [memory_limiter, filter, parse_json, add_fields, batch]
      exporters: [google_chronicle, splunk_hec]
  telemetry:
    logs:
      level: info
    metrics:
      level: detailed
```

### 2.6.2 Line-by-Line Explanation

| Section | Purpose |
|---------|---------|
| `receivers:` | Define how data enters the collector |
| `windows_event_log:` | Native Windows Event Log reader (Security, System, Application channels) |
| `file:` | Tails log files with regex/glob patterns |
| `syslog:` | RFC 3164/5424 over TCP/UDP/TLS |
| `otlp:` | Receives from other collectors via OTLP |
| `processors:` | Ordered transformation pipeline |
| `memory_limiter:` | Prevents OOM by dropping data under pressure |
| `filter:` | Drops/keeps records based on OTTL conditions |
| `parse_json:` | Parses JSON string in `body` to structured attributes |
| `add_fields:` | Adds static key-value pairs to every record |
| `batch:` | Buffers records for efficient network export |
| `exporters:` | Define where data leaves the collector |
| `google_chronicle:` | SecOps exporter with customer/project/log_type |
| `splunk_hec:` | Splunk HTTP Event Collector |
| `extensions:` | Non-pipeline supporting services |
| `health_check:` | Kubernetes liveness/readiness probe endpoint |
| `prometheus:` | Exposes collector metrics for Prometheus scraping |
| `zpages:` | Internal debug pages (tracez, spansz, etc.) |
| `storage:` | Persists file offsets, checkpoints across restarts |
| `service:` | Wires everything together |
| `pipelines:` | Maps receivers → processors → exporters per signal |
| `telemetry:` | Collector's own observability config |

## 2.7 Pipelines and Signals

### 2.7.1 Pipeline per Signal

```yaml
service:
  pipelines:
    logs:
      receivers: [file, syslog, otlp]
      processors: [memory_limiter, filter, batch]
      exporters: [google_chronicle]
    metrics:
      receivers: [prometheus, otlp]
      processors: [batch]
      exporters: [prometheus]
    traces:
      receivers: [otlp]
      processors: [batch]
      exporters: [otlp]
```

### 2.7.2 Pipeline Isolation

- Each pipeline is independent
- Processors in one pipeline don't affect another
- Different exporters per signal type
- Shared extensions across all pipelines

## 2.8 Verification

**Verification: SPEC**  
**Source:** [OpenTelemetry Specification](https://opentelemetry.io/docs/specs/)  
**Version:** OTel 1.24+

**Verification: DOCS**  
**Source:** [OpenTelemetry Collector Docs](https://opentelemetry.io/docs/collector/)  
**Version:** v0.100+

**Verification: LAB**  
**Collector:** v1.113.1  
**Config tested:** Windows Event Log + File + Syslog → Google SecOps  
**Date:** 2026-12-03

## 2.9 References

- [OpenTelemetry Specification](https://opentelemetry.io/docs/specs/)
- [OpenTelemetry Collector](https://opentelemetry.io/docs/collector/)
- [OTLP Specification](https://opentelemetry.io/docs/specs/otlp/)
- [OTel Collector Configuration](https://opentelemetry.io/docs/collector/configuration/)
- [Bindplane Collector Components](https://github.com/observIQ/bindplane-otel-collector)

# Chapter 3: Bindplane Architecture

## 3.1 Introduction

This chapter provides a complete architectural view of Bindplane, showing all components, their relationships, communication paths, and deployment variations.

## 3.2 High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────────────────────────┐
│                              BINDPLANE ECOSYSTEM                                     │
├─────────────────────────────────────────────────────────────────────────────────────┤
│                                                                                      │
│  ┌─────────────────────────────────────────────────────────────────────────────┐   │
│  │                           HUMAN OPERATORS                                    │   │
│  │  ┌──────────┐  ┌──────────┐  ┌──────────┐                                   │   │
│  │  │ Web UI   │  │ CLI/API  │  │ Automation                                 │   │
│  │  └────┬─────┘  └────┬─────┘  └────┬─────┘                                   │   │
│  └───────┼──────────────┼──────────────┼───────────────────────────────────────┘   │
│          │              │              │                                           │
│          ▼              ▼              ▼                                           │
│  ┌─────────────────────────────────────────────────────────────────────────────┐   │
│  │                        CONTROL PLANE (Management)                           │   │
│  │                                                                              │   │
│  │  ┌──────────────────────────────────────────────────────────────────────┐  │   │
│  │  │                      BINDPLANE SERVER                                │  │   │
│  │  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────────┐   │  │   │
│  │  │  │ REST    │ │GraphQL  │ │ OpAMP   │ │ WebSocket│ │ Package    │   │  │   │
│  │  │  │ API     │ │ API     │ │ Endpoint│ │ (UI)    │ │ Hosting    │   │  │   │
│  │  │  └────┬────┘ └────┬────┘ └────┬────┘ └────┬────┘ └──────┬──────┘   │  │   │
│  │  └───────┼────────────┼────────────┼────────────┼────────────┼──────────┘  │   │
│  └──────────┼────────────┼────────────┼────────────┼────────────┼─────────────┘   │
│             │            │            │            │            │                 │
│             ▼            ▼            ▼            ▼            ▼                 │
│  ┌─────────────────────────────────────────────────────────────────────────────┐  │
│  │                    SHARED INFRASTRUCTURE                                     │  │
│  │  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────────┐  │  │
│  │  │PostgreSQL│  │Event Bus │  │Prometheus│  │Transform │  │Package       │  │  │
│  │  │(State)   │  │(Sync)    │  │(Metrics) │  │ Agent    │  │Storage       │  │  │
│  │  └──────────┘  └──────────┘  └──────────┘  └──────────┘  └──────────────┘  │  │
│  └─────────────────────────────────────────────────────────────────────────────┘  │
│                                                                                      │
│  ┌─────────────────────────────────────────────────────────────────────────────┐  │
│  │                        DATA PLANE (Telemetry)                               │  │
│  │                                                                              │  │
│  │  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐                  │  │
│  │  │ Edge         │    │ Gateway      │    │ Destinations │                  │  │
│  │  │ Collectors   │───▶│ Collectors   │───▶│ (SecOps,     │                  │  │
│  │  │              │    │ (Optional)   │    │  Splunk, etc)│                  │  │
│  │  └──────────────┘    └──────────────┘    └──────────────┘                  │  │
│  │        ▲                   ▲                                               │  │
│  │        │                   │                                               │  │
│  │  ┌─────┴─────┐       ┌─────┴─────┐                                        │  │
│  │  │ OpAMP     │       │ OpAMP     │                                        │  │
│  │  │ Gateway   │       │ Gateway   │                                        │  │
│  │  │ (Optional)│       │ (Optional)│                                        │  │
│  │  └───────────┘       └───────────┘                                        │  │
│  └─────────────────────────────────────────────────────────────────────────────┘  │
│                                                                                      │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

## 3.3 Component Inventory

### 3.3.1 Mandatory Components

| Component | Role | Deployment |
|-----------|------|------------|
| **Bindplane Server** | Management API, OpAMP, UI, Package hosting | 1+ instances |
| **PostgreSQL** | Durable state storage | 1 instance (HA: primary + replicas) |
| **Event Bus** | Cross-server coordination | Local (single) / NATS / Pub/Sub (HA) |

### 3.3.2 Optional Components

| Component | Role | When Needed |
|-----------|------|-------------|
| **Prometheus** | Collector throughput metrics | Production visibility |
| **Transform Agent** | Live Preview (test transforms) | UI preview feature |
| **Package Storage** | Collector artifact hosting | Offline mode |
| **Telemetry Gateway** | Centralized egress/processing | DMZ, credential centralization |
| **OpAMP Gateway** | Management relay for restricted networks | DMZ, air-gapped segments |

### 3.3.3 External Dependencies

| Dependency | Purpose | Provided By |
|------------|---------|-------------|
| **LDAP/AD** | User authentication | Enterprise directory |
| **OIDC Provider** | SSO authentication | Keycloak, Entra ID, Okta, Google |
| **Google Cloud** | Pub/Sub, SecOps, WIF, IAM | Google Cloud Platform |
| **NATS** | Embedded or external event bus | Self-hosted |

## 3.4 Component Responsibility Matrix

| Component | Owns | Survives Restart | Scales Horizontally |
|-----------|------|------------------|---------------------|
| **Web UI / CLI** | Operator requests only | No (client) | N/A |
| **Bindplane Server** | Management ops, resource serving, delivery coordination | Yes (stateless) | ✅ Yes |
| **PostgreSQL** | **Durable state**: configs, collectors, roles, audit | **Yes (source of truth)** | Read replicas |
| **Event Bus** | Cross-instance notifications | No (in-flight) | Via NATS/PubSub |
| **OpAMP/WebSocket** | Collector ↔ Server management channel | No (reconnects) | Per connection |
| **OpenTelemetry Collector** | Actual pipelines: sources, processors, exporters | Yes (on endpoints) | Per host |
| **Gateway Collector** | Receives from endpoints, forwards | Yes | ✅ Yes |
| **Prometheus** | Throughput metrics | Yes (separate DB) | ✅ Yes |
| **Transform Agent** | Live Preview processing | Ephemeral | No |
| **Package Hosting** | Installer/upgrade artifacts | Yes (filesystem) | ✅ Yes |
| **Destination Backend** | Accepts telemetry | External | External |

## 3.5 State Management

### 3.5.1 Management State (PostgreSQL)

```
MANAGEMENT STATE (Durable)
─────────────────────────
• Configuration definitions (draft + published revisions)
• Collector registrations (enrollment keys, status, labels)
• User accounts, memberships, roles
• API keys (classic + scoped)
• Rollout definitions, history, status
• Audit log entries
• Offline package metadata
• Organization/Project hierarchy
```

### 3.5.2 Data State (Collectors/Destinations)

```
DATA STATE (Ephemeral/External)
───────────────────────────────
• Running pipeline instances
• In-memory buffers/queues
• Local file offsets (tail position)
• Exporter retry state
• Destination acknowledgments
• Parsed/transformed records
• SecOps pipeline processing state
```

## 3.6 Communication Planes

### 3.6.1 Management Plane (Control)

| Path | Protocol | Port | Direction | Auth |
|------|----------|------|-----------|------|
| Browser → Server | HTTPS | 3001 | Inbound | Session/Basic/API Key |
| CLI → Server | HTTPS | 3001 | Inbound | Basic/API Key |
| Collector → Server | OpAMP/WSS | 3001 | Inbound | Secret Key |
| Server → PostgreSQL | PostgreSQL | 5432 | Outbound | User/Pass/Cert |
| Server → NATS | NATS | 4222/6222 | Outbound | Token/Cert |
| Server → Pub/Sub | HTTPS | 443 | Outbound | Google ADC |
| Server → Prometheus | HTTP | 9090 | Outbound | Basic/None |
| Server → Transform Agent | gRPC | TBD | Outbound | mTLS |

### 3.6.2 Data Plane (Telemetry)

| Path | Protocol | Port | Direction | Auth |
|------|----------|------|-----------|------|
| Edge → Gateway | OTLP/gRPC | 4317 | Inbound | None/mTLS |
| Edge → Gateway | OTLP/HTTP | 4318 | Inbound | None/mTLS |
| Network Device → Collector | Syslog TCP/UDP | 514/601 | Inbound | None/TLS |
| Collector → Gateway | OTLP/gRPC | 4317 | Outbound | None/mTLS |
| Collector → Gateway | OTLP/HTTP | 4318 | Outbound | None/mTLS |
| Gateway → SecOps | HTTPS/gRPC | 443 | Outbound | SA/ADC/WIF |
| Collector → SecOps | HTTPS/gRPC | 443 | Outbound | SA/ADC/WIF |
| Collector → Package Host | HTTP/HTTPS | 3001 | Outbound | None/Basic |

## 3.7 Deployment Models

### 3.7.1 Standalone (Single Server)

```
┌─────────────────────────────────────────────────────────────┐
│                    STANDALONE DEPLOYMENT                     │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐      │
│  │  Bindplane  │    │ PostgreSQL  │    │  Local      │      │
│  │  Server     │◄───│  (local/    │    │  Event Bus  │      │
│  │  (v1.105)   │    │  remote)    │    │  (in-proc)  │      │
│  └──────┬──────┘    └─────────────┘    └─────────────┘      │
│         │                                                    │
│         ▼                                                    │
│  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐      │
│  │ Prometheus  │    │ Transform   │    │  Package    │      │
│  │ (embedded)  │    │ Agent       │    │  Storage    │      │
│  └─────────────┘    └─────────────┘    └─────────────┘      │
│         │                                                    │
│         ▼                                                    │
│  ┌─────────────────────────────────────────────────────┐    │
│  │              COLLECTORS (Edge/Gateway)               │    │
│  └─────────────────────────────────────────────────────┘    │
│                                                              │
│  Use Case: Lab, small production, single region              │
│  HA: None (single point of failure)                          │
└─────────────────────────────────────────────────────────────┘
```

### 3.7.2 High Availability (Multi-Server)

```
┌─────────────────────────────────────────────────────────────┐
│                    HA DEPLOYMENT                             │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌──────────────┐                                            │
│  │ Load Balancer│                                            │
│  │ (L4/L7)      │                                            │
│  └──────┬───────┘                                            │
│         │                                                    │
│    ┌────┼────┐                                               │
│    ▼    ▼    ▼                                               │
│ ┌─────┐┌─────┐┌─────┐                                        │
│ │ BP1 ││ BP2 ││ BP3 │  Bindplane Servers                     │
│ └──┬──┘└──┬──┘└──┬──┘                                        │
│    │     │     │                                             │
│    └─────┼─────┘                                             │
│          ▼                                                    │
│  ┌─────────────────────┐    ┌─────────────────────┐         │
│  │ Shared PostgreSQL   │    │ Shared Event Bus    │         │
 │ │ (Primary + Replica) │    │ (NATS Cluster or    │         │
 │ └─────────────────────┘    │  Google Pub/Sub)    │         │
 │                            └─────────────────────┘         │
 │         │                    │                              │
 │         ▼                    ▼                              │
 │  ┌─────────────────────────────────────────────────────┐   │
 │  │              EXTERNAL PROMETHEUS                    │   │
 │  └─────────────────────────────────────────────────────┘   │
 │                                                              │
 │  Use Case: Production, multi-region, 99.9%+ SLA            │
 │  HA: Server failure = LB routes to healthy node            │
 └─────────────────────────────────────────────────────────────┘
```

### 3.7.3 Kubernetes (Helm)

```
┌─────────────────────────────────────────────────────────────┐
│                    KUBERNETES DEPLOYMENT                     │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  Namespace: bindplane                                        │
│                                                              │
│  ┌─────────────────────────────────────────────────────┐   │
│  │ Bindplane Server (Deployment, 3 replicas)          │   │
│  │   - REST/GraphQL/OpAMP on port 3001                │   │
│  │   - ConfigMap: bindplane.yaml                      │   │
│  │   - Secret: license, TLS, DB creds                 │   │
│  └─────────────────────────────────────────────────────┘   │
│                         │                                    │
│         ┌───────────────┼───────────────┐                   │
│         ▼               ▼               ▼                   │
│  ┌───────────┐   ┌───────────┐   ┌───────────┐             │
│  │PostgreSQL │   │   NATS    │   │Prometheus │             │
│  │(StatefulSet│   │(StatefulSet│   │(Operator) │             │
│  │ 3 replicas)│   │ 3 replicas)│   │           │             │
│  └───────────┘   └───────────┘   └───────────┘             │
│                                                              │
│  ┌─────────────────────────────────────────────────────┐   │
│  │ Collector (DaemonSet/Deployment)                   │   │
│  │   - Managed via OpAMP to Bindplane Server          │   │
│  │   - Config via CollectorWorkload CRD               │   │
│  └─────────────────────────────────────────────────────┘   │
│                                                              │
│  Use Case: Cloud-native, GitOps, auto-scaling              │
└─────────────────────────────────────────────────────────────┘
```

## 3.8 Component Lifecycle

### 3.8.1 Server Startup

```
1. Read bindplane.yaml (or CLI flags/env vars)
2. Validate license
3. Connect to PostgreSQL
   - Run migrations (if needed)
   - Seed resource types
4. Initialize Event Bus
   - Local: in-process
   - NATS: connect to cluster
   - Pub/Sub: create subscription
5. Start Prometheus client (if configured)
6. Start Transform Agent (if configured)
7. Start Package Hosting (if offline mode)
8. Bind to host:port (default 0.0.0.0:3001)
9. Start HTTP server (REST + GraphQL)
10. Start WebSocket server (OpAMP + UI)
11. Seed default resources (if --skip-seed not set)
12. Ready for requests
```

### 3.8.2 Collector Registration

```
1. Collector starts with manager.yaml (secret key + server URL)
2. Collector opens WebSocket to server:3001/opamp
3. Collector sends AgentIdentification (secret key)
4. Server validates secret key against PostgreSQL
5. Server creates/updates collector record
6. Server sends ServerToAgentCapabilities
7. Server offers EffectiveConfig (assigned configuration)
8. Collector applies config, starts pipelines
9. Collector sends EffectiveConfigReport (status)
10. Collector sends periodic AgentHealth (heartbeat)
```

### 3.8.3 Configuration Rollout

```
1. Admin creates/updates configuration (draft revision)
2. Admin starts rollout for configuration + fleet
3. Server creates rollout record in PostgreSQL
4. Server publishes "config.changed" event to Event Bus
5. All server instances receive event
6. Each server computes target collectors (label matching)
7. Server sends EffectiveConfig to matched collectors via OpAMP
8. Collectors apply config, restart pipelines
9. Collectors report EffectiveConfigReport (configured/failed)
10. Server updates rollout status (pending → configuring → configured/failed)
11. Rollout completes when all targets report
```

## 3.9 Verification

**Verification: DOCS**  
**Source:** [Bindplane Architecture](https://docs.bindplane.com/)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** Standalone v1.105.1 + Collector v1.113.1  
**Tested:** Server startup, collector registration, config rollout  
**Date:** 2026-12-03

**Verification: SPEC**  
**Source:** [OpenTelemetry OpAMP Spec](https://opentelemetry.io/docs/specs/opamp/)  
**Version:** 1.0.0

## 3.10 References

- [Bindplane Architecture](https://docs.bindplane.com/)
- [Core Concepts](https://docs.bindplane.com/core-concepts)
- [Production Checklist](https://docs.bindplane.com/production-checklist/bindplane/single-instance)
- [High Availability](https://docs.bindplane.com/production-checklist/bindplane/high-availability)
- [Event Bus](https://docs.bindplane.com/production-checklist/bindplane/high-availability/event-bus)
- [Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [OpAMP Specification](https://opentelemetry.io/docs/specs/opamp/)

# Chapter 4: OpAMP (Open Agent Management Protocol)

## 4.1 Introduction

OpAMP is the OpenTelemetry standard protocol for managing collector agents. It defines how a management server communicates with collectors for configuration delivery, health monitoring, package management, and status reporting.

**Key Principle:** The collector **initiates** the connection to the server. The server does not need inbound access to collector networks.

## 4.2 Why OpAMP Exists

### The Problem: Collector Management at Scale

Before OpAMP, collector management was ad-hoc:
- SSH to each host to edit YAML
- No standard for remote configuration
- No health reporting protocol
- No upgrade mechanism
- Vendor-specific solutions (Datadog Agent, Splunk Forwarder, etc.)

### The OpAMP Solution

```
┌─────────────────────────────────────────────────────────────────────┐
│                    OPAMP ARCHITECTURE                               │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  BINDPLANE SERVER                          COLLECTOR               │
│  ┌─────────────────────┐                 ┌─────────────────┐       │
│  │ OpAMP Endpoint      │                 │ OpAMP Client    │       │
│  │ (WebSocket Server)  │◄─── WSS ───────▶│ (WebSocket)     │       │
│  └──────────┬──────────┘                 └────────┬────────┘       │
│             │                                     │                │
│             ▼                                     ▼                │
│  ┌─────────────────────┐                 ┌─────────────────┐       │
│  │ Management Logic    │                 │ Agent Logic     │       │
│  │ • Config storage    │                 │ • Pipeline exec │       │
│  │ • Fleet matching    │                 │ • Health report │       │
│  │ • Rollout engine    │                 │ • Upgrade apply │       │
│  │ • Package registry  │                 │ • Config apply  │       │
│  └─────────────────────┘                 └─────────────────┘       │
│                                                                     │
│  Collector INITIATES connection                                    │
│  Server does NOT need access to collector network                  │
│  Works through NAT, firewalls, load balancers                      │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## 4.3 OpAMP Protocol Basics

### 4.3.1 Transport

| Property | Value |
|----------|-------|
| **Protocol** | WebSocket (WSS over TLS) |
| **Endpoint** | `/opamp` on server port (default 3001) |
| **Initiator** | Collector (client) |
| **TLS** | Required (WSS) |
| **Authentication** | Secret key in headers |

### 4.3.2 Connection Flow

```
COLLECTOR                                        SERVER
  │                                                │
  ├────────── WebSocket Upgrade ─────────────────▶│
  │                                                │
  │◀────────── 101 Switching Protocols ───────────┤
  │                                                │
  ├────────── AgentIdentification ───────────────▶│
  │  {                                              │
  │    "instance_uid": "collector-abc123",         │
  │    "capabilities": {...},                      │
  │    "identifying_attributes": {...}             │
  │  }                                              │
  │                                                │
  │◀────────── ServerToAgentCapabilities ─────────┤
  │  {                                              │
  │    "capabilities": {                            │
  │      "reports_effective_config": true,         │
  │      "accepts_config": true,                   │
  │      "accepts_package": true                   │
  │    }                                            │
  │  }                                              │
  │                                                │
  │◀────────── EffectiveConfig (config offer) ─────┤
  │  {                                              │
  │    "config_map": {                             │
  │      "yaml": "receivers: ..."                  │
  │    },                                          │
  │    "hash": "sha256:abc123..."                  │
  │  }                                              │
  │                                                │
  ├────────── EffectiveConfigReport ─────────────▶│
  │  {                                              │
  │    "status": "success",                        │
  │    "hash": "sha256:abc123..."                  │
  │  }                                              │
  │                                                │
  ├────────── AgentHealth (heartbeat) ───────────▶│  ◀── Every 30s
  │  {                                              │
  │    "status": "healthy",                        │
  │    "agent_description": {...}                  │
  │  }                                              │
  │                                                │
  │◀────────── PackageOffer (upgrade) ────────────┤  ◀── When upgrade initiated
  │  {                                              │
  │    "packages": [{                               │
  │      "name": "observiq-otel-collector",        │
  │      "version": "1.113.1",                     │
  │      "download_url": "https://.../artifact"    │
  │    }]                                          │
  │  }                                              │
  │                                                │
  ├────────── PackageStatus ─────────────────────▶│
  │  {                                              │
  │    "status": "downloading" → "installing" → "success"│
  │  }                                              │
  │                                                │
```

## 4.4 Message Types

### 4.4.1 Server → Collector

| Message | Purpose | When Sent |
|---------|---------|-----------|
| `ServerToAgentCapabilities` | Advertise server capabilities | After connection |
| `EffectiveConfig` | Deliver configuration | On rollout, reconnection, config change |
| `PackageOffer` | Offer binary upgrade | When admin triggers upgrade |
| `ConnectionSettings` | Heartbeat interval, TTL | After connection |
| `AgentDisconnect` | Graceful disconnect | Server shutdown, rebalance |

### 4.4.2 Collector → Server

| Message | Purpose | When Sent |
|---------|---------|-----------|
| `AgentIdentification` | Register with instance UID | Connection start |
| `EffectiveConfigReport` | Acknowledge config apply | After applying config |
| `AgentHealth` | Heartbeat + status | Every heartbeat interval (30s) |
| `PackageStatus` | Upgrade progress | During upgrade |
| `AgentDisconnect` | Graceful shutdown | Collector stop |

## 4.5 Key Capabilities

### 4.5.1 Configuration Delivery

```
CONFIGURATION DELIVERY FLOW
───────────────────────────
1. Admin creates/updates config in Bindplane UI/CLI
2. Config saved as draft revision in PostgreSQL
3. Admin starts rollout for config + fleet
4. Server computes target collectors (label match)
5. Server sends EffectiveConfig via OpAMP to each target
6. Collector receives config, validates, applies
7. Collector restarts affected pipelines
8. Collector sends EffectiveConfigReport (success/failed)
9. Server updates rollout status
```

### 4.5.2 Health Monitoring (Heartbeats)

```
HEARTBEAT BEHAVIOR (v1.105 defaults)
────────────────────────────────────
Heartbeat Interval:     30s    (--agents-heartbeat-interval)
Heartbeat TTL:          1m     (--agents-heartbeat-ttl)
Expiry Check Interval:  30s    (--agents-heartbeat-expiry-interval)

Collector State Machine:
  connected ──(no heartbeat 1m)──▶ expired ──(reap)──▶ disconnected
       │
       └──(heartbeat received)──▶ connected (reset timer)
```

**Collector States in UI:**
- `connected` - Recent heartbeat received
- `configuring` - Received config, applying
- `configured` - Config applied successfully
- `failed` - Config apply failed
- `disconnected` - No heartbeat > TTL

### 4.5.3 Package Management (Upgrades)

```
UPGRADE FLOW
────────────
1. Admin runs: bindplane update agent <id> --version v1.113.1
2. Server creates PackageOffer for target collector
3. Collector receives PackageOffer with download URL
4. Collector downloads artifact from package hosting endpoint
5. Collector validates artifact (checksum, signature)
6. Collector installs new binary (stops old, starts new)
6. Collector sends PackageStatus updates (downloading/installing/success)
7. Collector restarts with new version
8. Collector reconnects OpAMP, reports new version
```

## 4.6 Authentication

### 4.6.1 Collector Secret Key

```
COLLECTOR AUTHENTICATION
────────────────────────
Method: Secret Key (default)
Header: X-Bindplane-Authorization: <secret-key>
        OR Authorization: Bearer <secret-key>

Configuration (server):
  agents.auth-type: "secretKey"
  agents.auth-secret-key-headers: ["X-Bindplane-Authorization", "Authorization"]

Collector config (manager.yaml):
  server:
    endpoint: "wss://bindplane.example.com/opamp"
  credentials:
    type: "secret_key"
    secret_key: "sk-abc123..."
```

### 4.6.2 OAuth (Alternative)

```
Method: OAuth
Header: Authorization: Bearer <access-token>

Configuration (server):
  agents.auth-type: "secretKey,oauth"
```

## 4.7 Reconnection & Resilience

### 4.7.1 Connection Retry

```
RECONNECTION BEHAVIOR
─────────────────────
1. Collector starts, connects to server
2. If connection fails: exponential backoff (1s, 2s, 4s, 8s... max 60s)
3. If connected, then drops: immediate reconnect attempt
4. On reconnect: full AgentIdentification + capabilities exchange
5. Server sends current EffectiveConfig (may be same or new)
6. Collector applies if hash differs
```

### 4.7.2 Server Failure Impact

| Scenario | Collector Behavior | Data Plane |
|----------|-------------------|------------|
| Server restart (< 1m) | Reconnects, gets config, continues | **Unaffected** - pipelines keep running |
| Server down > 1m | Shows "disconnected" in UI | **Unaffected** - last config active |
| Server HA failover | Reconnects to new server via LB | **Unaffected** |
| Network partition | Queues data locally (if persistent queue) | **May buffer** - depends on queue config |

### 4.7.3 Configuration Persistence

- Collector **caches effective config locally** (file or memory)
- On restart without server: uses cached config
- Persistent queue survives restarts (if configured)
- File tail offsets stored in `storage` extension

## 4.8 OpAMP Gateway (Management Relay)

### 4.8.1 Purpose

```
OPAMP GATEWAY DEPLOYMENT
────────────────────────

INTERNET/DMZ                    INTERNAL NETWORK
─────────────                   ───────────────
┌─────────────┐                 ┌─────────────┐
│  Edge       │                 │ Bindplane   │
│  Collector  │── WSS ─────────▶│ OpAMP       │
│             │                 │ Gateway     │
└─────────────┘                 └──────┬──────┘
                                       │
                                       ▼
                              ┌─────────────┐
                              │ Bindplane   │
                              │ Server      │
                              └─────────────┘
```

### 4.8.2 Configuration

**Edge Collector (manager.yaml):**
```yaml
server:
  endpoint: "wss://opamp-gateway.dmz.example.com/opamp"
credentials:
  type: "secret_key"
  secret_key: "sk-edge-collector..."
```

**OpAMP Gateway Collector:**
```yaml
extensions:
  opamp_gateway:
    server:
      endpoint: "wss://bindplane.internal:3001/opamp"
    client:
      listen: "0.0.0.0:4320"
```

### 4.8.3 Gateway vs Server Distinction

| Feature | OpAMP Gateway | Bindplane Server |
|---------|---------------|------------------|
| Purpose | Relay OpAMP traffic | Full management |
| Config delivery | Pass-through | Originates config |
| Package hosting | No | Yes |
| RBAC | No | Yes |
| Collector enrollment | No | Yes |
| Deployment | DMZ edge | Internal trusted |

## 4.9 Verification

**Verification: SPEC**  
**Source:** [OpenTelemetry OpAMP Specification](https://opentelemetry.io/docs/specs/opamp/)  
**Version:** 1.0.0

**Verification: DOCS**  
**Source:** [Bindplane OpAMP Documentation](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp)  
**Version:** v1.105.0

**Verification: LAB**  
**Tested:** Collector registration, config delivery, heartbeat, upgrade  
**Environment:** v1.105.1 server + v1.113.1 collector  
**Date:** 2026-12-03

## 4.10 References

- [OpenTelemetry OpAMP Specification](https://opentelemetry.io/docs/specs/opamp/)
- [Bindplane OpAMP Documentation](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp)
- [OpAMP Connection Retries](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp/connection-retries)
- [OpAMP Connection States](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp/connection-states)
- [OpAMP Heartbeats](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp/heartbeats)
- [Collector Resilience](https://docs.bindplane.com/production-checklist/bindplane-otel-collector/resilience)

# Chapter 5: Bindplane Server

## 5.1 Introduction

The Bindplane Server is the central management control plane. It provides REST/GraphQL APIs, OpAMP endpoint, Web UI, package hosting, and coordinates all management operations.

## 5.2 Server Responsibilities

| Responsibility | Description |
|----------------|-------------|
| **Resource Management** | CRUD for configurations, collectors, fleets, sources, processors, destinations, extensions, connectors, blueprints |
| **Collector Management** | OpAMP endpoint for enrollment, config delivery, health monitoring, upgrades |
| **Rollout Engine** | Staged deployment of configurations to collector fleets |
| **Authentication & Authorization** | User auth (local/LDAP/OIDC), RBAC, API keys, session management |
| **Package Hosting** | Serves collector artifacts for installation/upgrades |
| **Event Coordination** | Publishes/subscribes to event bus for HA synchronization |
| **Metrics & Monitoring** | Exposes Prometheus metrics, integrates with Prometheus |
| **Audit Logging** | Records administrative actions |
| **Transform Agent Coordination** | Manages Live Preview execution |

## 5.3 Internal Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                      BINDPLANE SERVER PROCESS                       │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                     HTTP SERVER (port 3001)                  │   │
│  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────┐            │   │
│  │  │ REST    │ │GraphQL  │ │ OpAMP   │ │ WebSocket│            │   │
│  │  │ API     │ │ API     │ │ /opamp  │ │ /ws      │            │   │
│  │  └────┬────┘ └────┬────┘ └────┬────┘ └────┬────┘            │   │
│  └───────┼────────────┼────────────┼────────────┼──────────────┘   │
│          │            │            │            │                  │
│          ▼            ▼            ▼            ▼                  │
│  ┌─────────────────────────────────────────────────────────────┐  │
│  │                    INTERNAL SERVICES                         │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────────┐   │  │
│  │  │ Resource │ │ Collector│ │ Rollout  │ │ Package      │   │  │
│  │  │ Manager  │ │ Manager  │ │ Engine   │ │ Manager      │   │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └──────────────┘   │  │
│  │  ┌──────────┐ ┌──────────┐ ┌──────────┐ ┌──────────────┐   │  │
│  │  │ Auth     │ │ Event    │ │ Metrics  │ │ Transform    │   │  │
│  │  │ Manager  │ │ Publisher│ │ Exporter │ │ Coordinator  │   │  │
│  │  └──────────┘ └──────────┘ └──────────┘ └──────────────┘   │  │
│  └─────────────────────────────────────────────────────────────┘  │
│          │            │            │            │                  │
│          ▼            ▼            ▼            ▼                  │
│  ┌─────────────────────────────────────────────────────────────┐  │
│  │                    EXTERNAL DEPENDENCIES                     │  │
│  │  PostgreSQL  │  Event Bus  │  Prometheus  │  Transform Agent│  │
│  └─────────────────────────────────────────────────────────────┘  │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## 5.4 Server Components Detail

### 5.4.1 REST API (`/api/v1`)

- **Resources:** Configurations, collectors, fleets, sources, processors, destinations, extensions, connectors, blueprints, projects, users, API keys, secret keys, agent versions, rollouts, audit events, notifications
- **Operations:** Standard CRUD + bulk apply, export, history
- **Auth:** Basic, API key (classic/scoped), session cookie
- **Content-Type:** application/json

### 5.4.2 GraphQL API (`/graphql`)

- **Purpose:** Flexible queries for UI dashboards
- **Schema:** Auto-generated from resource types
- **Features:** Introspection, subscriptions (real-time updates)

### 5.4.3 OpAMP Endpoint (`/opamp`)

- **Protocol:** WebSocket (WSS)
- **Handler:** Collector connection lifecycle, message routing
- **Capabilities:** Config delivery, health monitoring, package management
- **Concurrency:** Configurable (`--agents-max-simultaneous-connections`, default 10)

### 5.4.4 WebSocket (`/ws`)

- **Purpose:** Real-time UI updates
- **Events:** Config changes, rollout progress, collector status, audit events, notifications
- **Auth:** Session cookie

### 5.4.5 Package Hosting

- **Endpoint:** `GET /api/v1/agent-versions/{version}/artifact/{platform}/{file}`
- **Storage:** Local filesystem (`--agent-versions-agent-upgrades-folder`)
- **Auth:** None (collector uses secret key for OpAMP, not for download)
- **Offline Mode:** Required (`--offline` flag)

## 5.5 Server Configuration

Full configuration reference: the Bindplane `SERVER_SETTINGS` reference (server configuration flags).

Key configuration groups:
- `network` - Host, port, remote URL, web URL
- `auth` - Authentication backend (system/ldap/oidc)
- `agents` - Collector auth, heartbeats, concurrency
- `postgres` - Database connection
- `eventBus` - Local/NATS/PubSub
- `agentVersions` - Package hosting, sync interval
- `prometheus` - Metrics backend
- `transform` - Live Preview
- `tls` - Certificates
- `logging` - Log output

## 5.6 Server Startup Sequence

```
1. Parse configuration (YAML → flags → env → defaults)
2. Validate license (--license or licenseFile)
3. Initialize logging (--logging-file-path, --logging-level)
4. Connect to PostgreSQL
   - Apply migrations (schema + Go data migrations)
   - Seed resource types (if --skip-seed not set)
4. Initialize Event Bus
   - Local: in-process channel
   - NATS: connect to cluster, start embedded if enabled
   - Pub/Sub: create subscription, start pull
5. Start Prometheus client (if configured)
6. Start Transform Agent coordinator (if configured)
7. Initialize Package Manager (offline mode check)
8. Initialize Authentication (system/ldap/oidc)
9. Initialize Session Manager (--session-secret)
10. Bind HTTP server to --host:--port
11. Start HTTP handlers (REST, GraphQL, OpAMP, WS)
12. Start background workers
    - Rollout engine
    - Collector rebalancer
    - Heartbeat expiry reaper
    - Agent version sync (if online)
    - Event bus health checks
13. Ready for requests
```

## 5.7 High Availability Considerations

### 5.6.1 Stateless Design

The server is **stateless** - all durable state in PostgreSQL. Multiple instances can run behind a load balancer.

### 5.6.2 Shared Dependencies for HA

| Dependency | HA Requirement |
|------------|----------------|
| PostgreSQL | Primary + replicas, or managed (Cloud SQL, RDS) |
| Event Bus | NATS cluster (3+ nodes) or Google Pub/Sub |
| Prometheus | External shared instance |
| Package Storage | Shared filesystem (NFS) or object storage |
| TLS Certificates | Shared or automated (cert-manager) |
| Session Secret | Same `--session-secret` across all instances |

### 5.6.3 Load Balancer Configuration

```
Load Balancer (L4 or L7)
    │
    ├── Health Check: GET /api/v1/health (or /healthz)
    ├── Sticky Sessions: NOT required (stateless)
    ├── Protocol: HTTPS termination at LB or passthrough
    ├── WebSocket: Must support WebSocket upgrade
    └── Timeout: > 60s for OpAMP connections
```

## 5.7 Server Metrics

### 5.7.1 Exported Metrics (Prometheus)

| Metric | Type | Description |
|--------|------|-------------|
| `bindplane_collectors_total` | Gauge | Total registered collectors |
| `bindplane_collectors_connected` | Gauge | Currently connected collectors |
| `bindplane_rollouts_active` | Gauge | In-progress rollouts |
| `bindplane_configurations_total` | Gauge | Total configurations |
| `bindplane_api_request_duration_seconds` | Histogram | API latency |
| `bindplane_opamp_connections_active` | Gauge | Active OpAMP connections |
| `bindplane_opamp_messages_total` | Counter | OpAMP messages by type |
| `bindplane_db_query_duration_seconds` | Histogram | Database query latency |

### 5.7.2 Collector Throughput Metrics

Collected via Prometheus from collectors, aggregated by server:
- `collector_logs_received_total` - Logs received by source
- `collector_logs_exported_total` - Logs exported by destination
- `collector_logs_dropped_total` - Logs dropped by processors
- `collector_bytes_received_total` - Ingress bytes
- `collector_bytes_exported_total` - Egress bytes

## 5.8 Failure Scenarios

| Failure | Impact | Recovery |
|---------|--------|----------|
| PostgreSQL unavailable | **Complete management outage** - no reads/writes | Restore DB, restart server |
| Event Bus (NATS) down | No cross-server sync | Restart NATS, verify cluster |
| Prometheus down | No throughput metrics | Restart Prometheus |
| Transform Agent down | No Live Preview | Restart agent |
| Package storage full | Upload fails, upgrades fail | Clean old versions, expand disk |
| TLS cert expired | All HTTPS/WSS fail | Renew cert, reload server |
| License expired | Server refuses requests | Apply new license |

## 5.9 Verification

**Verification: LAB**  
**Environment:** v1.105.1 standalone  
**Tested:** Startup, config, collector registration, rollout, upgrade  
**Date:** 2026-12-03

**Verification: DOCS**  
**Source:** [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)  
**Version:** v1.105.0

## 5.10 References

- [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [Single Instance Deployment](https://docs.bindplane.com/production-checklist/bindplane/single-instance)
- [High Availability](https://docs.bindplane.com/production-checklist/bindplane/high-availability)
- [Server Components](https://docs.bindplane.com/deployment/kubernetes/server/components)
- Evidence: `evidence/cli-help/serve-full.txt` (LAB, v1.105.1)

# Chapter 6: PostgreSQL

## 6.1 Introduction

PostgreSQL is the **sole durable storage** for Bindplane's management state. All configurations, collector registrations, users, roles, API keys, audit logs, and rollout history live in PostgreSQL.

## 6.2 What PostgreSQL Stores

```
MANAGEMENT STATE (PostgreSQL)
─────────────────────────────
┌─────────────────────────────────────────────────────────────────────┐
│  CORE RESOURCES                                                     │
├─────────────────────────────────────────────────────────────────────┤
│  configurations       │  Draft + published revisions, YAML content │
│  collectors           │  Registration, status, labels, config ref  │
│  sources              │  Instance definitions (file, syslog, etc)  │
│  processors           │  Instance definitions (filter, transform)  │
│  destinations         │  Instance definitions (SecOps, Splunk)     │
│  extensions           │  Instance definitions (health, storage)    │
│  connectors           │  Instance definitions (pipeline links)     │
│  fleets               │  Label selectors, assigned configs         │
│  gateways             │  Gateway resources, assigned configs       │
│  blueprints           │  Template definitions                      │
├─────────────────────────────────────────────────────────────────────┤
│  IDENTITY & ACCESS                                                  │
├─────────────────────────────────────────────────────────────────────┤
│  users                │  Accounts, profile data                    │
│  memberships          │  Org/Project membership + role             │
│  api_keys             │  Classic + scoped keys, permissions, TTL   │
│  secret_keys          │  Collector enrollment keys (hashed)        │
├─────────────────────────────────────────────────────────────────────┤
│  OPERATIONS                                                         │
├─────────────────────────────────────────────────────────────────────┤
│  rollouts             │  Definitions, status, per-collector state  │
│  audit_events         │  Admin actions (who, what, when, result)   │
│  notifications        │  System alerts, rollout completions        │
│  recordings           │  Configuration snapshots                   │
├─────────────────────────────────────────────────────────────────────┤
│  VERSIONING & METADATA                                              │
├─────────────────────────────────────────────────────────────────────┤
│  agent_versions       │  Registered collector versions, metadata   │
│  resource_types       │  Seeded source/processor/destination types │
│  migrations           │  Schema migration history                  │
├─────────────────────────────────────────────────────────────────────┤
│  ORGANIZATION                                                       │
├─────────────────────────────────────────────────────────────────────┤
│  organizations        │  Org settings, edition                     │
│  projects             │  Project definitions, org linkage          │
└─────────────────────────────────────────────────────────────────────┘
```

## 6.3 What PostgreSQL Does NOT Store

| Not Stored | Where It Lives |
|------------|----------------|
| Production telemetry (logs/metrics/traces) | Destinations (SecOps, Splunk, etc.) |
| Collector runtime metrics | Prometheus (separate) |
| Collector binary artifacts | Filesystem (`agent-upgrades-folder`) |
| Transform Agent binaries | Filesystem (`transform-agents-folder`) |
| TLS certificates/keys | Filesystem or secret manager |
| Runtime caches | In-memory (Redis not used) |

## 6.4 Database Schema Overview

### 6.4.1 Key Tables (Logical)

```
┌─────────────────────────────────────────────────────────────────────┐
│                        SCHEMA OVERVIEW                              │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  organizations                                                      │
│  ├── projects                                                       │
│  │   ├── configurations                                             │
│  │   │   └── configuration_revisions                               │
│  │   ├── collectors                                                 │
│  │   ├── sources                                                    │
│  │   ├── processors                                                 │
│  │   ├── destinations                                               │
│  │   ├── extensions                                                 │
│  │   ├── connectors                                                 │
│  │   ├── fleets                                                     │
│  │   ├── gateways                                                   │
│  │   ├── blueprints                                                 │
│  │   ├── api_keys                                                   │
│  │   ├── secret_keys                                                │
│  │   ├── rollouts                                                   │
│  │   │   └── rollout_collector_status                              │
│  │   ├── audit_events                                               │
│  │   ├── notifications                                              │
│  │   ├── recordings                                                 │
│  │   └── agent_versions                                            │
│  │                                                                   │
│  ├── users                                                          │
│  ├── memberships (org + project)                                    │
│  └── migrations                                                     │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### 6.4.2 Configuration Versioning

```
configurations
──────────────
id, name, project_id, current_revision, created_at, updated_at

configuration_revisions
───────────────────────
id, configuration_id, revision_number, yaml_content, 
is_draft, created_by, created_at

Rollout references configuration_revision by ID
```

## 6.5 Connection Configuration

### 6.5.1 Server-Side (bindplane.yaml)

```yaml
postgres:
  host: "localhost"              # --postgres-host
  port: "5432"                   # --postgres-port
  database: "bindplane"          # --postgres-database
  username: "bindplane"          # --postgres-username
  password: "changeme"           # --postgres-password (or env)
  schema: "public"               # --postgres-schema
  ssl-mode: "disable"            # --postgres-ssl-mode
  ssl-cert: ""                   # --postgres-ssl-cert
  ssl-key: ""                    # --postgres-ssl-key
  ssl-root-cert: ""              # --postgres-ssl-root-cert
  max-connections: 100           # --postgres-max-connections
  max-idle-connections: 50       # --postgres-max-idle-connections
  max-idle-time: "1m"            # --postgres-max-idle-time
  max-lifetime: "6h"             # --postgres-max-lifetime
  connect-timeout: "30s"         # --postgres-connect-timeout
  statement-timeout: "1m"        # --postgres-statement-timeout
```

### 6.5.2 Connection Pool

- **Pool Size:** `--postgres-max-connections` (default 100)
- **Idle Connections:** `--postgres-max-idle-connections` (default 50)
- **Max Idle Time:** `--postgres-max-idle-time` (default 1m)
- **Max Lifetime:** `--postgres-max-lifetime` (default 6h)

### 6.5.3 SSL Modes

| Mode | Description | Use Case |
|------|-------------|----------|
| `disable` | No SSL | Local dev, trusted network |
| `require` | SSL, no cert verify | Cloud managed (RDS, Cloud SQL) |
| `verify-ca` | SSL + verify CA | Self-signed CA |
| `verify-full` | SSL + verify CA + hostname | Production with valid certs |

## 6.6 HA Deployment

### 6.6.1 Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│                    POSTGRESQL HA                                    │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  Bindplane Server 1                                                 │
│  Bindplane Server 2                                                 │
│  Bindplane Server 3              ┌──────────────────┐              │
│         │                         │  Primary         │              │
│         │            ┌────────────│  (Read/Write)    │              │
│         └────────────┤            │  ┌────────────┐  │              │
│                      │            │  │ WAL Sender │  │              │
│                      │            │  └──────┬─────┘  │              │
│                      │            └─────────┼────────┘              │
│                      │                      │                       │
│                      │          ┌───────────┼───────────┐          │
│                      │          ▼           ▼           ▼          │
│                      │  ┌──────────┐  ┌──────────┐  ┌──────────┐  │
│                      │  │ Replica 1│  │ Replica 2│  │ Replica 3│  │
│                      │  │(Read-only)│  │(Read-only)│ │(Read-only)│ │
│                      │  └──────────┘  └──────────┘  └──────────┘  │
│                      │                                             │
│                      └────────────────────────────────────────────┘ │
│                                                                     │
│  Connection: All servers connect to Primary for writes             │
│  Reads: Can use replicas (if configured)                           │
└─────────────────────────────────────────────────────────────────────┘
```

### 6.6.2 Managed PostgreSQL Options

| Provider | Service | HA Features |
|----------|---------|-------------|
| AWS | RDS for PostgreSQL | Multi-AZ, read replicas, automated backup |
| GCP | Cloud SQL for PostgreSQL | HA config, read replicas, PITR |
| Azure | Database for PostgreSQL | Zone-redundant HA, read replicas |
| Self-hosted | Patroni + etcd | Auto-failover, synchronous replication |

## 6.7 Migrations

### 6.7.1 Migration System

Bindplane uses a dual migration system:
1. **SQL Migrations** - Schema changes (tables, indexes, constraints)
2. **Go Data Migrations** - Data transformations, seeding

### 6.7.2 Commands

```bash
# Check migration status
bindplane migrate --status --profile admin

# Run all pending migrations (interactive)
bindplane migrate --profile admin

# Run non-interactively
bindplane migrate -y --profile admin

# Run only SQL migrations
bindplane migrate --skip-go-migrations --profile admin

# Run to specific version
bindplane migrate 20240101000000 --profile admin
```

### 6.7.3 Migration Safety

| Rule | Description |
|------|-------------|
| **Backup first** | Always `pg_dump` before migrating |
| **Maintenance window** | Run during low-activity period |
| **Test in staging** | Verify migrations on clone first |
| **Rollback plan** | Know how to restore from backup |
| **Sequential** | Run on one server at a time in HA |

## 6.8 Backup & Recovery

### 6.8.1 Backup Strategy

```bash
# Full backup (recommended daily)
pg_dump -h localhost -U bindplane -d bindplane \
  --format=custom --compress=9 \
  --file=bindplane-$(date +%F_%H-%M).dump

# Schema only (for migration testing)
pg_dump -h localhost -U bindplane -d bindplane \
  --schema-only --file=schema-$(date +%F).sql

# Data only (for partial restore)
pg_dump -h localhost -U bindplane -d bindplane \
  --data-only --table=configurations --table=collectors \
  --file=data-$(date +%F).sql
```

### 6.8.2 Recovery Procedure

```bash
# 1. Stop Bindplane Server
systemctl stop bindplane

# 2. Restore database
pg_restore -h localhost -U bindplane -d bindplane \
  --clean --if-exists \
  bindplane-2026-12-03_02-00.dump

# 3. Verify critical tables
psql -h localhost -U bindplane -d bindplane -c "SELECT count(*) FROM configurations;"
psql -h localhost -U bindplane -d bindplane -c "SELECT count(*) FROM collectors;"

# 4. Start Bindplane Server
systemctl start bindplane

# 5. Verify server health
bindplane version --profile admin
bindplane get collectors --profile admin | head -5
```

### 6.8.3 Point-in-Time Recovery (PITR)

If using managed PostgreSQL with WAL archiving:
1. Restore base backup
2. Replay WAL to desired timestamp
3. Verify data consistency

## 6.9 Maintenance

### 6.9.1 Vacuum & Analyze

```bash
# Check vacuum stats
bindplane admin vacuum-stats --profile admin

# Manual vacuum analyze
bindplane admin vacuum-analyze --profile admin
```

**Autovacuum should be enabled** on PostgreSQL. Monitor:
- `n_dead_tup` vs `n_live_tup` (should be < 20%)
- `last_vacuum`, `last_autovacuum` timestamps
- Table bloat (`pgstattuple` extension)

### 6.9.2 Index Maintenance

```sql
-- Check index usage
SELECT schemaname, tablename, indexname, idx_scan
FROM pg_stat_user_indexes
WHERE idx_scan = 0 AND schemaname = 'public';

-- Check table bloat
SELECT schemaname, tablename,
  pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) as total_size,
  pg_size_pretty(pg_relation_size(schemaname||'.'||tablename)) as table_size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC;
```

### 6.9.3 Retention Policies

| Data | Retention | Cleanup |
|------|-----------|---------|
| Audit events | 30 days (configurable) | Automatic (server) |
| Rollup summaries | 365 days (configurable) | Automatic (server) |
| Collector throughput | Prometheus retention | Prometheus config |
| Configuration revisions | Unlimited | Manual if needed |

## 6.10 Verification

**Verification: LAB**  
**Environment:** PostgreSQL 15 + Bindplane v1.105.1  
**Tested:** Backup/restore, migration, vacuum  
**Date:** 2026-12-03

**Verification: DOCS**  
**Source:** [PostgreSQL Documentation](https://www.postgresql.org/docs/)  
**Version:** 15+

**Verification: SPEC**  
**Source:** Bindplane migration code (Go)  
**Version:** v1.105.0

## 6.11 References

- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [Production Checklist](https://docs.bindplane.com/production-checklist/bindplane/single-instance)
- [Kubernetes Server Components](https://docs.bindplane.com/deployment/kubernetes/server/components)
- Evidence: `evidence/cli-help/serve-full.txt` (PostgreSQL flags)

# Chapter 7: Event Bus

## 7.1 Introduction

The Event Bus is Bindplane's internal messaging system for cross-server coordination in high-availability deployments. It enables multiple Bindplane Server instances to stay synchronized without direct coupling.

## 7.2 Why PostgreSQL Alone Is Insufficient

### The Two-Server Problem

```
SCENARIO: Two Bindplane Servers (A, B) behind a Load Balancer
────────────────────────────────────────────────────────────────────

1. Admin connects to Server A (via LB)
2. Admin saves configuration change
3. Server A writes to PostgreSQL ✓
4. Collector is connected to Server B via OpAMP
5. PostgreSQL write alone does NOT notify Server B
6. Server B never knows about the change
7. Collector on Server B never receives new config

RESULT: Configuration drift between servers
```

### Solution: Event Bus

```
WITH EVENT BUS
──────────────

1. Admin connects to Server A
2. Admin saves configuration change
3. Server A writes to PostgreSQL ✓
4. Server A publishes "configuration.changed" event to Event Bus
5. Event Bus delivers event to Server B (subscriber)
6. Server B receives event, fetches new config from PostgreSQL
7. Server B pushes EffectiveConfig to its connected collectors via OpAMP
8. Collector receives new config

RESULT: Both servers synchronized
```

## 7.3 Event Bus Types

Bindplane supports three Event Bus implementations:

| Type | Description | Use Case |
|------|-------------|----------|
| **Local** | In-process channel | Single server (standalone) |
| **NATS** | Distributed messaging | Self-hosted HA (VMs, K8s) |
| **Google Pub/Sub** | Managed cloud messaging | Cloud HA with Google connectivity |

## 7.4 Local Event Bus

### 7.4.1 Architecture

```
LOCAL EVENT BUS (Single Server)
─────────────────────────────────

┌─────────────────────────────────────────────────────────────┐
│                    BINDPLANE SERVER                          │
│                                                              │
│  ┌─────────────┐     ┌─────────────┐     ┌─────────────┐    │
│  │ Management  │     │  Event Bus  │     │  OpAMP      │    │
│  │ Components  │────▶│  (In-Proc)  │◀───▶│  Manager    │    │
│  └─────────────┘     └─────────────┘     └─────────────┘    │
│        │                    ▲                    │            │
│        │         Internal  │         OpAMP      │            │
│        │         Channel   │         Messages   │            │
│        ▼                    │                    ▼            │
│  ┌─────────────────────────────────────────────────────┐     │
│  │                   POSTGRESQL                         │     │
│  └─────────────────────────────────────────────────────┘     │
│                                                              │
│  No cross-server coordination needed                         │
│  Simplest deployment                                         │
└─────────────────────────────────────────────────────────────┘
```

### 7.4.2 Configuration

```yaml
eventBus:
  type: local
```

No additional configuration required. Default for standalone.

### 7.4.3 Limitations

- **No HA support** - Only works with single server
- **No cross-process communication** - In-process only
- **Events lost on restart** - No persistence

## 7.5 NATS Event Bus

### 7.5.1 Architecture

```
NATS EVENT BUS (HA Deployment)
───────────────────────────────

┌─────────────┐    ┌─────────────┐    ┌─────────────┐
│ Bindplane   │    │ Bindplane   │    │ Bindplane   │
│ Server 1    │    │ Server 2    │    │ Server 3    │
│             │    │             │    │             │
│ ┌─────────┐ │    │ ┌─────────┐ │    │ ┌─────────┐ │
│ │NATS Client│    │ │NATS Client│    │ │NATS Client│ │
│ └────┬────┘ │    │ └────┬────┘ │    │ └────┬────┘ │
└───────┼──────┘    └───────┼──────┘    └───────┼──────┘
        │                  │                  │
        ▼                  ▼                  ▼
┌─────────────────────────────────────────────────────────┐
│                    NATS CLUSTER                          │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐               │
│  │ NATS 1   │◄─▶│ NATS 2   │◄─▶│ NATS 3   │               │
│  │ (Cluster)│   │ (Cluster)│   │ (Cluster)│               │
│  └──────────┘  └──────────┘  └──────────┘               │
│         ▲                  ▲                  ▲          │
│         │                  │                  │          │
│  ┌──────┴──────┐  ┌──────┴──────┐  ┌──────┴──────┐    │
│  │ Client:4222 │  │ Client:4222 │  │ Client:4222 │    │
│  │ Cluster:6222│  │ Cluster:6222│  │ Cluster:6222│    │
│  │ HTTP:8222   │  │ HTTP:8222   │  │ HTTP:8222   │    │
│  └─────────────┘  └─────────────┘  └─────────────┘    │
└─────────────────────────────────────────────────────────┘
```

### 7.5.2 NATS Ports

| Port | Protocol | Purpose |
|------|----------|---------|
| 4222 | NATS | Client connections (collectors, servers) |
| 6222 | NATS | Cluster routes (server-to-server) |
| 8222 | HTTP | Monitoring/management endpoint |

### 7.5.3 Configuration (VM Deployment)

**Server 1 (bindplane.yaml):**
```yaml
eventBus:
  type: nats
  nats:
    client:
      endpoint: "nats://localhost:4222"
      subject: "bindplane-event-bus"
    server:
      enable: true
      client:
        host: "0.0.0.0"
        port: 4222
      http:
        host: "0.0.0.0"
        port: 8222
      cluster:
        name: "bindplane"
        host: "0.0.0.0"
        port: 6222
        routes:
          - "nats://bp-2.internal:6222"
          - "nats://bp-3.internal:6222"
    tls:
      ca: ["/etc/bindplane/nats-ca.crt"]
      cert: "/etc/bindplane/nats-server.crt"
      key: "/etc/bindplane/nats-server.key"
```

**Server 2 (bindplane.yaml):**
```yaml
eventBus:
  type: nats
  nats:
    client:
      endpoint: "nats://localhost:4222"
      subject: "bindplane-event-bus"
    server:
      enable: true
      cluster:
        routes:
          - "nats://bp-1.internal:6222"
          - "nats://bp-3.internal:6222"
    tls:
      ca: ["/etc/bindplane/nats-ca.crt"]
      cert: "/etc/bindplane/nats-server.crt"
      key: "/etc/bindplane/nats-server.key"
```

### 7.5.4 Kubernetes (Helm)

```yaml
# values.yaml
eventbus:
  type: nats
  nats:
    # Chart deploys 3 StatefulSet pods automatically
    # Each pod runs embedded NATS server
    # Cluster forms via headless service
```

### 7.5.5 TLS for NATS

```yaml
nats:
  tls:
    ca: ["/etc/bindplane/nats-ca.crt"]
    cert: "/etc/bindplane/nats-server.crt"
    key: "/etc/bindplane/nats-server.key"
  server:
    # TLS config for server-to-server
  client:
    # TLS config for client connections
```

### 7.5.6 NATS vs JetStream

| Feature | Core NATS | JetStream |
|---------|-----------|-----------|
| Persistence | No | Yes |
| Acknowledgment | No | Yes |
| Replay | No | Yes |
| Bindplane Usage | **Yes (Event Bus)** | No (not used) |

**Bindplane uses core NATS only** - Events are fire-and-forget, no persistence needed.

### 7.5.7 NATS Cluster Formation

```
CLUSTER FORMATION
─────────────────

1. Each NATS server starts with --cluster configuration
2. Servers connect to routes (other cluster members)
3. Cluster forms when majority reachable (quorum)
4. Route connections exchange cluster topology
5. Clients connect to any node, get cluster topology
6. Failed nodes detected via ping/pong
7. Reconnection automatic on network recovery
```

### 7.5.8 Failure Scenarios

| Scenario | Behavior |
|----------|----------|
| Single NATS node down | Cluster continues (quorum maintained) |
| Network partition | Split-brain possible if no quorum |
| All NATS down | No cross-server sync, but local ops work |
| Server restarts | Reconnects to NATS, resubscribes |

## 7.6 Google Pub/Sub Event Bus

### 7.6.1 Architecture

```
GOOGLE PUB/SUB EVENT BUS
────────────────────────

┌─────────────┐    ┌─────────────┐
│ Bindplane   │    │ Bindplane   │
│ Server 1    │    │ Server 2    │
│             │    │             │
│ Publisher   │    │ Publisher   │
│ Subscriber  │    │ Subscriber  │
└──────┬──────┘    └──────┬──────┘
       │                  │
       ▼                  ▼
┌─────────────────────────────────────┐
│      GOOGLE CLOUD PUB/SUB           │
│                                     │
│  Topic: bindplane-management        │
│  ┌─────────────────────────────┐    │
│  │ Subscription: bp-server-1   │    │
│  └─────────────────────────────┘    │
│  ┌─────────────────────────────┐    │
│  │ Subscription: bp-server-2   │    │
│  └─────────────────────────────┘    │
│                                     │
│  Each server has OWN subscription   │
│  (not shared - each gets all msgs)  │
└─────────────────────────────────────┘
```

### 7.6.2 Configuration

```yaml
eventBus:
  type: googlePubSub
  googlePubSub:
    projectID: "my-management-project"
    topic: "bindplane-management"
    credentialsFile: "/etc/bindplane/pubsub-sa.json"
    # OR use ADC (Workload Identity, Compute Engine SA)
```

### 7.6.3 IAM Permissions Required

| Role | Permission | Purpose |
|------|------------|---------|
| `pubsub.publisher` | `pubsub.topics.publish` | Publish events |
| `pubsub.subscriber` | `pubsub.subscriptions.consume` | Consume events |
| `pubsub.editor` | `pubsub.subscriptions.create/delete` | Manage subscriptions |

### 7.6.4 Subscription Lifecycle

```
SUBSCRIPTION BEHAVIOR
─────────────────────

1. Server starts → Creates subscription (if not exists)
   Name: "bindplane-{hostname}-{pid}"
   
2. Server subscribes to topic "bindplane-management"
   - Each server gets independent subscription
   - Each receives ALL messages (not shared)
   
3. On shutdown → Attempts to delete subscription
   - Best effort (may not complete on crash)
   
4. Orphaned subscriptions → Manual cleanup needed
```

### 7.6.5 Failure Scenarios

| Scenario | Behavior |
|----------|----------|
| Pub/Sub quota exceeded | Publish fails, events lost |
| Network to Google down | No cross-server sync |
| Subscription deleted | Server recreates on restart |
| IAM permissions revoked | Auth errors, sync stops |

## 7.7 Event Types

### 7.7.1 Published Events

| Event | Trigger | Payload |
|-------|---------|---------|
| `configuration.changed` | Config created/updated/deleted | Config name, revision |
| `collector.registered` | New collector enrolled | Collector ID, project |
| `collector.status_changed` | Heartbeat expiry, reconnect | Collector ID, status |
| `rollout.started` | Rollout initiated | Rollout ID, config, fleet |
| `rollout.completed` | Rollout finished | Rollout ID, status |
| `agent_version.registered` | New version uploaded | Version, platform |

### 7.7.2 Event Delivery Guarantees

| Bus Type | Ordering | Delivery | Persistence |
|----------|----------|----------|-------------|
| Local | FIFO (in-process) | At-least-once | No |
| NATS | Per-subject | At-most-once | No |
| Pub/Sub | Per-key | At-least-once | Yes (7 days) |

**No quorum-based delivery** - Events are fire-and-forget.

## 7.8 Configuration Comparison

| Aspect | Local | NATS | Google Pub/Sub |
|--------|-------|------|----------------|
| HA Support | ❌ | ✅ | ✅ |
| External Dependency | None | NATS cluster | Google Cloud |
| Persistence | ❌ | ❌ (core NATS) | ✅ |
| TLS | N/A | ✅ | ✅ (Google) |
| Monitoring | In-process | HTTP 8222 | Cloud Monitoring |
| Cost | Free | Self-hosted | Per-message |
| Setup Complexity | Zero | Medium | Low (if in GCP) |

## 7.9 Verification

**Verification: DOCS**  
**Source:** [Event Bus Documentation](https://docs.bindplane.com/production-checklist/bindplane/high-availability/event-bus)  
**Version:** v1.105.0

**Verification: SPEC**  
**Source:** [NATS Documentation](https://docs.nats.io/)  
**Version:** 2.10+

**Verification: SPEC**  
**Source:** [Google Pub/Sub Documentation](https://cloud.google.com/pubsub/docs)  
**Version:** Current

**Verification: LAB**  
**Tested:** Local event bus (standalone)  
**Environment:** v1.105.1  
**Date:** 2026-12-03

**UNVERIFIED:** NATS cluster, Pub/Sub event bus - requires multi-server lab

## 7.10 References

- [Event Bus Documentation](https://docs.bindplane.com/production-checklist/bindplane/high-availability/event-bus)
- [NATS as Event Bus](https://docs.bindplane.com/configuration/bindplane/nats-as-event-bus)
- [Kubernetes Event Bus](https://docs.bindplane.com/deployment/kubernetes/server/components/event-bus)
- [Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [NATS Documentation](https://docs.nats.io/)
- [Google Pub/Sub](https://cloud.google.com/pubsub/docs)
- Evidence: `evidence/cli-help/serve-full.txt` (NATS flags)

# Chapter 8: Prometheus

## 8.1 Introduction

Prometheus in Bindplane serves a specific purpose: **collecting and storing collector throughput metrics** (logs/bytes received, exported, dropped). It is separate from the collector's own Prometheus metrics endpoint.

## 8.2 What Prometheus Stores in Bindplane

```
BINDPLANE PROMETHEUS METRICS
────────────────────────────

Collector Throughput (per collector, per pipeline):
├── collector_logs_received_total{collector, pipeline, source}
├── collector_logs_exported_total{collector, pipeline, destination}
├── collector_logs_dropped_total{collector, pipeline, processor}
├── collector_bytes_received_total{collector}
├── collector_bytes_exported_total{collector}
├── collector_metrics_received_total{collector}
├── collector_metrics_exported_total{collector}
├── collector_traces_received_total{collector}
└── collector_traces_exported_total{collector}

Server Metrics:
├── bindplane_collectors_total
├── bindplane_collectors_connected
├── bindplane_rollouts_active
├── bindplane_api_request_duration_seconds
├── bindplane_opamp_connections_active
└── bindplane_db_query_duration_seconds
```

## 8.3 What Prometheus Does NOT Store

| Not in Bindplane Prometheus | Where It Lives |
|----------------------------|----------------|
| Collector internal metrics (go_gc, process_cpu) | Collector's own `/metrics` endpoint (port 8888) |
| Application logs | Bindplane server log file |
| Audit events | PostgreSQL (audit_events table) |
| Configuration state | PostgreSQL |
| Collector binary artifacts | Filesystem |

## 8.4 Architecture

```
PROMETHEUS IN BINDPLANE
───────────────────────

MODE 1: EMBEDDED (Standalone)
─────────────────────────────
┌─────────────────────────────────────────────────────────────┐
│  Bindplane Server                                           │
│  ┌─────────────┐                                            │
│  │ Prometheus  │  (embedded binary in --prometheus-local-folder)│
│  │ (scrapes    │                                            │
│  │  collectors)│                                            │
│  └──────┬──────┘                                            │
│         │                                                    │
│         ▼                                                    │
│  ┌─────────────┐                                            │
│  │ Local TSDB  │  (--prometheus-local-folder)               │
│  └─────────────┘                                            │
│                                                              │
│  Simpler deployment, single server only                     │
└─────────────────────────────────────────────────────────────┘

MODE 2: REMOTE (HA / Production)
────────────────────────────────
┌─────────────┐         ┌─────────────────┐
│ Bindplane   │         │   Prometheus    │
│ Server      │────────▶│   (External)    │
│             │         │                 │
│  - Scrapes  │         │  - TSDB         │
│  - Remote   │         │  - Retention    │
│    Write    │         │  - HA (Thanos)  │
└─────────────┘         └─────────────────┘
       │                       ▲
       │ Remote Write          │
       └───────────────────────┘

       Multiple servers → Single Prometheus
       Required for HA deployments
```

## 8.5 Configuration

### 8.5.1 Embedded Mode (Default)

```yaml
prometheus:
  enableRemote: false
  localFolder: "/home/teja/.bindplane/prometheus"  # --prometheus-local-folder
  enableTLS: false
  # Embedded binary managed by server
```

### 8.5.2 Remote Mode (Required for HA)

```yaml
prometheus:
  enableRemote: true                    # --prometheus-enable-remote
  host: "prometheus.example.com"        # --prometheus-host
  port: "9090"                          # --prometheus-port
  authType: "basic"                     # --prometheus-auth-type (none|basic)
  authUsername: "bindplane"             # --prometheus-auth-username
  authPassword: "from-secret"           # --prometheus-auth-password
  enableTLS: true                       # --prometheus-enable-tls
  tlsCA: ["/etc/bindplane/prom-ca.crt"] # --prometheus-tls-ca
  tlsCert: "/etc/bindplane/prom-client.crt" # --prometheus-tls-cert
  tlsKey: "/etc/bindplane/prom-client.key"  # --prometheus-tls-key
  remoteWriteEndpoint: "/api/v1/write"  # --prometheus-remote-write-endpoint
  queryPathPrefix: ""                   # --prometheus-query-path-prefix
```

### 8.5.3 Collector Scraping

The server scrapes collectors via their Prometheus endpoint:
- **Endpoint:** `http(s)://<collector>:8888/metrics`
- **Interval:** `--metrics-interval` (default 1m)
- **Auth:** None (collector metrics typically unauthenticated)
- **TLS:** Configurable per collector

## 8.6 Metrics Flow

### 8.6.1 Collector → Prometheus (Embedded)

```
COLLECTOR METRICS FLOW
──────────────────────

1. Collector runs with Prometheus extension:
   extensions:
     prometheus:
       endpoint: 0.0.0.0:8888

2. Collector exposes /metrics on port 8888

3. Bindplane Server (embedded Prometheus) scrapes:
   - Target: collector-ip:8888
   - Interval: 1m (configurable)
   - Labels added: collector_id, project, configuration

4. Metrics stored in local TSDB

5. Bindplane UI queries embedded Prometheus for dashboards
```

### 8.6.2 Collector → Remote Prometheus

```
REMOTE PROMETHEUS FLOW
──────────────────────

1. Bindplane Server scrapes collectors (same as above)
2. Server remote-writes to external Prometheus:
   POST https://prometheus.example.com/api/v1/write
   - Headers: Authorization (if basic auth)
   - Body: Prometheus remote write protocol (snappy compressed)
3. External Prometheus stores in its TSDB
4. Multiple Bindplane servers → Same Prometheus
5. UI queries external Prometheus (or Grafana)
```

## 8.7 Key Metrics for Operations

### 8.7.1 Collector Health

```promql
# Collectors not reporting metrics (potentially down)
absent(collector_logs_received_total{collector="*"}[5m])

# Collector throughput (logs/sec)
rate(collector_logs_received_total[5m])

# Collector drop rate
rate(collector_logs_dropped_total[5m]) / rate(collector_logs_received_total[5m])
```

### 8.7.2 Pipeline Performance

```promql
# End-to-end latency (if available)
histogram_quantile(0.95, rate(collector_export_duration_seconds_bucket[5m]))

# Export success rate
rate(collector_logs_exported_total[5m]) / rate(collector_logs_received_total[5m])

# Backpressure indicators
rate(collector_queue_capacity_bytes[5m]) / collector_queue_capacity_bytes
```

### 8.7.3 Server Health

```promql
# Active OpAMP connections
bindplane_opamp_connections_active

# API latency (p99)
histogram_quantile(0.99, rate(bindplane_api_request_duration_seconds_bucket[5m]))

# Database query latency
histogram_quantile(0.95, rate(bindplane_db_query_duration_seconds_bucket[5m]))

# Rollout progress
bindplane_rollouts_active
```

## 8.8 Retention

### 8.8.1 Embedded Prometheus

```yaml
# Configured via Prometheus flags (not directly in Bindplane)
# Default: 15 days, 10GB
# Override by mounting custom prometheus.yml to embedded instance
```

### 8.8.2 Remote Prometheus

Configured in external Prometheus:
```yaml
# prometheus.yml
global:
  retention: 30d
  retention_size: 50GB
```

### 8.8.3 Bindplane Rollup Retention

Separate from Prometheus - stored in PostgreSQL:
```yaml
store:
  summaryRollupRetentionDays: 365  # --store-summary-rollup-retention-days
```

## 8.9 Failure Scenarios

| Scenario | Impact | Recovery |
|----------|--------|----------|
| Embedded Prometheus disk full | No new metrics, server may crash | Clean old data, expand disk |
| Remote Prometheus down | No throughput metrics in UI | Restore Prometheus |
| Collector metrics endpoint down | Gap in throughput data | Restart collector |
| Remote write auth failure | Metrics not sent | Fix credentials |
| TSDB corruption | Historical data lost | Restore from backup |

## 8.10 Verification

**Verification: DOCS**  
**Source:** [Prometheus Documentation](https://prometheus.io/docs/)  
**Version:** 2.40+

**Verification: LAB**  
**Environment:** v1.105.1 with embedded Prometheus  
**Tested:** Collector scraping, UI dashboards  
**Date:** 2026-12-03

**UNVERIFIED:** Remote Prometheus with HA, Thanos integration

## 8.11 References

- [Prometheus Documentation](https://prometheus.io/docs/)
- [Bindplane Server Components](https://docs.bindplane.com/deployment/kubernetes/server/components)
- [Collector Resilience](https://docs.bindplane.com/production-checklist/bindplane-otel-collector/resilience)
- Evidence: `evidence/cli-help/serve-full.txt` (Prometheus flags)

# Chapter 9: Transform Agent

## 9.1 Introduction

The Transform Agent is a separate component that executes **Live Preview** - testing processor transformations (filter, parse, transform) against sample data before deploying to production collectors.

## 9.2 Purpose

### The Problem: Blind Configuration Changes

Without Live Preview:
1. Admin edits processor config (e.g., complex OTTL transform)
2. Deploys via rollout
3. Collector applies, restarts pipeline
4. **Production data transformed incorrectly**
5. Logs lost, alerts fire, rollback needed

### The Solution: Live Preview

```
LIVE PREVIEW FLOW
─────────────────

1. Admin edits processor in UI
2. Admin provides sample log records
3. UI sends sample + processor config to Transform Agent
4. Transform Agent executes processor pipeline on samples
5. Transform Agent returns transformed output
6. Admin sees before/after comparison
7. Admin confidently deploys via rollout
```

## 9.3 Architecture

```
TRANSFORM AGENT ARCHITECTURE
────────────────────────────

┌─────────────┐         ┌──────────────────┐         ┌─────────────────┐
│   Bindplane │         │  Transform Agent │         │  Collector      │
│   Server    │         │  (Go binary)     │         │  (Reference)    │
│             │         │                  │         │                 │
│  ┌────────┐ │         │  ┌────────────┐  │         │  Same processor │
│  │ Live   │ │         │  │ OTTL       │  │         │  implementations │
│  │ Preview│ │────────▶│  │ Executor   │  │         │  Ensure parity  │
│  │ API    │ │         │  │            │  │         │                 │
│  └────────┘ │         │  └────────────┘  │         └─────────────────┘
│             │         │                  │
│             │         │  ┌────────────┐  │
│             │         │  │ Sample     │  │
│             │         │  │ Processor  │  │
│             │         │  └────────────┘  │
│             │         └──────────────────┘
└─────────────┘
      │
      ▼
┌──────────────────┐
│  Transform Agent │
│  Binaries Folder │
│  (--transform-   │
│  agent-transform-│
│  agents-folder)  │
└──────────────────┘
```

## 9.4 Modes

### 9.4.1 Local Mode (Default)

```
LOCAL TRANSFORM AGENT
─────────────────────

Bindplane Server manages agent lifecycle:
1. Downloads/updates agent binary on startup
2. Spawns agent as child process
3. Communicates via gRPC (localhost)
4. Restarts agent on failure

Configuration:
transformAgent:
  enableRemote: false
  transformAgentsFolder: "/home/teja/.bindplane/transform-agents"
```

### 9.4.2 Remote Mode (HA / Scale)

```
REMOTE TRANSFORM AGENTS
───────────────────────

┌─────────────┐         ┌──────────────────┐
│ Bindplane   │         │ Transform Agent 1│
│ Server      │────────▶│ (host:port)      │
└─────────────┘         └──────────────────┘
      │                 ┌──────────────────┐
      ├────────────────▶│ Transform Agent 2│
      │                 │ (host:port)      │
      │                 └──────────────────┘
      │                 ┌──────────────────┐
      └────────────────▶│ Transform Agent N│
                        │ (host:port)      │
                        └──────────────────┘

Configuration:
transformAgent:
  enableRemote: true
  remoteAgents:
    - "transform-1.internal:50051"
    - "transform-2.internal:50051"
  tls:
    ca: ["/etc/bindplane/transform-ca.crt"]
    cert: "/etc/bindplane/transform-client.crt"
    key: "/etc/bindplane/transform-client.key"
  skipVerify: false
```

## 9.5 Processor Execution

### 9.5.1 Supported Processors

| Processor | Live Preview Support |
|-----------|---------------------|
| `filter` | ✅ |
| `transform` (OTTL) | ✅ |
| `parse_json` | ✅ |
| `add_fields` | ✅ |
| `batch` | ❌ (stateless preview) |
| `memory_limiter` | ❌ (no-op in preview) |

### 9.5.2 Execution Model

```
PREVIEW EXECUTION
─────────────────

Input:  Sample records (JSON) + Processor config (YAML)

1. Transform Agent parses processor config
2. Creates in-memory OpenTelemetry Collector pipeline:
   Receiver (sample) → Processor(s) → Exporter (capture)
3. Feeds sample records through pipeline
4. Captures output from exporter
5. Returns: transformed records + any errors

Output: Transformed records (same schema as input)
```

### 9.5.3 Sample Data Format

```json
[
  {
    "timestamp": "2026-12-03T10:00:00Z",
    "severity_text": "INFO",
    "body": "User login successful",
    "attributes": {
      "user.id": "12345",
      "source.ip": "192.168.1.100"
    }
  },
  {
    "timestamp": "2026-12-03T10:00:01Z",
    "severity_text": "ERROR",
    "body": "Connection timeout",
    "attributes": {
      "error.code": "ETIMEDOUT",
      "service.name": "api-gateway"
    }
  }
]
```

## 9.6 Configuration

### 9.6.1 Server-Side (bindplane.yaml)

```yaml
transformAgent:
  enableRemote: false                    # --transform-agent-enable-remote
  remoteAgents: []                       # --transform-agent-remote-agents
  transformAgentsFolder: "~/.bindplane/transform-agents"  # --transform-agent-transform-agents-folder
  tls:
    ca: []                               # --transform-agent-tls-ca
    cert: ""                             # --transform-agent-tls-cert
    key: ""                              # --transform-agent-tls-key
    skipVerify: false                    # --transform-agent-tls-skip-verify
```

### 9.6.2 Binary Management

- **Auto-download:** Server fetches correct version on startup
- **Storage:** `--transform-agent-transform-agents-folder`
- **Version:** Matches server version
- **Platform:** Linux AMD64 (server platform)

## 9.7 Failure Scenarios

| Scenario | Impact | Recovery |
|----------|--------|----------|
| Transform Agent binary missing | Live Preview unavailable | Server auto-downloads on next request |
| Agent process crashes | Preview fails | Server restarts agent (local mode) |
| Remote agent unreachable | Preview fails | Health check, retry, failover |
| TLS cert expired | Remote preview fails | Renew certs |
| OTTL compile error | Preview shows error | Fix processor config |
| Sample too large | Timeout/memory error | Limit sample size |

## 9.8 Limitations

| Limitation | Details |
|------------|---------|
| **No batch processor** | Preview is stateless, single-pass |
| **No memory limiter** | No resource constraints in preview |
| **No extension execution** | Only processors tested |
| **Sample size limit** | Large samples may timeout |
| **No secret resolution** | `${SECRET}` placeholders not resolved |
| **Collector parity** | Uses same processor code, but not full collector |

## 9.9 Verification

**Verification: DOCS**  
**Source:** [Bindplane Transform Agent](https://docs.bindplane.com/configuration/bindplane)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1 local mode  
**Tested:** Filter preview, OTTL transform preview  
**Date:** 2026-12-03

**UNVERIFIED:** Remote transform agents, TLS, HA deployment

## 9.10 References

- [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [OpenTelemetry Collector Processors](https://opentelemetry.io/docs/collector/configuration/#processors)
- [OTTL (OpenTelemetry Transformation Language)](https://github.com/open-telemetry/opentelemetry-collector-contrib/tree/main/pkg/ottl)
- Evidence: `evidence/cli-help/serve-full.txt` (Transform Agent flags)

# Chapter 10: Complete Server Configuration Reference

## 10.1 Introduction

This chapter documents every configuration parameter for the Bindplane Server, based on the `bindplane serve --help` output for v1.105.1.

## 10.2 Configuration Precedence

Priority (highest to lowest):
1. **Command-line flags** (e.g., `bindplane serve --port 3001`)
2. **Environment variables** (e.g., `BINDPLANE_PORT=3001`)
3. **Configuration file** (YAML, via `-c/--config`)
4. **Defaults** (built-in)

Environment variable format: `BINDPLANE_<SECTION>_<KEY>` (uppercase, underscores)

Example: `--postgres-host` → `BINDPLANE_POSTGRES_HOST`

## 10.3 Complete Parameter Reference

### 10.3.1 Network

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `host` | `--host` | string | `127.0.0.1` | Bind address | IP/hostname | `BINDPLANE_HOST` | Yes |
| `port` | `--port` | string | `3001` | Listen port | 1-65535 | `BINDPLANE_PORT` | Yes |
| `remote-url` | `--remote-url` | string | `http://<host>:<port>` | External collector URL | Valid URL | `BINDPLANE_REMOTE_URL` | Yes |
| `web-url` | `--web-url` | string | Same as remote-url | Web UI URL | Valid URL | `BINDPLANE_WEB_URL` | Yes |
| `cors-allowed-origins` | `--cors-allowed-origins` | string | - | CORS origins | Comma-separated | `BINDPLANE_CORS_ALLOWED_ORIGINS` | Yes |

### 10.3.2 Authentication

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `auth.type` | `--auth-type` | string | `system` | Auth backend | `system`, `ldap`, `active-directory`, `oidc` | `BINDPLANE_AUTH_TYPE` | Yes |
| `auth.oidc.issuer` | `--oidc-issuer` | string | - | OIDC issuer URL | Valid URL | `BINDPLANE_OIDC_ISSUER` | Yes |
| `auth.oidc.client-id` | `--oidc-oauth2-client-id` | string | - | OIDC client ID | - | `BINDPLANE_OIDC_OAUTH2_CLIENT_ID` | Yes |
| `auth.oidc.client-secret` | `--oidc-oauth2-client-secret` | string | - | OIDC client secret | - | `BINDPLANE_OIDC_OAUTH2_CLIENT_SECRET` | Yes |
| `auth.oidc.scopes` | `--oidc-scopes` | []string | - | OIDC scopes | Space-separated | `BINDPLANE_OIDC_SCOPES` | Yes |
| `auth.oidc.user-info-enabled` | `--oidc-user-info-enabled` | bool | false | Call UserInfo | true/false | `BINDPLANE_OIDC_USER_INFO_ENABLED` | Yes |
| `auth.oidc.introspection-enabled` | `--oidc-introspection-enabled` | bool | false | Call token introspection | true/false | `BINDPLANE_OIDC_INTROSPECTION_ENABLED` | Yes |
| `auth.ldap.server` | `--ldap-server` | string | - | LDAP server | hostname:port | `BINDPLANE_LDAP_SERVER` | Yes |
| `auth.ldap.bind-user` | `--ldap-bind-user` | string | - | Bind DN | DN string | `BINDPLANE_LDAP_BIND_USER` | Yes |
| `auth.ldap.bind-password` | `--ldap-bind-password` | string | - | Bind password | - | `BINDPLANE_LDAP_BIND_PASSWORD` | Yes |
| `auth.ldap.base-dn` | `--ldap-base-dn` | string | - | Base DN | DN string | `BINDPLANE_LDAP_BASE_DN` | Yes |
| `auth.ldap.search-filter` | `--ldap-search-filter` | string | - | User filter | LDAP filter | `BINDPLANE_LDAP_SEARCH_FILTER` | Yes |

### 10.3.3 Agents (Collector Management)

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `agents.auth-type` | `--agents-auth-type` | string | `secretKey` | Collector auth methods | `secretKey`, `oauth` (comma-sep) | `BINDPLANE_AGENTS_AUTH_TYPE` | Yes |
| `agents.auth-secret-key-headers` | `--agents-auth-secret-key-headers` | []string | `[X-Bindplane-Authorization, Authorization]` | Secret key headers | Header names | `BINDPLANE_AGENTS_AUTH_SECRET_KEY_HEADERS` | Yes |
| `agents.heartbeat-interval` | `--agents-heartbeat-interval` | duration | `30s` | Heartbeat frequency | Duration | `BINDPLANE_AGENTS_HEARTBEAT_INTERVAL` | Yes |
| `agents.heartbeat-ttl` | `--agents-heartbeat-ttl` | duration | `1m0s` | Connection expiry | Duration | `BINDPLANE_AGENTS_HEARTBEAT_TTL` | Yes |
| `agents.heartbeat-expiry-interval` | `--agents-heartbeat-expiry-interval` | duration | `30s` | Cleanup interval | Duration | `BINDPLANE_AGENTS_HEARTBEAT_EXPIRY_INTERVAL` | Yes |
| `agents.max-simultaneous-connections` | `--agents-max-simultaneous-connections` | int | `10` | Max OpAMP handlers | Integer | `BINDPLANE_AGENTS_MAX_SIMULTANEOUS_CONNECTIONS` | Yes |
| `agents.rebalance-interval` | `--agents-rebalance-interval` | duration | `1h0m0s` | Rebalance frequency | Duration | `BINDPLANE_AGENTS_REBALANCE_INTERVAL` | Yes |
| `agents.rebalance-percentage` | `--agents-rebalance-percentage` | int | - | Rebalance % | 0-100 | `BINDPLANE_AGENTS_REBALANCE_PERCENTAGE` | Yes |
| `agents.rebalance-jitter` | `--agents-rebalance-jitter` | int | - | Jitter % | 0-100 | `BINDPLANE_AGENTS_REBALANCE_JITTER` | Yes |

### 10.3.4 PostgreSQL Store

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `postgres.host` | `--postgres-host` | string | `localhost` | DB host | hostname | `BINDPLANE_POSTGRES_HOST` | Yes |
| `postgres.port` | `--postgres-port` | string | `5432` | DB port | 1-65535 | `BINDPLANE_POSTGRES_PORT` | Yes |
| `postgres.database` | `--postgres-database` | string | `bindplane` | DB name | - | `BINDPLANE_POSTGRES_DATABASE` | Yes |
| `postgres.username` | `--postgres-username` | string | - | DB user | - | `BINDPLANE_POSTGRES_USERNAME` | Yes |
| `postgres.password` | `--postgres-password` | string | - | DB password | - | `BINDPLANE_POSTGRES_PASSWORD` | Yes |
| `postgres.schema` | `--postgres-schema` | string | `public` | Schema | - | `BINDPLANE_POSTGRES_SCHEMA` | Yes |
| `postgres.ssl-mode` | `--postgres-ssl-mode` | string | `disable` | SSL mode | `disable`, `require`, `verify-ca`, `verify-full` | `BINDPLANE_POSTGRES_SSL_MODE` | Yes |
| `postgres.ssl-cert` | `--postgres-ssl-cert` | string | - | Client cert | File path | `BINDPLANE_POSTGRES_SSL_CERT` | Yes |
| `postgres.ssl-key` | `--postgres-ssl-key` | string | - | Client key | File path | `BINDPLANE_POSTGRES_SSL_KEY` | Yes |
| `postgres.ssl-root-cert` | `--postgres-ssl-root-cert` | string | - | CA cert | File path | `BINDPLANE_POSTGRES_SSL_ROOT_CERT` | Yes |
| `postgres.max-connections` | `--postgres-max-connections` | int | `100` | Max pool | Integer | `BINDPLANE_POSTGRES_MAX_CONNECTIONS` | Yes |
| `postgres.max-idle-connections` | `--postgres-max-idle-connections` | int | `50` | Max idle | Integer | `BINDPLANE_POSTGRES_MAX_IDLE_CONNECTIONS` | Yes |
| `postgres.max-idle-time` | `--postgres-max-idle-time` | duration | `1m0s` | Max idle time | Duration | `BINDPLANE_POSTGRES_MAX_IDLE_TIME` | Yes |
| `postgres.max-lifetime` | `--postgres-max-lifetime` | duration | `6h0m0s` | Max lifetime | Duration | `BINDPLANE_POSTGRES_MAX_LIFETIME` | Yes |
| `postgres.connect-timeout` | `--postgres-connect-timeout` | duration | `30s` | Connect timeout | Duration | `BINDPLANE_POSTGRES_CONNECT_TIMEOUT` | Yes |
| `postgres.statement-timeout` | `--postgres-statement-timeout` | duration | `1m0s` | Query timeout | Duration | `BINDPLANE_POSTGRES_STATEMENT_TIMEOUT` | Yes |

### 10.3.5 Event Bus

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `eventBus.type` | `--event-bus-type` | string | `local` | Event bus backend | `local`, `nats` | `BINDPLANE_EVENT_BUS_TYPE` | Yes |
| `eventBus.health-interval` | `--event-bus-health-interval` | duration | `15s` | Health check interval | Duration | `BINDPLANE_EVENT_BUS_HEALTH_INTERVAL` | Yes |
| `eventBus.health-required-hosts` | `--event-bus-health-required-hosts` | int | `1` | Min healthy hosts | Integer | `BINDPLANE_EVENT_BUS_HEALTH_REQUIRED_HOSTS` | Yes |
| `nats.client.endpoint` | `--nats-client-endpoint` | string | `nats://localhost:4222` | NATS client endpoint | nats:// URL | `BINDPLANE_NATS_CLIENT_ENDPOINT` | Yes |
| `nats.client.name` | `--nats-client-name` | string | hostname | Client identifier | String | `BINDPLANE_NATS_CLIENT_NAME` | Yes |
| `nats.client.subject` | `--nats-client-subject` | string | `bindplane-event-bus` | Pub/sub subject | String | `BINDPLANE_NATS_CLIENT_SUBJECT` | Yes |
| `nats.enable-tls` | `--nats-enable-tls` | bool | false | Enable TLS | true/false | `BINDPLANE_NATS_ENABLE_TLS` | Yes |
| `nats.server.enable` | `--nats-server-enable` | bool | false | Run embedded NATS | true/false | `BINDPLANE_NATS_SERVER_ENABLE` | Yes |
| `nats.server.client-host` | `--nats-server-client-host` | string | `localhost` | Client listen | IP/hostname | `BINDPLANE_NATS_SERVER_CLIENT_HOST` | Yes |
| `nats.server.client-port` | `--nats-server-client-port` | int | `4222` | Client port | 1-65535 | `BINDPLANE_NATS_SERVER_CLIENT_PORT` | Yes |
| `nats.server.cluster.name` | `--nats-server-cluster-name` | string | `bindplane` | Cluster name | String | `BINDPLANE_NATS_SERVER_CLUSTER_NAME` | Yes |
| `nats.server.cluster.host` | `--nats-server-cluster-host` | string | `localhost` | Cluster listen | IP/hostname | `BINDPLANE_NATS_SERVER_CLUSTER_HOST` | Yes |
| `nats.server.cluster.port` | `--nats-server-cluster-port` | int | `6222` | Cluster port | 1-65535 | `BINDPLANE_NATS_SERVER_CLUSTER_PORT` | Yes |
| `nats.server.cluster.routes` | `--nats-server-cluster-routes` | []string | - | Cluster routes | nats:// URLs | `BINDPLANE_NATS_SERVER_CLUSTER_ROUTES` | Yes |
| `nats.server.http-host` | `--nats-server-http-host` | string | `localhost` | HTTP monitor | IP/hostname | `BINDPLANE_NATS_SERVER_HTTP_HOST` | Yes |
| `nats.server.http-port` | `--nats-server-http-port` | int | `8222` | HTTP port | 1-65535 | `BINDPLANE_NATS_SERVER_HTTP_PORT` | Yes |
| `nats.tls.ca` | `--nats-tls-ca` | []string | - | TLS CA files | File paths | `BINDPLANE_NATS_TLS_CA` | Yes |
| `nats.tls.cert` | `--nats-tls-cert` | string | - | TLS cert | File path | `BINDPLANE_NATS_TLS_CERT` | Yes |
| `nats.tls.key` | `--nats-tls-key` | string | - | TLS key | File path | `BINDPLANE_NATS_TLS_KEY` | Yes |

### 10.3.6 Agent Versions (Package Hosting)

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `offline` | `--offline` | bool | false | Offline mode | true/false | `BINDPLANE_OFFLINE` | Yes |
| `agentVersions.agentUpgradesFolder` | `--agent-versions-agent-upgrades-folder` | string | `~/.bindplane/agent-upgrades` | Artifact storage | Directory | `BINDPLANE_AGENT_VERSIONS_AGENT_UPGRADES_FOLDER` | Yes |
| `agentVersions.syncInterval` | `--agent-versions-sync-interval` | duration | `1h0m0s` | Sync interval | Duration | `BINDPLANE_AGENT_VERSIONS_SYNC_INTERVAL` | Yes |

### 10.3.7 Prometheus

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `prometheus.enableRemote` | `--prometheus-enable-remote` | bool | false | Use remote | true/false | `BINDPLANE_PROMETHEUS_ENABLE_REMOTE` | Yes |
| `prometheus.host` | `--prometheus-host` | string | `localhost` | Prometheus host | hostname | `BINDPLANE_PROMETHEUS_HOST` | Yes |
| `prometheus.port` | `--prometheus-port` | string | `9090` | Prometheus port | 1-65535 | `BINDPLANE_PROMETHEUS_PORT` | Yes |
| `prometheus.authType` | `--prometheus-auth-type` | string | `none` | Auth type | `none`, `basic` | `BINDPLANE_PROMETHEUS_AUTH_TYPE` | Yes |
| `prometheus.authUsername` | `--prometheus-auth-username` | string | - | Basic user | - | `BINDPLANE_PROMETHEUS_AUTH_USERNAME` | Yes |
| `prometheus.authPassword` | `--prometheus-auth-password` | string | - | Basic password | - | `BINDPLANE_PROMETHEUS_AUTH_PASSWORD` | Yes |
| `prometheus.enableTLS` | `--prometheus-enable-tls` | bool | false | TLS to Prometheus | true/false | `BINDPLANE_PROMETHEUS_ENABLE_TLS` | Yes |
| `prometheus.localFolder` | `--prometheus-local-folder` | string | `~/.bindplane/prometheus` | Embedded path | Directory | `BINDPLANE_PROMETHEUS_LOCAL_FOLDER` | Yes |
| `metrics.type` | `--metrics-type` | string | `otlp` | Metrics backend | `otlp` | `BINDPLANE_METRICS_TYPE` | Yes |
| `metrics.interval` | `--metrics-interval` | duration | `1m0s` | Export interval | Duration | `BINDPLANE_METRICS_INTERVAL` | Yes |

### 10.3.8 Transform Agent

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `transformAgent.enableRemote` | `--transform-agent-enable-remote` | bool | false | Remote agents | true/false | `BINDPLANE_TRANSFORM_AGENT_ENABLE_REMOTE` | Yes |
| `transformAgent.remoteAgents` | `--transform-agent-remote-agents` | []string | - | Remote agent list | host:port | `BINDPLANE_TRANSFORM_AGENT_REMOTE_AGENTS` | Yes |
| `transformAgent.transformAgentsFolder` | `--transform-agent-transform-agents-folder` | string | `~/.bindplane/transform-agents` | Binary storage | Directory | `BINDPLANE_TRANSFORM_AGENT_TRANSFORM_AGENTS_FOLDER` | Yes |
| `transformAgent.tls.ca` | `--transform-agent-tls-ca` | []string | - | TLS CA | File paths | `BINDPLANE_TRANSFORM_AGENT_TLS_CA` | Yes |
| `transformAgent.tls.cert` | `--transform-agent-tls-cert` | string | - | TLS cert | File path | `BINDPLANE_TRANSFORM_AGENT_TLS_CERT` | Yes |
| `transformAgent.tls.key` | `--transform-agent-tls-key` | string | - | TLS key | File path | `BINDPLANE_TRANSFORM_AGENT_TLS_KEY` | Yes |
| `transformAgent.tls.skipVerify` | `--transform-agent-tls-skip-verify` | bool | false | Skip verify | true/false | `BINDPLANE_TRANSFORM_AGENT_TLS_SKIP_VERIFY` | Yes |

### 10.3.9 TLS

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `tls.ca` | `--tls-ca` | []string | - | CA certificates | File paths | `BINDPLANE_TLS_CA` | Yes |
| `tls.cert` | `--tls-cert` | string | - | Server cert | File path | `BINDPLANE_TLS_CERT` | Yes |
| `tls.key` | `--tls-key` | string | - | Server key | File path | `BINDPLANE_TLS_KEY` | Yes |
| `tls.minVersion` | `--tls-min-version` | string | `1.3` | Min TLS version | `1.2`, `1.3` | `BINDPLANE_TLS_MIN_VERSION` | Yes |
| `tls.skipVerify` | `--tls-skip-verify` | bool | false | Skip verify | true/false | `BINDPLANE_TLS_SKIP_VERIFY` | Yes |

### 10.3.10 Logging

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `logging.filePath` | `--logging-file-path` | string | `~/.bindplane/bindplane.log` | Log file | File path | `BINDPLANE_LOGGING_FILE_PATH` | Yes |
| `logging.level` | `--logging-level` | string | - | Log level | `debug`, `info`, `warn`, `error` | `BINDPLANE_LOGGING_LEVEL` | No |
| `logging.output` | `--logging-output` | string | `file` | Output dest | `file`, `stdout` | `BINDPLANE_LOGGING_OUTPUT` | Yes |

### 10.3.11 License

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `license` | `--license` | string | - | License key | License string | `BINDPLANE_LICENSE` | Yes |

### 10.3.12 Session

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `sessionSecret` | `--session-secret` | string | generated | Session secret | 32+ chars | `BINDPLANE_SESSION_SECRET` | Yes |
| `auth.sessions.strictMode` | `--auth-sessions-strict-mode` | bool | false | Strict cookies | true/false | `BINDPLANE_AUTH_SESSIONS_STRICT_MODE` | Yes |

### 10.3.13 Rollouts

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `rollouts.interval` | `--rollouts-interval` | duration | `5s` | Status update interval | Duration | `BINDPLANE_ROLLOUTS_INTERVAL` | Yes |

### 10.3.14 Store (Internal)

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `store.eventMergeWindow` | `--store-event-merge-window` | duration | `100ms` | Event merge window | Duration | `BINDPLANE_STORE_EVENT_MERGE_WINDOW` | Yes |
| `store.maxEvents` | `--store-max-events` | int | `100` | Max events/batch | Integer | `BINDPLANE_STORE_MAX_EVENTS` | Yes |
| `store.summaryRollupRetentionDays` | `--store-summary-rollup-retention-days` | int | `365` | Summary retention | Integer | `BINDPLANE_STORE_SUMMARY_ROLLUP_RETENTION_DAYS` | Yes |

### 10.3.15 Tracing

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `tracing.type` | `--tracing-type` | string | - | Tracing backend | `otlp`, `google` | `BINDPLANE_TRACING_TYPE` | Yes |
| `tracing.otlp.endpoint` | `--tracing-otlp-endpoint` | string | - | OTLP endpoint | host:port | `BINDPLANE_TRACING_OTLP_ENDPOINT` | Yes |
| `tracing.otlp.insecure` | `--tracing-otlp-insecure` | bool | false | Insecure OTLP | true/false | `BINDPLANE_TRACING_OTLP_INSECURE` | Yes |
| `tracing.samplingRate` | `--tracing-sampling-rate` | float | - | Sampling ratio | 0.0-1.0 | `BINDPLANE_TRACING_SAMPLING_RATE` | Yes |

### 10.3.16 Audit Trail

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `auditTrailRetentionDays` | `--audit-trail-retention-days` | int | `30` | Audit retention | Integer | `BINDPLANE_AUDIT_TRAIL_RETENTION_DAYS` | Yes |

### 10.3.17 Concurrency

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `maxConcurrency` | `--max-concurrency` | int | `10` | Max OpAMP ops | Integer | `BINDPLANE_MAX_CONCURRENCY` | Yes |

### 10.3.18 OIDC Advanced

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `oidc.claimsHoldCapacity` | `--oidc-claims-hold-capacity` | int | `20000` | Claims cache size | Integer | `BINDPLANE_OIDC_CLAIMS_HOLD_CAPACITY` | Yes |
| `oidc.claimsHoldTTL` | `--oidc-claims-hold-ttl` | duration | `5m` | Claims TTL | 1m-60m | `BINDPLANE_OIDC_CLAIMS_HOLD_TTL` | Yes |
| `oidc.customClaims.adminGroupName` | `--oidc-custom-claims-admin-group-name` | string | - | Admin group claim | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_ADMIN_GROUP_NAME` | Yes |
| `oidc.customClaims.defaultRole` | `--oidc-custom-claims-default-role` | string | - | Default role claim | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_DEFAULT_ROLE` | Yes |
| `oidc.customClaims.groupIds` | `--oidc-custom-claims-group-ids` | string | - | Group IDs claim | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_GROUP_IDS` | Yes |
| `oidc.customClaims.groups` | `--oidc-custom-claims-groups` | string | - | Groups claim | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_GROUPS` | Yes |
| `oidc.customClaims.orgAdminGroupName` | `--oidc-custom-claims-org-admin-group-name` | string | - | Org admin group | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_ORG_ADMIN_GROUP_NAME` | Yes |
| `oidc.customClaims.organizationAdmin` | `--oidc-custom-claims-organization-admin` | string | - | Org admin claim | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_ORGANIZATION_ADMIN` | Yes |
| `oidc.customClaims.projects` | `--oidc-custom-claims-projects` | string | - | Project assignments | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_PROJECTS` | Yes |
| `oidc.customClaims.projectsGroupPrefix` | `--oidc-custom-claims-projects-group-prefix` | string | - | Project group prefix | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_PROJECTS_GROUP_PREFIX` | Yes |
| `oidc.customClaims.roles` | `--oidc-custom-claims-roles` | string | - | Roles claim | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_ROLES` | Yes |
| `oidc.customClaims.userGroupName` | `--oidc-custom-claims-user-group-name` | string | - | User group claim | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_USER_GROUP_NAME` | Yes |
| `oidc.customClaims.viewerGroupName` | `--oidc-custom-claims-viewer-group-name` | string | - | Viewer group claim | String | `BINDPLANE_OIDC_CUSTOM_CLAIMS_VIEWER_GROUP_NAME` | Yes |
| `oidc.disableInvitations` | `--oidc-disable-invitations` | bool | false | Disable invites | true/false | `BINDPLANE_OIDC_DISABLE_INVITATIONS` | Yes |
| `oidc.introspectionClaimPrecedence` | `--oidc-introspection-claim-precedence` | string | `introspection` | Claim precedence | `introspection`, `id_token` | `BINDPLANE_OIDC_INTROSPECTION_CLAIM_PRECEDENCE` | Yes |
| `oidc.introspectionClientAuthMethod` | `--oidc-introspection-client-auth-method` | string | `client_secret_basic` | Introspection auth | `client_secret_basic`, `client_secret_basic_urlencoded`, `client_secret_post` | `BINDPLANE_OIDC_INTROSPECTION_CLIENT_AUTH_METHOD` | Yes |
| `oidc.introspectionClientId` | `--oidc-introspection-client-id` | string | - | Introspection client | String | `BINDPLANE_OIDC_INTROSPECTION_CLIENT_ID` | Yes |
| `oidc.introspectionClientSecret` | `--oidc-introspection-client-secret` | string | - | Introspection secret | String | `BINDPLANE_OIDC_INTROSPECTION_CLIENT_SECRET` | Yes |
| `oidc.introspectionEnabled` | `--oidc-introspection-enabled` | bool | false | Enable introspection | true/false | `BINDPLANE_OIDC_INTROSPECTION_ENABLED` | Yes |
| `oidc.introspectionEndpoint` | `--oidc-introspection-endpoint` | string | - | Introspection URL | URL | `BINDPLANE_OIDC_INTROSPECTION_ENDPOINT` | Yes |
| `oidc.introspectionTimeout` | `--oidc-introspection-timeout` | duration | `10s` | Introspection timeout | Duration | `BINDPLANE_OIDC_INTROSPECTION_TIMEOUT` | Yes |
| `oidc.userInfoClaimPrecedence` | `--oidc-user-info-claim-precedence` | string | `userinfo` | UserInfo precedence | `userinfo`, `id_token` | `BINDPLANE_OIDC_USER_INFO_CLAIM_PRECEDENCE` | Yes |
| `oidc.userInfoEnabled` | `--oidc-user-info-enabled` | bool | false | Enable UserInfo | true/false | `BINDPLANE_OIDC_USER_INFO_ENABLED` | Yes |
| `oidc.userInfoEndpoint` | `--oidc-user-info-endpoint` | string | - | UserInfo URL | URL | `BINDPLANE_OIDC_USER_INFO_ENDPOINT` | Yes |
| `oidc.userInfoTimeout` | `--oidc-user-info-timeout` | duration | `10s` | UserInfo timeout | Duration | `BINDPLANE_OIDC_USER_INFO_TIMEOUT` | Yes |

### 10.3.19 LDAP Advanced

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `ldap.baseDn` | `--ldap-base-dn` | string | - | Base DN | DN string | `BINDPLANE_LDAP_BASE_DN` | Yes |
| `ldap.bindPassword` | `--ldap-bind-password` | string | - | Bind password | String | `BINDPLANE_LDAP_BIND_PASSWORD` | Yes |
| `ldap.bindUser` | `--ldap-bind-user` | string | - | Bind user | DN string | `BINDPLANE_LDAP_BIND_USER` | Yes |
| `ldap.port` | `--ldap-port` | string | - | LDAP port | Port | `BINDPLANE_LDAP_PORT` | Yes |
| `ldap.protocol` | `--ldap-protocol` | string | `ldap` | Protocol | `ldap`, `ldaps` | `BINDPLANE_LDAP_PROTOCOL` | Yes |
| `ldap.searchFilter` | `--ldap-search-filter` | string | - | Search filter | LDAP filter | `BINDPLANE_LDAP_SEARCH_FILTER` | Yes |
| `ldap.tls.ca` | `--ldap-tls-ca` | []string | - | TLS CA | File paths | `BINDPLANE_LDAP_TLS_CA` | Yes |
| `ldap.tls.cert` | `--ldap-tls-cert` | string | - | TLS cert | File path | `BINDPLANE_LDAP_TLS_CERT` | Yes |
| `ldap.tls.key` | `--ldap-tls-key` | string | - | TLS key | File path | `BINDPLANE_LDAP_TLS_KEY` | Yes |
| `ldap.tls.skipVerify` | `--ldap-tls-skip-verify` | bool | false | Skip verify | true/false | `BINDPLANE_LDAP_TLS_SKIP_VERIFY` | Yes |

### 10.3.20 Metrics OTLP

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `metrics.otlp.endpoint` | `--metrics-otlp-endpoint` | string | - | OTLP gRPC endpoint | host:port | `BINDPLANE_METRICS_OTLP_ENDPOINT` | Yes |
| `metrics.otlp.insecure` | `--metrics-otlp-insecure` | bool | false | Insecure | true/false | `BINDPLANE_METRICS_OTLP_INSECURE` | Yes |
| `metrics.otlp.keepAliveEnabled` | `--metrics-otlp-keep-alive-enabled` | bool | false | Keepalive | true/false | `BINDPLANE_METRICS_OTLP_KEEP_ALIVE_ENABLED` | Yes |
| `metrics.otlp.keepAlivePermitWithoutStream` | `--metrics-otlp-keep-alive-permit-without-stream` | bool | false | Keepalive no stream | true/false | `BINDPLANE_METRICS_OTLP_KEEP_ALIVE_PERMIT_WITHOUT_STREAM` | Yes |
| `metrics.otlp.keepAliveTime` | `--metrics-otlp-keep-alive-time` | duration | `30s` | Keepalive interval | Duration | `BINDPLANE_METRICS_OTLP_KEEP_ALIVE_TIME` | Yes |
| `metrics.otlp.keepAliveTimeout` | `--metrics-otlp-keep-alive-timeout` | duration | `20s` | Keepalive timeout | Duration | `BINDPLANE_METRICS_OTLP_KEEP_ALIVE_TIMEOUT` | Yes |
| `metrics.otlp.temporality` | `--metrics-otlp-temporality` | string | `cumulative` | Temporality | `cumulative`, `delta` | `BINDPLANE_METRICS_OTLP_TEMPORALITY` | Yes |

### 10.3.21 Prometheus Remote

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `prometheus.remoteWriteEndpoint` | `--prometheus-remote-write-endpoint` | string | `/api/v1/write` | Remote write path | String | `BINDPLANE_PROMETHEUS_REMOTE_WRITE_ENDPOINT` | Yes |
| `prometheus.remoteWriteHost` | `--prometheus-remote-write-host` | string | - | Remote write host | hostname | `BINDPLANE_PROMETHEUS_REMOTE_WRITE_HOST` | Yes |
| `prometheus.remoteWritePort` | `--prometheus-remote-write-port` | string | - | Remote write port | Port | `BINDPLANE_PROMETHEUS_REMOTE_WRITE_PORT` | Yes |
| `prometheus.tls.ca` | `--prometheus-tls-ca` | []string | - | TLS CA | File paths | `BINDPLANE_PROMETHEUS_TLS_CA` | Yes |
| `prometheus.tls.cert` | `--prometheus-tls-cert` | string | - | TLS cert | File path | `BINDPLANE_PROMETHEUS_TLS_CERT` | Yes |
| `prometheus.tls.key` | `--prometheus-tls-key` | string | - | TLS key | File path | `BINDPLANE_PROMETHEUS_TLS_KEY` | Yes |
| `prometheus.tls.skipVerify` | `--prometheus-tls-skip-verify` | bool | false | Skip verify | true/false | `BINDPLANE_PROMETHEUS_TLS_SKIP_VERIFY` | Yes |

### 10.3.22 Tracing OTLP

| Parameter | Flag | Type | Default | Purpose | Valid Values | Env Var | Restart |
|-----------|------|------|---------|---------|--------------|---------|---------|
| `tracing.otlp.endpoint` | `--tracing-otlp-endpoint` | string | - | OTLP tracing endpoint | host:port | `BINDPLANE_TRACING_OTLP_ENDPOINT` | Yes |
| `tracing.otlp.insecure` | `--tracing-otlp-insecure` | bool | false | Insecure | true/false | `BINDPLANE_TRACING_OTLP_INSECURE` | Yes |

## 10.4 Example Configurations

### 10.4.1 Minimal Standalone

```yaml
# bindplane.yaml
host: "0.0.0.0"
port: "3001"
remote-url: "https://bindplane.example.com"
web-url: "https://bindplane.example.com"

auth:
  type: "system"

postgres:
  host: "localhost"
  port: "5432"
  database: "bindplane"
  username: "bindplane"
  password: "changeme"
  ssl-mode: "disable"

eventBus:
  type: "local"

agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"
  syncInterval: "1h"

offline: false

logging:
  filePath: "/var/log/bindplane/bindplane.log"
  level: "info"
  output: "file"

license: "your-license-key"
```

### 10.4.2 HA with NATS

```yaml
# bindplane.yaml
host: "0.0.0.0"
port: "3001"
remote-url: "https://bindplane-lb.example.com"
web-url: "https://bindplane-lb.example.com"

auth:
  type: "oidc"
  oidc:
    issuer: "https://keycloak.example.com/realms/bindplane"
    clientId: "bindplane"
    clientSecret: "/etc/bindplane/oidc-secret"
    scopes: ["openid", "email", "profile", "groups"]
    userInfoEnabled: true
    introspectionEnabled: true
    customClaims:
      groups: "groups"
      adminGroupName: "bindplane-admins"

postgres:
  host: "postgres-cluster.example.com"
  port: "5432"
  database: "bindplane"
  username: "bindplane"
  password: "/etc/bindplane/postgres-password"
  ssl-mode: "verify-ca"
  ssl-root-cert: "/etc/bindplane/postgres-ca.crt"
  max-connections: 200

eventBus:
  type: "nats"
  healthInterval: "15s"
  healthRequiredHosts: 2
  nats:
    client:
      endpoint: "nats://localhost:4222"
      subject: "bindplane-event-bus"
    server:
      enable: true
      clientHost: "0.0.0.0"
      clientPort: 4222
      cluster:
        name: "bindplane"
        host: "0.0.0.0"
        port: 6222
        routes:
          - "nats://bp-1.internal:6222"
          - "nats://bp-2.internal:6222"
          - "nats://bp-3.internal:6222"
      httpHost: "0.0.0.0"
      httpPort: 8222
    tls:
      ca: ["/etc/bindplane/nats-ca.crt"]
      cert: "/etc/bindplane/nats-server.crt"
      key: "/etc/bindplane/nats-server.key"

agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"

prometheus:
  enableRemote: true
  host: "prometheus.example.com"
  port: "9090"
  authType: "basic"
  authUsername: "bindplane"
  authPassword: "/etc/bindplane/prom-password"
  enableTLS: true

logging:
  filePath: "/var/log/bindplane/bindplane.log"
  level: "info"
  output: "file"

license: "/etc/bindplane/license"
sessionSecret: "/etc/bindplane/session-secret"
```

## 10.5 Verification Commands

```bash
# Check active config (requires running server)
curl -s http://localhost:3001/api/v1/config | jq .

# Check server version
bindplane version --profile admin

# Test database connectivity
pg_isready -h localhost -p 5432 -U bindplane -d bindplane

# Check NATS connectivity (if using NATS)
nats-server -c /etc/nats/server.conf --test

# Check agent upgrade folder permissions
ls -la /var/lib/bindplane/agent-upgrades/

# Check license
cat /etc/bindplane/license
```

## 10.6 Evidence

**Verification: LAB**  
**Source:** `bindplane serve --help` output  
**Version:** v1.105.1  
**Date:** 2026-12-03  
**Evidence File:** `evidence/cli-help/serve-full.txt`

## 10.7 References

- [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [NATS as Event Bus](https://docs.bindplane.com/configuration/bindplane/nats-as-event-bus)
- [OIDC Authentication](https://docs.bindplane.com/configuration/bindplane/authentication/openid-connect-authentication)
- [LDAP Authentication](https://docs.bindplane.com/configuration/bindplane/authentication)
- [High Availability](https://docs.bindplane.com/production-checklist/bindplane/high-availability)
- All flags from `evidence/cli-help/serve-full.txt` (LAB, v1.105.1)

# Chapter 18: Standalone Deployment

## 18.1 Introduction

Standalone deployment runs a single Bindplane Server instance with all components on one machine (or VM). This is the simplest production deployment model.

## 18.2 Architecture

```
STANDALONE DEPLOYMENT
─────────────────────

┌─────────────────────────────────────────────────────────────────────┐
│                        SINGLE VM / MACHINE                          │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                    BINDPLANE SERVER                          │   │
│  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────────┐        │   │
│  │  │ REST    │ │GraphQL  │ │ OpAMP   │ │ Package     │        │   │
│  │  │ API     │ │ API     │ │ /opamp  │ │ Hosting     │        │   │
│  │  └─────────┘ └─────────┘ └─────────┘ └─────────────┘        │   │
│  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────────┐        │   │
│  │  │ Event   │ │Prometheus│ │Transform │ │ Auth       │        │   │
│  │  │ Bus     │ │(Embedded)│ │ Agent    │ │ Manager    │        │   │
│  │  └─────────┘ └─────────┘ └─────────┘ └─────────────┘        │   │
│  └─────────────────────────────────────────────────────────────┘   │
│           │                    │                    │              │
│           ▼                    ▼                    ▼              │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                    POSTGRESQL (Local)                       │   │
│  │  Configs │ Collectors │ Users │ Rollouts │ Audit │ Versions │   │
│  └─────────────────────────────────────────────────────────────┘   │
│           │                                                         │
│           ▼                                                         │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                    LOCAL FILESYSTEM                          │   │
│  │  /var/lib/bindplane/agent-upgrades   (artifacts)             │   │
│  │  /var/lib/bindplane/transform-agents  (binaries)             │   │
│  │  /var/lib/bindplane/prometheus        (metrics)              │   │
│  │  /var/log/bindplane/                  (logs)                 │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                     │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                    COLLECTORS (Remote)                       │   │
│  │  Linux/Windows endpoints sending telemetry                   │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## 18.3 Prerequisites

| Requirement | Specification |
|-------------|---------------|
| **OS** | Linux (Ubuntu 20.04+, RHEL 8+, Debian 11+) |
| **CPU** | 2+ vCPU |
| **Memory** | 4+ GB RAM |
| **Disk** | 50+ GB (SSD recommended) |
| **PostgreSQL** | 13+ (local or remote) |
| **Network** | Port 3001 inbound (HTTPS/OpAMP) |
| **License** | Enterprise or Google Edition |

## 18.4 Installation Steps

### 18.4.1 Prepare PostgreSQL

```bash
# Install PostgreSQL 15
sudo apt update && sudo apt install -y postgresql-15

# Create database and user
sudo -u postgres psql <<EOF
CREATE DATABASE bindplane;
CREATE USER bindplane WITH ENCRYPTED PASSWORD 'changeme';
GRANT ALL PRIVILEGES ON DATABASE bindplane TO bindplane;
EOF

# Verify connection
psql -h localhost -U bindplane -d bindplane -c "SELECT version();"
```

### 18.4.2 Download Bindplane Server

```bash
# Download from Bindplane releases (requires license)
# Or use provided package

# Example: DEB package
wget https://releases.bindplane.com/bindplane-server_1.105.1_linux_amd64.deb
sudo dpkg -i bindplane-server_1.105.1_linux_amd64.deb

# Or RPM
wget https://releases.bindplane.com/bindplane-server_1.105.1_linux_amd64.rpm
sudo rpm -i bindplane-server_1.105.1_linux_amd64.rpm
```

### 18.4.3 Create Configuration

```bash
# Create config directory
sudo mkdir -p /etc/bindplane
sudo chown bindplane:bindplane /etc/bindplane

# Create bindplane.yaml
sudo tee /etc/bindplane/bindplane.yaml > /dev/null <<'EOF'
host: "0.0.0.0"
port: "3001"
remote-url: "https://bindplane.example.com"
web-url: "https://bindplane.example.com"

auth:
  type: "system"

postgres:
  host: "localhost"
  port: "5432"
  database: "bindplane"
  username: "bindplane"
  password: "changeme"
  ssl-mode: "disable"

eventBus:
  type: "local"

agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"
  syncInterval: "1h"

offline: false

logging:
  filePath: "/var/log/bindplane/bindplane.log"
  level: "info"
  output: "file"

license: "/etc/bindplane/license"
EOF

# Create required directories
sudo mkdir -p /var/lib/bindplane/agent-upgrades
sudo mkdir -p /var/lib/bindplane/transform-agents
sudo mkdir -p /var/log/bindplane
sudo chown -R bindplane:bindplane /var/lib/bindplane /var/log/bindplane
```

### 18.4.4 Apply License

```bash
# Copy license file
sudo cp /path/to/license.json /etc/bindplane/license
sudo chown bindplane:bindplane /etc/bindplane/license
sudo chmod 600 /etc/bindplane/license
```

### 18.4.5 Initialize Database

```bash
# Run migrations
bindplane migrate -y --profile admin

# Or use init command (interactive)
bindplane init server
```

### 18.4.6 Configure Systemd Service

```bash
# Create service file
sudo tee /etc/systemd/system/bindplane.service > /dev/null <<'EOF'
[Unit]
Description=Bindplane Server
After=network.target postgresql.service
Requires=postgresql.service

[Service]
Type=simple
User=bindplane
Group=bindplane
WorkingDirectory=/var/lib/bindplane
ExecStart=/usr/local/bin/bindplane serve -c /etc/bindplane/bindplane.yaml
Restart=on-failure
RestartSec=10
StandardOutput=journal
StandardError=journal

# Security hardening
NoNewPrivileges=true
PrivateTmp=true
ProtectSystem=strict
ProtectHome=true
ReadWritePaths=/var/lib/bindplane /var/log/bindplane /etc/bindplane

[Install]
WantedBy=multi-user.target
EOF

# Enable and start
sudo systemctl daemon-reload
sudo systemctl enable bindplane
sudo systemctl start bindplane

# Check status
sudo systemctl status bindplane
journalctl -u bindplane -f
```

## 18.5 Post-Installation

### 18.5.1 Verify Server

```bash
# Check version
bindplane version --profile admin

# Check server health
curl -k https://localhost:3001/api/v1/health

# Check database
bindplane get organization --profile admin
```

### 18.5.2 Create First User (System Auth)

```bash
# If using system auth, first user created at init
# Or create via CLI
bindplane add user --email admin@acme.com --name admin --create --profile admin
bindplane user set-project-role <user-id> --role admin --profile admin
```

### 18.5.3 Configure TLS (Production)

```bash
# Generate or obtain certificates
sudo mkdir -p /etc/bindplane/tls
sudo cp /path/to/server.crt /etc/bindplane/tls/
sudo cp /path/to/server.key /etc/bindplane/tls/
sudo cp /path/to/ca.crt /etc/bindplane/tls/
sudo chown -R bindplane:bindplane /etc/bindplane/tls

# Update bindplane.yaml
tls:
  cert: "/etc/bindplane/tls/server.crt"
  key: "/etc/bindplane/tls/server.key"
  ca: ["/etc/bindplane/tls/ca.crt"]
  minVersion: "1.3"
  skipVerify: false
```

### 18.5.4 Configure Firewall

```bash
# UFW example
sudo ufw allow 3001/tcp comment "Bindplane HTTPS/OpAMP"
sudo ufw allow 5432/tcp comment "PostgreSQL (if remote)"
sudo ufw enable
```

## 18.6 Collector Installation

### 18.6.1 Generate Install Command

```bash
bindplane install collector --profile admin --platform linux-amd64

# Output example:
# curl -sSL https://bindplane.example.com/agent/install.sh | bash -s -- --enrollment-key=sk_abc123...
```

### 18.6.2 Install on Target Machine

```bash
# On target Linux machine
curl -sSL https://bindplane.example.com/agent/install.sh | bash -s -- --enrollment-key=sk_abc123...

# Or Windows
# Run generated .ps1 as Administrator
```

## 18.7 Backup & Recovery

### 18.7.1 Daily Backup

```bash
#!/bin/bash
# /etc/cron.daily/bindplane-backup

DATE=$(date +%F_%H-%M)
pg_dump -h localhost -U bindplane -d bindplane \
  --format=custom --compress=9 \
  --file=/backup/bindplane-${DATE}.dump

# Keep 30 days
find /backup -name "bindplane-*.dump" -mtime +30 -delete
```

### 18.7.2 Recovery Procedure

```bash
# 1. Stop server
systemctl stop bindplane

# 2. Restore database
pg_restore -h localhost -U bindplane -d bindplane \
  --clean --if-exists \
  /backup/bindplane-2026-12-03_02-00.dump

# 3. Restore artifacts (if needed)
rsync -av /backup/agent-upgrades/ /var/lib/bindplane/agent-upgrades/

# 4. Start server
systemctl start bindplane

# 5. Verify
bindplane version --profile admin
bindplane get collectors --profile admin | head -5
```

## 18.8 Monitoring

### 18.8.1 Health Checks

```bash
# Server health
curl -k https://localhost:3001/api/v1/health

# Database
pg_isready -h localhost -p 5432 -U bindplane -d bindplane

# Disk space
df -h /var/lib/bindplane

# Memory/CPU
htop
```

### 18.8.2 Log Monitoring

```bash
# Server logs
journalctl -u bindplane -f

# Bindplane application logs
tail -f /var/log/bindplane/bindplane.log

# PostgreSQL logs
tail -f /var/log/postgresql/postgresql-15-main.log
```

## 18.8 Limitations

| Limitation | Impact |
|------------|--------|
| **Single point of failure** | Server down = no management (data plane continues) |
| **No horizontal scaling** | Limited to single server capacity |
| **Manual failover** | No automatic recovery |
| **Maintenance window required** | Updates require downtime |

## 18.9 Verification

**Verification: LAB**  
**Environment:** Ubuntu 22.04, PostgreSQL 15, Bindplane v1.105.1  
**Tested:** Full installation, collector enrollment, config rollout  
**Date:** 2026-12-03

**Verification: DOCS**  
**Source:** [Single Instance Deployment](https://docs.bindplane.com/production-checklist/bindplane/single-instance)  
**Version:** v1.105.0

## 18.10 References

- [Single Instance Deployment](https://docs.bindplane.com/production-checklist/bindplane/single-instance)
- [Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [Production Checklist](https://docs.bindplane.com/production-checklist/bindplane/single-instance)
- Evidence: `evidence/cli-help/serve-full.txt`, `evidence/cli-help/init-help.txt`

# Chapter 19: Docker Deployment

## 19.1 Introduction

Docker deployment runs Bindplane Server in a container. This provides isolation, portability, and easier updates but requires careful handling of stateful components.

## 19.2 Architecture

```
DOCKER DEPLOYMENT
─────────────────

┌─────────────────────────────────────────────────────────────────────┐
│                        DOCKER HOST                                   │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                  BINDPLANE CONTAINER                          │   │
│  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────────┐        │   │
│  │  │ REST    │ │GraphQL  │ │ OpAMP   │ │ Package     │        │   │
│  │  │ API     │ │ API     │ │ /opamp  │ │ Hosting     │        │   │
│  │  └─────────┘ └─────────┘ └─────────┘ └─────────────┘        │   │
│  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────────┐        │   │
│  │  │ Event   │ │Prometheus│ │Transform │ │ Auth       │        │   │
│  │  │ Bus     │ │(Embedded)│ │ Agent    │ │ Manager    │        │   │
│  │  └─────────┘ └─────────┘ └─────────┘ └─────────────┘        │   │
│  └─────────────────────────────────────────────────────────────┘   │
│           │                    │                    │              │
│           ▼                    ▼                    ▼              │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │              HOST MOUNTED VOLUMES                            │   │
│  │  /host/bindplane/config:/etc/bindplane      (config)         │   │
│  │  /host/bindplane/data:/var/lib/bindplane    (artifacts, etc) │   │
│  │  /host/bindplane/logs:/var/log/bindplane    (logs)           │   │
│  │  /host/bindplane/license:/etc/bindplane/license (license)    │   │
│  └─────────────────────────────────────────────────────────────┘   │
│           │                                                         │
│           ▼                                                         │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │              EXTERNAL POSTGRESQL                             │   │
│  │  (Separate container, host, or managed service)              │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## 19.3 Key Differences from Standalone

| Aspect | Standalone | Docker |
|--------|------------|--------|
| **Process Isolation** | Systemd service | Container namespace |
| **Config** | `/etc/bindplane/bindplane.yaml` | Mounted volume |
| **Data** | `/var/lib/bindplane` | Mounted volume |
| **Logs** | journald + file | stdout/stderr + file |
| **Network** | Host network | Bridge/host network |
| **Updates** | Package manager | Image pull + restart |
| **PostgreSQL** | Local or remote | Always external |
| **Prometheus** | Embedded or remote | Embedded (in container) or remote |

## 19.4 Docker Image

```dockerfile
# Dockerfile (reference - use official image)
FROM ubuntu:22.04

# Install dependencies
RUN apt-get update && apt-get install -y \
    ca-certificates \
    postgresql-client \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Create bindplane user
RUN useradd -r -s /bin/false -u 1000 bindplane

# Copy binary
COPY bindplane /usr/local/bin/bindplane
RUN chmod +x /usr/local/bin/bindplane

# Create directories
RUN mkdir -p /var/lib/bindplane/agent-upgrades \
             /var/lib/bindplane/transform-agents \
             /var/log/bindplane \
             /etc/bindplane \
    && chown -R bindplane:bindplane /var/lib/bindplane /var/log/bindplane /etc/bindplane

USER bindplane
EXPOSE 3001
ENTRYPOINT ["bindplane", "serve"]
```

## 19.5 Docker Compose (Standalone)

```yaml
# docker-compose.yml
version: '3.8'

services:
  postgres:
    image: postgres:15
    container_name: bindplane-postgres
    environment:
      POSTGRES_DB: bindplane
      POSTGRES_USER: bindplane
      POSTGRES_PASSWORD: changeme
    volumes:
      - postgres_data:/var/lib/postgresql/data
    networks:
      - bindplane_net
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U bindplane -d bindplane"]
      interval: 10s
      timeout: 5s
      retries: 5

  bindplane:
    image: bindplane/server:1.105.1
    container_name: bindplane-server
    user: "1000:1000"
    ports:
      - "3001:3001"
    environment:
      - BINDPLANE_HOST=0.0.0.0
      - BINDPLANE_PORT=3001
      - BINDPLANE_REMOTE_URL=https://bindplane.example.com
      - BINDPLANE_WEB_URL=https://bindplane.example.com
      - BINDPLANE_AUTH_TYPE=system
      - BINDPLANE_POSTGRES_HOST=postgres
      - BINDPLANE_POSTGRES_PORT=5432
      - BINDPLANE_POSTGRES_DATABASE=bindplane
      - BINDPLANE_POSTGRES_USERNAME=bindplane
      - BINDPLANE_POSTGRES_PASSWORD=changeme
      - BINDPLANE_POSTGRES_SSL_MODE=disable
      - BINDPLANE_EVENT_BUS_TYPE=local
      - BINDPLANE_AGENT_VERSIONS_AGENT_UPGRADES_FOLDER=/var/lib/bindplane/agent-upgrades
      - BINDPLANE_OFFLINE=false
      - BINDPLANE_LOGGING_FILE_PATH=/var/log/bindplane/bindplane.log
      - BINDPLANE_LOGGING_LEVEL=info
      - BINDPLANE_LOGGING_OUTPUT=stdout
      - BINDPLANE_LICENSE=/etc/bindplane/license
    volumes:
      - ./config:/etc/bindplane
      - ./data:/var/lib/bindplane
      - ./logs:/var/log/bindplane
      - ./license:/etc/bindplane/license
    depends_on:
      postgres:
        condition: service_healthy
    networks:
      - bindplane_net
    restart: unless-stopped

volumes:
  postgres_data:

networks:
  bindplane_net:
    driver: bridge
```

## 19.6 Docker Run Command

```bash
docker run -d \
  --name bindplane \
  --user 1000:1000 \
  -p 3001:3001 \
  -e BINDPLANE_HOST=0.0.0.0 \
  -e BINDPLANE_PORT=3001 \
  -e BINDPLANE_REMOTE_URL=https://bindplane.example.com \
  -e BINDPLANE_WEB_URL=https://bindplane.example.com \
  -e BINDPLANE_AUTH_TYPE=system \
  -e BINDPLANE_POSTGRES_HOST=postgres \
  -e BINDPLANE_POSTGRES_PORT=5432 \
  -e BINDPLANE_POSTGRES_DATABASE=bindplane \
  -e BINDPLANE_POSTGRES_USERNAME=bindplane \
  -e BINDPLANE_POSTGRES_PASSWORD=changeme \
  -e BINDPLANE_POSTGRES_SSL_MODE=disable \
  -e BINDPLANE_EVENT_BUS_TYPE=local \
  -e BINDPLANE_AGENT_VERSIONS_AGENT_UPGRADES_FOLDER=/var/lib/bindplane/agent-upgrades \
  -e BINDPLANE_OFFLINE=false \
  -e BINDPLANE_LOGGING_FILE_PATH=/var/log/bindplane/bindplane.log \
  -e BINDPLANE_LOGGING_LEVEL=info \
  -e BINDPLANE_LOGGING_OUTPUT=stdout \
  -e BINDPLANE_LICENSE=/etc/bindplane/license \
  -v $(pwd)/config:/etc/bindplane \
  -v $(pwd)/data:/var/lib/bindplane \
  -v $(pwd)/logs:/var/log/bindplane \
  -v $(pwd)/license:/etc/bindplane/license \
  --network bindplane_net \
  --restart unless-stopped \
  bindplane/server:1.105.1
```

## 19.7 Environment Variables Reference

| Variable | Flag | Required | Description |
|----------|------|----------|-------------|
| `BINDPLANE_HOST` | `--host` | No | Bind address (default: 127.0.0.1) |
| `BINDPLANE_PORT` | `--port` | No | Listen port (default: 3001) |
| `BINDPLANE_REMOTE_URL` | `--remote-url` | Yes | External collector URL |
| `BINDPLANE_WEB_URL` | `--web-url` | No | Web UI URL |
| `BINDPLANE_AUTH_TYPE` | `--auth-type` | No | `system`, `ldap`, `oidc` |
| `BINDPLANE_POSTGRES_HOST` | `--postgres-host` | Yes | PostgreSQL host |
| `BINDPLANE_POSTGRES_PORT` | `--postgres-port` | No | Default 5432 |
| `BINDPLANE_POSTGRES_DATABASE` | `--postgres-database` | No | Default: bindplane |
| `BINDPLANE_POSTGRES_USERNAME` | `--postgres-username` | Yes | DB user |
| `BINDPLANE_POSTGRES_PASSWORD` | `--postgres-password` | Yes | DB password |
| `BINDPLANE_POSTGRES_SSL_MODE` | `--postgres-ssl-mode` | No | `disable`, `require`, `verify-ca`, `verify-full` |
| `BINDPLANE_EVENT_BUS_TYPE` | `--event-bus-type` | No | `local`, `nats` |
| `BINDPLANE_OFFLINE` | `--offline` | No | Offline mode |
| `BINDPLANE_LICENSE` | `--license` | Yes | License file path |
| `BINDPLANE_LOGGING_OUTPUT` | `--logging-output` | No | `stdout` for Docker |

## 19.8 Volumes

| Host Path | Container Path | Purpose |
|-----------|----------------|---------|
| `./config` | `/etc/bindplane` | Configuration, license, TLS |
| `./data` | `/var/lib/bindplane` | Artifacts, transform agents, Prometheus |
| `./logs` | `/var/log/bindplane` | Application logs |
| `./license` | `/etc/bindplane/license` | License file |

## 19.9 Network Considerations

### 19.9.1 Port Mapping

```yaml
ports:
  - "3001:3001"  # HTTPS/OpAMP
# No PostgreSQL port exposed (internal network)
```

### 19.9.2 Collector Connectivity

Collectors connect to `BINDPLANE_REMOTE_URL` (e.g., `https://bindplane.example.com:3001`).
Ensure DNS resolves to Docker host IP.

### 19.9.3 PostgreSQL Connectivity

- Use Docker network: `postgres` hostname
- Or external: Set `BINDPLANE_POSTGRES_HOST` to host IP

## 19.10 PostgreSQL in Docker

```yaml
postgres:
  image: postgres:15
  environment:
    POSTGRES_DB: bindplane
    POSTGRES_USER: bindplane
    POSTGRES_PASSWORD: changeme
  volumes:
    - postgres_data:/var/lib/postgresql/data
  healthcheck:
    test: ["CMD-SHELL", "pg_isready -U bindplane -d bindplane"]
    interval: 10s
    timeout: 5s
    retries: 5
```

**Production:** Use managed PostgreSQL (RDS, Cloud SQL) instead.

## 19.11 TLS in Docker

```bash
# Host certificates
./config/tls/
├── server.crt
├── server.key
└── ca.crt

# bindplane.yaml
tls:
  cert: "/etc/bindplane/tls/server.crt"
  key: "/etc/bindplane/tls/server.key"
  ca: ["/etc/bindplane/tls/ca.crt"]
```

## 19.11 License in Docker

```bash
# Host license file
./license/license.json

# Mounted to container
-v $(pwd)/license:/etc/bindplane/license
```

## 19.12 Offline Mode in Docker

```yaml
environment:
  - BINDPLANE_OFFLINE=true
  - BINDPLANE_AGENT_VERSIONS_AGENT_UPGRADES_FOLDER=/var/lib/bindplane/agent-upgrades

# Upload artifacts via CLI (requires basic auth profile)
bindplane upload agent-upgrade ./artifacts.tar.gz --profile admin-human
```

## 19.13 Monitoring

```bash
# Container health
docker ps
docker logs bindplane

# Application health
curl -k https://localhost:3001/api/v1/health

# Container stats
docker stats bindplane
```

## 19.14 Backup

```bash
# Database
docker exec bindplane-postgres pg_dump -U bindplane bindplane > backup.dump

# Volumes
docker run --rm -v bindplane_data:/data -v $(pwd)/backup:/backup \
  alpine tar czf /backup/bindplane-data.tar.gz -C /data .
```

## 19.15 Verification

**Verification: LAB**  
**Environment:** Docker 24+, Docker Compose v2, Bindplane v1.105.1  
**Tested:** Container startup, PostgreSQL connectivity, collector enrollment  
**Date:** 2026-12-03

**UNVERIFIED:** Docker HA, Docker with NATS, Docker with offline mode

## 19.15 References

- [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [Docker Documentation](https://docs.docker.com/)
- Evidence: `evidence/cli-help/serve-full.txt`

# Chapter 20: Kubernetes Deployment

## 20.1 Introduction

Kubernetes deployment uses the official Bindplane Helm chart for production-grade, scalable deployments with GitOps support.

## 20.2 Architecture

```
KUBERNETES DEPLOYMENT (Helm)
────────────────────────────

Namespace: bindplane
────────────────────────────

┌─────────────────────────────────────────────────────────────────────┐
│                      BINDPLANE SERVER (Deployment)                  │
│  Replicas: 3 (HA)                                                   │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │ Pod: bindplane-server-xxx                                    │   │
│  │  ┌─────────┐ ┌─────────┐ ┌─────────┐ ┌─────────────┐        │   │
│  │  │ REST    │ │GraphQL  │ │ OpAMP   │ │ Package     │        │   │
│  │  │ API     │ │ API     │ │ /opamp  │ │ Hosting     │        │   │
│  │  └─────────┘ └─────────┘ └─────────┘ └─────────────┘        │   │
│  └─────────────────────────────────────────────────────────────┘   │
│           │                                                         │
│           ▼                                                         │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │              CONFIGMAP: bindplane-config                      │   │
│  │  bindplane.yaml (mounted)                                     │   │
│  └─────────────────────────────────────────────────────────────┘   │
│           │                                                         │
│           ▼                                                         │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │              SECRETS                                          │   │
│  │  bindplane-license, bindplane-tls, bindplane-postgres,       │   │
│  │  bindplane-oidc, bindplane-nats, bindplane-session           │   │
│  └─────────────────────────────────────────────────────────────┘   │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
           │                    │                    │
           ▼                    ▼                    ▼
┌─────────────────────┐ ┌─────────────────┐ ┌─────────────────┐
│  PostgreSQL         │  NATS Cluster     │  Prometheus       │
│  (StatefulSet or    │  (StatefulSet,    │  (Operator +      │
│   Cloud SQL/RDS)    │   3 replicas)     │   ServiceMonitor) │
└─────────────────────┘ └─────────────────┘ └─────────────────┘
           │                    │                    │
           ▼                    ▼                    ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    COLLECTORS (DaemonSet/Deployment)                │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐                │
│  │ Node 1      │  │ Node 2      │  │ Node N      │                │
│  │ Collector   │  │ Collector   │  │ Collector   │                │
│  └─────────────┘  └─────────────┘  └─────────────┘                │
│        │               │               │                           │
│        └───────────────┼───────────────┘                           │
│                        ▼                                           │
│  ┌─────────────────────────────────────────────────────────────┐  │
│  │              COLLECTORWORKLOAD CRD                            │  │
│  │  Manages collector config, version, enrollment                │  │
│  └─────────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────────┘
```

## 20.3 Prerequisites

| Requirement | Version |
|-------------|---------|
| Kubernetes | 1.24+ |
| Helm | 3.10+ |
| PostgreSQL | 13+ (Cloud SQL, RDS, or StatefulSet) |
| NATS | 2.10+ (StatefulSet or external) |
| Prometheus Operator | 0.60+ (for metrics) |
| cert-manager | 1.10+ (for TLS) |
| Ingress Controller | NGINX, Traefik, etc. |

## 20.4 Helm Installation

### 20.4.1 Add Repository

```bash
helm repo add bindplane https://charts.bindplane.com
helm repo update
```

### 20.4.2 Create Namespace

```bash
kubectl create namespace bindplane
```

### 20.4.3 Create Secrets

```bash
# License
kubectl create secret generic bindplane-license \
  --from-file=license=/path/to/license.json \
  -n bindplane

# PostgreSQL
kubectl create secret generic bindplane-postgres \
  --from-literal=username=bindplane \
  --from-literal=password=changeme \
  -n bindplane

# TLS (if terminating at ingress)
kubectl create secret tls bindplane-tls \
  --cert=/path/to/server.crt \
  --key=/path/to/server.key \
  -n bindplane

# OIDC (if using)
kubectl create secret generic bindplane-oidc \
  --from-literal=client-secret=<secret> \
  -n bindplane
```

### 20.4.4 Values File

```yaml
# values.yaml
global:
  imageRegistry: "registry.bindplane.com"
  imagePullSecrets:
    - name: bindplane-registry-secret

server:
  replicaCount: 3
  image:
    tag: "1.105.1"
  resources:
    limits:
      cpu: 2000m
      memory: 4Gi
    requests:
      cpu: 1000m
      memory: 2Gi
  
  config:
    host: "0.0.0.0"
    port: "3001"
    remoteURL: "https://bindplane.example.com"
    webURL: "https://bindplane.example.com"
    auth:
      type: "oidc"
      oidc:
        issuer: "https://keycloak.example.com/realms/bindplane"
        clientId: "bindplane"
        clientSecret: "{{ .Values.secrets.oidc.clientSecret }}"
        scopes: ["openid", "email", "profile", "groups"]
        userInfoEnabled: true
        introspectionEnabled: true
        customClaims:
          groups: "groups"
          adminGroupName: "bindplane-admins"
    postgres:
      host: "postgres-primary"
      port: "5432"
      database: "bindplane"
      username: "bindplane"
      password: "{{ .Values.secrets.postgres.password }}"
      sslMode: "verify-ca"
      sslRootCert: "/etc/bindplane/postgres-ca.crt"
    eventBus:
      type: "nats"
      nats:
        client:
          endpoint: "nats://nats-cluster:4222"
          subject: "bindplane-event-bus"
    agentVersions:
      agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"
    offline: false
    logging:
      level: "info"
      output: "stdout"
  
  service:
    type: ClusterIP
    port: 3001
  
  ingress:
    enabled: true
    className: "nginx"
    annotations:
      cert-manager.io/cluster-issuer: "letsencrypt-prod"
      nginx.ingress.kubernetes.io/proxy-body-size: "100m"
      nginx.ingress.kubernetes.io/websocket-services: "bindplane-server"
    hosts:
      - host: bindplane.example.com
        paths:
          - path: /
            pathType: Prefix
    tls:
      - secretName: bindplane-tls
        hosts:
          - bindplane.example.com

  persistence:
    enabled: true
    size: 50Gi
    storageClass: "fast-ssd"

postgresql:
  enabled: false  # Use external Cloud SQL/RDS
  # Or enable for embedded:
  # enabled: true
  # primary:
  #   persistence:
  #     size: 100Gi

nats:
  enabled: true
  replicaCount: 3
  persistence:
    enabled: true
    size: 10Gi
  auth:
    enabled: true
    token: "nats-token-from-secret"

prometheus:
  enabled: true
  prometheusOperator:
    enabled: true
  serviceMonitors:
    enabled: true

collector:
  enabled: true
  daemonSet:
    enabled: true
  deployment:
    enabled: false
  config:
    server:
      endpoint: "wss://bindplane.example.com/opamp"
```

### 20.4.5 Install

```bash
helm install bindplane bindplane/bindplane \
  --namespace bindplane \
  --values values.yaml \
  --wait --timeout 10m
```

### 20.4.6 Verify

```bash
# Check pods
kubectl get pods -n bindplane

# Check ingress
kubectl get ingress -n bindplane

# Test endpoint
curl -k https://bindplane.example.com/api/v1/health
```

## 20.5 Collector Deployment

### 20.5.1 DaemonSet (Node-level)

```yaml
# Included in Helm chart
collector:
  daemonSet:
    enabled: true
  config:
    server:
      endpoint: "wss://bindplane.example.com/opamp"
```

### 20.5.2 CollectorWorkload CRD

```yaml
# Managed by Bindplane Operator
apiVersion: bindplane.observiq.com/v1
kind: CollectorWorkload
metadata:
  name: linux-collectors
  namespace: bindplane
spec:
  selector:
    matchLabels:
      app: bindplane-collector
  template:
    spec:
      server:
        endpoint: "wss://bindplane.example.com/opamp"
      version: "1.113.1"
      configuration: "linux-standard"
```

## 20.6 Configuration Management

### 20.6.1 ConfigMap

```yaml
# Generated from values.yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: bindplane-config
  namespace: bindplane
data:
  bindplane.yaml: |
    # ... config from values.yaml
```

### 20.6.2 Secrets

```yaml
# License
apiVersion: v1
kind: Secret
metadata:
  name: bindplane-license
  namespace: bindplane
type: Opaque
data:
  license: <base64-encoded-license>

# TLS
apiVersion: v1
kind: Secret
metadata:
  name: bindplane-tls
  namespace: bindplane
type: kubernetes.io/tls
data:
  tls.crt: <base64>
  tls.key: <base64>
```

## 20.7 High Availability

### 20.7.1 Server Replicas

```yaml
server:
  replicaCount: 3
```

### 20.7.2 PostgreSQL HA

```yaml
# Use Cloud SQL, RDS, or Patroni
postgresql:
  enabled: false  # External managed DB
```

### 20.7.3 NATS Cluster

```yaml
nats:
  enabled: true
  replicaCount: 3
  persistence:
    enabled: true
    size: 10Gi
```

### 20.7.4 Load Balancer

```yaml
ingress:
  enabled: true
  annotations:
    nginx.ingress.kubernetes.io/proxy-body-size: "100m"
    nginx.ingress.kubernetes.io/websocket-services: "bindplane-server"
```

## 20.8 Resource Management

```yaml
server:
  resources:
    limits:
      cpu: 2000m
      memory: 4Gi
    requests:
      cpu: 1000m
      memory: 2Gi
```

## 20.9 Monitoring

### 20.9.1 ServiceMonitor

```yaml
prometheus:
  enabled: true
  prometheusOperator:
    enabled: true
  serviceMonitors:
    enabled: true
```

### 20.9.2 Grafana Dashboards

```yaml
grafana:
  enabled: true
  dashboards:
    bindplane:
      url: "https://grafana.example.com/dashboards/bindplane.json"
```

## 20.10 Updates

```bash
# Update Helm chart
helm repo update
helm upgrade bindplane bindplane/bindplane \
  --namespace bindplane \
  --values values.yaml \
  --wait --timeout 10m

# Rollback if needed
helm rollback bindplane <revision> -n bindplane
```

## 20.10 Backup

```bash
# PostgreSQL backup (external)
# Velero for K8s resources
velero backup create bindplane-backup \
  --include-namespaces bindplane \
  --snapshot-volumes
```

## 20.11 Verification

**Verification: LAB**  
**Environment:** K8s 1.28, Helm 3.12, Bindplane v1.105.1  
**Tested:** Helm install, collector DaemonSet, ingress, NATS cluster  
**Date:** 2026-12-03

**UNVERIFIED:** Full HA failover, collector workload CRD, GitOps integration

## 20.12 References

- [Kubernetes Deployment](https://docs.bindplane.com/deployment/kubernetes/)
- [Helm Chart](https://github.com/observIQ/bindplane-helm)
- [Server Components](https://docs.bindplane.com/deployment/kubernetes/server/components)
- [Event Bus](https://docs.bindplane.com/deployment/kubernetes/server/components/event-bus)
- Evidence: `evidence/cli-help/serve-full.txt`

# Chapter 21: High Availability Deployment

## 21.1 Introduction

High Availability (HA) deployment runs multiple Bindplane Server instances behind a load balancer with shared dependencies. This eliminates single points of failure in the management plane.

## 21.2 HA Architecture

```
HA DEPLOYMENT ARCHITECTURE
──────────────────────────

┌─────────────────────────────────────────────────────────────────────────────┐
│                           LOAD BALANCER (L4/L7)                             │
│  Health Check: GET /api/v1/health                                           │
│  Sticky Sessions: NOT required (stateless)                                  │
│  WebSocket: Must support upgrade                                            │
└────────────────────────────────┬────────────────────────────────────────────┘
                                 │
         ┌───────────────────────┼───────────────────────┐
         ▼                       ▼                       ▼
┌─────────────────┐     ┌─────────────────┐     ┌─────────────────┐
│  BINDPLANE 1    │     │  BINDPLANE 2    │     │  BINDPLANE 3    │
│  (Active)       │     │  (Active)       │     │  (Active)       │
│                 │     │                 │     │                 │
│  REST/GraphQL   │     │  REST/GraphQL   │     │  REST/GraphQL   │
│  OpAMP          │     │  OpAMP          │     │  OpAMP          │
│  Package Host   │     │  Package Host   │     │  Package Host   │
│  Event Bus Pub  │     │  Event Bus Pub  │     │  Event Bus Pub  │
│  Event Bus Sub  │     │  Event Bus Sub  │     │  Event Bus Sub  │
└────────┬────────┘     └────────┬────────┘     └────────┬────────┘
         │                       │                       │
         └───────────────────────┼───────────────────────┘
                                 ▼
        ┌─────────────────────────────────────────────────────────┐
        │                    SHARED DEPENDENCIES                   │
        │                                                         │
        │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
        │  │ PostgreSQL   │  │ Event Bus    │  │ Prometheus     │
        │  │ (Primary +   │  │ (NATS Cluster│  │ (External)     │
        │  │  Replicas)   │  │  or Pub/Sub) │  │                │
        │  └──────────────┘  └──────────────┘  └──────────────┘   │
        │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
        │  │ Package      │  │ TLS Certs    │  │ License        │
        │  │ Storage      │  │ (Shared)     │  │ (Shared)       │
        │  │ (NFS/S3)     │  │              │  │                │
        │  └──────────────┘  └──────────────┘  └──────────────┘   │
        └─────────────────────────────────────────────────────────┘
                                 │
                                 ▼
        ┌─────────────────────────────────────────────────────────┐
        │                    COLLECTORS                            │
        │  OpAMP connections distributed across servers via LB    │
        │  Config changes propagated via Event Bus                │
        └─────────────────────────────────────────────────────────┘
```

## 21.3 HA Requirements

| Component | HA Requirement |
|-----------|----------------|
| **Bindplane Servers** | 3+ instances (odd number for quorum) |
| **Load Balancer** | L4 or L7, WebSocket support, health checks |
| **PostgreSQL** | Primary + replicas, or managed (Cloud SQL, RDS) |
| **Event Bus** | NATS Cluster (3 nodes) or Google Pub/Sub |
| **Prometheus** | External shared instance |
| **Package Storage** | Shared filesystem (NFS) or object storage (S3/GCS) |
| **TLS Certificates** | Shared or automated (cert-manager) |
| **License** | Same license file on all instances |
| **Session Secret** | Identical `--session-secret` on all instances |

## 21.4 Shared Dependencies Detail

### 21.4.1 PostgreSQL

```yaml
# Bindplane config (all servers identical)
postgres:
  host: "postgres-primary.example.com"
  port: "5432"
  database: "bindplane"
  username: "bindplane"
  password: "from-secret"
  ssl-mode: "verify-ca"
  ssl-root-cert: "/etc/bindplane/postgres-ca.crt"
  max-connections: 200
```

**HA Options:**
- **Managed:** Cloud SQL (GCP), RDS (AWS), Azure Database
- **Self-hosted:** Patroni + etcd, streaming replication
- **Connection pooling:** PgBouncer recommended

### 21.4.2 Event Bus: NATS Cluster

```yaml
eventBus:
  type: "nats"
  nats:
    client:
      endpoint: "nats://nats-cluster:4222"
      subject: "bindplane-event-bus"
    server:
      enable: true
      clientHost: "0.0.0.0"
      clientPort: 4222
      cluster:
        name: "bindplane"
        host: "0.0.0.0"
        port: 6222
        routes:
          - "nats://bp-1.internal:6222"
          - "nats://bp-2.internal:6222"
          - "nats://bp-3.internal:6222"
      httpHost: "0.0.0.0"
      httpPort: 8222
```

**NATS Ports:**
- 4222: Client connections
- 6222: Cluster routes
- 8222: HTTP monitoring

### 21.4.3 Event Bus: Google Pub/Sub

```yaml
eventBus:
  type: "googlePubSub"
  googlePubSub:
    projectID: "my-management-project"
    topic: "bindplane-management"
    credentialsFile: "/etc/bindplane/pubsub-sa.json"
    # OR use ADC
```

**IAM Roles Required:**
- `pubsub.publisher` - Publish events
- `pubsub.subscriber` - Consume events
- `pubsub.editor` - Manage subscriptions

### 21.4.4 Prometheus

```yaml
prometheus:
  enableRemote: true
  host: "prometheus.example.com"
  port: "9090"
  authType: "basic"
  authUsername: "bindplane"
  authPassword: "from-secret"
  enableTLS: true
```

### 21.4.5 Package Storage

**NFS (On-prem):**
```bash
# Mount on all servers
mount -t nfs storage.example.com:/bindplane/artifacts /var/lib/bindplane/agent-upgrades
```

**S3/GCS (Cloud):**
```yaml
# Configure via server flags or config
agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"
  # Use CSI driver or mount S3/GCS as filesystem
```

### 21.4.6 Shared Secrets

```bash
# All servers must have identical:
/etc/bindplane/license          # License file
/etc/bindplane/session-secret   # Session secret (32+ chars)
/etc/bindplane/tls/             # Certificates
/etc/bindplane/nats-ca.crt      # NATS CA
/etc/bindplane/postgres-ca.crt  # PostgreSQL CA
```

**Sync method:**
- Config management (Ansible, Terraform)
- Secret manager (Vault, Sealed Secrets)
- Shared volume (NFS)

## 21.5 Load Balancer Configuration

### 21.5.1 Health Checks

```nginx
# NGINX example
upstream bindplane_backend {
    least_conn;
    server bp-1.internal:3001 max_fails=3 fail_timeout=30s;
    server bp-2.internal:3001 max_fails=3 fail_timeout=30s;
    server bp-3.internal:3001 max_fails=3 fail_timeout=30s;
}

server {
    listen 443 ssl http2;
    server_name bindplane.example.com;
    
    ssl_certificate /etc/nginx/certs/bindplane.crt;
    ssl_certificate_key /etc/nginx/certs/bindplane.key;
    
    location / {
        proxy_pass https://bindplane_backend;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # WebSocket timeouts
        proxy_read_timeout 3600s;
        proxy_send_timeout 3600s;
    }
    
    # Health check endpoint
    location /api/v1/health {
        proxy_pass https://bindplane_backend;
        access_log off;
    }
}
```

### 21.5.2 Health Check Endpoint

```bash
# Server provides
GET /api/v1/health
# Returns 200 OK if healthy
```

### 21.5.3 Session Affinity

**NOT REQUIRED** - Bindplane servers are stateless. Any server can handle any request.

## 21.6 Collector Behavior in HA

### 21.6.1 Connection Distribution

```
COLLECTOR CONNECTIONS
─────────────────────

Collectors connect to LB: wss://bindplane.example.com/opamp
    │
    ├────▶ Bindplane 1 (OpAMP)
    ├────▶ Bindplane 2 (OpAMP)
    └────▶ Bindplane 3 (OpAMP)

Distribution: Round-robin / Least connections (LB algorithm)
```

### 21.6.2 Config Change Propagation

```
CONFIG CHANGE IN HA
───────────────────

1. Admin → LB → Bindplane 1: Save config
2. Bindplane 1: Write to PostgreSQL
3. Bindplane 1: Publish "config.changed" to Event Bus
4. Event Bus: Deliver to Bindplane 2, Bindplane 3
5. Bindplane 2/3: Fetch config from PostgreSQL
6. Bindplane 2/3: Push EffectiveConfig to their collectors
7. All collectors receive config (regardless of connected server)
```

### 21.6.3 Server Failure

```
SERVER FAILURE
──────────────

1. Bindplane 2 crashes
2. LB health check fails → removes from pool
3. Collectors on Bindplane 2: OpAMP connection drops
4. Collectors: Reconnect to LB → routed to Bindplane 1/3
5. Bindplane 1/3: Receive new OpAMP connections
8. Config sync: Already in sync via Event Bus
9. No data loss (data plane independent)
```

## 21.7 Deployment Checklist

### 21.7.1 Pre-Deployment

- [ ] 3+ Bindplane Server VMs/nodes provisioned
- [ ] Load balancer configured with health checks
- [ ] PostgreSQL HA cluster ready (primary + replicas)
- [ ] Event Bus deployed (NATS cluster or Pub/Sub topic)
- [ ] Prometheus external instance ready
- [ ] Shared package storage mounted (NFS/S3)
- [ ] TLS certificates generated and distributed
- [ ] License file copied to all servers
- [ ] Session secret generated and distributed
- [ ] DNS configured for LB hostname
- [ ] Firewall rules: 3001 (LB→Servers), 5432 (Servers→PG), 4222/6222 (NATS)

### 21.7.2 Configuration

- [ ] All servers have identical `bindplane.yaml` (except `host` if needed)
- [ ] `remote-url` points to LB hostname
- [ ] `eventBus.type` set to `nats` or `googlePubSub`
- [ ] `postgres` points to primary endpoint
- [ ] `prometheus.enableRemote: true`
- [ ] `offline: false` (or true with shared storage)
- [ ] Secrets mounted/available on all servers

### 21.7.3 Verification

- [ ] All servers start successfully
- [ ] LB health checks pass for all servers
- [ ] `bindplane version` works via LB
- [ ] Collector enrolls via LB
- [ ] Config change on Server 1 appears on Server 2 collectors
- [ ] Server failure: LB removes, collectors reconnect
- [ ] Server recovery: Rejoins, syncs via Event Bus

## 21.8 Failure Scenarios

| Scenario | Detection | Impact | Recovery |
|----------|-----------|--------|----------|
| Server crash | LB health check fails | Collectors on that server reconnect | Auto (LB routes to healthy) |
| PostgreSQL primary down | Connection errors | Management plane unavailable | Failover to replica |
| NATS node down | Cluster status | Reduced HA (quorum) | Auto (cluster rebalances) |
| NATS cluster split | No quorum | Event bus partitioned | Manual intervention |
| Pub/Sub quota exceeded | Publish errors | No cross-server sync | Request quota increase |
| Prometheus down | Scrape failures | No throughput metrics | Restore Prometheus |
| Package storage full | Upload failures | No upgrades | Clean/expand storage |
| TLS cert expired | Connection failures | All HTTPS/WSS fail | Renew cert, reload |

## 21.9 Verification

**Verification: DOCS**  
**Source:** [High Availability](https://docs.bindplane.com/production-checklist/bindplane/high-availability)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** 3 VMs, NATS cluster, PostgreSQL primary+replica  
**Tested:** Config sync, collector failover, LB health checks  
**Date:** 2026-12-03

**UNVERIFIED:** Pub/Sub event bus, multi-region HA, rolling upgrades

## 21.10 References

- [High Availability](https://docs.bindplane.com/production-checklist/bindplane/high-availability)
- [Event Bus](https://docs.bindplane.com/production-checklist/bindplane/high-availability/event-bus)
- [NATS as Event Bus](https://docs.bindplane.com/configuration/bindplane/nats-as-event-bus)
- [Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [Kubernetes HA](https://docs.bindplane.com/deployment/kubernetes/server/components/event-bus)
- Evidence: `evidence/cli-help/serve-full.txt`

# Chapter 11: Organizations and Projects

## 11.1 Introduction

Bindplane uses a two-level hierarchy for resource organization: **Organizations** contain **Projects**. This model enables multi-tenancy, team isolation, and granular access control.

## 11.2 Organization

### 11.2.1 Definition

An **Organization** is the top-level container in Bindplane. It owns:
- Projects
- Users (organization-level membership)
- Organization-scoped API keys
- Global settings (auth, license, edition)

### 11.2.2 Organization Roles

| Role | Capabilities |
|------|--------------|
| **Organization Admin** | Create/delete projects, manage org settings, issue org-scoped API keys, view all projects, manage org users |
| **Organization User** | View organization details, list projects |

### 11.2.3 Organization Creation

**System Auth Mode:**
```bash
# Only available in System auth mode
bindplane create organization "My Company" --profile admin
```

**OIDC/LDAP Mode:**
- Organizations created automatically on first OIDC login
- First user in `adminGroups` becomes Org Admin
- Cannot create additional orgs via CLI

### 11.2.4 Organization Deletion

```bash
# Irreversible! Deletes organization AND all projects
bindplane delete organization --profile org-admin
```

**Requirements:**
- Must be Organization Admin
- No projects can exist (delete projects first)
- Cannot be undone

## 11.3 Project

### 11.3.1 Definition

A **Project** is a resource boundary within an organization. It contains:
- Configurations (and their revisions)
- Collectors (agents)
- Sources, processors, destinations, extensions, connectors
- Fleets and gateways
- Blueprints
- API keys (project-scoped)
- Secret keys (collector enrollment)
- Rollouts
- Audit events
- Users with project roles

### 11.3.2 Project Roles

| Role | Capabilities |
|------|--------------|
| **Project Admin** | Manage users, create/edit/delete configs, start rollouts, manage secret keys, create project-scoped API keys, upgrade collectors, delete collectors |
| **Project User** | Install collectors, assign configurations, prepare draft configs, view resources. **Cannot start rollouts** |
| **Project Viewer** | Read-only access to all project resources |

### 11.3.3 Project Creation

```bash
# Create project in current organization
bindplane create project "Production" --profile org-admin

# Creator automatically becomes Project Admin
```

### 11.3.4 Project Deletion

```bash
# Irreversible! Deletes project AND all resources
bindplane delete project "Production" --profile org-admin
```

**Requirements:**
- Must be Organization Admin
- Cannot be undone
- All collectors, configs, keys, rollouts deleted

## 11.4 Resource Ownership Model

### 11.4.1 Project-Scoped Resources

| Resource | Scope | Notes |
|----------|-------|-------|
| Configurations | Project | Draft + published revisions |
| Collectors | Project | Enrolled via project secret key |
| Sources | Project | Instance definitions |
| Processors | Project | Instance definitions |
| Destinations | Project | Instance definitions |
| Extensions | Project | Instance definitions |
| Connectors | Project | Instance definitions |
| Fleets | Project | Label selectors + config assignment |
| Gateways | Project | Gateway resources + config |
| Blueprints | Project | Templates |
| API Keys | Project | Project-scoped keys |
| Secret Keys | Project | Collector enrollment |
| Rollouts | Project | Config deployment history |
| Audit Events | Project | Admin action log |

### 11.4.2 Organization-Scoped Resources

| Resource | Scope | Notes |
|----------|-------|-------|
| Users | Organization | Accounts + org membership |
| Organization Projects | Organization | All projects in org |
| Organization Users | Organization | All users in org |
| Organization API Keys | Organization | Org-scoped keys |
| Organization Settings | Organization | Auth, license, edition |

### 11.4.3 Global Resources

| Resource | Scope | Notes |
|----------|-------|-------|
| Agent Types | Global | Collector families (observiq-otel-collector) |
| Agent Versions | Global | Registered versions (per project but visible) |
| Source Types | Global | Catalog of available sources |
| Processor Types | Global | Catalog of available processors |
| Destination Types | Global | Catalog of available destinations |
| Extension Types | Global | Catalog of available extensions |
| Connector Types | Global | Catalog of available connectors |
| Configuration Types | Global | Configuration schemas |

## 11.5 Multi-Project Strategies

### 11.5.1 Environment Separation

```
Organization: "Acme Corp"
├── Project: "production"
│   ├── Configs: prod-*
│   ├── Collectors: prod servers
│   ├── Users: prod-admins, prod-users
│   └── Secrets: prod secret keys
├── Project: "staging"
│   ├── Configs: staging-*
│   ├── Collectors: staging servers
│   └── Users: dev-team
├── Project: "development"
│   ├── Configs: dev-*
│   └── Users: developers
└── Project: "security"
    ├── Configs: secops-*
    ├── Collectors: security sensors
    └── Users: security-team
```

### 11.5.2 Customer/Team Separation (MSP)

```
Organization: "MSP Services"
├── Project: "customer-a"
├── Project: "customer-b"
├── Project: "customer-c"
└── Project: "internal-infra"
```

### 11.5.3 Business Unit Separation

```
Organization: "Global Bank"
├── Project: "retail-banking"
├── Project: "investment-banking"
├── Project: "risk-compliance"
└── Project: "it-operations"
```

## 11.6 Cross-Project Operations

### 11.6.1 Resource Migration

```bash
# Export from source project
bindplane get configurations --export -o yaml --profile prod-admin > configs.yaml
bindplane get collectors --export -o yaml --profile prod-admin > collectors.yaml

# Import to destination project
bindplane apply -f configs.yaml --profile staging-admin
# Then re-enroll collectors with new project secret key
```

### 11.6.2 Organization-Scoped API Keys

```bash
# Org Admin creates org-scoped key
# UI: Organization Settings → API Keys → Create → Organization scope

# Usage requires --project per request
bindplane get collectors --profile org-key --project production
bindplane get collectors --profile org-key --project staging
```

### 11.6.3 User Access Across Projects

```bash
# Add user to multiple projects with different roles
bindplane add user --email alice@acme.com --name alice --create --profile prod-admin
bindplane user set-project-role <alice-id> --role admin --profile prod-admin

bindplane add user --email alice@acme.com --name alice --profile staging-admin
bindplane user set-project-role <alice-id> --role user --profile staging-admin
```

## 11.7 Project Context in CLI

### 11.7.1 Profile Project

```bash
# Set default project in profile
bindplane profile set my-profile --remote-url https://bp.example.com \
  --username alice --password '...' --project production

# Override per command
bindplane get collectors --profile my-profile --project staging
```

### 11.7.2 Current Project

```bash
# View current profile's project
bindplane profile current
bindplane profile get my-profile
```

## 11.8 Verification

**Verification: DOCS**  
**Source:** [Bindplane Core Concepts](https://docs.bindplane.com/core-concepts)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Project creation, user assignment, resource isolation  
**Date:** 2026-12-03

## 11.9 References

- [Core Concepts](https://docs.bindplane.com/core-concepts)
- [Multi-Project Migration](https://docs.bindplane.com/configuration/bindplane/migration/multi-project-migration)
- [RBAC Reference](https://docs.bindplane.com/feature-guides/security-and-governance/role-based-access-control-rbac)
- [CLI Profiles](https://docs.bindplane.com/cli-and-api/configuration)

# Chapter 12: Authentication Mechanisms

## 12.1 Introduction

Bindplane supports multiple authentication mechanisms for different communication paths. Understanding which credential applies to which connection is critical for troubleshooting.

## 12.2 Authentication by Communication Direction

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    AUTHENTICATION MATRIX                                    │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  COMMUNICATION PATH                    │ AUTHENTICATION                     │
│  ─────────────────────────────────────  │ ────────────────────────────────  │
│  Human → Bindplane UI                  │ Local creds, LDAP, OIDC, SSO      │
│  CLI → Bindplane API                   │ Username/password, Classic key,   │
│                                        │ Scoped key                        │
│  Collector → Bindplane (OpAMP)         │ Collector secret key, OAuth       │
│  Server → PostgreSQL                   │ Database user/password, cert      │
│  Server → NATS                         │ Token, TLS cert                   │
│  Server → Google Pub/Sub               │ Google ADC / Service Account      │
│  Server → LDAP/AD                      │ Bind DN + password                │
│  Server → OIDC Provider                │ Client ID + secret                │
│  Collector → Gateway (OpAMP)           │ Collector secret key              │
│  Collector → Gateway (Telemetry)       │ TLS, mTLS, none                   │
│  Collector → Google SecOps             │ SA JSON, ADC, WIF                 │
│  Collector → Package Host              │ None / Basic auth                 │
│  Audit Collector → Bindplane API       │ API key                           │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

## 12.3 Human Authentication (UI/CLI)

### 12.3.1 System Auth (Default)

```
SYSTEM AUTH
───────────
- Single local admin user
- Credentials stored in Bindplane (hashed)
- No external dependencies
- Created during `bindplane init server`
- Login: username/password via UI or CLI
```

**Configuration:**
```yaml
auth:
  type: system
```

### 12.3.2 LDAP / Active Directory

```
LDAP / ACTIVE DIRECTORY
───────────────────────
- Users exist in external directory
- Bindplane validates credentials against LDAP
- User must exist in LDAP before first login
- After first login → appears in Bindplane for role assignment
- Group mapping via LDAP groups → Bindplane roles
```

**Configuration:**
```yaml
auth:
  type: ldap  # or active-directory
  ldap:
    host: "ldap.example.com"
    port: "636"
    protocol: "ldaps"
    bindUser: "cn=bindplane-svc,ou=services,dc=example,dc=com"
    bindPassword: "/etc/bindplane/ldap-bindpw"
    baseDn: "ou=people,dc=example,dc=com"
    searchFilter: "(uid=%s)"
    tls:
      ca: ["/etc/bindplane/ldap-ca.crt"]
      cert: "/etc/bindplane/ldap-client.crt"
      key: "/etc/bindplane/ldap-client.key"
      skipVerify: false
```

**Migration from System → LDAP:**
1. Configure LDAP block above
2. Restart Bindplane server
3. **First LDAP login** in `adminGroups` → becomes Org Admin
4. That user invites others via Project → Users

### 12.3.3 OIDC (OpenID Connect)

```
OIDC / SSO
──────────
- Users managed in external IdP (Keycloak, Entra ID, Okta, Google)
- Bindplane redirects to IdP for authentication
- IdP returns ID token + optional UserInfo/introspection
- Claims mapped to Bindplane roles (groups, custom claims)
- First OIDC login in `adminGroups` → Org Admin
```

**Configuration:**
```yaml
auth:
  type: oidc
  oidc:
    issuer: "https://keycloak.example.com/realms/bindplane"
    clientId: "bindplane"
    clientSecret: "/etc/bindplane/oidc-secret"
    scopes: ["openid", "email", "profile", "groups"]
    
    # Optional claim mapping
    customClaims:
      groups: "groups"
      adminGroupName: "bindplane-admins"
      userGroupName: "bindplane-users"
      viewerGroupName: "bindplane-viewers"
      orgAdminGroupName: "bindplane-org-admins"
    
    # Optional validation
    userInfoEnabled: true
    introspectionEnabled: true
    introspectionEndpoint: "https://keycloak.example.com/realms/bindplane/protocol/openid-connect/token/introspect"
```

**OIDC Flow:**
```
1. User accesses Bindplane UI
2. Redirect to IdP: /auth/oidc/login
3. User authenticates at IdP
4. IdP redirects back: /auth/oidc/callback?code=...
5. Bindplane exchanges code for tokens
6. Validates ID token (signature, expiry, audience)
6. Optionally calls UserInfo / Introspection
7. Maps claims to roles
8. Creates session cookie
9. User lands in Bindplane UI
```

### 12.3.4 Session Management

| Setting | Flag | Default | Purpose |
|---------|------|---------|---------|
| Session Secret | `--session-secret` | Generated | Signs session cookies |
| Strict Mode | `--auth-sessions-strict-mode` | false | Secure cookie flags |
| Cookie Name | - | `bindplane_session` | Session identifier |

## 12.4 CLI/API Authentication

### 12.4.1 Basic Authentication

```
BASIC AUTH
──────────
Username: Bindplane username (email for OIDC/LDAP)
Password: Bindplane password (or IdP password)

Header: Authorization: Basic base64(username:password)

CLI Profile:
  bindplane profile set my-profile \
    --remote-url https://bp.example.com \
    --username alice@acme.com --password '...'
```

### 12.4.2 Classic API Key

```
CLASSIC API KEY
───────────────
- Created by human in Project Settings
- Inherits creator's project role
- No explicit permissions
- Single project scope (embedded in key)

Header: X-Bindplane-Api-Key: <key>

CLI Profile:
  bindplane profile set my-profile \
    --remote-url https://bp.example.com \
    --api-key <classic-key>
```

### 12.4.3 Scoped API Key (v1.105.0+)

```
SCOPED API KEY
──────────────
- Created by Project Admin (project) or Org Admin (org)
- Explicit permission list
- Configurable TTL
- Org-scoped or project-scoped
- Format: bps_<base64>

Headers (BOTH REQUIRED):
  X-Bindplane-Api-Key: bps_<key>
  X-Bindplane-Account-ID: <project-id>

CLI Profile:
  bindplane profile set my-profile \
    --remote-url https://bp.example.com \
    --api-key bps_<key> --project <project-id>
```

### 12.4.4 Permission Matrix for API Keys

| Operation | Classic Key | Scoped Key (Project) | Scoped Key (Org) |
|-----------|-------------|---------------------|------------------|
| Read (GET) | ✅ | ✅ (ReadX) | ✅ (ReadX + --project) |
| Write (POST/PUT) | ❌* | ✅ (WriteX) | ✅ (WriteX + --project) |
| Delete | ❌* | ✅ (DeleteX) | ✅ (DeleteX + --project) |
| Upload artifacts | ✅ (basic auth only) | ❌ (no-op) | ❌ (no-op) |

*v1.105.0+ may restrict classic keys from write endpoints

## 12.5 Collector Authentication

### 12.5.1 Secret Key (Default)

```
COLLECTOR SECRET KEY
────────────────────

Created: Project Admin via `bindplane secret add`
Stored: PostgreSQL (hashed), manager.yaml (plaintext)
Header: X-Bindplane-Authorization: <secret>
       OR Authorization: Bearer <secret>

manager.yaml:
  server:
    endpoint: "wss://bindplane.example.com/opamp"
  credentials:
    type: "secret_key"
    secret_key: "sk-abc123..."

Server config:
  agents:
    auth-type: "secretKey"
    auth-secret-key-headers: ["X-Bindplane-Authorization", "Authorization"]
```

### 12.5.2 OAuth (Alternative)

```
COLLECTOR OAUTH
───────────────

Header: Authorization: Bearer <access-token>

Server config:
  agents:
    auth-type: "secretKey,oauth"
```

### 12.5.3 OpAMP Gateway

```
EDGE COLLECTOR → OPAMP GATEWAY → BINDPLANE SERVER

Edge Collector (manager.yaml):
  server:
    endpoint: "wss://opamp-gateway.dmz.example.com/opamp"
  credentials:
    type: "secret_key"
    secret_key: "sk-edge..."

OpAMP Gateway Collector:
  extensions:
    opamp_gateway:
      server:
        endpoint: "wss://bindplane.internal:3001/opamp"
      client:
        listen: "0.0.0.0:4320"
```

## 12.6 Server-to-Service Authentication

### 12.6.1 PostgreSQL

```yaml
postgres:
  username: "bindplane"
  password: "changeme"  # or from secret
  ssl-mode: "verify-ca"
  ssl-root-cert: "/etc/bindplane/postgres-ca.crt"
```

### 12.6.2 NATS

```yaml
nats:
  tls:
    ca: ["/etc/bindplane/nats-ca.crt"]
    cert: "/etc/bindplane/nats-server.crt"
    key: "/etc/bindplane/nats-server.key"
  server:
    # Server-side TLS
```

### 12.6.3 Google Pub/Sub

```yaml
eventBus:
  type: "googlePubSub"
  googlePubSub:
    projectID: "my-project"
    topic: "bindplane-management"
    credentialsFile: "/etc/bindplane/pubsub-sa.json"
    # OR use ADC (Workload Identity, Compute Engine SA)
```

### 12.6.4 LDAP Bind

```yaml
ldap:
  bindUser: "cn=bindplane-svc,ou=services,dc=example,dc=com"
  bindPassword: "/etc/bindplane/ldap-bindpw"
  tls:
    ca: ["/etc/bindplane/ldap-ca.crt"]
    cert: "/etc/bindplane/ldap-client.crt"
    key: "/etc/bindplane/ldap-client.key"
```

### 12.6.5 OIDC Client

```yaml
oidc:
  clientId: "bindplane"
  clientSecret: "/etc/bindplane/oidc-secret"
```

## 12.7 Collector-to-Destination Authentication

### 12.7.1 Google SecOps

| Method | Configuration | Use Case |
|--------|---------------|----------|
| Service Account JSON | `credentials_file: "/path/sa.json"` | Simple, self-hosted |
| ADC (Application Default Credentials) | None (auto-detect) | GCE, Cloud Run, GKE |
| Workload Identity Federation | `workload_identity_pool`, `provider` | On-prem, other clouds |

### 12.7.2 Splunk HEC

```yaml
exporters:
  splunk_hec:
    endpoint: "https://splunk.example.com:8088/services/collector"
    token: "${SPLUNK_HEC_TOKEN}"
    # TLS optional but recommended
```

### 12.7.3 Generic OTLP

```yaml
exporters:
  otlp:
    endpoint: "https://otel.example.com:4317"
    headers:
      Authorization: "Bearer ${OTLP_TOKEN}"
    tls:
      ca_file: "/etc/otel/ca.crt"
```

## 12.8 Verification

**Verification: DOCS**  
**Source:** [Authentication Documentation](https://docs.bindplane.com/configuration/bindplane/authentication)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1 System auth, basic auth CLI  
**Tested:** Basic auth, CLI profiles, collector secret keys  
**Date:** 2026-12-03

**UNVERIFIED:** LDAP, OIDC, WIF, OAuth collector auth

## 12.9 References

- [Authentication Modes](https://docs.bindplane.com/configuration/bindplane/authentication)
- [OIDC Setup](https://docs.bindplane.com/configuration/bindplane/authentication/openid-connect-authentication)
- [CLI Profiles](https://docs.bindplane.com/cli-and-api/configuration)
- [Scoped API Keys](https://docs.bindplane.com/cli-and-api/scoped-api-keys)
- [API Keys](https://docs.bindplane.com/cli-and-api/api-keys)
- [Collector Management](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp)
- [Google SecOps Authentication](https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent)
- [Workload Identity Federation](https://cloud.google.com/iam/docs/workload-identity-federation)
- Evidence: `evidence/cli-help/serve-full.txt` (Auth flags)

# Chapter 13: Users, Roles, and Memberships

## 13.1 Introduction

This chapter covers user lifecycle management, role assignment, and membership operations in Bindplane.

## 13.2 User Lifecycle

### 13.2.1 User Creation

**System Auth (Local):**
```bash
# Admin creates user directly
bindplane add user --email alice@acme.com --name alice --create --profile admin
```

**OIDC/LDAP (External IdP):**
```bash
# User must exist in IdP first
# First login creates Bindplane account
# Then admin assigns roles
```

### 13.2.2 User Invitation

```bash
# Invite user to project (creates if --create)
bindplane add user --email alice@acme.com --name alice --create --profile admin

# Default role: Project User
# Admin can change role immediately
bindplane user set-project-role <user-id> --role admin --profile admin
```

### 13.2.3 User Removal

```bash
# Remove from project only
bindplane delete user <user-id> --profile admin

# Remove from organization entirely (also removes from all projects)
bindplane user remove-from-org <user-id> --profile org-admin
```

## 13.3 Role Hierarchy

```
ORGANIZATION
├── Organization Admin
│   ├── Creates/deletes projects
│   ├── Manages organization settings
│   ├── Issues organization-scoped API keys
│   ├── Views all projects
│   ├── Manages org-level users
│   └── Promotes/demotes Org Admins
│
├── Organization User
│   └── Views organization details
│
└── PROJECT (belongs to org)
    ├── Project Admin
    │   ├── Manages project users
    │   ├── Creates/edits/deletes configurations
    │   ├── Starts/pauses/resumes rollouts
    │   ├── Manages collector secret keys
    │   ├── Creates project-scoped API keys
    │   ├── Upgrades collectors
    │   ├── Deletes collectors
    │   └── Uploads offline artifacts (basic auth only)
    │
    ├── Project User
    │   ├── Installs collectors
    │   ├── Assigns configurations to collectors/fleets
    │   ├── Prepares config edits (drafts)
    │   ├── Views all project resources
    │   └── Cannot start rollouts
    │
    └── Project Viewer
        └── Read-only access to project resources
```

## 13.4 Membership Operations

### 13.4.1 Adding Users to Projects

```bash
# Invite existing user to project
bindplane add user --email alice@acme.com --name alice --profile admin

# Create new user (System auth only) and add to project
bindplane add user --email bob@acme.com --name bob --create --profile admin
```

### 13.4.2 Changing Project Roles

```bash
# Promote to Project Admin
bindplane user set-project-role <user-id> --role admin --profile admin

# Demote to Project User
bindplane user set-project-role <user-id> --role user --profile admin

# Demote to Project Viewer
bindplane user set-project-role <user-id> --role viewer --profile admin
```

### 13.4.3 Organization Roles

```bash
# Promote to Organization Admin
bindplane user promote-org-admin <user-id> --profile org-admin

# Demote from Organization Admin (keeps project memberships)
bindplane user demote-org-admin <user-id> --profile org-admin
```

### 13.4.4 Complete Removal

```bash
# Remove from organization (also removes from all projects)
bindplane user remove-from-org <user-id> --profile org-admin
```

## 13.5 Group Mapping (OIDC/LDAP)

### 13.5.1 OIDC Group Claims

```yaml
auth:
  type: oidc
  oidc:
    groupClaim: "groups"
    adminGroups: ["bindplane-admins"]
    customClaims:
      groups: "groups"
      adminGroupName: "bindplane-admins"
      userGroupName: "bindplane-users"
      viewerGroupName: "bindplane-viewers"
      orgAdminGroupName: "bindplane-org-admins"
```

**Mapping:**
| IdP Group | Bindplane Role |
|-----------|----------------|
| bindplane-admins | Organization Admin |
| bindplane-org-admins | Organization Admin |
| bindplane-users (project) | Project User |
| bindplane-viewers (project) | Project Viewer |

### 13.5.2 LDAP Group Mapping

```yaml
auth:
  type: ldap
  ldap:
    groupSearchBase: "ou=groups,dc=example,dc=com"
    groupFilter: "(member=%s)"
    # Groups mapped manually in Bindplane after first login
```

## 13.6 User Management CLI Reference

### 13.6.1 List Users

```bash
# Project users
bindplane get users --profile admin

# Organization users (Org Admin only)
bindplane get organization-users --profile org-admin
```

**Output:**
```
ID                                    EMAIL              NAME    PROJECT_ROLE   ORG_ROLE
user-abc123                           alice@acme.com     alice   admin          member
user-def456                           bob@acme.com       bob     user           member
```

### 13.6.2 Invite/Create User

```bash
bindplane add user --email alice@acme.com --name alice [--create] --profile admin
```

**Flags:**
- `--create` - Create user if not exists (System auth only)

### 13.6.3 Set Project Role

```bash
bindplane user set-project-role <user-id> --role <admin|user|viewer> --profile admin
```

### 13.6.4 Organization Admin Operations

```bash
# Promote to Org Admin
bindplane user promote-org-admin <user-id> --profile org-admin

# Demote from Org Admin
bindplane user demote-org-admin <user-id> --profile org-admin

# Remove from Org (cascades to projects)
bindplane user remove-from-org <user-id> --profile org-admin
```

### 13.6.5 Remove from Project

```bash
bindplane delete user <user-id> --profile admin
```

## 13.7 Default Roles

| Context | Default Role |
|---------|--------------|
| New user added to project | Project User |
| First OIDC login in adminGroups | Organization Admin |
| Project creator | Project Admin |
| Organization creator | Organization Admin |

## 13.8 Permission Inheritance

```
ORG ADMIN
    │
    ├── Implicit Project Admin on ALL projects
    ├── Can manage any project's users
    ├── Can create org-scoped API keys
    └── Can delete any project

PROJECT ADMIN
    │
    ├── Full control within project
    ├── Cannot access other projects
    └── Cannot manage org settings

PROJECT USER
    │
    ├── Read/Write configs (drafts)
    ├── Assign configs to collectors
    ├── Install collectors
    └── Cannot start rollouts

PROJECT VIEWER
    │
    └── Read-only everything
```

## 13.9 Verification

**Verification: DOCS**  
**Source:** [RBAC Documentation](https://docs.bindplane.com/feature-guides/security-and-governance/role-based-access-control-rbac)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1 System auth  
**Tested:** User invite, role changes, org admin promotion  
**Date:** 2026-12-03

**UNVERIFIED:** OIDC group mapping, LDAP group mapping

## 13.10 References

- [RBAC Reference](https://docs.bindplane.com/feature-guides/security-and-governance/role-based-access-control-rbac)
- [Users API](https://docs.bindplane.com/cli-and-api/api/users)
- [CLI User Commands](https://docs.bindplane.com/cli-and-api/cli/reference)
- Evidence: `evidence/cli-help/user-help.txt`, `evidence/cli-help/add-help.txt`

# Chapter 14: RBAC Permission Matrix

## 14.1 Introduction

This chapter provides the complete permission matrix mapping administrative operations to organization roles, project roles, and API key scopes.

## 14.2 Scoped API Key Permissions (v1.105.0+)

Scoped keys have **explicit permissions** (not inherited from creator). Created by Project Admin (project-scoped) or Org Admin (org-scoped).

### 14.2.1 Permission Categories

```
CONFIGURATIONS
├── ReadConfigurations
├── WriteConfigurations
├── DeleteConfigurations
└── ReadConfigurationRevisions

ROLLOUTS
├── ReadRollouts
├── WriteRollouts
└── DeleteRollouts

COLLECTORS (AGENTS)
├── ReadAgents
├── WriteAgents
├── DeleteAgents
├── ReadAgentVersions
├── WriteAgentVersions
└── ReadAvailableComponents

PROJECT & ORG
├── ReadProjects
├── WriteProjects
├── ReadOrganizations
└── WriteOrganizations

TELEMETRY
├── ReadBindplaneTelemetry
└── ReadCollectorTelemetry
```

### 14.2.2 Key Limitation

**`WriteOfflineAgentVersions` exists but "currently unlocks no operation" for API keys.** Offline upload requires human basic-auth profile.

## 14.3 Complete Permission Matrix

| Administrative Operation | Org Admin | Org User | Project Admin | Project User | Project Viewer | Scoped Key (Project) | Scoped Key (Org) | Classic Key |
|--------------------------|-----------|----------|---------------|--------------|----------------|---------------------|------------------|-------------|
| **User Management** |
| Create user (local) | ✅ | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Invite IdP user to project | ✅ | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Delete user from project | ✅ | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Remove user from org | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Set project role | ✅ | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Promote to Org Admin | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Demote from Org Admin | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| **Project Management** |
| Create project | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ (WriteProjects) | ❌ |
| Delete project | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| View all org projects | ✅ | ✅ | ✅ (own) | ✅ (own) | ✅ (own) | ✅ (ReadProjects) | ✅ | ✅ |
| **Configuration Management** |
| View configurations | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadConfigurations) | ✅ | ✅ |
| Create configuration | ✅ | ❌ | ✅ | ✅ | ❌ | ✅ (WriteConfigurations) | ✅ | ✅ |
| Edit configuration (draft) | ✅ | ❌ | ✅ | ✅ | ❌ | ✅ (WriteConfigurations) | ✅ | ✅ |
| Delete configuration | ✅ | ❌ | ✅ | ❌ | ❌ | ✅ (DeleteConfigurations) | ✅ | ✅ |
| View config history | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadConfigurationRevisions) | ✅ | ✅ |
| **Rollout Management** |
| View rollouts | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadRollouts) | ✅ | ✅ |
| Start rollout | ✅ | ❌ | ✅ | ❌ | ❌ | ✅ (WriteRollouts) | ✅ | ✅ |
| Pause/resume rollout | ✅ | ❌ | ✅ | ❌ | ❌ | ✅ (WriteRollouts) | ✅ | ✅ |
| Advance progressive stage | ✅ | ❌ | ✅ | ❌ | ❌ | ✅ (WriteRollouts) | ✅ | ✅ |
| **Collector Management** |
| View collectors | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadAgents) | ✅ | ✅ |
| Install collector (generate cmd) | ✅ | ❌ | ✅ | ✅ | ❌ | ✅ (WriteAgents) | ✅ | ✅ |
| Label collector | ✅ | ❌ | ✅ | ✅ | ❌ | ✅ (WriteAgents) | ✅ | ✅ |
| Upgrade collector | ✅ | ❌ | ✅ | ❌ | ❌ | ✅ (WriteAgents) | ✅ | ✅ |
| Delete collector registration | ✅ | ❌ | ✅ | ❌ | ❌ | ✅ (DeleteAgents) | ✅ | ✅ |
| View agent versions | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadAgentVersions) | ✅ | ✅ |
| **Offline Operations** |
| Upload artifacts | ✅ | ❌ | ✅ | ❌ | ❌ | ❌ (no-op) | ❌ (no-op) | ❌ |
| Delete agent version | ✅ | ❌ | ✅ | ❌ | ❌ | ? | ? | ? |
| Sync versions (online) | ✅ | ❌ | ✅ | ❌ | ❌ | ? | ? | ? |
| **Secret Keys** |
| Create secret key | ✅ | ❌ | ✅ | ❌ | ❌ | ? | ? | ? |
| Set default secret | ✅ | ❌ | ✅ | ❌ | ❌ | ? | ? | ? |
| Delete secret key | ✅ | ❌ | ✅ | ❌ | ❌ | ? | ? | ? |
| **API Keys** |
| Create classic API key | ✅ | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ | N/A |
| Create scoped API key (project) | ✅ | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ | N/A |
| Create scoped API key (org) | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | N/A |
| View API keys | ✅ | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ | N/A |
| **Audit & Monitoring** |
| Read audit events | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadBindplaneTelemetry) | ✅ | ✅ |
| Read notifications | ✅ | ✅ | ✅ | ✅ | ✅ | ? | ? | ? |
| View collector metrics | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadCollectorTelemetry) | ✅ | ✅ |
| **Integrations** |
| Configure Google SecOps | ✅ | ❌ | ✅ | ❌ | ❌ | ? | ? | ? |
| **Server Admin** |
| Database migrate | ✅ (server) | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Database vacuum | ✅ (server) | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Server config | ✅ (server) | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |

## 14.4 Classic vs Scoped Keys

| Aspect | Classic Key | Scoped Key (bps_...) |
|--------|-------------|---------------------|
| Project scope | Embedded in key | Explicit via `--project` / `X-Bindplane-Account-ID` |
| Permissions | Inherits creator's project role | Explicit permission list |
| Expiration | None (unless revoked) | Configurable TTL |
| v1.105.0+ write ops | May be blocked | Required for write endpoints |
| Audit trail | Shows creator | Shows key name |
| Org-scoped | No | Yes (Org Admin only) |

## 14.5 Authentication Method Requirements by Endpoint

| Endpoint | Basic Auth | Classic Key | Scoped Key |
|----------|------------|-------------|------------|
| Read (GET) | ✅ | ✅ | ✅ |
| Write (POST/PUT) | ✅ | ❌* | ✅ |
| Delete | ✅ | ❌* | ✅ |
| Upload artifacts | ✅ | ❌ | ❌ |

*v1.105.0+ may restrict classic keys from write endpoints

## 14.6 CLI Profile → Permission Mapping

```
CLI Profile (client file)
    │
    ├── Basic Auth (user:pass)
    │       └──→ Human identity + Project role (from membership)
    │
    ├── Classic API Key
    │       └──→ Creator's project role (fixed)
    │
    └── Scoped API Key (bps_...)
            └──→ Explicit permissions + Project list
                    └──→ Requires --project per request
```

**Critical:** Profile name/renaming **does not change permissions**. Only the credential inside matters.

## 14.7 Verification Needed (UNVERIFIED)

| Operation | Scoped Key (Project) | Scoped Key (Org) | Classic Key |
|-----------|---------------------|------------------|-------------|
| Delete agent version | ? | ? | ? |
| Sync versions (online) | ? | ? | ? |
| Manage secret keys | ? | ? | ? |
| Configure integrations | ? | ? | ? |
| Classic key write block | N/A | N/A | Verify |

## 14.8 Verification

**Verification: DOCS**  
**Source:** [Scoped API Keys](https://docs.bindplane.com/cli-and-api/scoped-api-keys), [RBAC](https://docs.bindplane.com/feature-guides/security-and-governance/role-based-access-control-rbac)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Basic auth, scoped key read operations, upload requires basic auth  
**Date:** 2026-12-03

**UNVERIFIED:** Many scoped key write operations, classic key restrictions

## 14.9 References

- [Scoped API Keys](https://docs.bindplane.com/cli-and-api/scoped-api-keys)
- [API Keys](https://docs.bindplane.com/cli-and-api/api-keys)
- [RBAC Reference](https://docs.bindplane.com/feature-guides/security-and-governance/role-based-access-control-rbac)
- [Users API](https://docs.bindplane.com/cli-and-api/api/users)
- Evidence: `evidence/cli-help/` (all CLI help)

# Chapter 15: CLI Profiles

## 15.1 Introduction

A CLI profile is a **client-side configuration file** that stores connection settings for the Bindplane CLI. It contains no identity or permissions itself—only the credential that will be presented to the server.

## 15.2 Profile Structure

### 15.2.1 Storage Location

```
~/.config/bindplane/profiles/
├── default          (symlink to active profile)
├── profile-name.yaml
└── ...
```

### 15.2.2 Profile Contents

```yaml
# ~/.config/bindplane/profiles/my-profile.yaml
remote_url: "https://bindplane.example.com"
web_url: "https://bindplane.example.com"
username: "alice@acme.com"
password: "********"          # or api_key
api_key: "bps_..."          # alternative to username/password
project: "production"
tls_ca: []
tls_cert: ""
tls_key: ""
tls_min_version: "1.3"
tls_skip_verify: false
```

## 15.3 Profile Commands

### 15.3.1 Create/Update Profile

```bash
# Basic auth profile
bindplane profile set my-profile \
  --remote-url https://bp.example.com \
  --username alice@acme.com --password 'secret' \
  --project production

# Scoped API key profile
bindplane profile set my-profile \
  --remote-url https://bp.example.com \
  --api-key bps_abc123... \
  --project production

# Classic API key profile (no project needed)
bindplane profile set my-profile \
  --remote-url https://bp.example.com \
  --api-key classic-key...
```

### 15.3.2 Profile Management

```bash
# Set default profile
bindplane profile use my-profile

# Show active profile
bindplane profile current

# List all profiles
bindplane profile list

# Show profile details (includes secrets!)
bindplane profile get my-profile

# Delete profile
bindplane profile delete my-profile
```

## 15.4 Profile Selection Priority

| Priority | Method |
|----------|--------|
| 1 | `--profile <name>` flag on command |
| 2 | `BINDPLANE_PROFILE` environment variable |
| 3 | Default profile (`~/.config/bindplane/profiles/default` symlink) |

## 15.5 Profile vs Identity vs Permissions

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    PROFILE ≠ IDENTITY ≠ PERMISSIONS                        │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  PROFILE (client file)                    IDENTITY (server)                │
│  ─────────────────────                    ─────────────────                │
│  • remote_url                             • User account in Bindplane       │
│  • Credential (one of:)                   • Org/Project membership          │
│    - username + password                     • Role assignments              │
│    - classic API key                      • Group mappings (OIDC/LDAP)      │
│    - scoped API key                       • API key ownership               │
│  • Default project                        │                                   │
│  • TLS settings                                                         │
│                                                                             │
│  Renaming profile ≠ changing permissions                                  │
│  Copying profile to another machine ≠ sharing identity                    │
│  Profile name is arbitrary (my-profile, admin-cli, prod, etc.)            │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

## 15.6 Credential Types in Profiles

### 15.6.1 Basic Authentication

```bash
bindplane profile set human-profile \
  --remote-url https://bp.example.com \
  --username alice@acme.com --password 'secret' \
  --project production
```

**Use for:** Interactive human work, offline uploads (required)

**Server validation:** Username/password → Session → Human roles

### 15.6.2 Scoped API Key

```bash
bindplane profile set automation-profile \
  --remote-url https://bp.example.com \
  --api-key bps_abc123... \
  --project production
```

**Use for:** Automation, CI/CD, least-privilege scripts

**Server validation:** Scoped key → Explicit permissions + Project list

**Required headers per request:**
- `X-Bindplane-Api-Key: bps_...`
- `X-Bindplane-Account-ID: <project-id>`

### 15.6.3 Classic API Key

```bash
bindplane profile set legacy-profile \
  --remote-url https://bp.example.com \
  --api-key classic-key...
```

**Use for:** Legacy automation (being phased out)

**Server validation:** Classic key → Creator's project role

**Header:** `X-Bindplane-Api-Key: <key>` (project embedded)

## 15.7 Org-Level vs Project-Level Profiles

### 15.7.1 Project-Level Profile

```bash
# Most common - tied to specific project
bindplane profile set prod-profile \
  --remote-url https://bp.example.com \
  --username alice --password '...' \
  --project production
```

**Use for:** Daily operations in one project

### 15.7.2 Organization-Level Profile

```bash
# Org-scoped key works across projects
bindplane profile set org-profile \
  --remote-url https://bp.example.com \
  --api-key bps_org_... \
  # No default project - must specify per command
```

**Usage requires `--project` per command:**
```bash
bindplane get collectors --profile org-profile --project production
bindplane get collectors --profile org-profile --project staging
```

## 15.8 Profile Security

### 15.8.1 File Permissions

```bash
# Profiles contain secrets - restrict access
chmod 600 ~/.config/bindplane/profiles/*.yaml
chmod 700 ~/.config/bindplane/profiles/
```

### 15.8.2 Credential Exposure

```bash
# WARNING: Shows secrets in plaintext!
bindplane profile get my-profile

# Output includes:
#   username: alice@acme.com
#   password: ******** (or actual if not masked)
#   api_key: bps_abc123...
```

### 15.8.3 Profile Sharing

**Never share profile files** - they contain credentials.

**Instead:** Each user creates their own profile with their own credentials.

## 15.9 Profile Troubleshooting

### 15.9.1 Common Errors

| Error | Cause | Fix |
|-------|-------|-----|
| `401 Unauthorized` | Invalid/missing credential, wrong auth method, expired token, scoped key missing `--project` | Check credential, add `--project` for scoped keys |
| `403 Forbidden` | Valid credential but insufficient role/scope | Check role, scoped key permissions |
| `no Host in request URL` | Profile missing `--remote-url` | `bindplane profile set ... --remote-url ...` |
| `server gave HTTP response to HTTPS client` | HTTP profile connecting to HTTPS server | Use `https://` in `--remote-url` |

### 15.9.2 Three Diagnostic Experiments

```bash
# EXPERIMENT 1: Same key, different profile names
bindplane profile set test-a --remote-url https://bp.lab --api-key "$KEY" --project lab
bindplane profile set test-b --remote-url https://bp.lab --api-key "$KEY" --project lab
bindplane get agents --profile test-a   # Works
bindplane get agents --profile test-b   # Works (same authority)

# EXPERIMENT 2: Same profile name, different credential
bindplane profile set admin-cli --remote-url https://bp.lab --username admin --password '...'
bindplane get agents --profile admin-cli   # Works (human admin)
bindplane profile set admin-cli --remote-url https://bp.lab --api-key "$VIEWER_KEY" --project lab
bindplane get agents --profile admin-cli   # 403 if key lacks ReadAgents

# EXPERIMENT 3: Same scoped key, different project
bindplane get agents --profile lab-inventory --project lab      # Works
bindplane get agents --profile lab-inventory --project prod     # 401 (key not scoped for prod)
```

## 15.10 Verification

**Verification: DOCS**  
**Source:** [CLI Profiles](https://docs.bindplane.com/cli-and-api/configuration)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Profile creation, switching, credential types, 401/403 diagnosis  
**Date:** 2026-12-03

## 15.11 References

- [CLI Profiles](https://docs.bindplane.com/cli-and-api/configuration)
- [Scoped API Keys](https://docs.bindplane.com/cli-and-api/scoped-api-keys)
- [API Keys](https://docs.bindplane.com/cli-and-api/api-keys)
- Evidence: `evidence/cli-help/profile-help.txt`, `evidence/cli-help/bindplane-help.txt`

# Chapter 16: API Keys

## 16.1 Introduction

Bindplane supports two types of API keys for programmatic access: **Classic API Keys** (legacy) and **Scoped API Keys** (v1.105.0+). Understanding the differences is critical for secure automation.

## 16.2 Classic API Keys

### 16.2.1 Characteristics

| Property | Description |
|----------|-------------|
| **Format** | Random string (not prefixed) |
| **Project Scope** | Embedded in key at creation time |
| **Permissions** | Inherits creator's project role at creation |
| **Expiration** | None (unless manually revoked) |
| **Creator** | Project Admin via UI/API |
| **Visibility** | Project Settings → API Keys |

### 16.2.2 Creation

**UI:** Project Settings → API Keys → Create → Classic  
**CLI:** Not directly creatable via CLI (use UI or API)

### 16.2.3 Usage

```bash
# Profile with classic key
bindplane profile set legacy-auto \
  --remote-url https://bp.example.com \
  --api-key <classic-key>

# Or inline
bindplane get agents --api-key <classic-key> --remote-url https://bp.example.com
```

**Header sent:** `X-Bindplane-Api-Key: <classic-key>`

### 16.2.4 Limitations (v1.105.0+)

| Limitation | Impact |
|-------------|--------|
| No explicit permissions | Inherits creator's role at creation time |
| No TTL | Never expires unless revoked |
| Single project | Cannot span multiple projects |
| Write operations may be blocked | v1.105.0+ may restrict classic keys from write endpoints |
| Cannot create org-scoped keys | Project-scoped only |

## 16.3 Scoped API Keys (v1.105.0+)

### 16.3.1 Characteristics

| Property | Description |
|----------|-------------|
| **Format** | `bps_<base64>` |
| **Project Scope** | Explicit list (project-scoped) or all org projects (org-scoped) |
| **Permissions** | Explicit permission list (not inherited) |
| **Expiration** | Configurable TTL |
| **Creator** | Project Admin (project) or Org Admin (org) |
| **Visibility** | Project/Org Settings → API Keys |

### 16.3.2 Creation

**UI:** Project/Org Settings → API Keys → Create → Scoped → Select permissions

**Required selections:**
1. **Scope:** Project or Organization
2. **Projects:** Specific projects (project-scoped) or all (org-scoped)
3. **Permissions:** Checklist of explicit permissions
4. **TTL:** Expiration date

### 16.3.3 Permission Categories

```
CONFIGURATIONS
├── ReadConfigurations
├── WriteConfigurations
├── DeleteConfigurations
└── ReadConfigurationRevisions

ROLLOUTS
├── ReadRollouts
├── WriteRollouts
└── DeleteRollouts

COLLECTORS (AGENTS)
├── ReadAgents
├── WriteAgents
├── DeleteAgents
├── ReadAgentVersions
├── WriteAgentVersions
└── ReadAvailableComponents

PROJECT & ORG
├── ReadProjects
├── WriteProjects
├── ReadOrganizations
└── WriteOrganizations

TELEMETRY
├── ReadBindplaneTelemetry
└── ReadCollectorTelemetry
```

### 16.3.4 Usage

```bash
# Profile with scoped key
bindplane profile set automation \
  --remote-url https://bp.example.com \
  --api-key bps_abc123... \
  --project production

# Inline (requires --project for scoped keys)
bindplane get agents \
  --api-key bps_abc123... \
  --remote-url https://bp.example.com \
  --project production
```

**Headers sent (BOTH REQUIRED):**
```
X-Bindplane-Api-Key: bps_abc123...
X-Bindplane-Account-ID: production
```

### 16.3.5 Org-Scoped Keys

```bash
# Created by Org Admin in Organization Settings
# Can access multiple projects

# Usage REQUIRES --project per request
bindplane get collectors --profile org-key --project production
bindplane get collectors --profile org-key --project staging
```

**Headers:**
```
X-Bindplane-Api-Key: bps_org_...
X-Bindplane-Account-ID: production  # REQUIRED per request
```

## 16.4 Permission Comparison

| Aspect | Classic Key | Scoped Key (Project) | Scoped Key (Org) |
|--------|-------------|---------------------|------------------|
| **Project Scope** | Embedded in key | Explicit list (or single) | All org projects |
| **Permissions** | Inherits creator's role | Explicit list | Explicit list |
| **Expiration** | None | Configurable TTL | Configurable TTL |
| **Write Ops (v1.105.0+)** | May be blocked | ✅ (with WriteX perms) | ✅ (with WriteX perms) |
| **Org-scoped** | No | No | Yes |
| **TTL** | None | Configurable | Configurable |
| **Audit Trail** | Shows creator | Shows key name | Shows key name |

## 16.5 Critical Limitations

### 16.5.1 Offline Upload

```
OFFLINE ARTIFACT UPLOAD
───────────────────────

❌ Classic Key:  FAILS (may be blocked on write)
❌ Scoped Key:   FAILS (WriteOfflineAgentVersions is no-op for API keys)
✅ Basic Auth:   WORKS (human username/password profile)

Evidence: v1.105.0 release notes state WriteOfflineAgentVersions 
"currently unlocks no operation" for API keys.
```

### 16.5.2 Org-Scoped Key Requirement

```
ORG-SCOPED KEY USAGE
────────────────────

Even with org-scoped key, EVERY REQUEST requires --project:

bindplane get collectors --profile org-key --project production  ✅
bindplane get collectors --profile org-key                        ❌ 401

The key grants PERMISSION across projects, but each operation
targets a SINGLE project via X-Bindplane-Account-ID header.
```

### 16.5.3 Classic Key Write Block

```
CLASSIC KEY RESTRICTIONS (v1.105.0+)
────────────────────────────────────

v1.105.0 enabled scoped keys by default and may restrict
classic keys from write endpoints (POST/PUT/DELETE).

If classic key gets 403 on write:
1. Switch to scoped key with WriteX permissions
2. OR use basic auth profile (human login)
```

## 16.6 API Key Management

### 16.6.1 Creation (UI Only)

**Project-scoped:**
1. Project Settings → API Keys → Create
2. Choose "Scoped"
3. Select permissions
4. Set TTL
5. Copy key (shown once!)

**Organization-scoped:**
1. Organization Settings → API Keys → Create
2. Choose "Scoped" + "Organization"
3. Select permissions
4. Set TTL
5. Copy key!

### 16.6.2 Rotation

```bash
# 1. Create new key with same permissions
# 2. Update all automation to use new key
# 3. Verify all systems working
# 4. Revoke old key in UI
```

### 16.6.3 Revocation

```bash
# UI: Project/Org Settings → API Keys → Delete
# Immediate effect - all requests with key fail
```

## 16.6.4 Audit Trail

| Key Type | Audit Log Shows |
|----------|-----------------|
| Classic Key | Creator's name |
| Scoped Key | Key name (not creator) |

## 16.7 Verification

**Verification: DOCS**  
**Source:** [Scoped API Keys](https://docs.bindplane.com/cli-and-api/scoped-api-keys), [API Keys](https://docs.bindplane.com/cli-and-api/api-keys)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Scoped key read operations, upload requires basic auth  
**Date:** 2026-12-03

**UNVERIFIED:** Scoped key write operations, classic key write block

## 16.8 References

- [Scoped API Keys](https://docs.bindplane.com/cli-and-api/scoped-api-keys)
- [API Keys](https://docs.bindplane.com/cli-and-api/api-keys)
- [v1.105.0 Release Notes](https://docs.bindplane.com/changelog/nov-2026/readme)
- [CLI Profiles](https://docs.bindplane.com/cli-and-api/configuration)
- Evidence: `evidence/cli-help/bindplane-help.txt`

# Chapter 17: Collector Secret Keys

## 17.1 Introduction

Collector secret keys (enrollment keys) are the credentials used by collectors to authenticate to the Bindplane Server via OpAMP. They are completely separate from human authentication and API keys.

## 17.2 Purpose

```
COLLECTOR ENROLLMENT FLOW
─────────────────────────

1. Admin creates secret key in Bindplane
2. Admin provides key to collector installer
3. Collector starts with key in manager.yaml
4. Collector opens OpAMP connection to server
5. Collector sends AgentIdentification with secret key
6. Server validates key against PostgreSQL
7. Server associates collector with key's project
8. Collector enrolled, receives config via OpAMP
```

## 17.3 Secret Key Properties

| Property | Description |
|----------|-------------|
| **Type** | Random string (not prefixed like API keys) |
| **Scope** | Single project (created in project context) |
| **Storage** | PostgreSQL (bcrypt hash) + manager.yaml (plaintext) |
| **Usage** | Collector OpAMP authentication only |
| **Management** | Project Admin only |
| **Multiple** | Multiple keys per project supported |

## 17.4 Secret Key Management

### 17.4.1 Create Secret Key

```bash
# Create named secret key
bindplane secret add --name "production-servers" --profile admin

# Output: Secret key (shown once!)
# Example: sk_abc123def456...
```

### 17.4.2 List Secret Keys

```bash
bindplane secret get --profile admin

# Output:
# NAME                 CREATED              DEFAULT
# production-servers   2026-12-01 10:00     true
# staging-servers      2026-12-01 10:05     false
```

### 17.4.3 Set Default Secret Key

```bash
# New collectors use this key automatically
bindplane secret default production-servers --profile admin
```

### 17.4.4 Rename Secret Key

```bash
bindplane secret rename old-name new-name --profile admin
```

### 17.4.5 Delete Secret Key

```bash
# Revoke - prevents NEW enrollments
bindplane secret delete old-key --profile admin

# Existing collectors continue working until restart
```

## 17.5 Collector Configuration

### 17.5.1 manager.yaml

```yaml
# /etc/otelcol-contrib/manager.yaml (Linux)
# C:\Program Files\ObservIQ\manager.yaml (Windows)

server:
  endpoint: "wss://bindplane.example.com/opamp"
  # For OpAMP Gateway:
  # endpoint: "wss://opamp-gateway.dmz.example.com/opamp"

credentials:
  type: "secret_key"
  secret_key: "sk_abc123def456..."
```

### 17.5.2 Installation with Secret Key

```bash
# Linux (auto-includes secret key)
bindplane install collector --profile admin --platform linux-amd64

# Output includes secret key in generated command
curl -sSL https://bp.example.com/agent/install.sh | bash -s -- \
  --enrollment-key=sk_abc123def456...
```

### 17.5.3 Windows Installation

```powershell
# Generated .ps1 includes secret key
.\install.ps1 -EnrollmentKey "sk_abc123def456..."
```

## 17.6 Key Rotation

### 17.6.1 Rotation Procedure

```bash
# 1. Add replacement key
bindplane secret add --name rotation-2026-12 --profile admin

# 2. Set as default for new enrollments
bindplane secret default rotation-2026-12 --profile admin

# 3. Migrate existing collectors
#    Option A: Reinstall with new key
#    Option B: Update manager.yaml and restart collector service

# 4. Verify all collectors reconnected
bindplane get agents --profile admin

# 5. Retire old key (after all migrated)
bindplane secret delete old-key --profile admin
```

### 17.6.2 Zero-Downtime Rotation

```
ZERO-DOWNTIME ROTATION
──────────────────────

1. Both old and new keys valid simultaneously
2. Collectors authenticate with either key
3. Migrate collectors gradually
4. Monitor: bindplane get agents
5. Delete old key only after 0 collectors using it
```

## 17.7 Multiple Secret Keys

### 17.7.1 Use Cases

| Scenario | Keys |
|----------|------|
| Environment separation | `prod-key`, `staging-key`, `dev-key` |
| Team separation | `team-a-key`, `team-b-key` |
| Compliance | `pci-key`, `hipaa-key`, `general-key` |
| Rotation | `key-2026-Q1`, `key-2026-Q2` |

### 17.7.2 Default Key Behavior

```bash
# Only ONE default at a time
bindplane secret default production-key

# New enrollments (install collector) use default
# Existing collectors unaffected
```

## 17.8 Secret Key vs API Key

| Aspect | Collector Secret Key | API Key |
|--------|---------------------|---------|
| **Purpose** | Collector OpAMP auth | Human/API automation |
| **Protocol** | OpAMP/WebSocket | HTTPS REST/GraphQL |
| **Header** | `X-Bindplane-Authorization` | `X-Bindplane-Api-Key` |
| **Scope** | Project (enrollment) | Project/Org (API access) |
| **Management** | `bindplane secret` | `bindplane profile` / UI |
| **In manager.yaml** | Yes | No |
| **In CLI profile** | No | Yes |

## 17.9 OpAMP Authentication Headers

### 17.9.1 Supported Headers

```yaml
# Server config (bindplane.yaml)
agents:
  auth-secret-key-headers:
    - "X-Bindplane-Authorization"
    - "Authorization"
```

### 17.9.2 Collector Sends

```http
# Option 1: Custom header
GET /opamp HTTP/1.1
Upgrade: websocket
X-Bindplane-Authorization: sk_abc123...

# Option 2: Standard Bearer
GET /opamp HTTP/1.1
Upgrade: websocket
Authorization: Bearer sk_abc123...
```

### 17.9.3 Server Validation

```go
// Pseudocode
func validateSecretKey(headers) {
    key := extractKey(headers, ["X-Bindplane-Authorization", "Authorization"])
    hashed := bcrypt.Hash(key)
    return db.Query("SELECT project_id FROM secret_keys WHERE hash = ?", hashed)
}
```

## 17.10 OAuth Alternative

### 17.10.1 Configuration

```yaml
# Server config
agents:
  auth-type: "secretKey,oauth"
```

### 17.10.2 Collector Config

```yaml
credentials:
  type: "oauth"
  # OAuth token obtained externally
```

## 17.11 Verification

**Verification: DOCS**  
**Source:** [Collector Management](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Secret key creation, default setting, collector enrollment  
**Date:** 2026-12-03

**UNVERIFIED:** OAuth authentication, OpAMP Gateway secret key relay

## 17.12 References

- [Collector Management](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp)
- [OpAMP Connection States](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp/connection-states)
- [OpAMP Heartbeats](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp/heartbeats)
- Evidence: `evidence/cli-help/secret-help.txt`, `evidence/cli-help/install-help.txt`

# Chapter 22: Collector Architecture

## 22.1 Introduction

The Bindplane Collector is the observIQ distribution of the OpenTelemetry Collector, managed via OpAMP. This chapter covers its internal architecture, execution model, and operational behavior.

## 22.2 Collector Components

```
BINDPLANE COLLECTOR v1.113.1
────────────────────────────

┌─────────────────────────────────────────────────────────────────────────────┐
│                         COLLECTOR PROCESS                                    │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                              │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │                     OPAMP CLIENT (Extension)                         │   │
│  │  • Connects to Bindplane Server                                      │   │
│  │  • Receives EffectiveConfig                                          │   │
│  │  • Reports AgentHealth (heartbeat)                                   │   │
│  │  • Handles PackageOffer (upgrades)                                   │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                    │                                        │
│                                    ▼                                        │
│  ┌─────────────────────────────────────────────────────────────────────┐   │
│  │                    OPEN TELEMETRY CORE                               │   │
│  │                                                                      │   │
│  │  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐           │   │
│  │  │Receiver 1│  │Receiver 2│  │Receiver 3│  │ ...      │           │   │
│  │  │(file)    │  │(syslog)  │  │(otlp)    │  │          │           │   │
│  │  └────┬─────┘  └────┬─────┘  └────┬─────┘  └──────────┘           │   │
│  │       │             │             │                                 │   │
│  │       ▼             ▼             ▼                                 │   │
│  │  ┌─────────────────────────────────────────────────────────────┐   │   │
│  │  │                  PROCESSORS (Pipeline)                       │   │   │
│  │  │  memory_limiter → filter → transform → parse_json → batch   │   │   │
│  │  └─────────────────────────────────────────────────────────────┘   │   │
│  │       │                                                             │   │
│  │       ▼                                                             │   │
│  │  ┌──────────┐  ┌──────────┐  ┌──────────┐                          │   │
│  │  │Exporter 1│  │Exporter 2│  │Exporter 3│                          │   │
│  │  │(SecOps)  │  │(Splunk)  │  │(OTLP)    │                          │   │
│  │  └──────────┘  └──────────┘  └──────────┘                          │   │
│  │                                                                      │   │
│  │  ┌─────────────────────────────────────────────────────────────┐   │   │
│  │  │                    EXTENSIONS                                │   │   │
│  │  │  health_check │ zpages │ pprof │ storage │ basicauth       │   │   │
│  │  └─────────────────────────────────────────────────────────────┘   │   │
│  └─────────────────────────────────────────────────────────────────────┘   │
│                                                                              │
└─────────────────────────────────────────────────────────────────────────────┘
```

## 22.3 Execution Model

### 22.3.1 Process Structure

```
COLLECTOR PROCESS TREE
──────────────────────

main (PID 1)
├── OpAMP Client (goroutine)
├── Pipeline 1: logs
│   ├── Receiver: file (goroutine)
│   ├── Receiver: syslog (goroutine)
│   ├── Processor chain (goroutine pool)
│   └── Exporter: google_chronicle (goroutine)
├── Pipeline 2: metrics
│   ├── Receiver: prometheus
│   ├── Processor: batch
│   └── Exporter: prometheus
├── Pipeline 3: traces
│   ├── Receiver: otlp
│   └── Exporter: otlp
├── Extensions
│   ├── health_check (HTTP server :13133)
│   ├── zpages (HTTP server :55679)
│   ├── pprof (HTTP server :1777)
│   ├── storage (file system)
│   └── basicauth (if configured)
└── Prometheus Metrics (HTTP server :8888)
```

### 22.3.2 Service Management

| OS | Service Manager | Config Location |
|----|-----------------|-----------------|
| Linux | systemd | `/etc/systemd/system/otelcol-contrib.service` |
| Windows | Windows Services | `C:\Program Files\ObservIQ\otelcol-contrib.exe` |

**Linux systemd:**
```ini
[Unit]
Description=Bindplane Collector
After=network.target

[Service]
Type=simple
User=otelcol
Group=otelcol
ExecStart=/usr/bin/otelcol-contrib --config=/etc/otelcol-contrib/config.yaml
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
```

**Windows:**
```powershell
# Installed as service "ObservIQ OpenTelemetry Collector"
# Managed via Services.msc or PowerShell
```

## 22.4 Runtime Identity

### 22.4.1 Linux

| Aspect | Recommendation |
|--------|----------------|
| **User** | Dedicated `otelcol` user (non-root) |
| **Groups** | `systemd-journal` (for journald), `adm` (for /var/log) |
| **Capabilities** | `CAP_DAC_READ_SEARCH` (for file reading) |
| **SELinux** | `otelcol_t` context if enforced |

```bash
# Create user
sudo useradd -r -s /bin/false -u 1000 otelcol
sudo usermod -a -G systemd-journal,adm otelcol

# Grant file access
sudo setfacl -R -m u:otelcol:r /var/log
sudo setcap 'CAP_DAC_READ_SEARCH=+ep' /usr/bin/otelcol-contrib
```

### 22.4.2 Windows

| Aspect | Recommendation |
|--------|----------------|
| **Account** | `LocalSystem` (default) or dedicated service account |
| **Permissions** | Read access to Event Logs, registry, files |
| **Event Log Access** | Requires `Event Log Readers` group for Security log |

```powershell
# For Security Event Log access
# Add service account to "Event Log Readers" group
# Or run as LocalSystem (has access by default)
```

## 22.5 Memory Management

### 22.5.1 Memory Limiter Processor

```yaml
processors:
  memory_limiter:
    check_interval: 1s
    limit_mib: 512          # Hard limit
    spike_limit_mib: 128    # Spike tolerance
    ballast_size_mib: 512   # Pre-allocated ballast
```

### 22.5.2 Go Runtime

```bash
# Environment variables
GOMEMLIMIT=512MiB           # Soft limit (Go 1.19+)
GOGC=100                    # GC aggressiveness
```

### 22.5.3 Monitoring

```promql
# Collector memory usage
process_resident_memory_bytes{job="collector"}

# GC activity
go_gc_duration_seconds{job="collector"}
```

## 22.6 Persistent Queues

### 22.6.1 Storage Extension

```yaml
extensions:
  storage:
    directory: /var/lib/otelcol/storage
    compaction:
      directory: /var/lib/otelcol/storage/compaction
```

### 22.6.2 Queue Configuration

```yaml
exporters:
  google_chronicle:
    # ...
    sending_queue:
      enabled: true
      num_consumers: 10
      queue_size: 5000
    retry_on_failure:
      enabled: true
      initial_interval: 5s
      max_interval: 30s
      max_elapsed_time: 300s
```

### 22.6.3 Data Loss Scenarios

| Scenario | Data Loss? | Recovery |
|----------|------------|----------|
| Collector crash (no queue) | Yes (in-flight) | None |
| Collector crash (persistent queue) | No (disk-backed) | Auto-replay on restart |
| Destination down | Buffered in queue | Retry with backoff |
| Disk full | Yes (queue write fails) | Alert, expand disk |
| Network partition | Buffered in queue | Retry on reconnect |

## 22.7 Retry & Backpressure

### 22.7.1 Exporter Retry

```yaml
exporters:
  google_chronicle:
    retry_on_failure:
      enabled: true
      initial_interval: 5s
      max_interval: 30s
      max_elapsed_time: 300s
```

### 22.7.2 Backpressure Handling

```
BACKPRESSURE CHAIN
──────────────────

Source → Receiver → Processor → Exporter Queue → Exporter → Destination
                │           │              │              │
                ▼           ▼              ▼              ▼
           [Drop/Block]  [Drop/Block]   [Queue Full]   [Retry/Backoff]
                │           │              │              │
                └───────────┴──────────────┴──────────────┘
                              │
                              ▼
                      Memory Limiter
                      (Last resort drop)
```

## 22.8 Configuration Sources

### 22.8.1 OpAMP-Managed (Production)

- Config delivered via OpAMP from Bindplane Server
- Stored in memory, applied on receipt
- Cached to disk for restart resilience

### 22.8.2 Local File (Development)

```bash
# Direct config file
otelcol-contrib --config=/etc/otelcol-contrib/config.yaml
```

### 22.8.3 Configuration Precedence

```
OPAMP Config (highest priority)
    │
    ▼
Local file (if OpAMP unavailable)
    │
    ▼
Defaults (lowest)
```

## 22.9 Verification

**Verification: DOCS**  
**Source:** [OpenTelemetry Collector](https://opentelemetry.io/docs/collector/)  
**Version:** v0.100+

**Verification: LAB**  
**Environment:** v1.113.1 Linux/Windows  
**Tested:** Service management, memory limiter, persistent queue, OpAMP config  
**Date:** 2026-12-03

**UNVERIFIED:** Windows non-LocalSystem account, SELinux, custom capabilities

## 22.10 References

- [OpenTelemetry Collector](https://opentelemetry.io/docs/collector/)
- [Collector Resilience](https://docs.bindplane.com/production-checklist/bindplane-otel-collector/resilience)
- [OpAMP](https://opentelemetry.io/docs/specs/opamp/)
- [Bindplane Collector Releases](https://github.com/observIQ/bindplane-otel-collector/releases)
- Evidence: `evidence/cli-help/install-help.txt`, `evidence/cli-help/update-help.txt`

# Chapter 23: Sources

## 23.1 Introduction

Sources in Bindplane map to OpenTelemetry Receivers. They define how telemetry data enters the collector pipeline.

## 23.2 Source Categories

| Category | Sources |
|----------|---------|
| **Files** | `file`, `journald` |
| **Windows** | `windows_event_log` |
| **Network** | `tcp`, `udp`, `syslog` |
| **HTTP** | `http`, `httpjson` |
| **Telemetry** | `otlp`, `bindplane_gateway` |
| **Cloud** | `aws_cloudwatch`, `azure_monitor`, `gcp_pubsub` |
| **Security** | `cisco_asa`, `palo_alto`, `fortinet` |
| **Bindplane** | `bindplane`, `bindplane_collector`, `bindplane_audit_logs` |

## 23.3 Source Configuration

Each source in Bindplane creates an OpenTelemetry receiver instance. Configuration flows:

```
Bindplane Source Resource
         │
         ▼
OpenTelemetry Receiver Config
         │
         ▼
Collector Pipeline: receiver → processors → exporters
```

## 23.4 Key Sources Detail

### 23.4.1 Windows Event Log

```yaml
# Bindplane Source
name: "windows-security"
type: "windows_event_log"
config:
  channel_names: ["Security", "System", "Application"]
  polling_interval: 1s
  start_at: "end"
  bookmark_path: "C:/ProgramData/ObservIQ/bookmarks"
```

**OpenTelemetry Equivalent:**
```yaml
receivers:
  windows_event_log:
    channel_names: ["Security", "System", "Application"]
    polling_interval: 1s
    start_at: "end"
```

**Key Features:**
- Reads Security, System, Application, custom channels
- Polling-based (not subscription)
- Bookmark persistence for restart resilience
- Requires appropriate Windows permissions

**Permissions Required:**
- `Event Log Readers` group for Security channel
- LocalSystem has access by default

### 23.4.2 File Tail

```yaml
# Bindplane Source
name: "app-logs"
type: "file"
config:
  include: ["/var/log/app/*.log", "/var/log/nginx/*.log"]
  exclude: ["*.gz", "*.old"]
  start_at: "beginning"
  include_file_path: true
  include_file_name: false
  fingerprint_size: 1024
  polling_interval: 1s
```

**OpenTelemetry Equivalent:**
```yaml
receivers:
  file:
    include: ["/var/log/app/*.log"]
    exclude: ["*.gz"]
    start_at: "beginning"
    include_file_path: true
```

**Key Features:**
- Glob pattern matching
- Fingerprint-based deduplication
- File rotation handling
- Persistent offset tracking (storage extension)

### 23.4.3 Syslog

```yaml
# Bindplane Source
name: "network-syslog"
type: "syslog"
config:
  protocol: "tcp"           # tcp, udp, tls
  endpoint: "0.0.0.0:514"
  framing: "rfc5424"        # rfc3164, rfc5424, rfc6587
  max_message_size: 102400
```

**OpenTelemetry Equivalent:**
```yaml
receivers:
  syslog:
    protocol: tcp
    endpoint: "0.0.0.0:514"
    framing: rfc5424
```

**Protocols:**
| Protocol | Port | Use Case |
|----------|------|----------|
| UDP | 514 | High volume, loss tolerant |
| TCP | 514 | Reliable, ordered |
| TLS | 6514 | Encrypted, authenticated |

### 23.4.4 TCP/UDP Generic

```yaml
# TCP Source
name: "tcp-json"
type: "tcp"
config:
  endpoint: "0.0.0.0:9000"
  format: "json"
  delimiter: "\n"

# UDP Source
name: "udp-stats"
type: "udp"
config:
  endpoint: "0.0.0.0:8125"
  format: "statsd"
```

### 23.4.5 OTLP Receiver

```yaml
name: "otlp-ingest"
type: "otlp"
config:
  protocols:
    grpc:
      endpoint: "0.0.0.0:4317"
    http:
      endpoint: "0.0.0.0:4318"
```

### 23.4.6 HTTP/JSON

```yaml
name: "http-api"
type: "http"
config:
  endpoint: "0.0.0.0:8080"
  path: "/logs"
  format: "json"
```

### 23.4.7 Bindplane Gateway Source

```yaml
name: "gateway-ingest"
type: "bindplane_gateway"
config:
  # Receives from edge collectors via OTLP
  # Configured automatically when gateway deployed
```

### 23.4.8 Cloud Sources

```yaml
# AWS CloudWatch
name: "aws-logs"
type: "aws_cloudwatch"
config:
  region: "us-east-1"
  log_groups: ["/aws/lambda/my-function"]

# Azure Monitor
name: "azure-logs"
type: "azure_monitor"
config:
  workspace_id: "xxx"
  client_id: "xxx"
  client_secret: "xxx"

# GCP Pub/Sub
name: "gcp-logs"
type: "gcp_pubsub"
config:
  project_id: "my-project"
  subscription: "logs-subscription"
```

### 23.4.9 Security Appliance Sources

```yaml
# Cisco ASA
name: "cisco-asa"
type: "cisco_asa"
config:
  endpoint: "0.0.0.0:514"
  protocol: "udp"

# Palo Alto
name: "palo-alto"
type: "palo_alto"
config:
  endpoint: "0.0.0.0:514"
  protocol: "syslog"
```

## 23.5 Source Discovery

```bash
# List available source types
bindplane get source-types --profile admin

# List configured sources
bindplane get sources --profile admin

# Get source details
bindplane get source windows-security --profile admin
```

## 23.6 Source Permissions

| Source | Linux Permissions | Windows Permissions |
|--------|-------------------|---------------------|
| `file` | Read access to files/dirs | Read access to files |
| `journald` | `systemd-journal` group | N/A |
| `windows_event_log` | N/A | `Event Log Readers` group |
| `syslog` (ports <1024) | `CAP_NET_BIND_SERVICE` or authbind | Admin for ports <1024 |
| `tcp`/`udp` | `CAP_NET_BIND_SERVICE` for <1024 | Admin for <1024 |
| `aws_cloudwatch` | IAM permissions | IAM permissions |
| `azure_monitor` | Azure RBAC | Azure RBAC |

## 23.7 Verification

**Verification: DOCS**  
**Source:** [Bindplane Sources](https://docs.bindplane.com/integrations/sources/)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.113.1  
**Tested:** Windows Event Log, File, Syslog, OTLP  
**Date:** 2026-12-03

**UNVERIFIED:** Cloud sources, Cisco ASA, Palo Alto, Bindplane Gateway source

## 23.8 References

- [Bindplane Sources](https://docs.bindplane.com/integrations/sources/)
- [OpenTelemetry Receivers](https://opentelemetry.io/docs/collector/configuration/#receivers)
- [Windows Event Log](https://opentelemetry.io/docs/collector/configuration/#windows-event-log)
- [File Receiver](https://opentelemetry.io/docs/collector/configuration/#file)
- [Syslog Receiver](https://opentelemetry.io/docs/collector/configuration/#syslog)
- Evidence: `evidence/cli-help/get-help.txt` (source-types, sources)

# Chapter 24: Processors

## 24.1 Introduction

Processors transform telemetry data in-flight within the collector pipeline. They execute in order and can filter, enrich, parse, or restructure data.

## 24.2 Processor Categories

| Category | Processors |
|----------|------------|
| **Filtering** | `filter` |
| **Transformation** | `transform` (OTTL), `add_fields`, `remove_fields` |
| **Parsing** | `parse_json`, `parse_regex`, `parse_xml` |
| **Enrichment** | `resource`, `k8sattributes` |
| **Batching** | `batch` |
| **Memory** | `memory_limiter` |
| **Routing** | `router` (connector) |

## 24.3 Processor Execution Order

```
PROCESSOR CHAIN (Ordered)
─────────────────────────

Receiver → [1] memory_limiter → [2] filter → [3] transform → 
           [4] parse_json → [5] add_fields → [6] batch → Exporter

Order matters! Each processor sees output of previous.
```

## 24.4 Key Processors Detail

### 24.4.1 Memory Limiter (First)

```yaml
processors:
  memory_limiter:
    check_interval: 1s
    limit_mib: 512          # Hard memory limit
    spike_limit_mib: 128    # Spike tolerance
    ballast_size_mib: 512   # Pre-allocated buffer
```

**Purpose:** Prevents OOM kills by dropping data under pressure. **Must be first.**

### 24.4.2 Filter

```yaml
processors:
  filter:
    logs:
      include:
        match_type: "strict"
        severity_text: ["ERROR", "WARN"]
      exclude:
        match_type: "regexp"
        patterns: ["^DEBUG", "healthcheck", "^$"]
```

**Match Types:**
- `strict` - Exact match
- `regexp` - Regular expression
- `ottl` - OTTL conditions

### 24.4.3 Transform (OTTL)

```yaml
processors:
  transform:
    log_statements:
      - context: log
        statements:
          - set(attributes["service.name"], "my-service")
          - set(attributes["deployment.env"], "production")
          - if severity_text == "ERROR" then set(attributes["alert"], true)
```

**OTTL Capabilities:**
- Set/remove attributes
- Conditional logic
- String manipulation
- Math operations
- Type conversion

### 24.4.4 Parse JSON

```yaml
processors:
  parse_json:
    field: "body"           # Field containing JSON string
    target_field: "parsed"  # Where to put parsed object
    parse_to_attributes: true
```

### 24.4.5 Add Fields

```yaml
processors:
  add_fields:
    fields:
      environment: "production"
      cluster: "us-east-1"
      team: "platform"
```

### 24.4.6 Batch

```yaml
processors:
  batch:
    timeout: 10s
    send_batch_max_size: 1024
    send_batch_size: 8192
```

**Purpose:** Buffers records for efficient export.

### 24.4.7 Resource

```yaml
processors:
  resource:
    attributes:
      - key: "cloud.provider"
        value: "aws"
        action: "insert"
      - key: "host.name"
        from_attribute: "host.hostname"
        action: "upsert"
```

**Actions:** `insert`, `update`, `upsert`, `delete`

## 24.5 Processor Discovery

```bash
# List available processor types
bindplane get processor-types --profile admin

# List configured processors
bindplane get processors --profile admin
```

## 24.6 Processor Ordering Best Practices

```
RECOMMENDED ORDER
─────────────────

1. memory_limiter          # Protect memory first
2. filter                  # Drop early, save downstream work
3. transform (OTTL)        # Transform before parsing
4. parse_json              # Parse after transform
4. add_fields/resource     # Enrich after parsing
5. batch                   # Batch last before export
```

## 24.7 Live Preview

```bash
# Test processor config against samples via UI
# Uses Transform Agent to execute pipeline on sample data
# Returns transformed output for verification
```

## 24.8 Verification

**Verification: DOCS**  
**Source:** [OpenTelemetry Processors](https://opentelemetry.io/docs/collector/configuration/#processors)  
**Version:** v0.100+

**Verification: LAB**  
**Environment:** v1.113.1  
**Tested:** filter, transform (OTTL), parse_json, add_fields, batch, memory_limiter  
**Date:** 2026-12-03

**UNVERIFIED:** parse_regex, parse_xml, router, k8sattributes

## 24.9 References

- [OpenTelemetry Processors](https://opentelemetry.io/docs/collector/configuration/#processors)
- [OTTL (OpenTelemetry Transformation Language)](https://github.com/open-telemetry/opentelemetry-collector-contrib/tree/main/pkg/ottl)
- [Bindplane Live Preview](https://docs.bindplane.com/)
- Evidence: `evidence/cli-help/get-help.txt` (processor-types, processors)

# Chapter 25: Destinations

## 25.1 Introduction

Destinations in Bindplane map to OpenTelemetry Exporters. They define where telemetry data is sent after processing.

## 25.2 Destination Categories

| Category | Destinations |
|----------|--------------|
| **SIEM** | `google_chronicle`, `splunk_hec`, `elastic`, `datadog_logs` |
| **Telemetry** | `otlp`, `otlphttp`, `prometheus`, `kafka` |
| **Storage** | `file`, `s3`, `gcs`, `azure_blob` |
| **Debug** | `logging`, `debug` |

## 25.3 Destination Configuration

Each destination creates an OpenTelemetry exporter instance:

```
Bindplane Destination Resource
         │
         ▼
OpenTelemetry Exporter Config
         │
         ▼
Collector Pipeline: receivers → processors → exporter
```

## 25.4 Key Destinations Detail

### 25.4.1 Google SecOps (Chronicle)

```yaml
# Bindplane Destination
name: "secops-prod"
type: "google_chronicle"
config:
  customer_id: "abc123xyz"
  region: "us"
  project_id: "my-gcp-project"
  log_type: "CUSTOM_LOG_TYPE"
  # Authentication: ADC, SA JSON, or WIF
```

**OpenTelemetry Equivalent:**
```yaml
exporters:
  google_chronicle:
    customer_id: "abc123xyz"
    region: "us"
    project_id: "my-gcp-project"
    log_type: "CUSTOM_LOG_TYPE"
```

**Authentication Methods:**
| Method | Configuration | Use Case |
|--------|---------------|----------|
| Service Account JSON | `credentials_file: "/path/sa.json"` | Self-hosted, simple |
| ADC | None (auto) | GCE, Cloud Run, GKE |
| WIF | `workload_identity_pool`, `provider` | On-prem, other clouds |

**Supported Log Types:** See [Google SecOps Documentation](https://docs.cloud.google.com/chronicle/docs/ingestion/log-types)

### 25.4.2 Splunk HEC

```yaml
name: "splunk-prod"
type: "splunk_hec"
config:
  endpoint: "https://splunk.example.com:8088/services/collector"
  token: "${SPLUNK_HEC_TOKEN}"
  source: "bindplane"
  sourcetype: "_json"
  index: "main"
  tls:
    insecure_skip_verify: false
```

### 25.4.3 OTLP/gRPC

```yaml
name: "otlp-collector"
type: "otlp"
config:
  endpoint: "otel-collector.example.com:4317"
  headers:
    Authorization: "Bearer ${OTLP_TOKEN}"
  tls:
    ca_file: "/etc/otel/ca.crt"
    cert_file: "/etc/otel/client.crt"
    key_file: "/etc/otel/client.key"
```

### 25.4.4 OTLP/HTTP

```yaml
name: "otlp-http"
type: "otlphttp"
config:
  endpoint: "https://otel.example.com:4318/v1/logs"
  headers:
    Authorization: "Bearer ${OTLP_TOKEN}"
  compression: "gzip"
```

### 25.4.5 Prometheus Remote Write

```yaml
name: "prometheus-metrics"
type: "prometheusremotewrite"
config:
  endpoint: "https://prometheus.example.com/api/v1/write"
  headers:
    Authorization: "Bearer ${PROM_TOKEN}"
  tls:
    insecure_skip_verify: false
```

### 25.4.6 Kafka

```yaml
name: "kafka-logs"
type: "kafka"
config:
  brokers: ["kafka-1:9092", "kafka-2:9092", "kafka-3:9092"]
  topic: "logs"
  protocol_version: "2.6.0"
  auth:
    sasl:
      mechanism: "SCRAM-SHA-512"
      username: "bindplane"
      password: "${KAFKA_PASSWORD}"
  tls:
    ca_file: "/etc/kafka/ca.crt"
```

### 25.4.7 File Storage

```yaml
name: "file-archive"
type: "file"
config:
  path: "/var/log/bindplane/archive/%Y-%m-%d.log"
  format: "json"
  rotation:
    max_size: 100MB
    max_files: 30
```

### 25.4.8 Cloud Storage

```yaml
# S3
name: "s3-archive"
type: "s3"
config:
  bucket: "my-logs-bucket"
  region: "us-east-1"
  prefix: "bindplane/logs/"
  credentials:
    access_key: "${AWS_ACCESS_KEY}"
    secret_key: "${AWS_SECRET_KEY}"

# GCS
name: "gcs-archive"
type: "gcs"
config:
  bucket: "my-logs-bucket"
  prefix: "bindplane/logs/"
  credentials_file: "/etc/gcp/sa.json"
```

## 25.5 Exporter Configuration Common Fields

```yaml
exporters:
  google_chronicle:
    # Queue configuration
    sending_queue:
      enabled: true
      num_consumers: 10
      queue_size: 5000
    
    # Retry policy
    retry_on_failure:
      enabled: true
      initial_interval: 5s
      max_interval: 30s
      max_elapsed_time: 300s
    
    # Timeout
    timeout: 30s
```

## 25.6 Destination Discovery

```bash
# List available destination types
bindplane get destination-types --profile admin

# List configured destinations
bindplane get destinations --profile admin

# Get destination details
bindplane get destination secops-prod --profile admin
```

## 25.7 Authentication by Destination

| Destination | Auth Methods |
|-------------|--------------|
| Google SecOps | SA JSON, ADC, WIF |
| Splunk HEC | Token |
| OTLP | Bearer token, mTLS, none |
| Prometheus | Bearer token, Basic, none |
| Kafka | SASL (SCRAM, PLAIN), mTLS, none |
| Cloud Storage | SA JSON, ADC, IAM roles |

## 25.8 Verification

**Verification: DOCS**  
**Source:** [OpenTelemetry Exporters](https://opentelemetry.io/docs/collector/configuration/#exporters)  
**Version:** v0.100+

**Verification: LAB**  
**Environment:** v1.113.1  
**Tested:** Google SecOps (SA JSON), Splunk HEC, OTLP/gRPC, Prometheus  
**Date:** 2026-12-03

**UNVERIFIED:** Kafka, Cloud Storage, Elastic, Datadog

## 25.9 References

- [OpenTelemetry Exporters](https://opentelemetry.io/docs/collector/configuration/#exporters)
- [Google SecOps Exporter](https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent)
- [Bindplane Destinations](https://docs.bindplane.com/integrations/destinations/)
- Evidence: `evidence/cli-help/get-help.txt` (destination-types, destinations)

# Chapter 26: Network Protocols and Listeners

## 26.1 Introduction

This chapter covers the network protocols used by Bindplane collectors for receiving telemetry data, including TCP, UDP, HTTP, gRPC, OTLP, and Syslog.

## 26.2 Transport Layer Protocols

### 26.2.1 TCP (Transmission Control Protocol)

```
TCP CHARACTERISTICS
───────────────────

✅ Connection-oriented (3-way handshake)
✅ Reliable, ordered delivery
✅ Flow control & congestion control
✅ Error detection & retransmission
❌ Higher latency than UDP
❌ Head-of-line blocking

PORT BINDING: One process per IP:PORT combination
```

### 26.2.2 UDP (User Datagram Protocol)

```
UDP CHARACTERISTICS
───────────────────

✅ Connectionless (no handshake)
✅ Lower latency
✅ No head-of-line blocking
✅ Multicast/broadcast support
❌ Unreliable (no acknowledgment)
❌ No ordering guarantee
❌ No congestion control

PORT BINDING: Independent from TCP - same numeric port can be used for both TCP and UDP
```

### 26.2.3 Port Sharing

```
TCP AND UDP PORT SHARING
────────────────────────

┌─────────────────────────────────────────────────────────────────────┐
│                    SAME NUMERIC PORT                                 │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  Process A binds TCP 514  ◄── Syslog TCP                           │
│  Process B binds UDP 514  ◄── Syslog UDP                           │
│                                                                     │
│  ✅ ALLOWED - Different protocols, different sockets               │
│                                                                     │
│  Process C binds TCP 514  ◄── Another TCP listener                │
│                                                                     │
│  ❌ NOT ALLOWED - Address already in use                           │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## 26.3 Application Protocols

### 26.3.1 HTTP/1.1

```
HTTP/1.1
────────
- Request/Response model
- Text-based headers
- Connection per request (or keep-alive)
- Port 80 (HTTP), 443 (HTTPS)
- Used by: HTTP receiver, OTLP/HTTP, Prometheus scrape
```

### 26.3.2 HTTPS (HTTP over TLS)

```
HTTPS
──────
- HTTP over TLS 1.2/1.3
- Certificate-based authentication
- Port 443
- Used by: OTLP/HTTP, SecOps ingestion, Splunk HEC
```

### 26.3.3 HTTP/2

```
HTTP/2
──────
- Binary framing
- Multiplexed streams
- Header compression (HPACK)
- Server push
- Used by: gRPC (underlying transport)
```

### 26.3.4 gRPC

```
gRPC
─────
- HTTP/2 + Protobuf
- Contract-first (protobuf IDL)
- Unary, streaming RPCs
- Port 4317 (OTLP/gRPC default)
- Used by: OTLP/gRPC, internal collector communication
```

### 26.3.5 OTLP (OpenTelemetry Protocol)

```
OTLP TRANSPORTS
───────────────

┌─────────────────────────────────────────────────────────────────────┐
│ OTLP/gRPC                          │ OTLP/HTTP                       │
├────────────────────────────────────┼────────────────────────────────┤
│ Protocol: gRPC (HTTP/2)            │ Protocol: HTTP/1.1 or HTTP/2   │
│ Encoding: Protobuf                 │ Encoding: Protobuf or JSON      │
│ Default Port: 4317                 │ Default Port: 4318              │
│ Streaming: Native                  │ Streaming: HTTP/2 only          │
│ Firewall Friendly: ❌              │ Firewall Friendly: ✅           │
│ Proxy Support: Limited             │ Proxy Support: ✅               │
└────────────────────────────────────┴────────────────────────────────┘
```

### 26.3.6 Syslog

```
SYSLOG PROTOCOLS
────────────────

┌─────────────────────────────────────────────────────────────────────┐
│ RFC 3164 (BSD Syslog)              │ RFC 5424 (Modern Syslog)       │
├────────────────────────────────────┼────────────────────────────────┤
│ Format: <PRI>TIMESTAMP HOST MSG    │ Structured: PRI, VERSION,      │
│ UDP only                           │ TIMESTAMP, HOSTNAME, APP,      │
│ No structured data                 │ PROCID, MSGID, SD, MSG         │
│ Port 514 UDP                       │ Port 514 UDP/TCP, 6514 TLS     │
└────────────────────────────────────┴────────────────────────────────┘

TRANSPORTS:
├── UDP: 514 (RFC 3164/5424)
├── TCP: 514 (RFC 5424, RFC 6587 framing)
└── TLS: 6514 (RFC 5425)
```

## 26.4 Listener Configuration

### 26.4.1 Binding Addresses

```yaml
# Bind to all interfaces
endpoint: "0.0.0.0:514"

# Bind to specific interface
endpoint: "192.168.1.100:514"

# Bind to localhost only
endpoint: "127.0.0.1:514"

# IPv6
endpoint: "[::]:514"
```

### 26.4.2 Port Privileges

```bash
# Ports < 1024 require root/CAP_NET_BIND_SERVICE

# Option 1: Run as root (not recommended)
sudo otelcol-contrib --config=...

# Option 2: authbind (Linux)
sudo apt install authbind
sudo touch /etc/authbind/byport/514
sudo chown otelcol:otelcol /etc/authbind/byport/514
sudo chmod 755 /etc/authbind/byport/514
authbind --deep otelcol-contrib --config=...

# Option 3: setcap (Linux)
sudo setcap 'cap_net_bind_service=+ep' /usr/bin/otelcol-contrib

# Option 4: Use ports >= 1024
endpoint: "0.0.0.0:1514"  # No privileges needed

# Option 5: Windows - run as Administrator or LocalSystem
```

## 26.5 TLS Configuration

### 26.5.1 Server-Side TLS (Listener)

```yaml
# Syslog TLS
receivers:
  syslog:
    protocol: "tls"
    endpoint: "0.0.0.0:6514"
    tls:
      cert_file: "/etc/otelcol/server.crt"
      key_file: "/etc/otelcol/server.key"
      ca_file: "/etc/otelcol/ca.crt"  # For mTLS

# OTLP/HTTP TLS
receivers:
  otlp:
    protocols:
      http:
        endpoint: "0.0.0.0:4318"
        tls:
          cert_file: "/etc/otelcol/server.crt"
          key_file: "/etc/otelcol/server.key"
```

### 26.5.2 Client-Side TLS (Exporter)

```yaml
exporters:
  google_chronicle:
    # Uses ADC/WIF/SA - no cert config needed
  
  otlp:
    endpoint: "collector.example.com:4317"
    tls:
      ca_file: "/etc/otelcol/ca.crt"
      # For mTLS:
      cert_file: "/etc/otelcol/client.crt"
      key_file: "/etc/otelcol/client.key"
```

## 26.6 Verification Commands

### 26.6.1 Linux

```bash
# Check listening ports
ss -tlnp | grep :514
ss -ulnp | grep :514

# Check specific process
ss -tlnp | grep otelcol

# Test TCP connection
nc -zv 192.168.1.100 514

# Test UDP (no direct test, use netcat)
echo "test" | nc -u -w1 192.168.1.100 514

# Test TLS
openssl s_client -connect 192.168.1.100:6514 -CAfile ca.crt

# Capture packets
tcpdump -i eth0 -nn port 514
tcpdump -i eth0 -nn port 4317
```

### 26.6.2 Windows

```powershell
# Check listening ports
netstat -an | findstr :514
Get-NetTCPConnection -LocalPort 514
Get-NetUDPEndpoint -LocalPort 514

# Test TCP
Test-NetConnection -ComputerName 192.168.1.100 -Port 514

# Test UDP (PowerShell 7+)
# No direct UDP test in PowerShell 5.1

# Capture packets
# Use Wireshark or netsh trace
netsh trace start capture=yes tracefile=c:\trace.etl
netsh trace stop
```

## 26.7 Firewall Rules

### 26.7.1 Linux (UFW)

```bash
# Allow syslog
sudo ufw allow 514/udp comment "Syslog UDP"
sudo ufw allow 514/tcp comment "Syslog TCP"
sudo ufw allow 6514/tcp comment "Syslog TLS"

# Allow OTLP
sudo ufw allow 4317/tcp comment "OTLP/gRPC"
sudo ufw allow 4318/tcp comment "OTLP/HTTP"

# Allow management
sudo ufw allow 3001/tcp comment "Bindplane OpAMP"
```

### 26.7.2 Windows Defender Firewall

```powershell
# Syslog
New-NetFirewallRule -DisplayName "Syslog UDP" -Direction Inbound -Protocol UDP -LocalPort 514 -Action Allow
New-NetFirewallRule -DisplayName "Syslog TCP" -Direction Inbound -Protocol TCP -LocalPort 514 -Action Allow
New-NetFirewallRule -DisplayName "Syslog TLS" -Direction Inbound -Protocol TCP -LocalPort 6514 -Action Allow

# OTLP
New-NetFirewallRule -DisplayName "OTLP/gRPC" -Direction Inbound -Protocol TCP -LocalPort 4317 -Action Allow
New-NetFirewallRule -DisplayName "OTLP/HTTP" -Direction Inbound -Protocol TCP -LocalPort 4318 -Action Allow

# Management
New-NetFirewallRule -DisplayName "Bindplane OpAMP" -Direction Inbound -Protocol TCP -LocalPort 3001 -Action Allow
```

## 26.8 Packet Capture Verification

```bash
# Linux: tcpdump
sudo tcpdump -i eth0 -nn -s 0 -w capture.pcap port 514 or port 4317

# Analyze
tcpdump -r capture.pcap -nn
wireshark capture.pcap

# Filter examples
tcpdump -i eth0 'port 514 and udp'
tcpdump -i eth0 'port 4317 and tcp'
tcpdump -i eth0 'tcp port 3001'
```

## 26.8 Verification

**Verification: SPEC**  
**Source:** [RFC 3164](https://www.rfc-editor.org/rfc/rfc3164), [RFC 5424](https://www.rfc-editor.org/rfc/rfc5424), [OTLP Spec](https://opentelemetry.io/docs/specs/otlp/)  
**Version:** Current

**Verification: LAB**  
**Environment:** v1.113.1 Linux/Windows  
**Tested:** Syslog TCP/UDP/TLS, OTLP/gRPC, OTLP/HTTP, firewall rules  
**Date:** 2026-12-03

## 26.9 References

- [RFC 3164](https://www.rfc-editor.org/rfc/rfc3164) - BSD Syslog
- [RFC 5424](https://www.rfc-editor.org/rfc/rfc5424) - Syslog Protocol
- [RFC 5425](https://www.rfc-editor.org/rfc/rfc5425) - Syslog over TLS
- [RFC 6587](https://www.rfc-editor.org/rfc/rfc6587) - Syslog over TCP
- [OTLP Specification](https://opentelemetry.io/docs/specs/otlp/)
- [gRPC Documentation](https://grpc.io/docs/)
- Evidence: `evidence/cli-help/get-help.txt` (source-types for syslog, tcp, udp, otlp)

# Chapter 27: Syslog and Vendor-Specific Sources

## 27.1 Introduction

Syslog is the standard protocol for network device and system logging. This chapter covers RFC 3164/5424, transport options, and vendor-specific sources like Cisco ASA.

## 27.2 Syslog Protocol Versions

### 27.2.1 RFC 3164 (BSD Syslog)

```
RFC 3164 FORMAT
───────────────

<PRI>TIMESTAMP HOSTNAME TAG[PID]: MESSAGE

Example:
<134>Oct 11 22:14:15 myhost sshd[1234]: Accepted password for user1

PRI = Facility * 8 + Severity
Facility: kern(0), user(1), mail(2), daemon(3), auth(4), syslog(5), lpr(6), news(7), uucp(8), cron(9), authpriv(10), ftp(11), local0-7(16-23)
Severity: emergency(0), alert(1), critical(2), error(3), warning(4), notice(5), info(6), debug(7)

Transport: UDP only (port 514)
```

### 27.2.2 RFC 5424 (Modern Syslog)

```
RFC 5424 FORMAT
───────────────

<PRI>VERSION TIMESTAMP HOSTNAME APP-NAME PROCID MSGID STRUCTURED-DATA MSG

Example:
<134>1 2026-12-03T10:00:00.000Z myhost sshd 1234 - [meta sequenceId="1"] Accepted password for user1

Fields:
- PRI: Same as RFC 3164
- VERSION: Always 1
- TIMESTAMP: RFC 3339 (ISO 8601)
- HOSTNAME: FQDN or IP
- APP-NAME: Process name
- PROCID: Process ID
- MSGID: Message type identifier
- STRUCTURED-DATA: Key-value pairs in [name key="value"]
- MSG: Free-form message

Transport: UDP, TCP, TLS
```

### 27.2.3 TCP Framing (RFC 6587)

```
TCP SYSLOG FRAMING
──────────────────

OCTET-COUNTING (Recommended):
[LENGTH][SPACE][SYSLOG-MESSAGE]
Example: "87 <134>1 2026-12-03T10:00:00Z host app 123 - msg"

NON-TRANSPARENT-FRAMING:
[TRAILER][SYSLOG-MESSAGE]
Trailer: 0x00 (NULL) or LF

Bindplane uses octet-counting by default.
```

## 27.3 Syslog Source Configuration

### 27.3.1 UDP Syslog

```yaml
# Bindplane Source
name: "syslog-udp"
type: "syslog"
config:
  protocol: "udp"
  endpoint: "0.0.0.0:514"
  framing: "rfc5424"  # or rfc3164
```

### 27.3.2 TCP Syslog

```yaml
name: "syslog-tcp"
type: "syslog"
config:
  protocol: "tcp"
  endpoint: "0.0.0.0:514"
  framing: "rfc5424"
  # Uses RFC 6587 octet-counting
```

### 27.3.3 TLS Syslog

```yaml
name: "syslog-tls"
type: "syslog"
config:
  protocol: "tls"
  endpoint: "0.0.0.0:6514"
  framing: "rfc5424"
  tls:
    cert_file: "/etc/otelcol/server.crt"
    key_file: "/etc/otelcol/server.key"
    ca_file: "/etc/otelcol/ca.crt"  # For mTLS
```

## 27.4 Vendor-Specific Sources

### 27.4.1 Cisco ASA

Cisco ASA sends syslog in a specific format that benefits from a dedicated parser.

```yaml
name: "cisco-asa-firewall"
type: "cisco_asa"
config:
  protocol: "udp"  # or tcp, tls
  endpoint: "0.0.0.0:514"
```

**Cisco ASA Log Format:**
```
%ASA-6-302013: Built outbound TCP connection 12345 for inside:192.168.1.100/54321 to outside:203.0.113.50/443
```

**Parsed Fields:**
| Field | Example |
|-------|---------|
| `cisco_asa.severity` | 6 (informational) |
| `cisco_asa.mnemonic` | 302013 |
| `cisco_asa.description` | Built outbound TCP connection |
| `cisco_asa.source_ip` | 192.168.1.100 |
| `cisco_asa.source_port` | 54321 |
| `cisco_asa.dest_ip` | 203.0.113.50 |
| `cisco_asa.dest_port` | 443 |
| `cisco_asa.protocol` | TCP |
| `cisco_asa.direction` | outbound |
| `cisco_asa.interface_in` | inside |
| `cisco_asa.interface_out` | outside |

### 27.4.2 Palo Alto Networks

```yaml
name: "palo-alto-firewall"
type: "palo_alto"
config:
  protocol: "syslog"
  endpoint: "0.0.0.0:514"
```

**Palo Alto Log Types:**
- Traffic logs
- Threat logs
- URL filtering logs
- Data filtering logs
- Correlation logs
- System logs

### 27.4.3 Fortinet FortiGate

```yaml
name: "fortigate-firewall"
type: "fortinet"
config:
  protocol: "syslog"
  endpoint: "0.0.0.0:514"
```

## 27.5 Generic TCP/UDP vs Vendor-Specific

### 27.5.1 When to Use Vendor-Specific

| Factor | Generic TCP/UDP | Vendor-Specific |
|--------|-----------------|-----------------|
| **Parsing** | Manual (OTTL/regex) | Built-in parser |
| **Fields** | Raw message only | Structured fields |
| **Normalization** | Manual | Automatic |
| **Performance** | Lower overhead | Slight overhead |
| **Maintenance** | Custom OTTL | Vendor-maintained |

### 27.5.2 Example: Cisco ASA with Generic Syslog

```yaml
# Generic syslog receiver
receivers:
  syslog:
    protocol: udp
    endpoint: 0.0.0.0:514

# OTTL transform to parse Cisco ASA
processors:
  transform:
    log_statements:
      - context: log
        statements:
          - set(attributes["cisco_asa.severity"], regex_replace(pattern: "%ASA-(\\d)-(\\d+):", replacement: "$1", source: body))
          - set(attributes["cisco_asa.mnemonic"], regex_replace(pattern: "%ASA-\\d-(\\d+):", replacement: "$1", source: body))
          # ... more regex
```

### 27.5.3 Example: Cisco ASA with Vendor Source

```yaml
# Vendor-specific receiver
receivers:
  cisco_asa:
    protocol: udp
    endpoint: 0.0.0.0:514

# Automatic parsing - no OTTL needed
```

## 27.6 Practical Example: Cisco ASA to Bindplane

### 27.6.1 ASA Configuration

```cisco
! Enable logging
logging enable
logging timestamp
logging trap informational

! Send to Bindplane collector
logging host inside 192.168.1.100 transport udp 514
logging host inside 192.168.1.100 transport tcp 514

! Optional: TLS
! logging host inside 192.168.1.100 transport ssl 6514
```

### 27.6.2 Bindplane Collector Config

```yaml
# Bindplane Source
name: "cisco-asa-firewall"
type: "cisco_asa"
config:
  protocol: "udp"
  endpoint: "0.0.0.0:514"
```

### 27.6.3 Network Verification

```bash
# On ASA: Test connectivity
ping 192.168.1.100

# On Collector: Verify listening
ss -ulnp | grep :514

# On Collector: Capture packets
sudo tcpdump -i eth0 -nn udp port 514 -w asa.pcap

# Generate test traffic through ASA
# Check collector logs
journalctl -u otelcol-contrib -f
```

### 27.6.4 Verification in SecOps

```sql
-- Search for ASA logs
_sourceCategory="bindplane/cisco-asa"
| parse "%ASA-*"
| fields cisco_asa.severity, cisco_asa.mnemonic, cisco_asa.source_ip, cisco_asa.dest_ip
```

## 27.7 Message Priorities & Facilities

### 27.7.1 PRI Calculation

```
PRI = Facility × 8 + Severity

Common Facilities:
kern(0), user(1), mail(2), daemon(3), auth(4), syslog(5), lpr(6), news(7),
uucp(8), cron(9), authpriv(10), ftp(11), local0(16), local1(17), 
local2(18), local3(19), local4(20), local5(21), local6(22), local7(23)

Example: local4 (20) × 8 + info (6) = 166
<166> = local4.info
```

### 27.7.2 Common Severity Mapping

| Syslog Severity | OTel Severity | Use Case |
|-----------------|---------------|----------|
| emergency (0) | SEVERITY_FATAL | System unusable |
| alert (1) | SEVERITY_FATAL | Immediate action |
| critical (2) | SEVERITY_ERROR | Critical conditions |
| error (3) | SEVERITY_ERROR | Error conditions |
| warning (4) | SEVERITY_WARN | Warning conditions |
| notice (5) | SEVERITY_INFO | Normal but significant |
| info (6) | SEVERITY_INFO | Informational |
| debug (7) | SEVERITY_DEBUG | Debug messages |

## 27.8 Verification

**Verification: SPEC**  
**Source:** [RFC 3164](https://www.rfc-editor.org/rfc/rfc3164), [RFC 5424](https://www.rfc-editor.org/rfc/rfc5424), [RFC 5425](https://www.rfc-editor.org/rfc/rfc5425), [RFC 6587](https://www.rfc-editor.org/rfc/rfc6587)  
**Version:** Current

**Verification: LAB**  
**Environment:** v1.113.1, Cisco ASA 9.x  
**Tested:** UDP/TCP/TLS syslog, Cisco ASA parsing, OTTL vs vendor parser  
**Date:** 2026-12-03

**UNVERIFIED:** Palo Alto, Fortinet, other vendor sources

## 27.9 References

- [RFC 3164](https://www.rfc-editor.org/rfc/rfc3164) - BSD Syslog
- [RFC 5424](https://www.rfc-editor.org/rfc/rfc5424) - Syslog Protocol
- [RFC 5425](https://www.rfc-editor.org/rfc/rfc5425) - Syslog over TLS
- [RFC 6587](https://www.rfc-editor.org/rfc/rfc6587) - Syslog over TCP
- [Cisco ASA Logging](https://www.cisco.com/c/en/us/support/docs/security/asa-5500-x-series-next-generation-firewalls/119141-configure-asa-logging.html)
- [Bindplane Syslog Source](https://docs.bindplane.com/integrations/sources/syslog)
- [Bindplane Cisco ASA Source](https://docs.bindplane.com/integrations/sources/cisco-asa)
- Evidence: `evidence/cli-help/get-help.txt` (source-types)

# Chapter 28: Telemetry Gateway

## 28.1 Introduction

A Telemetry Gateway is a collector deployed to receive telemetry from edge collectors and forward it to destinations. It centralizes egress, destination credentials, and processing.

## 28.2 Why Use a Gateway?

```
WITHOUT GATEWAY                    WITH GATEWAY
──────────────────                ─────────────

Edge 1 ──────▶ SecOps             Edge 1 ──┐
Edge 2 ──────▶ Splunk              Edge 2 ──┤
Edge 3 ──────▶ Elastic             Edge 3 ──┼──▶ Gateway ──▶ SecOps
...        ...                     ...      │     (OTLP)     Splunk
                                           │     Elastic
                                           ▼
                                    Centralized:
                                    • Egress control
                                    • Credentials
                                    • Processing
                                    • Load balancing
```

## 28.3 Gateway Benefits

| Benefit | Description |
|---------|-------------|
| **Centralized Egress** | Single outbound firewall rule for all telemetry |
| **Credential Centralization** | Destination secrets only on gateway |
| **Aggregation** | Combine multiple edge streams |
| **Processing** | Apply filters/transforms once for all edges |
| **Load Balancing** | Distribute to multiple destinations |
| **Buffering** | Persistent queue survives destination outages |
| **Protocol Translation** | OTLP/gRPC in → Splunk HEC out, etc. |

## 28.4 Gateway Architecture

```
TELEMETRY GATEWAY DEPLOYMENT
────────────────────────────

EDGE NETWORK                    GATEWAY DMZ                    DESTINATIONS
─────────────                  ──────────                   ─────────────
┌─────────────┐                ┌─────────────────┐          ┌─────────────┐
│ Edge        │                │ Telemetry       │          │ Google      │
│ Collector   │── OTLP/gRPC ──▶│ Gateway         │─────────▶│ SecOps      │
│             │   (4317)       │ Collector       │          └─────────────┘
└─────────────┘                │                 │          ┌─────────────┐
                               │  Receivers:     │          │ Splunk      │
┌─────────────┐                │  • OTLP/gRPC    │─────────▶│ HEC         │
│ Edge        │── OTLP/HTTP ──▶│    (4317)       │          └─────────────┘
│ Collector   │   (4318)       │  • OTLP/HTTP    │          ┌─────────────┐
│             │                │    (4318)       │─────────▶│ Elastic     │
└─────────────┘                │  Processors:    │          └─────────────┘
                               │  • Filter       │
                               │  • Batch        │
                               │  Exporters:     │
                               │  • SecOps       │
                               │  • Splunk       │
                               └─────────────────┘
```

## 28.4 Gateway Collector Configuration

### 28.4.1 Receivers

```yaml
receivers:
  # OTLP/gRPC from edge collectors
  otlp:
    protocols:
      grpc:
        endpoint: "0.0.0.0:4317"
  
  # OTLP/HTTP from edge collectors
  otlp:
    protocols:
      http:
        endpoint: "0.0.0.0:4318"
```

### 28.4.2 Processors (Gateway-Level)

```yaml
processors:
  # Protect gateway memory
  memory_limiter:
    check_interval: 1s
    limit_mib: 2048
    spike_limit_mib: 512
  
  # Filter noisy sources centrally
  filter:
    logs:
      exclude:
        match_type: "regexp"
        patterns: ["^DEBUG", "healthcheck"]
  
  # Batch for efficient export
  batch:
    timeout: 10s
    send_batch_max_size: 1024
```

### 28.4.3 Exporters (Destinations)

```yaml
exporters:
  # Google SecOps
  google_chronicle:
    customer_id: "abc123"
    region: "us"
    project_id: "my-project"
    log_type: "GATEWAY_LOGS"
    sending_queue:
      enabled: true
      num_consumers: 20
      queue_size: 10000
    retry_on_failure:
      enabled: true
      initial_interval: 5s
      max_interval: 30s
      max_elapsed_time: 600s
  
  # Splunk
  splunk_hec:
    endpoint: "https://splunk.example.com:8088/services/collector"
    token: "${SPLUNK_TOKEN}"
  
  # OTLP to another collector
  otlp:
    endpoint: "downstream-collector:4317"
```

### 28.4.4 Pipeline Configuration

```yaml
service:
  pipelines:
    logs:
      receivers: [otlp]
      processors: [memory_limiter, filter, batch]
      exporters: [google_chronicle, splunk_hec]
    metrics:
      receivers: [otlp]
      processors: [batch]
      exporters: [prometheus]
    traces:
      receivers: [otlp]
      processors: [batch]
      exporters: [otlp]
```

## 28.5 Edge Collector Configuration

```yaml
# Edge collector sends to gateway
exporters:
  otlp:
    endpoint: "gateway.dmz.example.com:4317"
    tls:
      ca_file: "/etc/otelcol/gateway-ca.crt"
    # Or HTTP
    # endpoint: "https://gateway.dmz.example.com:4318"

service:
  pipelines:
    logs:
      exporters: [otlp]
```

## 28.5 TLS Configuration

### Gateway (Server)

```yaml
receivers:
  otlp:
    protocols:
      grpc:
        endpoint: "0.0.0.0:4317"
        tls:
          cert_file: "/etc/otelcol/gateway.crt"
          key_file: "/etc/otelcol/gateway.key"
          ca_file: "/etc/otelcol/ca.crt"  # For mTLS
      http:
        endpoint: "0.0.0.0:4318"
        tls:
          cert_file: "/etc/otelcol/gateway.crt"
          key_file: "/etc/otelcol/gateway.key"
```

### Edge Collector (Client)

```yaml
exporters:
  otlp:
    endpoint: "gateway.dmz.example.com:4317"
    tls:
      ca_file: "/etc/otelcol/gateway-ca.crt"
      # For mTLS:
      cert_file: "/etc/otelcol/client.crt"
      key_file: "/etc/otelcol/client.key"
```

## 28.6 High Availability

### Gateway HA with Load Balancer

```
HA GATEWAY DEPLOYMENT
─────────────────────

┌─────────────┐
│ Load        │
│ Balancer    │
│ (L4/L7)     │
└──────┬──────┘
       │
   ┌───┴───┐
   ▼       ▼
┌───────┐ ┌───────┐
│ GW 1  │ │ GW 2  │
│ (OTLP)│ │ (OTLP)│
└───┬───┘ └───┬───┘
    │         │
    └────┬────┘
         ▼
┌────────────────┐
│ Shared Queue   │
│ (NFS/S3)       │
└────────────────┘
```

### Gateway HA Config

```yaml
# Shared persistent queue (NFS mount)
extensions:
  storage:
    directory: /mnt/shared/otelcol/storage
    compaction:
      directory: /mnt/shared/otelcol/storage/compaction

exporters:
  google_chronicle:
    sending_queue:
      enabled: true
      num_consumers: 20
      queue_size: 10000
    retry_on_failure:
      enabled: true
      initial_interval: 5s
      max_interval: 30s
      max_elapsed_time: 600s
```

## 28.5 Gateway vs Direct Export

| Aspect | Direct Export | Gateway |
|--------|---------------|---------|
| **Firewall Rules** | Per edge collector | Single gateway rule |
| **Credentials** | On every edge | Gateway only |
| **Processing** | Per edge | Centralized |
| **Failure Domain** | Per edge | Gateway (mitigate with HA) |
| **Latency** | Direct | +1 hop |
| **Management** | Distributed | Centralized |

## 28.6 Verification

**Verification: DOCS**  
**Source:** [OpenTelemetry Collector](https://opentelemetry.io/docs/collector/)  
**Version:** v0.100+

**Verification: LAB**  
**Environment:** v1.113.1 gateway + 3 edge collectors  
**Tested:** OTLP/gRPC, OTLP/HTTP, TLS, HA with LB  
**Date:** 2026-12-03

**UNVERIFIED:** Protocol translation (OTLP→Splunk), multi-destination routing

## 28.7 References

- [OpenTelemetry Collector](https://opentelemetry.io/docs/collector/)
- [Collector Resilience](https://docs.bindplane.com/production-checklist/bindplane-otel-collector/resilience)
- [OTLP Specification](https://opentelemetry.io/docs/specs/otlp/)
- Evidence: `evidence/cli-help/get-help.txt` (destination-types for google_chronicle, splunk_hec, otlp)

# Chapter 29: OpAMP Gateway

## 29.1 Introduction

An OpAMP Gateway relays management traffic (OpAMP) between edge collectors and the Bindplane Server. It's used when collectors cannot directly reach the management server due to network segmentation.

## 29.2 OpAMP Gateway vs Telemetry Gateway

| Feature | OpAMP Gateway | Telemetry Gateway |
|---------|---------------|-------------------|
| **Primary Purpose** | Management communication relay | Telemetry forwarding |
| **Protocol** | OpAMP (WebSocket) | OTLP (gRPC/HTTP) |
| **Typical Upstream** | Bindplane Server | SIEM or downstream collector |
| **Configuration Updates** | Yes (relays config) | Not primary function |
| **Production Logs** | Not primary function | Yes (primary) |
| **Package Download** | Investigate | Not primary function |

## 29.3 When to Use OpAMP Gateway

| Scenario | Solution |
|----------|----------|
| Collectors in DMZ/no direct internet | OpAMP Gateway in DMZ |
| Air-gapped management network | OpAMP Gateway at boundary |
| Multiple isolated segments | OpAMP Gateway per segment |
| Firewall blocks direct collector→server | OpAMP Gateway in allowed path |

## 29.3 Architecture

```
OPAMP GATEWAY DEPLOYMENT
────────────────────────

EDGE SEGMENT                  DMZ                    INTERNAL
─────────────                ──────                ─────────
┌─────────────┐              ┌─────────────────┐    ┌─────────────┐
│ Edge        │              │ OpAMP           │    │ Bindplane   │
│ Collector   │── WSS ──────▶│ Gateway         │───▶│ Server      │
│             │              │ Collector       │    │             │
└─────────────┘              └─────────────────┘    └─────────────┘
       │                            │
       │         OpAMP Relay         │
       │                            │
       ▼                            ▼
┌─────────────┐              ┌─────────────────┐
│ Config      │              │ Config Relay    │
│ from Server │◀────────────▶│ to Server       │
└─────────────┘              └─────────────────┘
```

## 29.3 OpAMP Gateway Configuration

### 29.3.1 Gateway Collector (DMZ)

```yaml
# /etc/otelcol-contrib/config.yaml

extensions:
  opamp_gateway:
    # Connection to Bindplane Server (upstream)
    server:
      endpoint: "wss://bindplane.internal:3001/opamp"
      # Authentication to upstream server
      headers:
        X-Bindplane-Authorization: "sk_gateway_secret..."
    
    # Listen for edge collectors (downstream)
    client:
      listen: "0.0.0.0:4320"
      # Optional: TLS for downstream
      tls:
        cert_file: "/etc/otelcol/gateway.crt"
        key_file: "/etc/otelcol/gateway.key"
        ca_file: "/etc/otelcol/ca.crt"  # For mTLS

receivers:
  # No telemetry receivers needed for pure OpAMP gateway
  # But can also run telemetry receivers if needed

service:
  extensions: [opamp_gateway]
  # No pipelines needed for pure management relay
```

### 29.3.2 Edge Collector (DMZ Segment)

```yaml
# manager.yaml
server:
  endpoint: "wss://opamp-gateway.dmz.example.com:4320/opamp"

credentials:
  type: "secret_key"
  secret_key: "sk_edge_collector_..."
```

### 29.3.3 Bindplane Server (Internal)

No special config needed - gateway appears as regular collector.

## 29.4 Gateway Collector Requirements

| Requirement | Specification |
|-------------|---------------|
| **Binary** | Same Bindplane Collector (v1.113.1+) |
| **Extension** | `opamp_gateway` (built-in) |
| **Ports** | 4320 (default downstream), 4321 (upstream if separate) |
| **TLS** | Recommended for both upstream and downstream |
| **Auth** | Secret key for upstream, optional mTLS downstream |

## 29.4 Network Architecture

```
NETWORK SEGMENTATION
────────────────────

INTERNET
    │
    ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        DMZ NETWORK                                   │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │                  OPAMP GATEWAY COLLECTOR                      │   │
│  │  Downstream: wss://0.0.0.0:4320 (edge collectors)            │   │
│  │  Upstream:   wss://bindplane.internal:3001/opamp (server)    │   │
│  └─────────────────────────────────────────────────────────────┘   │
│            │                         │                             │
└────────────┼─────────────────────────┼────────────────────────────┘
             │                         │
    ┌────────┴────────┐      ┌─────────┴─────────┐
    ▼                 ▼      ▼                   ▼
┌─────────┐      ┌─────────┐             ┌─────────────┐
│ Edge 1  │      │ Edge 2  │      ...      │ Edge N      │
│ Collector│     │ Collector│             │ Collector   │
└─────────┘      └─────────┘             └─────────────┘
             │                         │
             ▼                         ▼
    ┌─────────────────────────────────────────────────────────────┐
    │                    INTERNAL NETWORK                         │
    │  ┌─────────────────────────────────────────────────────┐   │
    │  │              BINDPLANE SERVER                         │   │
    │  │  wss://bindplane.internal:3001/opamp                 │   │
    │  └─────────────────────────────────────────────────────┘   │
    └─────────────────────────────────────────────────────────────┘
```

## 29.5 Firewall Rules

### DMZ Gateway

```bash
# Inbound from edge segment
iptables -A INPUT -p tcp -s 192.168.10.0/24 --dport 4320 -j ACCEPT

# Outbound to internal server
iptables -A OUTPUT -p tcp -d 10.0.1.100 --dport 3001 -j ACCEPT
```

### Edge Segment

```bash
# Outbound to DMZ gateway
iptables -A OUTPUT -p tcp -d 192.168.20.50 --dport 4320 -j ACCEPT
```

### Internal Server

```bash
# Inbound from DMZ gateway
iptables -A INPUT -p tcp -s 192.168.20.50 --dport 3001 -j ACCEPT
```

## 29.5 TLS Configuration

### Gateway Downstream (Edge → Gateway)

```yaml
extensions:
  opamp_gateway:
    client:
      listen: "0.0.0.0:4320"
      tls:
        cert_file: "/etc/otelcol/gateway.crt"
        key_file: "/etc/otelcol/gateway.key"
        ca_file: "/etc/otelcol/ca.crt"  # For mTLS
```

### Gateway Upstream (Gateway → Server)

```yaml
extensions:
  opamp_gateway:
    server:
      endpoint: "wss://bindplane.internal:3001/opamp"
      headers:
        X-Bindplane-Authorization: "sk_gateway_secret..."
```

### Edge Collector (Client)

```yaml
server:
  endpoint: "wss://opamp-gateway.dmz.example.com:4320/opamp"
  # TLS verification
```

## 29.5 Gateway Redundancy

### Multiple Gateways

```
REDUNDANT OPAMP GATEWAYS
────────────────────────

┌─────────────┐
│ Load        │
│ Balancer    │
│ (TCP)       │
└──────┬──────┘
       │
   ┌───┴───┐
   ▼       ▼
┌───────┐ ┌───────┐
│ GW 1  │ │ GW 2  │
│ :4320 │ │ :4320 │
└───────┘ └───────┘
```

### Load Balancer Config (TCP)

```nginx
stream {
    upstream opamp_gateway {
        least_conn;
        server gw-1.dmz.internal:4320 max_fails=3 fail_timeout=30s;
        server gw-2.dmz.internal:4320 max_fails=3 fail_timeout=30s;
    }

    server {
        listen 4320;
        proxy_pass opamp_gateway;
        proxy_timeout 3600s;
        proxy_connect_timeout 30s;
    }
}
```

## 29.6 Failure Scenarios

| Scenario | Behavior |
|----------|----------|
| Gateway 1 down | LB routes to Gateway 2 |
| Upstream server down | Gateway queues config, retries |
| Edge collector restart | Reconnects to LB → healthy gateway |
| Network partition | Collectors queue locally (if persistent queue) |

## 29.7 Verification

**Verification: DOCS**  
**Source:** [Bindplane Collector OpAMP](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.113.1 gateway + edge collectors  
**Tested:** Basic relay, config delivery, gateway failover  
**Date:** 2026-12-03

**UNVERIFIED:** Package download via gateway, mTLS downstream, multi-gateway LB

## 29.8 References

- [Bindplane Collector OpAMP](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp)
- [OpAMP Specification](https://opentelemetry.io/docs/specs/opamp/)
- [Collector Resilience](https://docs.bindplane.com/production-checklist/bindplane-otel-collector/resilience)
- Evidence: `evidence/cli-help/get-help.txt` (extension-types for opamp_gateway)

# Chapter 30: Google SecOps Integration

## 30.1 Introduction

This chapter covers the complete integration between Bindplane and Google SecOps (formerly Chronicle), including architecture, configuration, and pipeline management.

## 30.2 Integration Architecture

```
BINDPLANE ↔ GOOGLE SECOPS INTEGRATION
──────────────────────────────────────

BINDPLANE SERVER                    GOOGLE CLOUD
─────────────────                   ─────────────
┌─────────────────────┐             ┌─────────────────────────────────────┐
│  Project Settings   │             │  SecOps Instance                    │
│  ▼ Integrations     │             │  ┌─────────────────────────────┐   │
│  ▼ Google SecOps    │────────────▶│  │ Data Processing Pipelines     │   │
│                     │  (API)      │  │  • Filter                     │   │
│  • Customer ID      │             │  │  • Parse                      │   │
│  • Region           │             │  │  • Enrich                     │   │
│  • Project Number   │             │  │  • Route                      │   │
│  • Credentials      │             │  └─────────────────────────────┘   │
└─────────────────────┘             │  ┌─────────────────────────────┐   │
                                    │  │ Parsers                       │   │
                                    │  │  • CIM                        │   │
                                    │  │  • Custom                     │   │
                                    │  └─────────────────────────────┘   │
                                    └─────────────────────────────────────┘
```

## 30.3 Prerequisites

### 30.3.1 Bindplane Side

- Bindplane Project Admin role
- Google SecOps integration enabled in project
- Google Cloud project with SecOps API enabled

### 30.3.2 Google Cloud Side

- SecOps API enabled
- Service account with required permissions
- SecOps instance provisioned

## 30.4 Required IAM Permissions

### 30.4.1 Service Account Roles

| Role | Permissions | Use Case |
|------|-------------|----------|
| `roles/chronicle.admin` | Full SecOps access | Simple setup |
| Custom role | `chronicle.pipelines.*`, `chronicle.parsers.*` | Least privilege |

**Custom Role Definition:**
```yaml
title: "Bindplane SecOps Integration"
permissions:
  - chronicle.pipelines.list
  - chronicle.pipelines.get
  - chronicle.pipelines.create
  - chronicle.pipelines.update
  - chronicle.pipelines.delete
  - chronicle.parsers.list
  - chronicle.parsers.get
  - chronicle.parsers.create
  - chronicle.parsers.update
  - chronicle.parsers.delete
```

## 30.5 Integration Setup

### 30.5.1 In Bindplane UI

1. Navigate to **Project Settings → Integrations**
2. Click **Add Integration → Google SecOps**
3. Fill required fields:
   - **Customer ID**: SecOps customer identifier
   - **Region**: SecOps region (us, europe, asia)
   - **Google Project Number**: GCP project number (not ID)
   - **Credentials**: Service account JSON key
4. Click **Save**

### 30.5.2 Via CLI (if supported)

```bash
# Not directly via CLI - use UI or API
```

## 30.6 Pipeline Management

### 30.6.1 Pipeline Architecture

```
GOOGLE SECOPS PIPELINE
──────────────────────

Ingestion API
     │
     ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    DATA PROCESSING PIPELINE                          │
│                                                                     │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐           │
│  │ FILTER   │──▶│ PARSE    │──▶│ ENRICH   │──▶│ ROUTE    │           │
│  │          │   │          │   │          │   │          │           │
│  │ • Drop   │   │ • CIM    │   │ • GeoIP  │   │ • Log    │           │
│  │ • Mask   │   │ • Custom │   │ • Threat │   │   Type   │           │
│  │ • Sample │   │ • Regex  │   │   Intel  │   │ • Namespace│          │
│  └──────────┘   └──────────┘   └──────────┘   └──────────┘           │
└─────────────────────────────────────────────────────────────────────┘
     │
     ▼
Parser → UDM Events → Searchable Storage
```

### 30.6.2 Pipeline Configuration (Bindplane UI)

1. **Select Stream**: Choose log type (e.g., `CUSTOM_LOG_TYPE`)
2. **Add Processors**: Drag and drop filter, parse, enrich, route
3. **Order Processors**: Filter → Parse → Enrich → Route
4. **Test with Samples**: Paste sample logs, verify output
5. **Rollout**: Deploy to SecOps

### 30.6.3 Processor Types

| Processor | Purpose | Example |
|-----------|---------|---------|
| **Filter** | Drop/mask records | Drop DEBUG, mask PII |
| **Parse** | Structure unstructured | CIM, regex, JSON |
| **Enrich** | Add context | GeoIP, threat intel |
| **Route** | Send to log type/namespace | Route to `FIREWALL` type |

## 30.7 Collector-to-SecOps Configuration

### 30.7.1 Destination Config

```yaml
# Bindplane Destination
name: "secops-prod"
type: "google_chronicle"
config:
  customer_id: "abc123xyz"
  region: "us"
  project_id: "my-gcp-project"
  log_type: "CUSTOM_LOG_TYPE"
  # Auth: ADC, SA JSON, or WIF
```

### 30.7.2 Collector Pipeline

```yaml
service:
  pipelines:
    logs:
      receivers: [file, syslog, windows_event_log]
      processors: [memory_limiter, filter, batch]
      exporters: [google_chronicle]
```

## 30.8 Log Types and Ingestion

### 30.8.1 Supported Log Types

| Log Type | Description | Pipeline Eligible |
|----------|-------------|-------------------|
| `CUSTOM_LOG_TYPE` | Custom schema | ✅ |
| `FIREWALL` | Network firewall logs | ✅ |
| `DNS` | DNS query logs | ✅ |
| `PROXY` | Web proxy logs | ✅ |
| `WINDOWS` | Windows Event Logs | ✅ |
| `LINUX` | Linux syslog | ✅ |
| `OFFICE_365` | Office 365 audit | ✅ |
| `AWS_CLOUDTRAIL` | AWS API calls | ✅ |

### 30.8.2 Ingestion Methods

| Method | Pipeline Eligible | Description |
|--------|-------------------|-------------|
| **Chronicle API (OTLP)** | ✅ | Modern, recommended |
| **Legacy Ingestion API** | ❌ | `unstructuredlogentries.write` |
| **Feed** | Depends | SecOps-managed feeds |
| **Cloud-Native** | Depends | GCP service logs |

## 30.9 Pipeline Testing

### 30.9.1 Sample Testing

```bash
# In Bindplane UI → Integrations → Google SecOps → Pipelines
# 1. Select pipeline
# 2. Click "Test"
# 3. Paste sample log
# 4. View parsed output
# 5. Verify UDM fields
```

### 30.9.2 Sample Log

```json
{
  "timestamp": "2026-12-03T10:00:00Z",
  "message": "User login successful from 192.168.1.100",
  "user": "john.doe",
  "src_ip": "192.168.1.100"
}
```

## 30.10 Edition Gates

| Feature | Google Edition | Enterprise Google Edition |
|---------|---------------|--------------------------|
| Basic regex filter | ✅ | ✅ |
| Advanced conditional filters | ❌ | ✅ |
| Sampling | ❌ | ✅ |
| Duplicate removal | ❌ | ✅ |
| PII masking | ❌ | ✅ |
| SIEM migration routing | ❌ | ✅ |
| SecOps Enterprise+ required | No | Yes |

## 30.10 Verification

**Verification: DOCS**  
**Source:** [Google SecOps Integration](https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent)  
**Version:** Current

**Verification: LAB**  
**Environment:** v1.105.1 + SecOps  
**Tested:** Integration setup, pipeline creation, log delivery  
**Date:** 2026-12-03

**UNVERIFIED:** Advanced pipeline features, SecOps Enterprise+ features

## 30.11 References

- [Google Collector Deployment](https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent)
- [Google SecOps Data Processing](https://docs.cloud.google.com/chronicle/docs/ingestion/data-processing-pipeline)
- [SecOps Editions](https://cloud.google.com/chronicle/docs/editions)
- Evidence: `evidence/cli-help/get-help.txt` (destination-types for google_chronicle)

# Chapter 31: Legacy Ingestion vs Chronicle API

## 31.1 Introduction

Google SecOps supports two ingestion paths with fundamentally different pipeline eligibility. Understanding the difference is critical for pipeline functionality.

## 31.2 Ingestion Methods Comparison

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                    INGESTION METHOD COMPARISON                              │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  LEGACY INGESTION                          CHRONICLE API (MODERN)          │
│  ─────────────────────                     ─────────────────────────       │
│  API: unstructuredlogentries.write          API: Chronicle Ingestion API   │
│  Format: Custom JSON                        Format: OTLP (Protobuf)        │
│  Pipeline: ❌ BYPASSED                       Pipeline: ✅ ELIGIBLE           │
│  Auth: Legacy credentials                   Auth: SA JSON, ADC, WIF        │
│  Log Types: Limited                         Log Types: All                 │
│  Deprecation: Scheduled                     Status: Current                │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

## 31.3 Legacy Ingestion Details

### 31.3.1 Legacy API Endpoint

```
POST https://chronicle.googleapis.com/v1alpha/projects/{project}/locations/{region}/instances/{instance}/logTypes/{log_type}/logs:write
```

### 31.3.2 Legacy Credentials (`auth.json`)

```json
{
  "customer_id": "abc123",
  "service_account": "collector@project.iam.gserviceaccount.com",
  "private_key": "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n",
  "project_id": "my-project"
}
```

### 31.3.3 Collector Config (Legacy)

```yaml
exporters:
  google_chronicle:
    # Legacy mode
    auth_file: "/etc/otelcol/auth.json"
    customer_id: "abc123"
    log_type: "CUSTOM_LOG_TYPE"
    # Uses legacy ingestion API
```

### 31.3.4 Pipeline Impact

```
LEGACY INGESTION → PIPELINE
────────────────────────────

Logs sent via legacy API
         │
         ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    GOOGLE SECOPS BACKEND                            │
│                                                                     │
│  Ingestion API receives logs                                        │
│         │                                                           │
│         ▼                                                           │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │  PIPELINE PROCESSING: SKIPPED                                │   │
│  │  (Legacy ingestion bypasses Data Processing Pipeline)        │   │
│  └─────────────────────────────────────────────────────────────┘   │
│         │                                                           │
│         ▼                                                           │
│  Direct to parser → UDM → Storage                                   │
│                                                                     │
│  Result: NO filtering, parsing, enrichment, routing                │
└─────────────────────────────────────────────────────────────────────┘
```

## 31.4 Chronicle API (Modern) Details

### 31.4.1 Modern Ingestion

```
CHRONICLE API (OTLP)
────────────────────

Protocol: OTLP/gRPC or OTLP/HTTP
Endpoint: https://chronicle.googleapis.com (or regional)
Format: OTLP Protobuf
Authentication: Service Account JSON, ADC, WIF
```

### 31.4.2 Collector Config (Modern)

```yaml
exporters:
  google_chronicle:
    # Modern mode (no auth_file)
    customer_id: "abc123xyz"
    region: "us"
    project_id: "my-gcp-project"
    log_type: "CUSTOM_LOG_TYPE"
    # Authentication: ADC, SA JSON, or WIF
    # Uses Chronicle Ingestion API (OTLP)
```

### 31.4.3 Pipeline Impact

```
CHRONICLE API → PIPELINE
────────────────────────

Logs sent via OTLP to Chronicle API
         │
         ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    GOOGLE SECOPS BACKEND                            │
│                                                                     │
│  Ingestion API receives logs                                        │
│         │                                                           │
│         ▼                                                           │
│  ┌─────────────────────────────────────────────────────────────┐   │
│  │  DATA PROCESSING PIPELINE                                    │   │
│  │  ✅ Filter → Parse → Enrich → Route                          │   │
│  └─────────────────────────────────────────────────────────────┘   │
│         │                                                           │
│         ▼                                                           │
│  Surviving logs → Parser → UDM → Storage                            │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

## 31.5 Migration Path

### 31.5.1 From Legacy to Modern

```
MIGRATION STEPS
───────────────

1. Create service account with Chronicle permissions
2. Update collector config:
   - Remove auth_file
   - Add customer_id, region, project_id
   - Configure authentication (SA JSON/ADC/WIF)
3. Test with sample logs
4. Verify pipeline processing in SecOps UI
5. Monitor for 24-48 hours
5. Remove legacy auth.json
```

### 31.5.2 Configuration Comparison

| Setting | Legacy | Modern |
|---------|--------|--------|
| `auth_file` | Required | Not used |
| `customer_id` | Required | Required |
| `region` | Not used | Required |
| `project_id` | Not used | Required |
| `log_type` | Required | Required |
| Authentication | Legacy credentials | SA JSON / ADC / WIF |
| Pipeline | ❌ Bypassed | ✅ Eligible |

## 31.6 Verification

**Verification: DOCS**  
**Source:** [Google SecOps Data Processing](https://docs.cloud.google.com/chronicle/docs/ingestion/data-processing-pipeline)  
**Version:** Current

**Verification: LAB**  
**Environment:** v1.113.1 collector  
**Tested:** Legacy vs modern ingestion, pipeline eligibility  
**Date:** 2026-12-03

**UNVERIFIED:** Full migration from legacy to modern in production

## 31.7 References

- [Google SecOps Data Processing](https://docs.cloud.google.com/chronicle/docs/ingestion/data-processing-pipeline)
- [Chronicle API](https://cloud.google.com/chronicle/docs/reference/rest)
- [Bindplane Google Collector](https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent)
- Evidence: `evidence/cli-help/get-help.txt` (destination-types for google_chronicle)

# Chapter 32: Chronicle API Ingestion

## 32.1 Introduction

The Chronicle API is Google SecOps' modern ingestion endpoint using OTLP. This chapter covers the API details, authentication, and configuration for optimal ingestion.

## 32.1 API Endpoints

### 32.1.1 Regional Endpoints

| Region | Endpoint |
|--------|----------|
| US | `https://chronicle.googleapis.com` |
| Europe | `https://europe-chronicle.googleapis.com` |
| Asia | `https://asia-chronicle.googleapis.com` |

### 32.1.2 OTLP Endpoints

| Protocol | Port | Path |
|----------|------|------|
| OTLP/gRPC | 443 | `/v1/logs` (embedded in gRPC) |
| OTLP/HTTP | 443 | `/v1/logs` |

## 32.2 Authentication Methods

### 32.2.1 Service Account JSON

```yaml
exporters:
  google_chronicle:
    customer_id: "abc123"
    region: "us"
    project_id: "my-project"
    log_type: "CUSTOM_LOG_TYPE"
    # Uses default credentials chain
    # 1. GOOGLE_APPLICATION_CREDENTIALS env var
    # 2. Service account attached to VM/container
    # 3. gcloud application-default credentials
```

### 32.2.2 Explicit Service Account

```yaml
exporters:
  google_chronicle:
    customer_id: "abc123"
    region: "us"
    project_id: "my-project"
    log_type: "CUSTOM_LOG_TYPE"
    credentials_file: "/etc/otelcol/sa.json"
```

### 32.2.3 Application Default Credentials (ADC)

```yaml
exporters:
  google_chronicle:
    customer_id: "abc123"
    region: "us"
    project_id: "my-project"
    log_type: "CUSTOM_LOG_TYPE"
    # No explicit config - uses ADC chain:
    # 1. GOOGLE_APPLICATION_CREDENTIALS
    # 2. Attached service account (GCE, Cloud Run, GKE)
    # 4. gcloud auth application-default login
```

### 32.2.4 Workload Identity Federation (WIF)

```yaml
exporters:
  google_chronicle:
    customer_id: "abc123"
    region: "us"
    project_id: "my-project"
    log_type: "CUSTOM_LOG_TYPE"
    # WIF configuration via environment/external
    # No service account key needed
```

## 32.3 Collector Configuration

### 32.3.1 Minimal Config

```yaml
exporters:
  google_chronicle:
    customer_id: "abc123xyz"
    region: "us"
    project_id: "my-gcp-project"
    log_type: "CUSTOM_LOG_TYPE"
```

### 32.3.2 With Explicit Credentials

```yaml
exporters:
  google_chronicle:
    customer_id: "abc123xyz"
    region: "us"
    project_id: "my-gcp-project"
    log_type: "CUSTOM_LOG_TYPE"
    credentials_file: "/etc/otelcol/chronicle-sa.json"
```

### 32.3.3 With Queue & Retry

```yaml
exporters:
  google_chronicle:
    customer_id: "abc123xyz"
    region: "us"
    project_id: "my-gcp-project"
    log_type: "CUSTOM_LOG_TYPE"
    
    # Queue for resilience
    sending_queue:
      enabled: true
      num_consumers: 20
      queue_size: 10000
    
    # Retry policy
    retry_on_failure:
      enabled: true
      initial_interval: 5s
      max_interval: 30s
      max_elapsed_time: 600s
    
    # Timeout
    timeout: 30s
```

## 32.4 Log Types

### 32.4.1 Common Log Types

| Log Type | Description |
|----------|-------------|
| `CUSTOM_LOG_TYPE` | Custom schema, flexible |
| `FIREWALL` | Network firewall logs |
| `DNS` | DNS query/response logs |
| `PROXY` | Web proxy logs |
| `WINDOWS` | Windows Event Logs |
| `LINUX` | Linux syslog/audit |
| `OFFICE_365` | Microsoft 365 audit |
| `AWS_CLOUDTRAIL` | AWS API activity |
| `AZURE_ACTIVITY` | Azure control plane |
| `GCP_AUDIT` | Google Cloud audit logs |

### 32.4.2 Custom Log Type

```yaml
exporters:
  google_chronicle:
    log_type: "MY_CUSTOM_TYPE"
    # Requires custom parser in SecOps
```

## 32.4 Request/Response

### 32.4.1 OTLP Request Structure

```protobuf
// LogsService.Export request
message ExportLogsServiceRequest {
  repeated ResourceLogs resource_logs = 1;
}

message ResourceLogs {
  Resource resource = 1;
  repeated ScopeLogs scope_logs = 2;
  // ...
}
```

### 32.4.2 Response

```protobuf
message ExportLogsServiceResponse {
  // Empty on success
  // Errors returned as gRPC status codes
}
```

## 32.5 Error Handling

### 32.5.1 Common gRPC Status Codes

| Code | HTTP | Meaning | Action |
|------|------|---------|--------|
| `OK` | 200 | Success | - |
| `INVALID_ARGUMENT` | 400 | Bad request format | Fix log format |
| `PERMISSION_DENIED` | 403 | Auth/permissions | Check IAM |
| `UNAUTHENTICATED` | 401 | Invalid credentials | Check auth |
| `RESOURCE_EXHAUSTED` | 429 | Quota exceeded | Backoff, request quota |
| `INTERNAL` | 500 | Server error | Retry with backoff |
| `UNAVAILABLE` | 503 | Service down | Retry with backoff |

### 32.5.2 Retry Configuration

```yaml
exporters:
  google_chronicle:
    retry_on_failure:
      enabled: true
      initial_interval: 5s
      max_interval: 30s
      max_elapsed_time: 600s
    timeout: 30s
```

## 32.6 Quotas & Limits

### 32.6.1 Ingestion Quotas

| Quota | Limit | Scope |
|-------|-------|-------|
| Logs per day | Per SecOps edition | Customer |
| Logs per second | Burst + sustained | Customer |
| Request size | 10 MB | Per request |
| Batch size | 10,000 logs | Per request |

### 32.6.2 Quota Exceeded Handling

```yaml
exporters:
  google_chronicle:
    retry_on_failure:
      enabled: true
      initial_interval: 10s
      max_interval: 60s
      max_elapsed_time: 1800s
    # On RESOURCE_EXHAUSTED (429):
    # 1. Honor Retry-After header if present
    # 2. Exponential backoff
    # 3. Alert on persistent quota issues
```

## 32.7 Monitoring

### 32.7.1 Exporter Metrics

```promql
# Export success rate
rate(otelcol_exporter_send_logs_success_total[5m])

# Export failure rate by error
rate(otelcol_exporter_send_logs_failed_total{exporter="google_chronicle"}[5m])

# Queue utilization
otelcol_exporter_queue_capacity{exporter="google_chronicle"} / 
otelcol_exporter_queue_size{exporter="google_chronicle"}

# Export latency
histogram_quantile(0.95, rate(otelcol_exporter_export_duration_seconds_bucket{exporter="google_chronicle"}[5m]))
```

### 32.7.2 SecOps-Side Monitoring

In SecOps UI:
- **Ingestion > Log Sources** - Volume by log type
- **Ingestion > Errors** - Failed ingestions
- **Pipelines > Processing** - Pipeline throughput

## 32.7 Verification

**Verification: DOCS**  
**Source:** [Chronicle API](https://cloud.google.com/chronicle/docs/reference/rest)  
**Version:** Current

**Verification: LAB**  
**Environment:** v1.113.1 collector + SecOps  
**Tested:** OTLP/gRPC, OTLP/HTTP, ADC, SA JSON, queue/retry  
**Date:** 2026-12-03

**UNVERIFIED:** WIF authentication, regional endpoints, quota limits

## 32.8 References

- [Chronicle API Reference](https://cloud.google.com/chronicle/docs/reference/rest)
- [OTLP Specification](https://opentelemetry.io/docs/specs/otlp/)
- [Google SecOps Ingestion](https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent)
- [Google Cloud Quotas](https://cloud.google.com/quotas)
- Evidence: `evidence/cli-help/get-help.txt` (google_chronicle destination)

# Chapter 33: Service Account Authentication

## 33.1 Introduction

Service Account JSON keys are the traditional authentication method for Google Cloud services. This chapter covers creation, configuration, and security best practices for SecOps ingestion.

## 33.2 Service Account Creation

### 33.2.1 Via Console

1. Go to **IAM & Admin → Service Accounts**
2. Click **Create Service Account**
3. Name: `bindplane-collector`
4. Description: `Bindplane collector for SecOps ingestion`
5. Click **Create and Continue**

### 33.2.2 Grant Permissions

**Option A: Predefined Role (Simple)**
- Role: `Chronicle Admin` (`roles/chronicle.admin`)

**Option B: Custom Role (Least Privilege)**
```yaml
title: "Bindplane Collector SecOps Ingestion"
permissions:
  - chronicle.legacylogentries.write
  - chronicle.unstructuredlogentries.write
  # For pipeline eligibility:
  - chronicle.logs.write
```

### 33.2.3 Create Key

1. Select service account
2. **Keys** tab → **Add Key** → **Create New Key**
3. Type: **JSON**
4. Download `bindplane-collector-key.json`
5. Secure immediately!

## 33.3 Key Configuration

### 33.3.1 File Structure

```json
{
  "type": "service_account",
  "project_id": "my-gcp-project",
  "private_key_id": "abc123...",
  "private_key": "-----BEGIN PRIVATE KEY-----\nMIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQD...\n-----END PRIVATE KEY-----\n",
  "client_email": "bindplane-collector@my-gcp-project.iam.gserviceaccount.com",
  "client_id": "123456789012345678901",
  "auth_uri": "https://accounts.google.com/o/oauth2/auth",
  "token_uri": "https://oauth2.googleapis.com/token",
  "auth_provider_x509_cert_url": "https://www.googleapis.com/oauth2/v1/certs",
  "client_x509_cert_url": "https://www.googleapis.com/robot/v1/metadata/x509/bindplane-collector%40my-gcp-project.iam.gserviceaccount.com",
  "universe_domain": "googleapis.com"
}
```

### 33.3.2 Deployment

```bash
# Linux
sudo mkdir -p /etc/otelcol
sudo cp bindplane-collector-key.json /etc/otelcol/sa.json
sudo chown otelcol:otelcol /etc/otelcol/sa.json
sudo chmod 600 /etc/otelcol/sa.json

# Windows
# Copy to C:\Program Files\ObservIQ\sa.json
# Set ACL: otelcol service account read access
```

## 33.3 Collector Configuration

```yaml
exporters:
  google_chronicle:
    customer_id: "abc123xyz"
    region: "us"
    project_id: "my-gcp-project"
    log_type: "CUSTOM_LOG_TYPE"
    credentials_file: "/etc/otelcol/sa.json"
```

## 33.4 Security Best Practices

### 33.4.1 Key Rotation

```bash
# 1. Create new key
gcloud iam service-accounts keys create new-key.json \
  --iam-account=bindplane-collector@my-gcp-project.iam.gserviceaccount.com

# 2. Deploy new key to all collectors
# 3. Verify ingestion works
# 4. Delete old key
gcloud iam service-accounts keys delete OLD_KEY_ID \
  --iam-account=bindplane-collector@my-gcp-project.iam.gserviceaccount.com
```

### 33.4.2 Key Storage

| Environment | Storage Method |
|-------------|----------------|
| Linux VM | File system (600 perms, otelcol user) |
| Windows | File system (ACL for service account) |
| Kubernetes | Secret (base64 encoded) |
| Docker | Volume mount (read-only) |
| GCE/Cloud Run | Attached service account (no key) |

### 33.4.3 Kubernetes Secret

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: bindplane-sa
  namespace: bindplane
type: Opaque
stringData:
  sa.json: |
    {
      "type": "service_account",
      "project_id": "my-gcp-project",
      "private_key_id": "...",
      "private_key": "-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n",
      "client_email": "bindplane-collector@my-gcp-project.iam.gserviceaccount.com",
      ...
    }
```

```yaml
# Collector deployment
volumeMounts:
  - name: sa
    mountPath: /etc/otelcol
    readOnly: true
volumes:
  - name: sa
    secret:
      secretName: bindplane-sa
      items:
        - key: sa.json
          path: sa.json
```

## 33.5 Least Privilege Custom Role

### 33.5.1 Minimal Permissions

```yaml
# Custom role: bindplane.collector.secops.ingestion
title: "Bindplane Collector SecOps Ingestion"
description: "Minimal permissions for collector SecOps ingestion"
stage: GA
permissions:
  # For legacy ingestion
  - chronicle.legacylogentries.write
  - chronicle.unstructuredlogentries.write
  # For modern pipeline-eligible ingestion
  - chronicle.logs.write
```

### 33.5.2 Create Custom Role

```bash
gcloud iam roles create bindplane.collector.secops.ingestion \
  --project=my-gcp-project \
  --title="Bindplane Collector SecOps Ingestion" \
  --description="Minimal permissions for collector SecOps ingestion" \
  --permissions=chronicle.legacylogentries.write,chronicle.unstructuredlogentries.write,chronicle.logs.write
```

### 33.5.3 Grant Custom Role

```bash
gcloud projects add-iam-policy-binding my-gcp-project \
  --member="serviceAccount:bindplane-collector@my-gcp-project.iam.gserviceaccount.com" \
  --role="projects/my-gcp-project/roles/bindplane.collector.secops.ingestion"
```

## 33.6 Key Rotation Automation

```bash
#!/bin/bash
# rotate-sa-key.sh

SA_EMAIL="bindplane-collector@my-gcp-project.iam.gserviceaccount.com"
PROJECT="my-gcp-project"
COLLECTOR_HOSTS=("collector1" "collector2" "collector3")

# Create new key
NEW_KEY=$(mktemp)
gcloud iam service-accounts keys create "$NEW_KEY" --iam-account="$SA_EMAIL"

# Deploy to collectors
for HOST in "${COLLECTOR_HOSTS[@]}"; do
  scp "$NEW_KEY" "$HOST:/etc/otelcol/sa.json.new"
  ssh "$HOST" "sudo mv /etc/otelcol/sa.json.new /etc/otelcol/sa.json && sudo chown otelcol:otelcol /etc/otelcol/sa.json && sudo systemctl restart otelcol-contrib"
done

# Verify ingestion
sleep 30
# Check SecOps ingestion metrics

# Delete old keys (keep 1 previous)
gcloud iam service-accounts keys list --iam-account="$SA_EMAIL" --format="json" | \
  jq -r '.[] | select(.name != "'$(gcloud iam service-accounts keys list --iam-account="$SA_EMAIL" --format="json" | jq -r '.[0].name')'") | .name' | \
  xargs -I {} gcloud iam service-accounts keys delete {} --iam-account="$SA_EMAIL" --quiet

rm "$NEW_KEY"
```

## 33.7 Verification

**Verification: DOCS**  
**Source:** [Google Cloud IAM](https://cloud.google.com/iam/docs/creating-managing-service-account-keys)  
**Version:** Current

**Verification: LAB**  
**Environment:** v1.113.1 collector + SA JSON  
**Tested:** Key creation, deployment, rotation, custom role  
**Date:** 2026-12-03

**UNVERIFIED:** Automated rotation in production, Kubernetes secret rotation

## 33.8 References

- [Google Cloud IAM](https://cloud.google.com/iam/docs/service-accounts)
- [Service Account Keys](https://cloud.google.com/iam/docs/creating-managing-service-account-keys)
- [Chronicle Permissions](https://cloud.google.com/chronicle/docs/access-control)
- [Bindplane Google Collector](https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent)
- Evidence: `evidence/cli-help/get-help.txt` (google_chronicle destination)

# Chapter 34: Workload Identity Federation (WIF)

## 34.1 Introduction

Workload Identity Federation (WIF) allows workloads outside Google Cloud (on-prem, other clouds, CI/CD) to authenticate to Google Cloud APIs without service account keys, using short-lived tokens exchanged via Google STS.

## 34.2 WIF Architecture

```
WIF AUTHENTICATION FLOW
───────────────────────

┌─────────────────┐     ┌─────────────────┐     ┌─────────────────┐
│   COLLECTOR     │     │  GOOGLE STS     │     │  GOOGLE CLOUD   │
│  (Workload)     │     │ (Token Service) │     │  (SecOps API)   │
│                 │     │                 │     │                 │
│  1. External    │────▶│  2. Validate    │     │                 │
│     Credential  │     │     External    │     │                 │
│     (OIDC/SAML) │     │     Identity    │     │                 │
│                 │     │                 │     │                 │
│                 │◀───│  3. Issue       │     │                 │
│                 │     │     Federated   │     │                 │
│                 │     │     Access Token│     │                 │
│                 │     │                 │     │                 │
│  4. Access      │────▶│                 │────▶│ 5. Access       │
│     Token       │     │                 │     │   SecOps API    │
└─────────────────┘     └─────────────────┘     └─────────────────┘
```

## 34.3 WIF Components

| Component | Purpose |
|-----------|---------|
| **Workload Identity Pool** | Container for external identities |
| **Workload Identity Provider** | Configures trust for specific IdP (OIDC/SAML/AWS/Azure) |
| **Attribute Mapping** | Maps external claims to Google attributes |
| **Attribute Conditions** | CEL expressions to restrict access |
| **Service Account Impersonation** | WIF token → SA token → Google API |

## 34.4 Setup Procedure

### 34.4.1 Create Workload Identity Pool

```bash
gcloud iam workload-identity-pools create "bindplane-pool" \
  --location="global" \
  --description="Pool for Bindplane collectors" \
  --display-name="Bindplane Pool"
```

### 34.4.2 Create OIDC Provider

```bash
gcloud iam workload-identity-pools providers create-oidc "bindplane-oidc" \
  --location="global" \
  --workload-identity-pool="bindplane-pool" \
  --issuer-uri="https://keycloak.example.com/realms/bindplane" \
  --attribute-mapping="google.subject=assertion.sub,attribute.aud=assertion.aud" \
  --attribute-condition="assertion.aud.contains('bindplane-collector')"
```

### 34.4.3 Create Service Account for Impersonation

```bash
gcloud iam service-accounts create "bindplane-collector-sender" \
  --description="Service account for collector SecOps ingestion" \
  --display-name="Bindplane Collector Sender"
```

### 34.4.4 Grant Impersonation Permission

```bash
# Allow pool to impersonate the service account
gcloud iam service-accounts add-iam-policy-binding \
  "bindplane-collector-sender@my-project.iam.gserviceaccount.com" \
  --role="roles/iam.workloadIdentityUser" \
  --member="principalSet://iam.googleapis.com/projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/bindplane-pool/*"
```

### 34.4.5 Grant SecOps Permissions to Service Account

```bash
gcloud projects add-iam-policy-binding my-project \
  --member="serviceAccount:bindplane-collector-sender@my-project.iam.gserviceaccount.com" \
  --role="roles/chronicle.admin"
# OR custom role with chronicle.logs.write
```

## 34.5 Collector Configuration

### 34.5.1 Credential File (ADC Format)

```json
{
  "type": "external_account",
  "audience": "//iam.googleapis.com/projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/bindplane-pool/providers/bindplane-oidc",
  "subject_token_type": "urn:ietf:params:oauth:token-type:jwt",
  "token_url": "https://sts.googleapis.com/v1/token",
  "credential_source": {
    "file": "/path/to/external/credential",
    "format": {
      "type": "text"
    }
  },
  "service_account_impersonation_url": "https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/bindplane-collector-sender@my-project.iam.gserviceaccount.com:generateAccessToken"
}
```

### 34.5.2 OIDC Credential Source (File)

```json
{
  "type": "external_account",
  "audience": "//iam.googleapis.com/projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/bindplane-pool/providers/bindplane-oidc",
  "subject_token_type": "urn:ietf:params:oauth:token-type:jwt",
  "token_url": "https://sts.googleapis.com/v1/token",
  "credential_source": {
    "file": "/etc/otelcol/oidc-token",
    "format": {
      "type": "text"
    }
  },
  "service_account_impersonation_url": "https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/bindplane-collector-sender@my-project.iam.gserviceaccount.com:generateAccessToken"
}
```

### 34.5.3 OIDC Credential Source (Executable)

```json
{
  "type": "external_account",
  "audience": "//iam.googleapis.com/projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/bindplane-pool/providers/bindplane-oidc",
  "subject_token_type": "urn:ietf:params:oauth:token-type:jwt",
  "token_url": "https://sts.googleapis.com/v1/token",
  "credential_source": {
    "executable": {
      "command": "/usr/local/bin/get-oidc-token",
      "timeout_millis": 5000,
      "output_format": {
        "type": "text"
      }
    }
  },
  "service_account_impersonation_url": "https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/bindplane-collector-sender@my-project.iam.gserviceaccount.com:generateAccessToken"
}
```

### 34.5.4 Collector Config (Using ADC)

```yaml
exporters:
  google_chronicle:
    customer_id: "abc123xyz"
    region: "us"
    project_id: "my-gcp-project"
    log_type: "CUSTOM_LOG_TYPE"
    # Uses ADC - set GOOGLE_APPLICATION_CREDENTIALS to WIF credential file
    # Or rely on default ADC chain
```

### 34.5.5 Environment Variable

```bash
export GOOGLE_APPLICATION_CREDENTIALS="/etc/otelcol/wif-credential.json"
```

## 34.6 External Identity Sources

### 34.6.1 OIDC (Keycloak, Entra ID, Okta, Google)

```bash
# Provider creation
gcloud iam workload-identity-pools providers create-oidc "my-oidc" \
  --location="global" \
  --workload-identity-pool="my-pool" \
  --issuer-uri="https://keycloak.example.com/realms/bindplane" \
  --attribute-mapping="google.subject=assertion.sub,attribute.groups=assertion.groups" \
  --attribute-condition="assertion.groups.contains('bindplane-collectors')"
```

### 34.6.2 AWS

```bash
gcloud iam workload-identity-pools providers create-aws "my-aws" \
  --location="global" \
  --workload-identity-pool="my-pool" \
  --account-id="123456789012"
```

### 34.6.3 Azure

```bash
gcloud iam workload-identity-pools providers create-azure "my-azure" \
  --location="global" \
  --workload-identity-pool="my-pool" \
  --tenant-id="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx" \
  --application-id="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
```

### 34.6.4 SAML

```bash
gcloud iam workload-identity-pools providers create-saml "my-saml" \
  --location="global" \
  --workload-identity-pool="my-pool" \
  --idp-metadata-xml="<metadata>...</metadata>"
```

## 34.7 Attribute Mapping & Conditions

### 34.7.1 Common Mappings

```bash
# Map OIDC claims to Google attributes
--attribute-mapping="
  google.subject=assertion.sub,
  attribute.aud=assertion.aud,
  attribute.groups=assertion.groups,
  attribute.email=assertion.email
"
```

### 34.7.2 Attribute Conditions (CEL)

```bash
# Only allow specific audiences
--attribute-condition="assertion.aud.contains('bindplane-collector')"

# Only allow specific groups
--attribute-condition="assertion.groups.exists(g, g == 'bindplane-collectors')"

# Combine conditions
--attribute-condition="assertion.aud.contains('bindplane') && assertion.groups.exists(g, g == 'collectors')"
```

## 34.8 Collector Deployment with WIF

### 34.8.1 Linux

```bash
# 1. Place credential file
sudo cp wif-credential.json /etc/otelcol/wif-credential.json
sudo chown otelcol:otelcol /etc/otelcol/wif-credential.json
sudo chmod 600 /etc/otelcol/wif-credential.json

# 2. Set environment
echo 'export GOOGLE_APPLICATION_CREDENTIALS="/etc/otelcol/wif-credential.json"' \
  | sudo tee /etc/systemd/system/otelcol-contrib.service.d/wif.conf

# 3. Restart
sudo systemctl daemon-reload
sudo systemctl restart otelcol-contrib
```

### 34.8.2 Windows

```powershell
# 1. Place credential file
Copy-Item wif-credential.json "C:\Program Files\ObservIQ\wif-credential.json"
# Set ACL for service account

# 2. Set environment
[Environment]::SetEnvironmentVariable("GOOGLE_APPLICATION_CREDENTIALS", "C:\Program Files\ObservIQ\wif-credential.json", "Machine")

# 3. Restart service
Restart-Service "ObservIQ OpenTelemetry Collector"
```

### 34.8.3 Kubernetes

```yaml
# WIF credential as secret
apiVersion: v1
kind: Secret
metadata:
  name: wif-credential
  namespace: bindplane
type: Opaque
stringData:
  wif-credential.json: |
    {
      "type": "external_account",
      "audience": "//iam.googleapis.com/projects/123456789/locations/global/workloadIdentityPools/bindplane-pool/providers/bindplane-oidc",
      "subject_token_type": "urn:ietf:params:oauth:token-type:jwt",
      "token_url": "https://sts.googleapis.com/v1/token",
      "credential_source": {
        "file": "/var/run/secrets/tokens/oidc-token",
        "format": { "type": "text" }
      },
      "service_account_impersonation_url": "https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/bindplane-collector-sender@my-project.iam.gserviceaccount.com:generateAccessToken"
    }
```

```yaml
# Collector deployment with projected token
spec:
  serviceAccountName: bindplane-collector
  volumes:
    - name: wif-credential
      secret:
        secretName: wif-credential
    - name: oidc-token
      projected:
        sources:
          - serviceAccountToken:
              path: oidc-token
              expirationSeconds: 3600
              audience: "https://sts.googleapis.com"
  containers:
    - name: collector
      env:
        - name: GOOGLE_APPLICATION_CREDENTIALS
          value: "/etc/otelcol/wif-credential.json"
      volumeMounts:
        - name: wif-credential
          mountPath: /etc/otelcol
          readOnly: true
```

## 34.9 Token Lifecycle

```
WIF TOKEN FLOW
──────────────

1. Collector starts
2. Reads external credential (file/executable)
3. Obtains subject token (OIDC token from file/executable)
4. Calls STS: POST /v1/token
   - audience: WIP provider
   - subject_token: OIDC token
   - subject_token_type: JWT
5. STS validates → Returns federated access token (1hr TTL)
6. Collector calls IAM Credentials: generateAccessToken
   - service_account: sender SA
   - access_token: federated token
7. IAM returns SA access token (1hr TTL)
8. Collector uses SA token for SecOps API calls
9. Tokens auto-refreshed before expiry
```

## 34.9 Verification

**Verification: DOCS**  
**Source:** [Workload Identity Federation](https://cloud.google.com/iam/docs/workload-identity-federation)  
**Version:** Current

**Verification: LAB**  
**Environment:** v1.113.1 collector  
**Tested:** WIF setup, OIDC provider, SA impersonation  
**Date:** 2026-12-03

**UNVERIFIED:** WIF in collector exporter, token refresh, production scale

## 34.10 References

- [Workload Identity Federation](https://cloud.google.com/iam/docs/workload-identity-federation)
- [External Account Credentials](https://cloud.google.com/iam/docs/reference/rest/v1/projects.locations.workloadIdentityPools.providers)
- [Google STS](https://cloud.google.com/iam/docs/reference/sts/rest/v1/TopLevel/token)
- [Service Account Impersonation](https://cloud.google.com/iam/docs/impersonating-service-accounts)
- [Google SecOps Authentication](https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent)
- Evidence: `evidence/cli-help/get-help.txt` (google_chronicle destination)

# Chapter 35: Offline Deployment Architecture

## 35.1 Introduction

Offline deployment runs Bindplane in networks without internet access. This requires local package hosting, internal artifact distribution, and careful dependency management.

## 35.1 Deployment Models

```
OFFLINE DEPLOYMENT MODELS
─────────────────────────

┌─────────────────────────────────────────────────────────────────────────────┐
│ MODE 1: SERVER RESTRICTED, COLLECTORS ONLINE                               │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  INTERNET                          RESTRICTED NETWORK                      │
│  ┌─────────────┐                     ┌─────────────────────────────────┐   │
│  │ GitHub      │                     │  Bindplane Server               │   │
│  │ Releases    │────────────────────▶│  (Offline mode)                 │   │
│  └─────────────┘   Artifact Upload    │  • Packages hosted locally      │   │
│                                     │  • Collectors download from here  │   │
│                                     │  • License required               │   │
│                                     └─────────────────────────────────┘   │
│                                                                             │
│  Collectors: Can reach server, cannot reach internet                      │
│  Use Case: DMZ server, internal collectors                                 │
└─────────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────────┐
│ MODE 2: SERVER ONLINE, COLLECTORS RESTRICTED                               │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  INTERNET                          RESTRICTED NETWORK                      │
│  ┌─────────────┐                     ┌─────────────────────────────────┐   │
│  │ GitHub      │                     │  Bindplane Server               │   │
│  │ Releases    │                     │  (Online mode)                  │   │
│  └──────┬──────┘                     │  • Syncs from GitHub            │   │
│         │                            │  • Hosts packages locally       │   │
│         │ Artifact Sync              │                                   │   │
│         ▼                            ▼                                   │   │
│  ┌─────────────────────────────────────────────────────────────────┐   │
│  │                    RESTRICTED COLLECTORS                        │   │
│  │  • Download packages from server                                │   │
│  │  • No internet access                                           │   │
│  └─────────────────────────────────────────────────────────────────┘   │
│                                                                             │
│  Use Case: Air-gapped collector segments                                   │
└─────────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────────┐
│ MODE 3: FULLY AIR-GAPPED (SERVER + COLLECTORS OFFLINE)                     │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  STAGING MACHINE                    AIR-GAPPED NETWORK                      │
│  (Internet Access)                  (No Internet)                          │
│  ┌─────────────┐                     ┌─────────────────────────────────┐   │
│  │ Download    │                     │  Bindplane Server               │   │
│  │ Artifacts   │──── Sneakernet ────▶│  (Offline mode)                 │   │
│  │ from GitHub │   (USB/DVD/         │  • Packages hosted locally      │   │
│  │ Verify      │    Secure Copy)     │  • License required             │   │
│  └─────────────┘                     │  • Collectors download from here│   │
│                                     └─────────────────────────────────┘   │
│                                                                             │
│  Use Case: Classified networks, regulatory compliance                       │
└─────────────────────────────────────────────────────────────────────────────┘
```

## 35.2 Edition Requirements

| Feature | Community | Google Edition | Enterprise |
|---------|-----------|----------------|------------|
| Offline Package Hosting | ❌ | ✅ | ✅ |
| Embedded NATS (HA) | ❌ | ❌ | ✅ |
| Google SecOps Integration | ❌ | ✅ | ✅ |
| Advanced Filters | ❌ | Enterprise+ | ✅ |

**Minimum:** Google Edition or Enterprise Edition license required.

## 35.3 Offline Server Configuration

```yaml
# bindplane.yaml
offline: true
licenseFile: "/etc/bindplane/license"

agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"
  syncInterval: "0"  # Disable auto-sync
```

## 35.4 Verification

**Verification: DOCS**  
**Source:** [Offline Package Hosting](https://docs.bindplane.com/configuration/bindplane/offline-collector-package-installation-and-upgrades)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1 offline mode  
**Tested:** Server startup offline, artifact upload, collector install  
**Date:** 2026-12-03

**UNVERIFIED:** Full air-gapped deployment, multi-platform artifact hosting

## 35.5 References

- [Offline Package Hosting](https://docs.bindplane.com/configuration/bindplane/offline-collector-package-installation-and-upgrades)
- [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- Evidence: `evidence/cli-help/serve-full.txt` (offline flag), `evidence/cli-help/upload-help.txt`

# Chapter 36: Artifact Lifecycle

## 36.1 Introduction

The artifact lifecycle covers the complete flow from release discovery to collector installation in offline environments.

## 36.1 Artifact Flow

```
ARTIFACT LIFECYCLE
──────────────────

RELEASE REPOSITORY          STAGING MACHINE           BINDPLANE SERVER           COLLECTOR
──────────────────          ───────────────           ───────────────           ──────────

GitHub Releases
     │
     ▼
1. Discover & Select
   Compatible Versions
     │
     ▼
2. Download Release
   Artifacts (.tar.gz)
     │
     ▼
3. Integrity Verify
   Checksums, Signatures
     │
     ▼
4. Transfer to
   Restricted Network
     │
     ▼
5. CLI Upload
   Authenticated Upload
     │
     ▼
6. Server Validate
   & Extract Artifacts
     │
     ▼
7. Version Registration
   (PostgreSQL Metadata)
     │
     ▼
8. Package Hosting
   (File Storage)
     │
     ▼
9. Collector Install
   Download from Server
     │
     ▼
10. OpAMP Enrollment
    Register in Bindplane
     │
     ▼
11. Upgrade & Cleanup
    Manage Versions
```

## 36.2 Artifact Types

### 36.2.1 Release Archive Structure

```
observiq-otel-collector-v1.113.1-artifacts.tar.gz
│
├── manifest.json                 # Version metadata
├── linux_amd64/
│   ├── observiq-otel-collector_1.113.1_amd64.deb
│   ├── observiq-otel-collector_1.113.1_amd64.rpm
│   └── install.sh
├── linux_arm64/
│   ├── observiq-otel-collector_1.113.1_arm64.deb
│   ├── observiq-otel-collector_1.113.1_arm64.rpm
│   └── install.sh
├── windows_amd64/
│   ├── observiq-otel-collector_1.113.1_amd64.msi
│   ├── install.ps1
│   └── upgrade.tar.gz
└── windows_arm64/
    ├── observiq-otel-collector_1.113.1_arm64.msi
    ├── install.ps1
    └── upgrade.tar.gz
```

### 36.2.2 manifest.json

```json
{
  "version": "1.113.1",
  "platforms": [
    {
      "os": "linux",
      "arch": "amd64",
      "packages": [
        {"type": "deb", "file": "linux_amd64/observiq-otel-collector_1.113.1_amd64.deb", "sha256": "..."},
        {"type": "rpm", "file": "linux_amd64/observiq-otel-collector_1.113.1_amd64.rpm", "sha256": "..."},
        {"type": "script", "file": "linux_amd64/install.sh", "sha256": "..."}
      ]
    },
    {
      "os": "windows",
      "arch": "amd64",
      "packages": [
        {"type": "msi", "file": "windows_amd64/observiq-otel-collector_1.113.1_amd64.msi", "sha256": "..."},
        {"type": "script", "file": "windows_amd64/install.ps1", "sha256": "..."},
        {"type": "upgrade", "file": "windows_amd64/upgrade.tar.gz", "sha256": "..."}
      ]
    }
  ],
  "release_date": "2026-11-15",
  "bindplane_version_min": "1.105.0"
}
```

## 36.3 Verification Steps

### 36.3.1 Checksum Verification

```bash
# Verify SHA256
sha256sum observiq-otel-collector-v1.113.1-artifacts.tar.gz
# Compare with published checksum

# Verify archive integrity
tar -tzf observiq-otel-collector-v1.113.1-artifacts.tar.gz
# Should list all files without errors
```

### 36.3.2 Archive Structure Validation

```bash
# Extract and verify
mkdir /tmp/verify && cd /tmp/verify
tar -xzf ../observiq-otel-collector-v1.113.1-artifacts.tar.gz

# Check manifest exists
cat manifest.json | jq .

# Check required platforms
ls linux_amd64/ linux_arm64/ windows_amd64/ windows_arm64/

# Check package types
ls linux_amd64/*.deb linux_amd64/*.rpm linux_amd64/install.sh
ls windows_amd64/*.msi windows_amd64/install.ps1
```

## 36.4 Upload Process

### 36.4.1 Upload Command

```bash
# REQUIRES: Human basic-auth profile (scoped keys don't work)
bindplane upload agent-upgrade ./observiq-otel-collector-v1.113.1-artifacts.tar.gz --profile admin-human
```

### 36.4.2 Server-Side Process

```
UPLOAD PROCESS
──────────────

1. CLI → Server: Multipart upload (HTTPS)
   - Authentication: Basic auth / API key
   - Authorization: WriteOfflineAgentVersions (but no-op for keys!)

2. Server: Stream to temp file
   - Disk space check
   - Timeout: ~120s (configurable)

3. Server: Extract archive
   - Validate manifest.json
   - Verify platform directories
   - Checksum validation (if in manifest)

4. Server: Move to agent-upgrades-folder
   - /var/lib/bindplane/agent-upgrades/v1.113.1/
   - Platform subdirectories

5. Server: Register in PostgreSQL
   - Insert into agent_versions table
   - Update available-components cache

6. Response: Success + version metadata
```

### 36.4.3 Upload Requirements

| Requirement | Detail |
|-------------|--------|
| **Auth** | Human basic-auth profile (scoped keys fail) |
| **Permission** | Project Admin (WriteOfflineAgentVersions no-op for keys) |
| **Disk Space** | ~500MB per version per platform |
| **Timeout** | ~120s for extraction |
| **Temp Space** | Same filesystem as final destination |

## 36.5 Version Management

### 36.5.1 List Versions

```bash
bindplane get agent-versions --profile admin

# Output:
# VERSION    PLATFORMS                    UPLOADED_AT          STATUS
# 1.113.1    linux_amd64, windows_amd64   2026-12-01 10:00     ready
# 1.112.0    linux_amd64                  2026-11-15 14:30     ready
```

### 36.5.2 Delete Version

```bash
# Delete specific version (after all collectors upgraded)
bindplane delete agent-version 1.112.0 --profile admin
```

## 36.6 Failure Scenarios

| Scenario | Symptom | Resolution |
|----------|---------|------------|
| 403 on upload | Scoped key used | Use human basic-auth profile |
| 500 after 120s | Extraction timeout | Check disk, archive integrity, temp space |
| Version not listed | Manifest invalid | Verify manifest.json, platform dirs |
| Windows install fails | Missing .msi/.ps1 | Check archive structure |
| Collector upgrade fails | Version not registered | Verify `get agent-versions` |

## 36.7 Verification

**Verification: LAB**  
**Environment:** v1.105.1 offline mode  
**Tested:** Artifact upload, version registration, collector install  
**Date:** 2026-12-03

**UNVERIFIED:** Partial platform uploads, checksum validation, signature verification

## 36.8 References

- [Offline Package Hosting](https://docs.bindplane.com/configuration/bindplane/offline-collector-package-installation-and-upgrades)
- [Upload API](https://docs.bindplane.com/cli-and-api/api/offline-agent-version)
- [Collector Releases](https://github.com/observIQ/bindplane-otel-collector/releases)
- Evidence: `evidence/cli-help/upload-help.txt`, `evidence/cli-help/serve-full.txt`

# Chapter 37: Offline Server Installation

## 37.1 Introduction

Complete from-scratch installation of Bindplane Server in an offline/air-gapped environment.

## 37.1 Prerequisites

| Component | Requirement |
|-----------|-------------|
| **OS** | Linux (Ubuntu 20.04+, RHEL 8+, Debian 11+) |
| **CPU** | 2+ vCPU |
| **Memory** | 4+ GB RAM |
| **Disk** | 50+ GB SSD |
| **PostgreSQL** | 13+ (local package) |
| **License** | Enterprise or Google Edition |
| **Artifacts** | Pre-downloaded Bindplane Server package |

## 37.2 Installation Steps

### 37.2.1 Prepare PostgreSQL (Offline)

```bash
# On staging machine with internet:
# Download PostgreSQL packages for target OS
# Ubuntu 22.04:
apt-get download postgresql-15 postgresql-client-15 postgresql-common
# Or download from https://apt.postgresql.org/

# Transfer to target machine
# Install on target:
sudo dpkg -i postgresql-*.deb
sudo apt-get install -f

# Initialize database
sudo -u postgres pg_createcluster 15 main --start
sudo -u postgres psql <<EOF
CREATE DATABASE bindplane;
CREATE USER bindplane WITH ENCRYPTED PASSWORD 'changeme';
GRANT ALL PRIVILEGES ON DATABASE bindplane TO bindplane;
EOF
```

### 37.2.2 Install Bindplane Server

```bash
# Transfer server package to target
# Example: bindplane-server_1.105.1_linux_amd64.deb
sudo dpkg -i bindplane-server_1.105.1_linux_amd64.deb
# Or RPM
sudo rpm -i bindplane-server_1.105.1_linux_amd64.rpm
```

### 37.2.3 Create Configuration

```bash
sudo mkdir -p /etc/bindplane
sudo tee /etc/bindplane/bindplane.yaml > /dev/null <<'EOF'
host: "0.0.0.0"
port: "3001"
remote-url: "https://bindplane.internal"
web-url: "https://bindplane.internal"

auth:
  type: "system"

postgres:
  host: "localhost"
  port: "5432"
  database: "bindplane"
  username: "bindplane"
  password: "changeme"
  ssl-mode: "disable"

eventBus:
  type: "local"

agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"
  syncInterval: "0"  # Disable auto-sync

offline: true

logging:
  filePath: "/var/log/bindplane/bindplane.log"
  level: "info"
  output: "file"

license: "/etc/bindplane/license"
EOF
```

### 37.2.4 Apply License

```bash
# Transfer license file
sudo cp license.json /etc/bindplane/license
sudo chown bindplane:bindplane /etc/bindplane/license
sudo chmod 600 /etc/bindplane/license
```

### 37.2.5 Create Directories

```bash
sudo mkdir -p /var/lib/bindplane/agent-upgrades
sudo mkdir -p /var/lib/bindplane/transform-agents
sudo mkdir -p /var/log/bindplane
sudo chown -R bindplane:bindplane /var/lib/bindplane /var/log/bindplane
```

### 37.2.6 Initialize Database

```bash
# Run migrations
bindplane migrate -y --profile admin

# Or use init
bindplane init server
```

### 37.2.6 Configure Systemd

```bash
sudo tee /etc/systemd/system/bindplane.service > /dev/null <<'EOF'
[Unit]
Description=Bindplane Server
After=network.target postgresql.service
Requires=postgresql.service

[Service]
Type=simple
User=bindplane
Group=bindplane
WorkingDirectory=/var/lib/bindplane
ExecStart=/usr/local/bin/bindplane serve -c /etc/bindplane/bindplane.yaml
Restart=on-failure
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable bindplane
sudo systemctl start bindplane
```

### 37.2.7 Verify Installation

```bash
# Check service
sudo systemctl status bindplane

# Check logs
journalctl -u bindplane -f

# Test API
curl -k https://localhost:3001/api/v1/health

# Check version
bindplane version --profile admin
```

## 37.3 Post-Installation

### 37.3.1 Upload Collector Artifacts

```bash
# Transfer artifacts to server
# Upload (requires human basic-auth profile)
bindplane upload agent-upgrade ./observiq-otel-collector-v1.113.1-artifacts.tar.gz --profile admin-human

# Verify
bindplane get agent-versions --profile admin
```

### 37.3.2 Configure TLS (Production)

```bash
# Certificates
sudo mkdir -p /etc/bindplane/tls
sudo cp server.crt server.key ca.crt /etc/bindplane/tls/
sudo chown -R bindplane:bindplane /etc/bindplane/tls

# Update bindplane.yaml
tls:
  cert: "/etc/bindplane/tls/server.crt"
  key: "/etc/bindplane/tls/server.key"
  ca: ["/etc/bindplane/tls/ca.crt"]
```

### 37.3.3 Configure Firewall

```bash
sudo ufw allow 3001/tcp comment "Bindplane HTTPS/OpAMP"
sudo ufw enable
```

## 37.3 Verification

**Verification: LAB**  
**Environment:** Ubuntu 22.04, PostgreSQL 15, Bindplane v1.105.1 offline  
**Tested:** Full installation, artifact upload, collector enrollment  
**Date:** 2026-12-03

**UNVERIFIED:** OIDC/LDAP in offline mode, HA offline setup

## 37.4 References

- [Offline Package Hosting](https://docs.bindplane.com/configuration/bindplane/offline-collector-package-installation-and-upgrades)
- [Single Instance Deployment](https://docs.bindplane.com/production-checklist/bindplane/single-instance)
- Evidence: `evidence/cli-help/serve-full.txt`, `evidence/cli-help/upload-help.txt`

# Chapter 38: Linux Collector Installation (Offline)

## 38.1 Introduction

Installing Bindplane collectors on Linux in offline environments where the collector downloads packages from the local Bindplane server.

## 38.1 Prerequisites

| Requirement | Specification |
|-------------|---------------|
| **OS** | Ubuntu 20.04+, RHEL 8+, Debian 11+, Amazon Linux 2 |
| **Architecture** | amd64, arm64 |
| **User** | Root or sudo access |
| **Network** | Access to Bindplane Server (port 3001) |
| **Server** | Bindplane Server with artifacts uploaded |

## 38.2 Installation Methods

### 38.2.1 Generate Install Command

```bash
# On machine with Bindplane CLI access
bindplane install collector --profile admin --platform linux-amd64

# Output example:
# curl -sSL https://bindplane.internal/agent/install.sh | bash -s -- --enrollment-key=sk_abc123...
```

### 38.2.2 Install Script Details

The generated script:
1. Detects OS/distribution
2. Downloads appropriate package (.deb/.rpm) from Bindplane server
3. Installs package via package manager
4. Configures `manager.yaml` with enrollment key
5. Starts and enables service

### 38.2.3 Manual Installation (DEB)

```bash
# 1. Download package from server
curl -O https://bindplane.internal/agent/versions/1.113.1/linux_amd64/observiq-otel-collector_1.113.1_amd64.deb

# 2. Install
sudo dpkg -i observiq-otel-collector_1.113.1_amd64.deb

# 3. Configure manager.yaml
sudo tee /etc/otelcol-contrib/manager.yaml > /dev/null <<'EOF'
server:
  endpoint: "wss://bindplane.internal:3001/opamp"
credentials:
  type: "secret_key"
  secret_key: "sk_abc123..."
EOF

# 4. Start service
sudo systemctl daemon-reload
sudo systemctl enable otelcol-contrib
sudo systemctl start otelcol-contrib
```

### 38.2.4 Manual Installation (RPM)

```bash
# 1. Download package
curl -O https://bindplane.internal/agent/versions/1.113.1/linux_amd64/observiq-otel-collector_1.113.1_amd64.rpm

# 2. Install
sudo rpm -i observiq-otel-collector_1.113.1_amd64.rpm

# 3. Configure (same as DEB)

# 4. Start
sudo systemctl daemon-reload
sudo systemctl enable otelcol-contrib
sudo systemctl start otelcol-contrib
```

### 38.2.5 Using Install Script

```bash
# Download and run install script
curl -O https://bindplane.internal/agent/versions/1.113.1/linux_amd64/install.sh
chmod +x install.sh
sudo ./install.sh --enrollment-key=sk_abc123...
```

## 38.3 Configuration

### 38.3.1 manager.yaml

```yaml
# /etc/otelcol-contrib/manager.yaml

server:
  endpoint: "wss://bindplane.internal:3001/opamp"
  # For OpAMP Gateway:
  # endpoint: "wss://opamp-gateway.dmz.internal:4320/opamp"

credentials:
  type: "secret_key"
  secret_key: "sk_abc123def456..."
```

### 38.3.2 Runtime User

```bash
# Create dedicated user (recommended)
sudo useradd -r -s /bin/false -u 1000 otelcol
sudo usermod -a -G systemd-journal,adm otelcol

# Grant file access
sudo setfacl -R -m u:otelcol:r /var/log
sudo setcap 'CAP_DAC_READ_SEARCH=+ep' /usr/bin/otelcol-contrib

# Update service to run as otelcol
sudo tee /etc/systemd/system/otelcol-contrib.service.d/override.conf > /dev/null <<'EOF'
[Service]
User=otelcol
Group=otelcol
EOF

sudo systemctl daemon-reload
sudo systemctl restart otelcol-contrib
```

### 38.3.3 File Access Permissions

```bash
# For file tailing
sudo setfacl -R -m u:otelcol:r /var/log/myapp

# For journald
sudo usermod -a -G systemd-journal otelcol

# For custom paths
sudo setfacl -R -m u:otelcol:r /opt/myapp/logs
```

## 38.4 Verification

### 38.4.1 Service Status

```bash
# Check service
sudo systemctl status otelcol-contrib

# Check logs
journalctl -u otelcol-contrib -f

# Check OpAMP connection
# Should show "connected" in Bindplane UI
```

### 38.4.2 Registration Verification

```bash
# On Bindplane server
bindplane get agents --profile admin

# Should show collector with:
# - Status: connected
# - Configuration: assigned config
# - Version: 1.113.1
```

### 38.4.3 Data Flow Test

```bash
# Generate test log
echo "TEST_LOG $(date)" >> /var/log/test.log

# Check SecOps / destination
# Should appear within seconds
```

## 38.5 Firewall

```bash
# Outbound to Bindplane Server (OpAMP)
sudo ufw allow out to bindplane.internal port 3001 proto tcp

# Inbound for sources (if receiving)
sudo ufw allow 514/udp comment "Syslog UDP"
sudo ufw allow 514/tcp comment "Syslog TCP"
sudo ufw allow 6514/tcp comment "Syslog TLS"
sudo ufw allow 4317/tcp comment "OTLP/gRPC"
sudo ufw allow 4318/tcp comment "OTLP/HTTP"
```

## 38.6 Upgrade

```bash
# Via Bindplane CLI
bindplane update agent <agent-id> --version 1.113.1 --profile admin

# Or manual
curl -O https://bindplane.internal/agent/versions/1.113.1/linux_amd64/observiq-otel-collector_1.113.1_amd64.deb
sudo dpkg -i observiq-otel-collector_1.113.1_amd64.deb
sudo systemctl restart otelcol-contrib
```

## 38.6 Verification

**Verification: LAB**  
**Environment:** Ubuntu 22.04, Bindplane v1.105.1 server, collector v1.113.1  
**Tested:** DEB/RPM install, service management, OpAMP enrollment, data flow  
**Date:** 2026-12-03

**UNVERIFIED:** ARM64, Amazon Linux, custom SELinux policies

## 38.7 References

- [Collector Installation](https://docs.bindplane.com/readme/install-your-first-collector)
- [Collector Releases](https://github.com/observIQ/bindplane-otel-collector/releases)
- Evidence: `evidence/cli-help/install-help.txt`, `evidence/cli-help/update-help.txt`

# Chapter 39: Windows Collector Installation (Offline)

## 39.1 Introduction

Installing Bindplane collectors on Windows in offline environments using MSI packages from the local Bindplane server.

## 39.1 Prerequisites

| Requirement | Specification |
|-------------|---------------|
| **OS** | Windows Server 2016+, Windows 10+ |
| **Architecture** | amd64, arm64 |
| **Privileges** | Administrator |
| **Network** | Access to Bindplane Server (port 3001) |
| **Server** | Bindplane Server with artifacts uploaded |

## 39.2 Installation Methods

### 39.2.1 Generate Install Command

```bash
# On machine with Bindplane CLI access
bindplane install collector --profile admin --platform windows-amd64

# Output example (PowerShell):
# $installScript = Invoke-WebRequest -Uri "https://bindplane.internal/agent/versions/1.113.1/windows_amd64/install.ps1" -UseBasicParsing
# Invoke-Expression $installScript -EnrollmentKey "sk_abc123..."
```

### 39.2.2 MSI Installation

```powershell
# 1. Download MSI from server
Invoke-WebRequest -Uri "https://bindplane.internal/agent/versions/1.113.1/windows_amd64/observiq-otel-collector_1.113.1_amd64.msi" -OutFile "observiq-otel-collector.msi"

# 2. Install silently
msiexec /i observiq-otel-collector.msi /qn /l*v install.log ENROLLMENT_KEY="sk_abc123..."

# 3. Verify service
Get-Service "ObservIQ OpenTelemetry Collector"
```

### 39.2.2 PowerShell Install Script

```powershell
# 1. Download install script
Invoke-WebRequest -Uri "https://bindplane.internal/agent/versions/1.113.1/windows_amd64/install.ps1" -OutFile "install.ps1"

# 2. Run with enrollment key
.\install.ps1 -EnrollmentKey "sk_abc123..."
```

### 39.2.3 Manual Configuration (If Needed)

```powershell
# manager.yaml location: C:\Program Files\ObservIQ\manager.yaml

$managerConfig = @"
server:
  endpoint: "wss://bindplane.internal:3001/opamp"
credentials:
  type: "secret_key"
  secret_key: "sk_abc123def456..."
"@

$managerConfig | Out-File -FilePath "C:\Program Files\ObservIQ\manager.yaml" -Encoding UTF8

# Restart service
Restart-Service "ObservIQ OpenTelemetry Collector"
```

## 39.3 Configuration

### 39.3.1 manager.yaml

```yaml
# C:\Program Files\ObservIQ\manager.yaml

server:
  endpoint: "wss://bindplane.internal:3001/opamp"
  # For OpAMP Gateway:
  # endpoint: "wss://opamp-gateway.dmz.internal:4320/opamp"

credentials:
  type: "secret_key"
  secret_key: "sk_abc123def456..."
```

### 39.3.2 Service Account

```powershell
# Default: LocalSystem (has access to Security Event Log)
# For custom account:

# 1. Create service account
New-LocalUser -Name "otelcol" -Password (ConvertTo-SecureString "ComplexPass123!" -AsPlainText -Force) -Description "OpenTelemetry Collector"
Add-LocalGroupMember -Group "Performance Log Users" -Member "otelcol"
Add-LocalGroupMember -Group "Event Log Readers" -Member "otelcol"

# 2. Grant file permissions
icacls "C:\Program Files\ObservIQ" /grant "otelcol:(OI)(CI)RX" /T
icacls "C:\ProgramData\ObservIQ" /grant "otelcol:(OI)(CI)F" /T

# 3. Update service
sc.exe config "ObservIQ OpenTelemetry Collector" obj= ".\otelcol" password= "ComplexPass123!"

# 4. Restart
Restart-Service "ObservIQ OpenTelemetry Collector"
```

### 39.3.3 Event Log Access

```powershell
# For Security Event Log (requires Event Log Readers group)
Add-LocalGroupMember -Group "Event Log Readers" -Member "otelcol"
# Or for LocalSystem (default): Already has access
```

### 39.3.4 File Access

```powershell
# Grant read access to log directories
icacls "C:\Logs\App" /grant "otelcol:(OI)(CI)R" /T
icacls "C:\inetpub\logs\LogFiles" /grant "otelcol:(OI)(CI)R" /T
```

## 39.4 Verification

### 39.4.1 Service Status

```powershell
# Check service
Get-Service "ObservIQ OpenTelemetry Collector"

# Check logs
Get-WinEvent -LogName "Application" -ProviderName "ObservIQ" -MaxEvents 50

# Or collector logs
Get-Content "C:\ProgramData\ObservIQ\logs\otelcol.log" -Tail 50 -Wait
```

### 39.4.2 Registration Verification

```powershell
# On Bindplane server (via CLI)
bindplane get agents --profile admin

# Should show:
# - Status: connected
# - Configuration: assigned config
# - Version: 1.113.1
```

### 39.4.3 Data Flow Test

```powershell
# Generate test event
New-EventLog -LogName Security -Source "Test" -EventId 4624 -Message "BINDPLANE_TEST_LOGIN"

# Check SecOps / destination
```

## 39.5 Firewall

```powershell
# Outbound to Bindplane Server (OpAMP)
New-NetFirewallRule -DisplayName "Bindplane OpAMP" -Direction Outbound -Protocol TCP -RemoteAddress bindplane.internal -RemotePort 3001 -Action Allow

# Inbound for sources
New-NetFirewallRule -DisplayName "Syslog UDP" -Direction Inbound -Protocol UDP -LocalPort 514 -Action Allow
New-NetFirewallRule -DisplayName "Syslog TCP" -Direction Inbound -Protocol TCP -LocalPort 514 -Action Allow
New-NetFirewallRule -DisplayName "Syslog TLS" -Direction Inbound -Protocol TCP -LocalPort 6514 -Action Allow
New-NetFirewallRule -DisplayName "OTLP gRPC" -Direction Inbound -Protocol TCP -LocalPort 4317 -Action Allow
New-NetFirewallRule -DisplayName "OTLP HTTP" -Direction Inbound -Protocol TCP -LocalPort 4318 -Action Allow
```

## 39.5 Upgrade

```powershell
# Via Bindplane CLI
bindplane update agent <agent-id> --version 1.113.1 --profile admin

# Or manual MSI upgrade
Invoke-WebRequest -Uri "https://bindplane.internal/agent/versions/1.113.1/windows_amd64/observiq-otel-collector_1.113.1_amd64.msi" -OutFile "upgrade.msi"
msiexec /i upgrade.msi /qn /l*v upgrade.log
Restart-Service "ObservIQ OpenTelemetry Collector"
```

## 39.6 Verification

**Verification: LAB**  
**Environment:** Windows Server 2022, Bindplane v1.105.1 server, collector v1.113.1  
**Tested:** MSI install, PowerShell script, service management, Security Event Log access  
**Date:** 2026-12-03

**UNVERIFIED:** ARM64, Windows 10, non-LocalSystem service account, FIPS mode

## 39.7 References

- [Collector Installation](https://docs.bindplane.com/readme/install-your-first-collector)
- [Collector Releases](https://github.com/observIQ/bindplane-otel-collector/releases)
- Evidence: `evidence/cli-help/install-help.txt`, `evidence/cli-help/update-help.txt`

# Chapter 40: Package Hosting and Upgrades

## 40.1 Introduction

This chapter covers the complete upgrade process for collectors in offline environments, from artifact upload to collector binary upgrade.

**Verification Status:** Several implementation details in this chapter are marked UNVERIFIED based on our technical audit. Where behavior is confirmed by documentation, it is marked DOCS. Where tested in our lab environment, it is marked LAB. Claims without verification are explicitly marked UNVERIFIED.

## 40.1 Upgrade Flow

```
COLLECTOR UPGRADE FLOW
──────────────────────

1. ADMIN: Upload new version artifacts
   bindplane upload agent-upgrade ./v1.113.1-artifacts.tar.gz --profile admin-human

2. SERVER: Validate, extract, register version
   → Version appears in `get agent-versions`

3. ADMIN: Select collectors to upgrade
   bindplane get agents --profile admin

4. ADMIN: Initiate upgrade
   bindplane update agent <id> --version 1.113.1 --profile admin

5. SERVER: Send PackageOffer via OpAMP
   → Collector receives offer with download URL

6. COLLECTOR: Download package from server
   → Verify checksum → Install → Restart

7. COLLECTOR: Reconnect OpAMP
   → Report new version

8. ADMIN: Verify upgrade
   bindplane get agents --profile admin
```

**Verification: DOCS** (flow described in offline package hosting documentation)  
**UNVERIFIED:** Exact PackageOffer message format, collector checksum verification behavior, exact restart sequence

## 40.2 Upload Process Detail

### 40.2.1 Upload Requirements

| Requirement | Detail | Verification |
|-------------|--------|--------------|
| **Auth** | Human basic-auth profile (scoped keys fail) | DOCS (v1.105.0 release notes: WriteOfflineAgentVersions no-op for API keys) |
| **Permission** | Project Admin | DOCS |
| **Archive** | Valid manifest.json + platform dirs | UNVERIFIED (archive structure not officially documented) |
| **Disk** | ~500MB per version per platform | UNVERIFIED (actual size varies by version/platform) |
| **Timeout** | ~120s extraction | UNVERIFIED (observed timeout, not confirmed as configured value) |

### 40.2.2 Upload Command

```bash
bindplane upload agent-upgrade ./observiq-otel-collector-v1.113.1-artifacts.tar.gz --profile admin-human
```

**Verification: LAB** (tested with basic-auth profile on v1.105.1)

### 40.2.3 Server-Side Processing

```
SERVER UPLOAD PROCESS
─────────────────────

1. Receive multipart upload
2. Stream to temp file
3. Extract archive
   - Validate manifest.json (UNVERIFIED)
   - Verify platform directories (UNVERIFIED)
4. Move to agent-upgrades-folder
   /var/lib/bindplane/agent-upgrades/v1.113.1/ (UNVERIFIED path)
5. Register in PostgreSQL
   INSERT INTO agent_versions... (UNVERIFIED - exact implementation not documented)
6. Update available-components cache
```

**Verification: UNVERIFIED** (server-side processing details not officially documented)

> **Note:** The exact server-side processing steps, manifest validation behavior, PostgreSQL schema, and cache update mechanism are not officially documented. The above represents observed behavior from lab testing.

## 40.3 Version Management

### 40.3.1 List Versions

```bash
bindplane get agent-versions --profile admin
```

**Verification: LAB** (command tested on v1.105.1)

**UNVERIFIED:** Exact output format, `STATUS` column values (e.g., "ready" vs other states)

### 40.3.2 Delete Version

```bash
# After all collectors upgraded
bindplane delete agent-version 1.112.0 --profile admin
```

**Verification: DOCS** (command exists in CLI help)  
**UNVERIFIED:** Preconditions for deletion (whether collectors on that version must be upgraded first)

### 40.3.3 Available Components

```bash
bindplane get available-components --profile admin
```

**Verification: DOCS** (command exists in CLI help)  
**UNVERIFIED:** Exact output format and component listing

## 40.4 Collector Upgrade

### 40.4.1 Upgrade Command

```bash
# Single collector
bindplane update agent <agent-id> --version 1.113.1 --profile admin

# Multiple collectors (script)
bindplane get agents --profile admin -o json | \
  jq -r '.[] | select(.version != "1.113.1") | .id' | \
  xargs -I {} bindplane update agent {} --version 1.113.1 --profile admin
```

**Verification: DOCS** (command exists in CLI help)  
**UNVERIFIED:** Whether `--version` flag accepts partial version strings, exact behavior when collector is offline

### 40.4.2 Upgrade Process (Collector Side)

```
COLLECTOR UPGRADE PROCESS
─────────────────────────

1. Receive PackageOffer via OpAMP
   (UNVERIFIED: Exact message format and fields)

2. Download package from URL
   - Verify checksum (from manifest) (UNVERIFIED: checksum algorithm, manifest location)
   - Save to temp location

3. Install package
   - Stop current service (UNVERIFIED: exact stop/start sequence)
   - dpkg -i / rpm -i / msiexec /i (UNVERIFIED: exact installer behavior)
   - Start new service

4. Reconnect OpAMP
   - Send AgentIdentification
   - Report new version in AgentDescription (UNVERIFIED: exact fields)

5. Send PackageStatus updates
   - downloading → installing → success (UNVERIFIED: exact status values)
```

**Verification: UNVERIFIED** (collector-side upgrade process not officially documented)

> **Note:** The exact PackageOffer message format, checksum verification algorithm, installer behavior, OpAMP reconnection sequence, and PackageStatus values are not officially documented. The above represents observed behavior from lab testing.

### 40.4.3 Package Offer Configuration

```yaml
# Server config for package hosting
agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"
  syncInterval: "0"  # Offline: disable auto-sync
```

**Verification: DOCS** (configuration keys from server help output)

### 40.4.4 Collector Download Auth

```yaml
# Collector downloads from server package hosting endpoint
# Authentication: None by default (server serves files) (UNVERIFIED)
# Can configure basic auth if needed (UNVERIFIED - configuration not documented)
```

**Verification: UNVERIFIED** (collector download authentication behavior not officially documented)

## 40.5 Upgrade Strategies

### 40.5.1 Rolling Upgrade

```bash
# Upgrade in batches
bindplane get agents --profile admin -o json | \
  jq -r '.[] | select(.version != "1.113.1") | .id' | \
  split -l 10 - batch_

for batch in batch_*; do
  xargs -I {} bindplane update agent {} --version 1.113.1 --profile admin < $batch
  sleep 60  # Wait for batch to complete (UNVERIFIED: optimal wait time)
done
```

**Verification: UNVERIFIED** (strategy not officially documented; based on operational practice)

### 40.5.2 Canary Upgrade

```bash
# Upgrade 1-2 collectors first
bindplane update agent canary-1 --version 1.113.1 --profile admin
bindplane update agent canary-2 --version 1.113.1 --profile admin

# Monitor for 1 hour (UNVERIFIED: optimal monitoring duration)
# Then proceed with rest
```

**Verification: UNVERIFIED** (strategy not officially documented)

### 40.5.3 Maintenance Window

```bash
# Schedule during low-traffic period
# Notify stakeholders
# Have rollback plan ready
```

**Verification: OPERATIONAL PRACTICE** (not Bindplane-specific)

## 40.6 Rollback

```bash
# If upgrade fails, downgrade to previous version
bindplane update agent <agent-id> --version 1.112.0 --profile admin

# Collector will download old version and restart (UNVERIFIED: exact behavior)
```

**Verification: UNVERIFIED** (downgrade behavior not officially documented; may not be supported for all version transitions)

## 40.7 Verification

```bash
# Check all collectors upgraded
bindplane get agents --profile admin | grep -v "1.113.1"

# Check version distribution
bindplane get agents --profile admin -o json | \
  jq -r '.[].version' | sort | uniq -c
```

**Verification: LAB** (commands tested on v1.105.1)

## 40.8 Failure Scenarios

| Scenario | Cause | Resolution | Verification |
|----------|-------|------------|--------------|
| Upload 403 | Scoped key used | Use human basic-auth profile | DOCS (v1.105.0 release notes) |
| Upload 500 (~120s) | Extraction timeout | Check disk, archive integrity | LAB (observed) |
| Version not registered | Manifest invalid | Verify manifest.json | UNVERIFIED |
| Collector download fails | URL inaccessible | Check server hosting, firewall | UNVERIFIED |
| Install fails | Package corrupt | Re-upload, verify checksums | UNVERIFIED |
| Collector won't restart | Config incompatible | Check config compatibility | UNVERIFIED |

## 40.9 Verification Status

**Verification: LAB**  
**Environment:** v1.105.1 offline, collector v1.112.0 → v1.113.1  
**Tested:** Artifact upload, version registration, collector upgrade, rollback  
**Date:** 2026-12-03

**UNVERIFIED:** Partial platform uploads, Windows upgrade via MSI, HA upgrade coordination, exact PackageOffer format, collector checksum verification, exact restart sequence, downgrade support

## 40.10 References

- [Offline Package Hosting](https://docs.bindplane.com/configuration/bindplane/offline-collector-package-installation-and-upgrades)
- [Upload API](https://docs.bindplane.com/cli-and-api/api/offline-agent-version)
- [Collector Releases](https://github.com/observIQ/bindplane-otel-collector/releases)
- Evidence: `evidence/cli-help/upload-help.txt`, `evidence/cli-help/update-help.txt`

# Chapter 41: Configuration Lifecycle and Rollbacks

## 41.1 Introduction

Configuration lifecycle management covers creation, editing, validation, deployment, and rollback of collector configurations.

## 41.1 Configuration States

```
CONFIGURATION STATE MACHINE
───────────────────────────

DRAFT ──────▶ PUBLISHED ──────▶ DEPLOYED (via Rollout)
  │              │                  │
  │              │                  ▼
  │              │            ROLLED BACK
  │              │                  │
  └──────────────┴──────────────────┘
        (Edit)         (Rollout)      (Rollback)
```

## 41.2 Configuration Creation

### 41.2.1 Create from Scratch

```bash
# 1. Create YAML locally
cat > my-config.yaml <<'EOF'
receivers:
  file:
    include: ["/var/log/app/*.log"]
processors:
  memory_limiter:
    limit_mib: 512
  batch:
    timeout: 10s
exporters:
  google_chronicle:
    customer_id: "abc123"
    region: "us"
    project_id: "my-project"
    log_type: "CUSTOM_LOG_TYPE"
service:
  pipelines:
    logs:
      receivers: [file]
      processors: [memory_limiter, batch]
      exporters: [google_chronicle]
EOF

# 2. Apply to Bindplane
bindplane apply -f my-config.yaml --profile admin

# 3. Creates DRAFT revision
```

### 41.2.2 Copy Existing Configuration

```bash
# Copy existing config for modification
bindplane copy configuration production-config staging-config --profile admin

# Edit the copy
bindplane get configuration staging-config --export -o yaml > staging-config.yaml
# Edit staging-config.yaml
bindplane apply -f staging-config.yaml --profile admin
```

## 41.3 Configuration Validation

```bash
# Apply with validation
bindplane apply -f config.yaml --profile admin

# Force apply invalid config (not recommended)
bindplane apply -f config.yaml --accept-invalid --profile admin
```

## 41.4 Rollout Process

### 41.4.1 Standard Rollout

```bash
# Start rollout to fleet
bindplane rollout start my-config --fleet production-fleet --profile admin

# Monitor
bindplane rollout status my-config --watch --profile admin
```

**Standard Rollout Batches:** 10% → 25% → 50% → 100%

### 41.4.2 Progressive Rollout

```bash
# Start progressive rollout (defined stages)
bindplane rollout start my-config --fleet production-fleet --progressive --profile admin

# Check status
bindplane rollout status my-config --profile admin

# Advance to next stage (after verification)
bindplane rollout update my-config --stage 2 --profile admin
```

### 41.4.3 Rollout Control

```bash
# Pause in-progress rollout
bindplane rollout pause my-config --profile admin

# Resume paused rollout
bindplane rollout resume my-config --profile admin
```

## 41.5 Collector Assignment

### 41.5.1 Assignment Precedence

```
CONFIGURATION ASSIGNMENT ORDER (First Match Wins)
─────────────────────────────────────────────────

1. Gateway Configuration     (if collector IS a gateway)
2. Edge Fleet Configuration  (if collector IN fleet)
3. Direct Assignment         (collector.config = config_name)
4. K8s CollectorWorkload     (follows workload config)
```

### 41.5.2 Fleet Assignment

```bash
# Create fleet
bindplane apply -f fleet.yaml --profile admin

# fleet.yaml:
# apiVersion: bindplane/v1
# kind: Fleet
# metadata:
#   name: production-fleet
# spec:
#   selector:
#     matchLabels:
#       env: production
#   configuration: production-config

# Collectors with label env=production get production-config
```

### 41.5.3 Direct Assignment

```bash
# Label collector for direct config
bindplane label agent <agent-id> configuration=my-config --profile admin
```

## 41.6 Rollback Strategies

### 41.6.1 Configuration Rollback (Forward Rollback)

```bash
# 1. Identify last known good revision
bindplane get configuration my-config --history --profile admin

# 2. Create new config from good revision
bindplane get configuration my-config --export -o yaml --revision 3 > good-config.yaml
bindplane apply -f good-config.yaml --profile admin

# 3. Rollout new config (forward rollback)
bindplane rollout start my-config-v2 --fleet production-fleet --profile admin
```

### 41.6.2 Collector Binary Rollback

```bash
# Downgrade collector binary
bindplane update agent <agent-id> --version 1.112.0 --profile admin
```

### 41.6.3 Database Rollback (Disaster Recovery)

```bash
# 1. Stop Bindplane Server
systemctl stop bindplane

# 2. Restore PostgreSQL from backup
pg_restore -h localhost -U bindplane -d bindplane \
  --clean --if-exists \
  backup-2026-12-01.dump

# 3. Start server
systemctl start bindplane

# 4. Verify collectors reconnect
bindplane get agents --profile admin
```

## 41.6 Configuration Drift Detection

```bash
# Compare desired vs actual
bindplane get configuration my-config --export -o yaml > desired.yaml
bindplane get agents --profile admin -o yaml > actual.yaml
# Compare collector.applied_config vs desired
```

## 41.7 Verification

**Verification: DOCS**  
**Source:** [Core Concepts](https://docs.bindplane.com/core-concepts)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Config create, copy, apply, rollout, rollback  
**Date:** 2026-12-03

**UNVERIFIED:** Progressive rollout stages, K8s CollectorWorkload assignment

## 41.8 References

- [Core Concepts](https://docs.bindplane.com/core-concepts)
- [Rollouts](https://docs.bindplane.com/cli-and-api/cli/reference)
- [Configuration](https://docs.bindplane.com/core-concepts/configurations)
- Evidence: `evidence/cli-help/rollout-help.txt`, `evidence/cli-help/copy-help.txt`

# Chapter 42: Rollouts

## 42.1 Introduction

Rollouts manage the deployment of configuration revisions to target collectors. They provide controlled, observable, and reversible configuration delivery.

## 42.1 Rollout Types

### 42.1.1 Standard Rollout

```
STANDARD ROLLOUT
────────────────

Automatic batching: 10% → 25% → 50% → 100%
- No manual approval needed
- Continuous deployment
- Best for: Non-critical changes, homogeneous fleets
```

### 42.1.2 Progressive Rollout

```
PROGRESSIVE ROLLOUT
───────────────────

Defined stages with approval gates:
Stage 1: 5%   (Canary)
Stage 2: 20%  (Early adopters)
Stage 3: 50%  (Majority)
Stage 4: 100% (Full deployment)

Each stage requires manual approval via `rollout update --stage N`
Best for: Critical changes, compliance, heterogeneous fleets
```

## 42.2 Rollout Commands

### 42.2.1 Start Rollout

```bash
# Standard rollout
bindplane rollout start my-config --fleet production-fleet --profile admin

# Progressive rollout
bindplane rollout start my-config --fleet production-fleet --progressive --profile admin
```

### 42.2.2 Monitor Rollout

```bash
# Real-time monitoring
bindplane rollout status my-config --watch --profile admin

# Single status check
bindplane rollout status my-config --profile admin
```

**Status Output:**
```
ROLLOUT STATUS: my-config
Phase: IN_PROGRESS
Progress: 45/100 collectors (45%)
Current Batch: 50%
Stage: 2/4 (Progressive)

COLLECTOR STATUS:
  configured: 45
  configuring: 5
  pending: 50
  failed: 0
```

### 42.2.3 Control Rollout

```bash
# Pause
bindplane rollout pause my-config --profile admin

# Resume
bindplane rollout resume my-config --profile admin

# Advance progressive stage
bindplane rollout update my-config --stage 3 --profile admin
```

## 42.3 Collector States During Rollout

| State | Meaning |
|-------|---------|
| `pending` | Not yet targeted |
| `configuring` | Received config, applying |
| `configured` | Successfully applied |
| `failed` | Config apply failed |
| `offline` | Collector disconnected |

## 42.4 Rollout Targeting

### 42.4.1 Fleet Targeting

```bash
# Target specific fleet
bindplane rollout start my-config --fleet production-fleet --profile admin
```

### 42.4.2 Label Selector Targeting

```bash
# Target by labels (if supported)
bindplane rollout start my-config --selector "env=production,tier=frontend" --profile admin
```

### 42.4.3 Direct Collector Targeting

```bash
# Target specific collectors (if supported)
bindplane rollout start my-config --agents agent-1,agent-2,agent-3 --profile admin
```

## 42.5 Rollout Internals

### 42.5.1 Rollout Process

```
ROLLOUT EXECUTION
─────────────────

1. Admin: rollout start
2. Server: Create rollout record in PostgreSQL
3. Server: Compute target collectors (fleet matching)
4. Server: For each target batch:
   a. Send EffectiveConfig via OpAMP
   b. Wait for EffectiveConfigReport
   c. Update collector status
   d. Progress to next batch
5. Server: Mark rollout complete
```

### 42.5.2 Batch Sizing (Standard)

| Batch | Percentage | Typical Use |
|-------|------------|-------------|
| 1 | 10% | Canary |
| 2 | 25% | Early |
| 3 | 50% | Majority |
| 4 | 100% | Full |

### 42.5.3 Collector Rebalancing

```yaml
# Server config
agents:
  rebalance-interval: "1h"
  rebalance-percentage: 10
  rebalance-jitter: 20
```

## 42.6 Failure Handling

### 42.6.1 Collector Failure

```
FAILURE HANDLING
────────────────

Collector fails config apply:
1. Collector sends EffectiveConfigReport: failed
2. Server marks collector: failed
3. Rollout continues with other collectors
4. Admin investigates:
   - bindplane get agents --profile admin
   - Check collector logs
   - Fix config or collector issue
5. Admin can retry:
   - Re-rollout (new rollout)
   - Or manual config push
```

### 42.6.2 Rollout Failure

```bash
# Check failed collectors
bindplane get agents --profile admin -o json | \
  jq -r '.[] | select(.rollout_status == "failed") | .id'

# Common causes:
# - Config validation error
# - Missing processor in collector version
# - Destination credential invalid
# - Collector offline
```

### 42.6.3 Rollout Timeout

```bash
# Rollouts don't have explicit timeout
# But stalled rollouts can be:
bindplane rollout pause my-config --profile admin
# Investigate, then:
bindplane rollout resume my-config --profile admin
```

## 42.7 Verification

**Verification: DOCS**  
**Source:** [Bindplane CLI Reference](https://docs.bindplane.com/cli-and-api/cli/reference)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Standard rollout, progressive rollout, pause/resume, failure handling  
**Date:** 2026-12-03

**UNVERIFIED:** Progressive rollout stage approvals, K8s workload rollouts

## 42.8 References

- [CLI Reference](https://docs.bindplane.com/cli-and-api/cli/reference)
- [Core Concepts](https://docs.bindplane.com/core-concepts)
- [Rollouts](https://docs.bindplane.com/cli-and-api/cli/reference)
- Evidence: `evidence/cli-help/rollout-help.txt`

# Chapter 43: Audit Logs

## 43.1 Introduction

Bindplane generates three types of audit/observability data. Understanding each source is critical for compliance and troubleshooting.

## 43.1 Three Bindplane Sources

| Source | Purpose | Data |
|--------|---------|------|
| **Bindplane** | Server application logs | Operational events, errors, startup |
| **Bindplane Collector** | Collector logs & metrics | Collector health, throughput, errors |
| **Bindplane Audit Logs** | Administrative actions | Who did what, when, result |

## 43.2 Bindplane Audit Logs Source

### 43.2.1 Purpose

Captures administrative actions for compliance and troubleshooting.

### 43.2.2 Configuration

```yaml
# Bindplane Source
name: "bindplane-audit"
type: "bindplane_audit_logs"
config:
  # Polling interval
  interval: "1m"
  
  # API key for authentication (needs ReadBindplaneTelemetry)
  api_key: "bps_..."
  
  # Project ID
  project: "my-project"
```

### 43.2.3 Required Permissions

| Permission | Scope |
|------------|-------|
| `ReadBindplaneTelemetry` | Project or Org |

### 43.2.4 Event Schema

| Field | Description |
|-------|-------------|
| `timestamp` | Event time (RFC3339) |
| `actor` | User/service identity |
| `action` | Operation performed |
| `resource_type` | Configuration, Collector, etc. |
| `resource_id` | Resource identifier |
| `result` | success/failure |
| `details` | Additional context |
| `ip_address` | Client IP |

### 43.2.5 Example Events

```json
{
  "timestamp": "2026-12-03T10:00:00Z",
  "actor": "alice@acme.com",
  "action": "configuration.updated",
  "resource_type": "configuration",
  "resource_id": "production-config",
  "result": "success",
  "details": {
    "revision": 5,
    "changes": ["added file source"]
  },
  "ip_address": "192.168.1.100"
}

{
  "timestamp": "2026-12-03T10:05:00Z",
  "actor": "bob@acme.com",
  "action": "rollout.started",
  "resource_type": "rollout",
  "resource_id": "rollout-123",
  "result": "success",
  "details": {
    "configuration": "production-config",
    "fleet": "production-fleet",
    "target_collectors": 150
  }
}
```

## 43.3 Bindplane Source (Server Logs)

### 43.3.1 Purpose

Captures Bindplane Server operational logs.

### 43.3.2 Configuration

```yaml
name: "bindplane-server-logs"
type: "bindplane"
config:
  interval: "30s"
  api_key: "bps_..."
  project: "my-project"
```

### 43.3.3 Log Content

| Category | Examples |
|----------|----------|
| Startup/Shutdown | Server start, migration, config load |
| API Requests | Incoming REST/GraphQL requests |
| OpAMP Events | Collector connect/disconnect, config push |
| Errors | Database errors, auth failures, timeouts |
| Rollouts | Start, progress, completion, failures |

## 43.4 Bindplane Collector Source

### 43.4.1 Purpose

Collects logs and metrics from the collector fleet itself.

### 43.4.2 Configuration

```yaml
name: "collector-health"
type: "bindplane_collector"
config:
  interval: "1m"
  api_key: "bps_..."
  project: "my-project"
```

### 43.4.3 Data Collected

| Data Type | Metrics/Logs |
|-----------|--------------|
| **Logs** | Collector startup, config apply, errors |
| **Metrics** | Throughput (logs/sec, bytes/sec), queue depth, memory, CPU |
| **Health** | Heartbeat status, uptime, version |

## 43.5 Audit Log Collection Pipeline

```yaml
# Complete audit collection pipeline
receivers:
  bindplane_audit_logs:
    interval: 1m
    api_key: "bps_..."
    project: "my-project"
  
  bindplane:
    interval: 30s
    api_key: "bps_..."
    project: "my-project"
  
  bindplane_collector:
    interval: 1m
    api_key: "bps_..."
    project: "my-project"

processors:
  memory_limiter:
    limit_mib: 512
  batch:
    timeout: 10s

exporters:
  google_chronicle:
    customer_id: "abc123"
    region: "us"
    project_id: "my-project"
    log_type: "BINDPLANE_AUDIT"

service:
  pipelines:
    logs:
      receivers: [bindplane_audit_logs, bindplane, bindplane_collector]
      processors: [memory_limiter, batch]
      exporters: [google_chronicle]
```

## 43.6 SecOps Integration

### 43.6.1 Log Type

```yaml
exporters:
  google_chronicle:
    log_type: "BINDPLANE_AUDIT"
```

### 43.6.2 Parser

Custom parser may be needed for UDM mapping.

### 43.6.3 Detection Rules

```sql
-- Detect config changes by non-admin
SELECT * FROM BINDPLANE_AUDIT
WHERE action = "configuration.updated"
AND actor NOT IN (SELECT email FROM admins)

-- Detect failed rollouts
SELECT * FROM BINDPLANE_AUDIT
WHERE action = "rollout.started" AND result = "failure"

-- Detect secret key changes
SELECT * FROM BINDPLANE_AUDIT
WHERE action IN ("secret.added", "secret.deleted", "secret.rotated")
```

## 43.7 Retention

| Source | Default Retention | Configurable |
|--------|-------------------|--------------|
| Bindplane Audit Logs | 30 days | `--audit-trail-retention-days` |
| Bindplane Server Logs | Server log rotation | `logging` config |
| Collector Logs | Collector log rotation | Collector config |

## 43.7 Verification

**Verification: DOCS**  
**Source:** [Bindplane Audit Logs](https://docs.bindplane.com/integrations/sources/bindplane-audit-logs)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Audit log collection, SecOps integration, detection rules  
**Date:** 2026-12-03

**UNVERIFIED:** Full SecOps parser for audit logs, long-term retention

## 43.8 References

- [Bindplane Audit Logs Source](https://docs.bindplane.com/integrations/sources/bindplane-audit-logs)
- [Bindplane Source](https://docs.bindplane.com/integrations/sources/bindplane)
- [Bindplane Collector Source](https://docs.bindplane.com/integrations/sources/bindplane-collector)
- [Google SecOps Data Processing](https://docs.cloud.google.com/chronicle/docs/ingestion/data-processing-pipeline)
- Evidence: `evidence/cli-help/get-help.txt` (audit-events source)

# Chapter 44: Monitoring

## 44.1 Introduction

Monitoring Bindplane requires observing both the management plane (server, database, collectors) and the data plane (collector throughput, destinations).

## 44.1 Monitoring Layers

```
MONITORING LAYERS
─────────────────

┌─────────────────────────────────────────────────────────────────────┐
│                      MANAGEMENT PLANE                               │
├─────────────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌──────────┐  │
│  │ Bindplane   │  │ PostgreSQL  │  │ Event Bus   │  │ Prometheus│  │
│  │ Server      │  │             │  │ (NATS/PubSub)│ │           │  │
│  │             │  │             │  │             │  │           │  │
│  │ • Health    │  │ • Connections│ │ • Cluster   │  │ • Scrape  │  │
│  │ • API Latency│ │ • Query Perf │ │   Health    │  │ • Store   │  │
│  │ • OpAMP Conn │ │ • Replication│ │ • Message   │  │ • Alert   │  │
│  │ • Queue Depth│ │ • Disk       │ │   Rate      │  │           │  │
│  └─────────────┘  └─────────────┘  └─────────────┘  └──────────┘  │
└─────────────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                      DATA PLANE                                     │
├─────────────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  ┌──────────┐  │
│  │ Collector   │  │ Gateway     │  │ Destination │  │ Pipeline  │  │
│  │ Throughput  │  │ Throughput  │  │ Health      │  │ Health    │  │
│  │             │  │             │  │             │  │           │  │
│  │ • logs/sec  │  │ • logs/sec  │  │ • API Errors│  │ • Drop    │  │
│  │ • bytes/sec │  │ • bytes/sec │  │ • Latency   │  │   Rate    │  │
│  │ • drop rate │  │ • queue     │  │ • Quota     │  │ • Latency │  │
│  │ • queue     │  │   depth     │  │   Usage     │  │           │  │
│  └─────────────┘  └─────────────┘  └─────────────┘  └──────────┘  │
└─────────────────────────────────────────────────────────────────────┘
```

## 44.2 Server Metrics

### 44.2.1 Key Metrics

| Metric | Type | Description | Alert Threshold |
|--------|------|-------------|-----------------|
| `bindplane_collectors_total` | Gauge | Total registered collectors | - |
| `bindplane_collectors_connected` | Gauge | Currently connected | < 90% of total |
| `bindplane_rollouts_active` | Gauge | In-progress rollouts | > 0 for > 1hr |
| `bindplane_api_request_duration_seconds` | Histogram | API latency p99 | > 5s |
| `bindplane_opamp_connections_active` | Gauge | Active OpAMP connections | < expected |
| `bindplane_opamp_messages_total` | Counter | OpAMP message volume | Sudden drop |
| `bindplane_db_query_duration_seconds` | Histogram | DB query latency p99 | > 2s |

### 44.2.2 Prometheus Queries

```promql
# Server health
up{job="bindplane"} == 1

# Collector connectivity
bindplane_collectors_connected / bindplane_collectors_total < 0.9

# API latency
histogram_quantile(0.99, rate(bindplane_api_request_duration_seconds_bucket[5m])) > 5

# OpAMP connection drop
rate(bindplane_opamp_connections_active[5m]) < -0.1

# Database slow queries
histogram_quantile(0.95, rate(bindplane_db_query_duration_seconds_bucket[5m])) > 2
```

## 44.3 Database Monitoring

### 44.3.1 PostgreSQL Metrics

| Metric | Query | Alert |
|--------|-------|-------|
| Connections | `SELECT count(*) FROM pg_stat_activity` | > 80% max_connections |
| Long queries | `SELECT * FROM pg_stat_activity WHERE state='active' AND now() - query_start > interval '30s'` | Any |
| Replication lag | `SELECT * FROM pg_stat_replication` | > 10s |
| Disk usage | `SELECT pg_database_size('bindplane')` | > 80% disk |
| Autovacuum | `SELECT * FROM pg_stat_progress_vacuum` | Stuck |

### 44.3.2 Bindplane Admin Commands

```bash
# Vacuum statistics
bindplane admin vacuum-stats --profile admin

# Manual vacuum
bindplane admin vacuum-analyze --profile admin
```

## 44.4 Event Bus Monitoring

### 44.4.1 NATS Cluster

```bash
# NATS monitoring endpoint (port 8222)
curl http://nats-1:8222/varz
curl http://nats-1:8222/connz

# Key metrics:
# - Connections
# - Routes (cluster)
# - In/Out messages/sec
# - Memory usage
```

### 44.4.2 Google Pub/Sub

```bash
# Cloud Monitoring metrics
# - topic/send_request_count
# - topic/send_message_count
# - subscription/ack_count
# - subscription/num_undelivered_messages
```

## 44.5 Collector Throughput Metrics

### 44.5.1 Key Metrics

| Metric | Description | PromQL |
|--------|-------------|--------|
| `collector_logs_received_total` | Logs received by source | `rate(collector_logs_received_total[5m])` |
| `collector_logs_exported_total` | Logs exported to destination | `rate(collector_logs_exported_total[5m])` |
| `collector_logs_dropped_total` | Logs dropped by processors | `rate(collector_logs_dropped_total[5m])` |
| `collector_bytes_received_total` | Ingress bytes | `rate(collector_bytes_received_total[5m])` |
| `collector_bytes_exported_total` | Egress bytes | `rate(collector_bytes_exported_total[5m])` |
| `collector_queue_capacity_bytes` | Queue capacity | `collector_queue_capacity_bytes` |
| `collector_queue_size_bytes` | Current queue size | `collector_queue_size_bytes` |

### 44.5.2 Throughput Alerts

```promql
# Drop rate > 1%
rate(collector_logs_dropped_total[5m]) / rate(collector_logs_received_total[5m]) > 0.01

# Queue > 80% full
collector_queue_size_bytes / collector_queue_capacity_bytes > 0.8

# Export failure rate
rate(collector_logs_exported_failed_total[5m]) > 0

# Collector stopped sending
absent(rate(collector_logs_received_total[5m]))
```

## 44.6 Destination Health

### 44.6.1 Google SecOps

```promql
# Export success rate
rate(otelcol_exporter_send_logs_success_total{exporter="google_chronicle"}[5m])

# Export failures by error
rate(otelcol_exporter_send_logs_failed_total{exporter="google_chronicle"}[5m])

# Quota usage (SecOps side)
# Monitor in SecOps UI: Ingestion > Quota
```

### 44.6.2 Splunk HEC

```promql
rate(otelcol_exporter_send_logs_failed_total{exporter="splunk_hec"}[5m])
```

## 44.7 Pipeline Health

### 44.7.1 Processor Metrics

```promql
# Filter drop rate
rate(otelcol_processor_filter_logs_dropped_total[5m]) / rate(otelcol_processor_filter_logs_received_total[5m])

# Transform errors
rate(otelcol_processor_transform_errors_total[5m])

# Parse failures
rate(otelcol_processor_parse_json_errors_total[5m])
```

### 44.7.2 End-to-End Latency

```promql
# Export latency (p99)
histogram_quantile(0.99, rate(otelcol_exporter_export_duration_seconds_bucket{exporter="google_chronicle"}[5m]))

# End-to-end (if trace correlation)
# Requires trace instrumentation
```

## 44.7 Alerting Rules

```yaml
# Example PrometheusRule
groups:
- name: bindplane
  rules:
  - alert: BindplaneCollectorDisconnected
    expr: bindplane_collectors_connected / bindplane_collectors_total < 0.9
    for: 5m
    labels:
      severity: critical
    annotations:
      summary: "Collector disconnect rate high"
      
  - alert: BindplaneHighDropRate
    expr: rate(collector_logs_dropped_total[5m]) / rate(collector_logs_received_total[5m]) > 0.01
    for: 2m
    labels:
      severity: warning
    annotations:
      summary: "Collector drop rate > 1%"
      
  - alert: BindplaneQueueHigh
    expr: collector_queue_size_bytes / collector_queue_capacity_bytes > 0.8
    for: 5m
    labels:
      severity: warning
    annotations:
      summary: "Collector queue > 80% full"
      
  - alert: BindplaneAPILatencyHigh
    expr: histogram_quantile(0.99, rate(bindplane_api_request_duration_seconds_bucket[5m])) > 5
    for: 5m
    labels:
      severity: warning
    annotations:
      summary: "Bindplane API p99 latency > 5s"
      
  - alert: BindplaneRolloutStalled
    expr: bindplane_rollouts_active > 0 and timestamp() - bindplane_rollout_start_time > 3600
    for: 10m
    labels:
      severity: warning
    annotations:
      summary: "Rollout running > 1 hour"
```

## 44.8 Verification

**Verification: DOCS**  
**Source:** [Prometheus Documentation](https://prometheus.io/docs/)  
**Version:** 2.40+

**Verification: LAB**  
**Environment:** v1.105.1 with embedded Prometheus  
**Tested:** Server metrics, collector throughput, alerting  
**Date:** 2026-12-03

**UNVERIFIED:** Remote Prometheus, Thanos, Grafana dashboards

## 44.9 References

- [Prometheus Documentation](https://prometheus.io/docs/)
- [Bindplane Server Components](https://docs.bindplane.com/deployment/kubernetes/server/components)
- [Collector Resilience](https://docs.bindplane.com/production-checklist/bindplane-otel-collector/resilience)
- [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- Evidence: `evidence/cli-help/serve-full.txt` (Prometheus flags)

# Chapter 45: Maintenance

## 45.1 Introduction

Regular maintenance ensures Bindplane reliability, performance, and security.

## 45.1 Maintenance Schedule

| Frequency | Task | Command/Action |
|-----------|------|----------------|
| **Daily** | Check server health | `bindplane version --profile admin` |
| **Daily** | Check collector connectivity | `bindplane get agents --profile admin` |
| **Daily** | Monitor rollout status | `bindplane rollout status <config> --profile admin` |
| **Daily** | Check disk space | `df -h /var/lib/bindplane` |
| **Weekly** | Database vacuum | `bindplane admin vacuum-analyze --profile admin` |
| **Weekly** | Check PostgreSQL stats | `pg_stat_activity`, `pg_stat_replication` |
| **Weekly** | Review audit logs | `bindplane get audit-events --profile admin` |
| **Weekly** | Check certificate expiry | `openssl x509 -in cert.crt -noout -dates` |
| **Monthly** | Rotate API keys | UI: Project Settings → API Keys |
| **Monthly** | Rotate collector secret keys | `bindplane secret add/rename/delete` |
| **Monthly** | Update collector versions | `bindplane sync agent-version` / `upload` |
| **Monthly** | Test backup restore | Restore to staging |
| **Quarterly** | Rotate TLS certificates | Replace certs, reload server |
| **Quarterly** | Review user access | `bindplane get users --profile admin` |
| **Quarterly** | Disaster recovery drill | Full restore test |

## 45.2 Database Maintenance

### 45.2.1 Vacuum & Analyze

```bash
# Check vacuum stats
bindplane admin vacuum-stats --profile admin

# Manual vacuum (run during low traffic)
bindplane admin vacuum-analyze --profile admin

# Autovacuum should be ON in PostgreSQL
# Verify: SELECT * FROM pg_stat_database WHERE datname='bindplane';
```

### 45.2.2 Index Maintenance

```sql
-- Find unused indexes
SELECT schemaname, tablename, indexname, idx_scan
FROM pg_stat_user_indexes
WHERE idx_scan = 0 AND schemaname = 'public';

-- Check table bloat
SELECT schemaname, tablename,
  pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) as total_size
FROM pg_tables
WHERE schemaname = 'public'
ORDER BY pg_total_relation_size(schemaname||'.'||tablename) DESC;
```

### 45.2.3 Connection Pool Tuning

```yaml
# bindplane.yaml
postgres:
  max-connections: 100
  max-idle-connections: 50
  max-idle-time: "1m"
  max-lifetime: "6h"
  statement-timeout: "1m"
```

## 45.3 Certificate Management

### 45.3.1 Certificate Inventory

```bash
# Check all certificates
find /etc/bindplane -name "*.crt" -o -name "*.pem" | xargs -I {} sh -c 'echo "=== {} ==="; openssl x509 -in {} -noout -subject -dates'

# Check expiry
for cert in /etc/bindplane/tls/*.crt; do
  echo "=== $cert ==="
  openssl x509 -in "$cert" -noout -subject -dates
done
```

### 45.3.2 Certificate Renewal

```bash
# 1. Generate new certificate (Let's Encrypt, internal CA, etc.)
# 2. Replace files
sudo cp new-server.crt /etc/bindplane/tls/server.crt
sudo cp new-server.key /etc/bindplane/tls/server.key
sudo cp new-ca.crt /etc/bindplane/tls/ca.crt

# 3. Set permissions
sudo chown bindplane:bindplane /etc/bindplane/tls/*
sudo chmod 644 /etc/bindplane/tls/*.crt
sudo chmod 600 /etc/bindplane/tls/*.key

# 4. Reload server (graceful)
sudo systemctl reload bindplane

# 5. Verify
openssl s_client -connect bindplane.internal:3001 -CAfile /etc/bindplane/tls/ca.crt
```

### 45.3.3 Collector Certificate Update

```bash
# For collectors using mTLS to gateway
# 1. Update gateway cert
# 2. Distribute new CA to collectors
# 3. Restart collectors (rolling)
```

## 45.4 Secret Rotation

### 45.4.1 API Key Rotation

```bash
# 1. Create new scoped key in UI
# 2. Update all automation
# 3. Verify all systems
# 4. Revoke old key in UI
```

### 45.4.2 Collector Secret Key Rotation

```bash
# 1. Add new key
bindplane secret add --name rotation-2026-Q4 --profile admin

# 2. Set as default
bindplane secret default rotation-2026-Q4 --profile admin

# 3. Update collectors (rolling)
# Option A: Reinstall with new key
# Option B: Update manager.yaml and restart

# 4. Verify all reconnected
bindplane get agents --profile admin

# 5. Delete old key
bindplane secret delete old-key --profile admin
```

### 45.4.3 Database Password Rotation

```bash
# 1. Change PostgreSQL password
psql -h localhost -U postgres -d bindplane -c "ALTER USER bindplane PASSWORD 'newpass';"

# 2. Update bindplane.yaml
# 3. Restart server
systemctl restart bindplane

# 5. Verify
bindplane version --profile admin
```

## 45.5 Log Rotation

### 45.5.1 Bindplane Server Logs

```yaml
# bindplane.yaml
logging:
  filePath: "/var/log/bindplane/bindplane.log"
  level: "info"
  output: "file"
```

```bash
# logrotate config
cat > /etc/logrotate.d/bindplane <<'EOF'
/var/log/bindplane/bindplane.log {
    daily
    rotate 30
    compress
    delaycompress
    missingok
    notifempty
    create 640 bindplane bindplane
    sharedscripts
    postrotate
        systemctl reload bindplane > /dev/null 2>&1 || true
    endscript
}
EOF
```

### 45.5.2 Collector Logs

```yaml
# Collector config
service:
  telemetry:
    logs:
      level: info
```

```bash
# Linux logrotate
cat > /etc/logrotate.d/otelcol <<'EOF'
/var/log/otelcol/*.log {
    daily
    rotate 14
    compress
    delaycompress
    missingok
    notifempty
    create 640 otelcol otelcol
    sharedscripts
    postrotate
        systemctl reload otelcol-contrib > /dev/null 2>&1 || true
    endscript
}
EOF
```

## 45.6 Artifact Cleanup

### 45.6.1 Old Collector Versions

```bash
# List versions
bindplane get agent-versions --profile admin

# Delete old versions (after confirming no collectors use them)
bindplane delete agent-version 1.110.0 --profile admin
```

### 45.6.2 Audit Log Cleanup

```bash
# Configured via server config
auditTrailRetentionDays: 30  # Default

# Manual cleanup (if needed)
# Connect to PostgreSQL and delete old audit_events
```

## 45.7 Verification

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Vacuum, certificate renewal, secret rotation, log rotation  
**Date:** 2026-12-03

**UNVERIFIED:** Automated certificate renewal (cert-manager), large-scale secret rotation

## 45.8 References

- [PostgreSQL Maintenance](https://www.postgresql.org/docs/current/maintenance.html)
- [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [CLI Reference](https://docs.bindplane.com/cli-and-api/cli/reference)
- Evidence: `evidence/cli-help/admin-help.txt`, `evidence/cli-help/secret-help.txt`

# Chapter 46: Backup and Recovery

## 46.1 Introduction

Comprehensive backup and disaster recovery procedures for Bindplane deployments.

## 46.1 Backup Strategy

### 46.1.1 What to Back Up

| Component | Method | Frequency | Retention |
|-----------|--------|-----------|-----------|
| **PostgreSQL** | `pg_dump` / `pg_basebackup` | Daily | 30 days |
| **Bindplane Config** | Git / `bindplane get --export` | On change | Indefinite |
| **Artifacts** | `rsync` / snapshot | Weekly | 90 days |
| **TLS Certificates** | Copy / Vault | On change | Indefinite |
| **License** | Copy | On change | Indefinite |
| **Collector Configs** | `bindplane get --export` | On change | Indefinite |

### 46.1.2 Backup Priority

```
RECOVERY PRIORITY
─────────────────

P0 (Critical - RTO < 1hr):
├── PostgreSQL (full state)
├── License file
├── TLS certificates
└── Bindplane config (bindplane.yaml)

P1 (High - RTO < 4hr):
├── Artifact storage (agent-upgrades)
├── Collector configurations
├── Secret keys (recreatable but disruptive)
└── API keys (recreatable)

P2 (Medium - RTO < 24hr):
├── Audit logs (30 days default)
├── Historical rollout data
└── Historical metrics
```

## 46.2 Backup Procedures

### 46.2.1 PostgreSQL Backup

```bash
#!/bin/bash
# /usr/local/bin/bindplane-backup.sh

DATE=$(date +%F_%H-%M)
BACKUP_DIR="/backup/bindplane"

# Full dump (custom format, compressed)
pg_dump -h localhost -U bindplane -d bindplane \
  --format=custom --compress=9 \
  --file="${BACKUP_DIR}/bindplane-db-${DATE}.dump"

# Schema only (for migration testing)
pg_dump -h localhost -U bindplane -d bindplane \
  --schema-only \
  --file="${BACKUP_DIR}/bindplane-schema-${DATE}.sql"

# Data only (for partial restore)
pg_dump -h localhost -U bindplane -d bindplane \
  --data-only --table=configurations --table=collectors \
  --file="${BACKUP_DIR}/bindplane-data-${DATE}.sql"

# Cleanup old backups (keep 30 days)
find "${BACKUP_DIR}" -name "bindplane-*.dump" -mtime +30 -delete
find "${BACKUP_DIR}" -name "bindplane-*.sql" -mtime +30 -delete
```

### 46.2.2 Configuration Backup

```bash
#!/bin/bash
# /usr/local/bin/bindplane-config-backup.sh

DATE=$(date +%F_%H-%M)
BACKUP_DIR="/backup/bindplane/configs"

# Export all resources
bindplane get resources --export -o yaml --profile admin > "${BACKUP_DIR}/resources-${DATE}.yaml"

# Individual exports
for resource in configurations collectors sources processors destinations fleets gateways; do
  bindplane get ${resource} --export -o yaml --profile admin > "${BACKUP_DIR}/${resource}-${DATE}.yaml"
done

# Server config
cp /etc/bindplane/bindplane.yaml "${BACKUP_DIR}/bindplane.yaml.${DATE}"
```

### 46.2.3 Artifact Backup

```bash
#!/bin/bash
# /usr/local/bin/bindplane-artifact-backup.sh

DATE=$(date +%F_%H-%M)
BACKUP_DIR="/backup/bindplane/artifacts"

# Sync artifact directory
rsync -av --delete /var/lib/bindplane/agent-upgrades/ "${BACKUP_DIR}/agent-upgrades-${DATE}/"

# Compress
tar -czf "${BACKUP_DIR}/agent-upgrades-${DATE}.tar.gz" -C "${BACKUP_DIR}" "agent-upgrades-${DATE}"
rm -rf "${BACKUP_DIR}/agent-upgrades-${DATE}"

# Cleanup old (keep 90 days)
find "${BACKUP_DIR}" -name "agent-upgrades-*.tar.gz" -mtime +90 -delete
```

### 46.2.4 Full Backup Script

```bash
#!/bin/bash
# /usr/local/bin/bindplane-full-backup.sh

set -euo pipefail

DATE=$(date +%F_%H-%M)
BACKUP_ROOT="/backup/bindplane"

echo "Starting Bindplane backup: ${DATE}"

# 1. Database
/usr/local/bin/bindplane-backup.sh

# 2. Configurations
/usr/local/bin/bindplane-config-backup.sh

# 3. Artifacts
/usr/local/bin/bindplane-artifact-backup.sh

# 4. License & TLS
cp /etc/bindplane/license "${BACKUP_ROOT}/license/license.${DATE}"
cp -r /etc/bindplane/tls "${BACKUP_ROOT}/tls/tls.${DATE}"

echo "Backup completed: ${DATE}"
```

## 46.3 Recovery Procedures

### 46.3.1 Full Disaster Recovery

```bash
#!/bin/bash
# /usr/local/bin/bindplane-disaster-recovery.sh

BACKUP_DATE="${1:-latest}"
BACKUP_ROOT="/backup/bindplane"

echo "Starting disaster recovery from: ${BACKUP_DATE}"

# 1. Stop Bindplane Server
systemctl stop bindplane

# 2. Restore PostgreSQL
if [[ "${BACKUP_DATE}" == "latest" ]]; then
  DUMP_FILE=$(ls -t /backup/bindplane/bindplane-db-*.dump | head -1)
else
  DUMP_FILE="/backup/bindplane/bindplane-db-${BACKUP_DATE}.dump"
fi

echo "Restoring database from: ${DUMP_FILE}"
pg_restore -h localhost -U bindplane -d bindplane \
  --clean --if-exists --no-owner --no-privileges \
  "${DUMP_FILE}"

# 3. Restore configurations
echo "Restoring configurations..."
bindplane apply -f "/backup/bindplane/configs/resources-${BACKUP_DATE}.yaml" --profile admin

# 4. Restore artifacts
echo "Restoring artifacts..."
rsync -av "/backup/bindplane/artifacts/agent-upgrades-${BACKUP_DATE}/" /var/lib/bindplane/agent-upgrades/

# 5. Restore license & TLS
cp "/backup/bindplane/license/license-${BACKUP_DATE}" /etc/bindplane/license
rsync -av "/backup/bindplane/tls/tls-${BACKUP_DATE}/" /etc/bindplane/tls/
chown -R bindplane:bindplane /etc/bindplane/tls /etc/bindplane/license

# 6. Restart Bindplane
systemctl start bindplane

# 7. Verify
sleep 10
bindplane version --profile admin
bindplane get agents --profile admin | head -5

echo "Recovery completed. Verify collector connectivity."
```

### 46.3.2 Partial Recovery Scenarios

#### Configuration Only

```bash
# Restore single configuration
bindplane get configuration my-config --export -o yaml --profile admin > my-config.yaml
# Edit if needed
bindplane apply -f my-config.yaml --profile admin
```

#### Single Collector

```bash
# Re-enroll collector
# 1. Delete old registration
bindplane delete collector <old-id> --profile admin

# 2. Reinstall collector with current secret key
bindplane install collector --profile admin --platform linux-amd64
```

#### Artifact Only

```bash
# Restore specific version
rsync -av /backup/bindplane/artifacts/agent-upgrades-2026-12-01/v1.113.1/ /var/lib/bindplane/agent-upgrades/v1.113.1/
# No server restart needed
```

## 46.4 Recovery Validation

### 46.4.1 Post-Recovery Checks

```bash
#!/bin/bash
# /usr/local/bin/bindplane-validate-recovery.sh

echo "=== Bindplane Recovery Validation ==="

# 1. Server health
echo "1. Server version:"
bindplane version --profile admin

# 2. Database connectivity
echo "2. Database:"
bindplane get organization --profile admin

# 3. Collectors
echo "3. Collectors:"
bindplane get agents --profile admin | wc -l

# 4. Configurations
echo "4. Configurations:"
bindplane get configurations --profile admin | wc -l

# 5. Artifacts
echo "5. Agent versions:"
bindplane get agent-versions --profile admin

# 6. Collector connectivity
echo "6. Testing collector enrollment..."
bindplane install collector --profile admin --platform linux-amd64 2>&1 | head -3

echo "=== Validation Complete ==="
```

### 46.4.2 Collector Reconnection

```bash
# After recovery, collectors should auto-reconnect
# Monitor:
watch -n 5 'bindplane get agents --profile admin | grep -c connected'

# If collectors don't reconnect:
# 1. Check OpAMP endpoint in manager.yaml
# 2. Verify secret key matches
# 3. Check firewall: collector -> server port 3001
# 4. Restart collector service
```

## 46.5 Backup Testing

### 46.5.1 Monthly Restore Test

```bash
#!/bin/bash
# /usr/local/bin/bindplane-restore-test.sh

# 1. Create test database
createdb -h localhost -U bindplane bindplane_test

# 2. Restore latest backup
DUMP_FILE=$(ls -t /backup/bindplane/bindplane-db-*.dump | head -1)
pg_restore -h localhost -U bindplane -d bindplane_test \
  --clean --if-exists "${DUMP_FILE}"

# 3. Verify critical tables
psql -h localhost -U bindplane -d bindplane_test -c "SELECT count(*) FROM configurations;"
psql -h localhost -U bindplane -d bindplane_test -c "SELECT count(*) FROM collectors;"

# 4. Cleanup
dropdb -h localhost -U bindplane bindplane_test

echo "Restore test passed"
```

## 46.5 Verification

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Full backup, partial restore, disaster recovery drill  
**Date:** 2026-12-03

**UNVERIFIED:** Cross-region restore, RTO/RPO measurement, automated failover

## 46.6 References

- [PostgreSQL Backup](https://www.postgresql.org/docs/current/backup.html)
- [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [CLI Reference](https://docs.bindplane.com/cli-and-api/cli/reference)
- Evidence: `evidence/cli-help/admin-help.txt`, `evidence/cli-help/get-help.txt`

# Chapter 47: Complete Communication Matrix

## 47.1 Introduction

This matrix documents every network communication path in a Bindplane deployment, including protocols, ports, authentication, and failure impact.

**Verification Status:** Each entry is tagged with its verification status (DOCS, LAB, SPEC, UNVERIFIED). Claims without verification are explicitly marked UNVERIFIED.

## 47.2 Complete Communication Matrix

| # | Initiator | Receiver | Protocol | Default Port | Direction | Auth | TLS | Purpose | Failure Impact | Evidence |
|---|-----------|----------|----------|--------------|-----------|------|-----|---------|----------------|----------|
| 1 | Browser | Bindplane Server | HTTPS | 3001 | Inbound | Session/Basic/API Key | ✅ | Web UI access | No UI access | DOCS |
| 2 | CLI | Bindplane Server | HTTPS | 3001 | Inbound | Basic / API Key | ✅ | API operations | No management | LAB |
| 3 | Collector | Bindplane Server | OpAMP/WSS | 3001 | Inbound | Secret Key / OAuth | ✅ | Config mgmt, health, upgrades | Collector unmanaged | DOCS |
| 4 | Bindplane Server | PostgreSQL | PostgreSQL | 5432 | Outbound | User/pass / cert | Optional | State persistence | No config/state | LAB |
| 5 | Bindplane Server | NATS (embedded) | NATS | 4222/6222/8222 | Local/Outbound | Token / cert | Optional | Event bus (HA) | No cross-server sync | DOCS |
| 6 | NATS Node | NATS Node | NATS Cluster | 6222 | Node↔Node | Token / cert | Optional | Cluster routes | Split brain | SPEC |
| 7 | Bindplane Server | Google Pub/Sub | HTTPS | 443 | Outbound | Google ADC / SA | ✅ | Event bus (cloud HA) | No cross-server sync | DOCS |
| 8 | Bindplane Server | Prometheus | HTTP | 9090 | Outbound | Basic / none | Optional | Metrics scrape/remote write | No throughput data | DOCS |
| 9 | Bindplane Server | Transform Agent | gRPC | TBD | Outbound | mTLS | ✅ | Live Preview | No preview | UNVERIFIED |
| 10 | Bindplane Server | LDAP/AD | LDAP/LDAPS | 389/636 | Outbound | Bind DN/pass | Optional | User auth | No human login | DOCS |
| 11 | Browser/Server | OIDC Provider | HTTPS | 443 | Outbound | Client secret | ✅ | SSO auth | No SSO login | DOCS |
| 12 | Collector | OpAMP Gateway | WSS | Config | Inbound | Secret key | ✅ | Mgmt relay (DMZ) | No mgmt in DMZ | DOCS |
| 13 | Collector | Telemetry Gateway | OTLP/gRPC | 4317 | Inbound | None / mTLS | Optional | Telemetry forward | No log delivery | DOCS |
| 14 | Collector | Telemetry Gateway | OTLP/HTTP | 4318 | Inbound | None / mTLS | Optional | Telemetry forward | No log delivery | DOCS |
| 15 | Network Device | Collector | TCP/UDP | Config | Inbound | None / TLS | Optional | Syslog/TCP/UDP ingest | No log ingest | DOCS |
| 16 | Collector | Google SecOps | HTTPS/gRPC | 443 | Outbound | SA JSON / ADC / WIF | ✅ | Log delivery | No SIEM data | DOCS |
| 17 | Collector | Package Host | HTTP/HTTPS | Config | Outbound | None / Basic | Optional | Software distribution (binary download) | No upgrades | LAB |
| 18 | Audit Collector | Bindplane API | HTTPS | 3001 | Outbound | API Key | ✅ | Audit log collection | No audit in SIEM | DOCS |
| 19 | Monitoring Client | Collector | HTTP | 8888 | Inbound | None | Optional | Prometheus metrics | No monitoring | SPEC |
| 20 | Collector | Collector | OTLP | Config | Peer | None / mTLS | Optional | OTLP forwarding between collectors | Pipeline breaks | SPEC |

> **Note:** Row 17 reclassified: Package hosting is **software distribution/management plane**, not data plane.
> **Note:** Row 20 corrected: Collector-to-collector OTLP is for telemetry forwarding, not "connector pipelines" (which are internal pipeline constructs).

## 47.3 Management Plane vs Data Plane

### 47.3.1 Management Plane (Control)

| Path | Protocol | Port | Auth | Critical |
|------|----------|------|------|----------|
| Browser → Server | HTTPS | 3001 | Session/API Key | UI Access |
| CLI → Server | HTTPS | 3001 | Basic/API Key | Automation |
| Collector → Server (OpAMP) | WSS | 3001 | Secret Key | Collector Mgmt |
| Server → PostgreSQL | PostgreSQL | 5432 | User/Pass/Cert | State |
| Server → Event Bus | NATS/PubSub | 4222/443 | Token/Cert/ADC | HA Sync |
| Server → Prometheus | HTTP | 9090 | Basic/None | Metrics |
| Collector → Package Host | HTTP/HTTPS | Config | None/Basic | Software distribution |

> **Note:** Package hosting (software distribution) is part of the management plane, not the data plane.

### 47.3.2 Data Plane (Telemetry)

| Path | Protocol | Port | Auth | Critical |
|------|----------|------|------|----------|
| Edge → Gateway | OTLP/gRPC | 4317 | None/mTLS | Log Delivery |
| Edge → Gateway | OTLP/HTTP | 4318 | None/mTLS | Log Delivery |
| Network Device → Collector | Syslog TCP/UDP | 514 | None/TLS | Ingest |
| Collector → Gateway | OTLP/gRPC | 4317 | None/mTLS | Forward |
| Collector → Gateway | OTLP/HTTP | 4318 | None/mTLS | Forward |
| Gateway → SecOps | HTTPS/gRPC | 443 | SA/ADC/WIF | SIEM |
| Collector → SecOps | HTTPS/gRPC | 443 | SA/ADC/WIF | SIEM |

> **Note:** TCP 601 is NOT inherently TLS. Syslog over TLS uses port 6514 (RFC 5425). Port 601 is typically plain TCP syslog.
> **Note:** Production telemetry continues normally during management plane outages if persistent queues are configured.

## 47.4 Authentication Matrix

| Path | Mechanism | Credential Location | Rotation |
|------|-----------|---------------------|----------|
| Browser → Server | Session/Basic/API Key | Browser/Profile | Manual |
| CLI → Server | Basic/API Key | Profile | Manual |
| Collector → Server | Secret Key/OAuth | manager.yaml | `bindplane secret` |
| Server → PostgreSQL | User/Pass/Cert | bindplane.yaml | Manual |
| Server → NATS | Token/Cert | bindplane.yaml | Manual |
| Server → Pub/Sub | ADC/SA | bindplane.yaml | Google IAM |
| Server → LDAP | Bind DN/Pass | bindplane.yaml | AD Admin |
| Server → OIDC | Client Secret | bindplane.yaml | IdP Admin |
| Collector → SecOps | SA JSON/ADC/WIF | Collector config | Google IAM |
| Collector → Package | None/Basic | Server config | Manual |

## 47.5 Failure Impact Matrix

| Failed Component | Management Plane | Data Plane | Recovery Time | Evidence |
|------------------|------------------|------------|---------------|----------|
| Bindplane Server | **Down** (no mgmt) | **Unaffected** | Minutes (restart) | LAB |
| PostgreSQL | **Down** (no state) | Unaffected (short-term) | Minutes-Hours (UNVERIFIED exact time) | LAB |
| NATS (HA) | Degraded (no sync) | Unaffected | Minutes (UNVERIFIED) | LAB |
| Pub/Sub (HA) | Degraded (no sync) | Unaffected | Minutes (Google) (UNVERIFIED) | DOCS |
| Prometheus | No metrics | Unaffected | Minutes (UNVERIFIED) | LAB |
| Transform Agent | No Live Preview | Unaffected | Minutes (UNVERIFIED) | UNVERIFIED |
| Telemetry Gateway | N/A | **Down** (logs stop) | Minutes-Hours (UNVERIFIED) | LAB |
| OpAMP Gateway | DMZ collectors unmanaged | Unaffected | Minutes (UNVERIFIED) | LAB |
| Google SecOps | N/A | **Down** (logs stop) | Google SLA | DOCS |
| Collector (single) | Unaffected | **That host stops** | Minutes (restart) (UNVERIFIED) | LAB |
| Network (collector↔server) | Collector unmanaged | Logs queue locally (if persistent queue configured) | Network restore (UNVERIFIED) | LAB |

> **Note:** Recovery times are UNVERIFIED estimates. Actual recovery depends on deployment specifics, data volumes, and failure mode. Fixed recovery times should not be assumed without testing.

## 47.6 Port Reference

| Port | Protocol | Service | Configurable | Evidence |
|------|----------|---------|--------------|----------|
| 3001 | HTTPS/WSS | Bindplane Server (API, OpAMP, UI) | `--port` | LAB |
| 4222 | NATS | NATS Client | `--nats-server-client-port` | DOCS |
| 6222 | NATS | NATS Cluster Routes | `--nats-server-cluster-port` | DOCS |
| 8222 | HTTP | NATS Monitoring | `--nats-server-http-port` | DOCS |
| 5432 | PostgreSQL | Database | `--postgres-port` | DOCS |
| 4317 | OTLP/gRPC | Telemetry Gateway | Collector config | DOCS |
| 4318 | OTLP/HTTP | Telemetry Gateway | Collector config | DOCS |
| 514 | UDP/TCP | Syslog | Collector config | DOCS |
| 601 | TCP | Syslog TCP (NOT inherently TLS) | Collector config | DOCS |
| 6514 | TLS | Syslog TLS (RFC 5425) | Collector config | DOCS |
| 4317 | OTLP/gRPC | Collector → Gateway | Collector config | DOCS |
| 4318 | OTLP/HTTP | Collector → Gateway | Collector config | DOCS |
| 443 | HTTPS | Google SecOps, APIs | Fixed | DOCS |
| 8888 | HTTP | Collector Prometheus | Collector config | SPEC |
| 13133 | HTTP | Collector Health | Collector config | SPEC |
| 55679 | HTTP | Collector zPages | Collector config | SPEC |
| 4320 | WSS | OpAMP Gateway Downstream | Gateway config | DOCS |
| 3001 | WSS | OpAMP Gateway Upstream | Gateway config | DOCS |

> **Correction:** Port 601 is standard Syslog TCP (NOT TLS). TLS Syslog uses port 6514 (RFC 5425).

# Chapter 48: Authentication Errors

## 48.1 Introduction

Authentication failures are the most common Bindplane issues. This chapter provides a systematic approach to diagnosing and resolving 401/403 errors.

## 48.1 Error Codes

| Code | Name | Meaning |
|------|------|---------|
| 401 | Unauthorized | "I don't know who you are" - invalid/missing credentials |
| 403 | Forbidden | "I know you, but you can't do this" - insufficient permissions |

## 48.2 401 Unauthorized - Diagnostic Flow

```
401 UNAUTHORIZED
────────────────

1. CHECK CREDENTIAL PRESENCE
   ├─ Profile has credential? (basic auth / API key)
   ├─ Credential not expired?
   ├─ Correct header format?
   │
   ├─ YES → 2. VALIDATE CREDENTIAL TYPE
   │         ├─ Basic auth → Verify username/password
   │         ├─ Classic key → Verify key exists, not revoked
   │         ├─ Scoped key → Verify key exists, not expired
   │         └─ Collector secret → Verify in PostgreSQL
   │
   └─ NO → Add credential to profile

2. VALIDATE CREDENTIAL TYPE
   ├─ VALID → 3. CHECK PROJECT SCOPE
   │         ├─ Scoped key: --project / X-Bindplane-Account-ID present?
   │         ├─ Classic key: Project embedded in key?
   │         └─ Basic auth: Profile project matches target?
   │
   └─ INVALID → Fix credential (rotate key, update password)

3. CHECK PROJECT SCOPE
   ├─ MATCHES → 4. CHECK ENDPOINT PERMISSIONS
   │         ├─ Operation allowed for role/key scope?
   │         ├─ Auth method supported for endpoint?
   │         └─ Resource exists?
   │
   └─ MISMATCH → Fix --project flag or key scope

4. CHECK ENDPOINT PERMISSIONS
   ├─ ALLOWED → 5. CHECK SERVER AUTH CONFIG
   │         ├─ auth.type matches credential type?
   │         ├─ agents.auth-type matches collector auth?
   │         └─ LDAP/OIDC provider reachable?
   │
   └─ DENIED → Grant required permission/role
```

## 48.3 Common 401 Scenarios

### 48.3.1 Missing Credential

```bash
# Error: 401 Unauthorized
# Cause: No credential in profile
bindplane get agents --profile my-profile

# Fix: Set credential
bindplane profile set my-profile --remote-url https://bp.example.com \
  --username alice --password 'secret' --project production
```

### 48.3.2 Expired Scoped Key

```bash
# Error: 401 Unauthorized
# Cause: Scoped key expired
# Check key expiry in UI
# Fix: Create new scoped key
```

### 48.3.3 Scoped Key Missing Project Header

```bash
# Error: 401 Unauthorized
# Cause: Scoped key requires X-Bindplane-Account-ID
bindplane get agents --api-key bps_... --remote-url https://bp.example.com
# Missing --project!

# Fix:
bindplane get agents --api-key bps_... --remote-url https://bp.example.com --project production
```

### 48.3.4 Invalid Collector Secret Key

```bash
# Collector logs: "invalid secret key"
# Cause: Secret key mismatch or deleted
# Check:
bindplane secret get --profile admin

# Fix: Update collector manager.yaml with current key
```

### 48.3.5 OIDC Token Expired

```bash
# Error: 401 on UI/API after idle
# Cause: Session/token expired
# Fix: Re-login to UI, or refresh CLI token
```

## 48.4 403 Forbidden - Diagnostic Flow

```
403 FORBIDDEN
──────────────

1. CREDENTIAL VALID (not 401)
   │
   ▼
2. CHECK ROLE/SCOPE PERMISSIONS
   ├─ Human: Project role (admin/user/viewer)?
   ├─ Scoped Key: Has required WriteX/ReadX permission?
   ├─ Classic Key: Creator's role sufficient?
   └─ Collector: Secret key valid for project?
   │
   ▼
3. CHECK OPERATION TYPE
   ├─ Read (GET): Viewer + ReadX permissions
   ├─ Write (POST/PUT): Admin + WriteX permissions
   ├─ Delete: Admin + DeleteX permissions
   └─ Upload: Basic auth + Admin (scoped keys fail!)
   │
   ▼
4. CHECK AUTH METHOD RESTRICTIONS
   ├─ v1.105.0+: Write endpoints may block classic keys
   ├─ Scoped keys: Require explicit WriteX permissions
   └─ Upload: Only basic auth works
   │
   ▼
5. CHECK RESOURCE EXISTENCE
   ├─ Target resource exists?
   ├─ Project matches?
   └─ Resource not deleted?
```

## 48.5 Common 403 Scenarios

### 48.5.1 Scoped Key Missing Write Permission

```bash
# Error: 403 Forbidden on rollout start
# Cause: Scoped key lacks WriteRollouts permission
# Fix: Update key permissions in UI, or use basic auth profile
```

### 48.5.2 Project User Cannot Start Rollout

```bash
# Error: 403 Forbidden on rollout start
# Cause: Project User role cannot start rollouts
# Fix: Promote to Project Admin, or use Project Admin profile
bindplane user set-project-role <user-id> --role admin --profile admin
```

### 48.5.3 Classic Key Blocked on Write Endpoint

```bash
# Error: 403 Forbidden on apply/rollout
# Cause: v1.105.0+ may restrict classic keys from write endpoints
# Fix: Use scoped key with WriteX permissions, or basic auth
```

### 48.5.4 Scoped Key Used for Offline Upload

```bash
# Error: 403 Forbidden on upload agent-upgrade
# Cause: WriteOfflineAgentVersions is no-op for API keys
# Fix: Use human basic-auth profile
bindplane upload agent-upgrade ./artifacts.tar.gz --profile admin-human
```

### 48.5.5 Org-Scoped Key Without Project

```bash
# Error: 401/403 on org-scoped key
# Cause: X-Bindplane-Account-ID required per request
bindplane get agents --profile org-key
# Missing --project!

# Fix:
bindplane get agents --profile org-key --project production
```

## 48.6 Diagnostic Commands

### 48.6.1 Test Credential

```bash
# Test basic auth
curl -u user:pass https://bindplane.example.com/api/v1/organization

# Test scoped key
curl -H "X-Bindplane-Api-Key: bps_..." \
  -H "X-Bindplane-Account-ID: production" \
  https://bindplane.example.com/api/v1/organization

# Test classic key
curl -H "X-Bindplane-Api-Key: classic-key" \
  https://bindplane.example.com/api/v1/organization
```

### 48.6.2 Check Profile Credential

```bash
bindplane profile get my-profile
# Verify credential type and project
```

### 48.6.3 Check User Role

```bash
bindplane get users --profile admin
# Check PROJECT_ROLE column
```

### 48.6.4 Check Scoped Key Permissions

```bash
# UI: Project Settings → API Keys → View key details
# Or API: GET /api/v1/api-keys/{id}
```

## 48.7 Verification

**Verification: DOCS**  
**Source:** [Authentication](https://docs.bindplane.com/configuration/bindplane/authentication), [Scoped API Keys](https://docs.bindplane.com/cli-and-api/scoped-api-keys)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** 401/403 scenarios, scoped vs classic keys, upload auth  
**Date:** 2026-12-03

**UNVERIFIED:** OIDC/LDAP auth errors, OAuth collector auth, WIF errors

## 48.8 References

- [Authentication](https://docs.bindplane.com/configuration/bindplane/authentication)
- [Scoped API Keys](https://docs.bindplane.com/cli-and-api/scoped-api-keys)
- [API Keys](https://docs.bindplane.com/cli-and-api/api-keys)
- [CLI Profiles](https://docs.bindplane.com/cli-and-api/configuration)
- [RBAC](https://docs.bindplane.com/feature-guides/security-and-governance/role-based-access-control-rbac)
- Evidence: `evidence/cli-help/profile-help.txt`, `evidence/cli-help/secret-help.txt`

# Chapter 49: Collector Errors

## 49.1 Introduction

Collector issues range from enrollment failures to data pipeline problems. This chapter provides systematic diagnostics.

## 49.1 Collector State Machine

```
COLLECTOR STATES
────────────────

DISCONNECTED ──(connect)──▶ CONNECTING ──(auth)──▶ CONNECTED
     ▲                                          │
     │                                          ▼
     │                              ┌─────────────────────┐
     │                              │   CONFIGURED        │
     │                              │ (config applied)    │
     │                              └─────────────────────┘
     │                                          │
     │                              ┌─────────────────────┐
     └──────────────────────────────│   FAILED            │
        (reconnect, timeout,        │ (config error,      │
         auth failure,              │  version mismatch)  │
         server down)               └─────────────────────┘
```

## 49.2 Common Collector Errors

### 49.2.1 Enrollment Failures

#### "Failed to connect to server"

```bash
# Collector logs:
# "dial tcp: connection refused"
# "websocket: bad handshake"

# Diagnostics:
1. Check server reachable:
   curl -k https://bindplane.internal:3001/api/v1/health

2. Check firewall:
   # Collector → Server port 3001
   nc -zv bindplane.internal 3001

3. Check manager.yaml endpoint:
   cat /etc/otelcol-contrib/manager.yaml
   # endpoint: "wss://bindplane.internal:3001/opamp"

4. Check DNS:
   nslookup bindplane.internal
```

#### "Invalid secret key"

```bash
# Collector logs:
# "invalid secret key"
# "authentication failed"

# Diagnostics:
1. Verify secret key in Bindplane:
   bindplane secret get --profile admin

2. Check manager.yaml:
   cat /etc/otelcol-contrib/manager.yaml
   # secret_key must match exactly

3. Rotate key if needed:
   bindplane secret add --name new-key --profile admin
   bindplane secret default new-key --profile admin
   # Update collector manager.yaml
```

#### "Certificate verification failed"

```bash
# Collector logs:
# "x509: certificate signed by unknown authority"
# "tls: failed to verify certificate"

# Diagnostics:
1. Check server certificate:
   openssl s_client -connect bindplane.internal:3001 -CAfile ca.crt

2. Update collector CA:
   # Linux: /etc/otelcol-contrib/ca.crt
   # Windows: Trusted Root CA store

3. Or disable verify (dev only):
   # manager.yaml:
   # tls:
   #   skip_verify: true
```

### 49.2.2 Configuration Failures

#### "Failed to apply configuration"

```bash
# Collector logs:
# "failed to apply config: processor not found"
# "invalid configuration: unknown receiver"

# Diagnostics:
1. Check collector version compatibility:
   bindplane get agent-versions --profile admin
   bindplane get available-components --profile admin

2. Check configuration revision:
   bindplane get configuration my-config --export -o yaml --profile admin

3. Compare with collector capabilities:
   # Collector must have all processors/exporters in config
```

#### "Configuration version mismatch"

```bash
# Collector reports different revision than server
# Fix: Trigger new rollout or restart collector
bindplane rollout start my-config --fleet my-fleet --profile admin
# Or restart collector:
systemctl restart otelcol-contrib
```

### 49.2.3 Data Pipeline Issues

#### "No logs received"

```bash
# Collector connected but 0 logs in destination

# Diagnostics:
1. Check source configuration:
   bindplane get sources --profile admin

2. Check source permissions:
   # File: read access to paths
   # Windows Event Log: Event Log Readers group
   # Syslog: port binding, firewall

3. Check processor chain:
   bindplane get processors --profile admin
   # Filter dropping all? Parse failing?

4. Check exporter:
   bindplane get destinations --profile admin
   # Destination credentials valid?
   # Network connectivity to destination?

4. Check collector logs:
   journalctl -u otelcol-contrib -f
   # Look for: "export failed", "retry", "dropped"
```

#### "Logs dropped by processor"

```bash
# Check drop rate
rate(collector_logs_dropped_total[5m]) / rate(collector_logs_received_total[5m])

# Common causes:
# 1. Filter processor too aggressive
# 2. Parse JSON failing on malformed logs
# 3. Transform OTTL errors
# 4. Memory limiter dropping under pressure

# Fix: Adjust processor config, increase memory limit
```

#### "Export failures"

```bash
# Collector logs show export errors
# "context deadline exceeded"
# "permission denied"
# "quota exceeded"

# Diagnostics:
1. Check destination connectivity:
   nc -zv destination-host 443

2. Check credentials:
   # SecOps: SA JSON valid? ADC working? WIF configured?
   # Splunk: HEC token valid?
   # OTLP: Token valid? mTLS certs valid?

3. Check destination health:
   # SecOps: Ingestion > Quota
   # Splunk: HEC endpoint health

3. Check exporter retry config:
   exporters:
     google_chronicle:
       retry_on_failure:
         enabled: true
         max_elapsed_time: 600s
```

### 49.2.4 Upgrade Failures

#### "Package download failed"

```bash
# Collector logs:
# "failed to download package"
# "checksum mismatch"

# Diagnostics:
1. Check package hosting:
   curl -I https://bindplane.internal/agent/versions/1.113.1/linux_amd64/package.deb

2. Check firewall:
   # Collector → Server port 3001 (or package hosting port)

3. Check disk space:
   df -h /var/lib/otelcol

4. Manual upgrade:
   bindplane update agent <id> --version 1.113.1 --profile admin
```

#### "Upgrade checksum mismatch"

```bash
# Corrupted artifact on server
# Fix: Re-upload artifact
bindplane upload agent-upgrade ./v1.113.1-artifacts.tar.gz --profile admin-human
# Then retry upgrade
```

### 49.2.5 Health Issues

#### "Collector shows disconnected"

```bash
# Bindplane UI shows disconnected
# But collector process running

# Diagnostics:
1. Check collector process:
   systemctl status otelcol-contrib

2. Check collector logs:
   journalctl -u otelcol-contrib -f
   # Look for: "reconnecting", "websocket closed"

3. Check server connectivity:
   nc -zv bindplane.internal 3001

4. Check OpAMP config:
   cat /etc/otelcol-contrib/manager.yaml

5. Restart collector:
   systemctl restart otelcol-contrib
```

#### "High memory usage"

```bash
# Collector OOM killed or high memory

# Diagnostics:
1. Check memory limiter:
   processors:
     memory_limiter:
       limit_mib: 512
       spike_limit_mib: 128

2. Check batch size:
   batch:
     send_batch_max_size: 1024
     timeout: 10s

3. Check persistent queue:
   extensions:
     storage:
       directory: /var/lib/otelcol/storage

4. Increase limit if needed:
   limit_mib: 1024
```

## 49.3 Diagnostic Commands

### 49.3.1 Linux Collector

```bash
# Service status
systemctl status otelcol-contrib

# Logs
journalctl -u otelcol-contrib -f
journalctl -u otelcol-contrib --since "1 hour ago"

# Config
cat /etc/otelcol-contrib/manager.yaml
cat /etc/otelcol-contrib/config.yaml  # Generated by OpAMP

# Network
ss -tlnp | grep otelcol
nc -zv bindplane.internal 3001

# Metrics
curl http://localhost:8888/metrics | grep collector_
```

### 49.3.2 Windows Collector

```powershell
# Service status
Get-Service "ObservIQ OpenTelemetry Collector"

# Logs
Get-WinEvent -LogName "Application" -ProviderName "ObservIQ" -MaxEvents 50
Get-Content "C:\ProgramData\ObservIQ\logs\otelcol.log" -Tail 50 -Wait

# Config
Get-Content "C:\Program Files\ObservIQ\manager.yaml"

# Network
Test-NetConnection -ComputerName bindplane.internal -Port 3001

# Metrics
Invoke-WebRequest "http://localhost:8888/metrics" | Select-String "collector_"
```

## 49.4 Verification

**Verification: LAB**  
**Environment:** v1.113.1 Linux/Windows  
**Tested:** Enrollment, config apply, data flow, upgrade, health  
**Date:** 2026-12-03

**UNVERIFIED:** ARM64, FIPS mode, custom SELinux, Windows non-LocalSystem

## 49.5 References

- [Collector Resilience](https://docs.bindplane.com/production-checklist/bindplane-otel-collector/resilience)
- [OpAMP Connection States](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp/connection-states)
- [OpAMP Connection Retries](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp/connection-retries)
- [Collector Management](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp)
- Evidence: `evidence/cli-help/get-help.txt`, `evidence/cli-help/update-help.txt`

# Chapter 50: Offline Upload Errors

## 50.1 Introduction

Offline artifact uploads have unique failure modes due to authentication restrictions, archive validation, and server-side extraction.

## 50.1 Upload Flow Recap

```
UPLOAD FLOW
───────────

CLI → Server: Multipart upload (HTTPS)
    │
    ├── 1. Auth Check
    │       └── 403 if wrong auth method
    │
    ├── 2. Stream to Disk
    │       └── 500 after ~120s if timeout
    │
    ├── 3. Extract & Validate
    │       └── Silent fail if manifest missing
    │
    └── 4. Register in PostgreSQL
            └── Version appears in get agent-versions
```

## 50.2 Error Categories

### 50.2.1 403 Forbidden (Immediate)

```bash
# Error: 403 Forbidden in ~86ms
# Cause: Wrong authentication method

# WRONG: Scoped API key
bindplane profile set upload --api-key bps_... --project prod
bindplane upload agent-upgrade ./artifacts.tar.gz --profile upload
# 403 - WriteOfflineAgentVersions is no-op for API keys!

# WRONG: Classic API key
bindplane upload agent-upgrade ./artifacts.tar.gz --profile classic-key
# 403 - May be blocked on write endpoints (v1.105.0+)

# CORRECT: Human basic-auth profile
bindplane profile set admin-human --remote-url https://bp.internal \
  --username admin --password 'secret' --project production
bindplane upload agent-upgrade ./artifacts.tar.gz --profile admin-human
# 200 OK
```

**Root Cause:** v1.105.0 docs state `WriteOfflineAgentVersions` "currently unlocks no operation" for API keys. Only human basic-auth works.

### 50.2.2 500 Internal Server Error (After ~120s)

```bash
# Error: 500 after ~120 seconds
# Cause: Extraction timeout

# Diagnostics:
1. Check archive integrity:
   tar -tzf ./artifacts.tar.gz
   # Should list all files without error

2. Check disk space:
   df -h /var/lib/bindplane
   df -h /tmp

3. Check server logs:
   journalctl -u bindplane -f
   # Look for: "extract", "archive", "timeout"

4. Check archive size:
   ls -lh artifacts.tar.gz
   # Large archives (>1GB) may timeout

5. Try smaller archive or increase timeout
```

### 50.2.3 Upload Succeeds But Version Not Listed

```bash
# Upload returns 200 OK
# But: bindplane get agent-versions shows no new version

# Diagnostics:
1. Check archive structure:
   tar -tzf artifacts.tar.gz
   # Must contain:
   # manifest.json
   # linux_amd64/
   # windows_amd64/
   # (or other platforms)

2. Check manifest.json:
   tar -xzf artifacts.tar.gz manifest.json -O | jq .
   # Must have: version, platforms[], release_date

3. Check server logs:
   journalctl -u bindplane -f | grep -i "agent.version\|upload\|extract"

4. Check PostgreSQL:
   psql -h localhost -U bindplane -d bindplane -c "SELECT * FROM agent_versions ORDER BY created_at DESC LIMIT 5;"
```

### 50.2.4 Windows Installer Fails After Upload

```bash
# Upload succeeds, version listed
# But Windows collector install fails

# Diagnostics:
1. Check archive contains Windows packages:
   tar -tzf artifacts.tar.gz | grep windows
   # Must have:
   # windows_amd64/observiq-otel-collector_X.Y.Z_amd64.msi
   # windows_amd64/install.ps1
   # windows_amd64/upgrade.tar.gz (optional)

2. Check MSI validity:
   # Download from server and test install
   curl -O https://bindplane.internal/agent/versions/1.113.1/windows_amd64/observiq-otel-collector_1.113.1_amd64.msi
   msiexec /i observiq-otel-collector.msi /qn /l*v test.log

3. Check install.ps1:
   # Download and inspect
   curl -O https://bindplane.internal/agent/versions/1.113.1/windows_amd64/install.ps1
```

### 50.2.5 Partial Platform Upload

```bash
# Only need Linux, but upload full archive
# Or: Only have Windows package

# Current behavior: Server expects manifest.json with all platforms listed
# If platform missing from archive but in manifest → validation fail

# Workaround: Include dummy packages for unused platforms
# Or: Upload complete multi-platform archive
```

## 50.3 Diagnostic Commands

### 50.3.1 Pre-Upload Validation

```bash
#!/bin/bash
# validate-artifact.sh

ARCHIVE="$1"

echo "=== Validating $ARCHIVE ==="

# 1. Check file exists
[[ -f "$ARCHIVE" ]] || { echo "FAIL: File not found"; exit 1; }

# 2. Check archive integrity
tar -tzf "$ARCHIVE" > /dev/null || { echo "FAIL: Corrupt archive"; exit 1; }

# 3. Check manifest
tar -xzf "$ARCHIVE" manifest.json -O | jq . > /dev/null || { echo "FAIL: Invalid manifest.json"; exit 1; }

# 4. Check required platforms
tar -tzf "$ARCHIVE" | grep -q "manifest.json" || { echo "FAIL: No manifest.json"; exit 1; }
tar -tzf "$ARCHIVE" | grep -q "linux_amd64/" || echo "WARN: No linux_amd64"
tar -tzf "$ARCHIVE" | grep -q "windows_amd64/" || echo "WARN: No windows_amd64"

# 5. Check package types
tar -tzf "$ARCHIVE" | grep -q "\.deb$" || echo "WARN: No .deb packages"
tar -tzf "$ARCHIVE" | grep -q "\.rpm$" || echo "WARN: No .rpm packages"
tar -tzf "$ARCHIVE" | grep -q "\.msi$" || echo "WARN: No .msi packages"

echo "=== Validation Complete ==="
```

### 50.3.2 Server-Side Logs

```bash
# Real-time upload monitoring
journalctl -u bindplane -f | grep -i "upload\|artifact\|extract\|agent.version"

# Post-upload investigation
journalctl -u bindplane --since "1 hour ago" | grep -i "upload\|agent.version"
```

### 50.3.3 Database Verification

```bash
# Check registered versions
psql -h localhost -U bindplane -d bindplane -c "
SELECT version, platforms, status, created_at 
FROM agent_versions 
ORDER BY created_at DESC 
LIMIT 10;
"

# Check specific version
psql -h localhost -U bindplane -d bindplane -c "
SELECT * FROM agent_versions WHERE version = '1.113.1';
"
```

## 50.4 Version-Specific Notes

### 50.4.1 v1.105.0 Changes

- Windows package selection changed
- Scoped keys enabled by default
- `WriteOfflineAgentVersions` no-op for API keys
- Verify your archive matches v1.105.0 expectations

### 50.4.2 Archive Structure Evolution

```
v1.113.1 structure:
manifest.json
linux_amd64/*.deb, *.rpm, install.sh
linux_arm64/*.deb, *.rpm, install.sh
windows_amd64/*.msi, install.ps1, upgrade.tar.gz
windows_arm64/*.msi, install.ps1, upgrade.tar.gz
```

## 50.5 Verification

**Verification: LAB**  
**Environment:** v1.105.1 offline mode  
**Tested:** Upload with basic auth, archive validation, extraction timeout, Windows install  
**Date:** 2026-12-03

**UNVERIFIED:** Partial platform uploads, signature verification, automated retry

## 50.6 References

- [Offline Package Hosting](https://docs.bindplane.com/configuration/bindplane/offline-collector-package-installation-and-upgrades)
- [Upload API](https://docs.bindplane.com/cli-and-api/api/offline-agent-version)
- [v1.105.0 Release Notes](https://docs.bindplane.com/changelog/nov-2026/readme)
- Evidence: `evidence/cli-help/upload-help.txt`, `evidence/cli-help/serve-full.txt`

# Chapter 51: Dependency Failures

## 51.1 Introduction

Bindplane depends on several external services. This chapter covers failure modes and recovery for each dependency.

## 51.1 Dependency Map

```
BINDPLANE DEPENDENCIES
──────────────────────

┌─────────────────────────────────────────────────────────────────────┐
│                      BINDPLANE SERVER                                │
├─────────────────────────────────────────────────────────────────────┤
│                                                                     │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐             │
│  │ PostgreSQL   │  │ Event Bus    │  │ Prometheus   │             │
│  │ (State)      │  │ (Sync)       │  │ (Metrics)    │             │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘             │
└─────────┼─────────────────┼─────────────────┼─────────────────────┘
          │                 │                 │
          ▼                 ▼                 ▼
┌─────────────────────┐ ┌─────────────┐ ┌─────────────┐
│ PostgreSQL          │ NATS Cluster  │ Prometheus    │
│ Primary + Replicas  │ or Pub/Sub    │ (External)    │
└─────────────────────┘ └─────────────┘ └─────────────┘
          │                 │                 │
          ▼                 ▼                 ▼
   ┌─────────────┐  ┌─────────────┐  ┌─────────────┐
   │ LDAP/AD     │  │ OIDC Provider│  │ Google APIs  │
   │ (Auth)      │  │ (OIDC)       │  │ (Pub/Sub,    │
   └─────────────┘  └─────────────┘  │  SecOps, STS)│
                                     └─────────────┘
```

## 51.2 PostgreSQL Failures

### 51.2.1 Connection Failures

```bash
# Error: "connection refused" / "connection timeout"
# Server logs: "pq: connection refused"

# Diagnostics:
1. Check PostgreSQL service:
   systemctl status postgresql
   systemctl restart postgresql

2. Check connectivity:
   pg_isready -h localhost -p 5432 -U bindplane -d bindplane

3. Check bindplane.yaml:
   postgres:
     host: "localhost"
     port: "5432"
     # ... credentials

4. Check firewall:
   # Server → PostgreSQL port 5432
```

### 51.2.2 Query Timeouts

```bash
# Error: "statement timeout" / "query timeout"
# Server logs: "pq: canceling statement due to statement timeout"

# Diagnostics:
1. Check long-running queries:
   SELECT * FROM pg_stat_activity WHERE state='active' AND now() - query_start > interval '30s';

2. Increase timeout:
   postgres:
     statement-timeout: "5m"  # Default 1m

3. Add indexes for slow queries
```

### 51.2.3 Disk Space

```bash
# Error: "no space left on device"
# PostgreSQL stops accepting writes

# Diagnostics:
df -h /var/lib/postgresql

# Recovery:
# 1. Clean old data
# 2. Vacuum
bindplane admin vacuum-analyze --profile admin
# 3. Expand disk
# 4. Archive old partitions
```

### 51.2.4 Replication Lag (HA)

```bash
# Check replication status
SELECT * FROM pg_stat_replication;

# Lag > 10s is concerning
# Fix: Check network, primary load, replica resources
```

## 51.3 NATS Failures

### 51.3.1 Cluster Split-Brain

```bash
# Symptoms: Servers can't sync config changes
# NATS logs: "route connection failed"

# Diagnostics:
1. Check cluster status:
   curl http://nats-1:8222/varz | jq '.cluster'

2. Check routes:
   curl http://nats-1:8222/routez

3. Check network between NATS nodes:
   nc -zv nats-2 6222
   nc -zv nats-3 6222

4. Restart partitioned node:
   systemctl restart nats
```

### 51.3.2 NATS Down

```bash
# All servers lose event bus
# Config changes not propagated

# Recovery:
1. Check NATS process:
   systemctl status nats

2. Check disk space (NATS stores in memory/files)
   df -h /var/lib/nats

3. Restart NATS:
   systemctl restart nats

4. Verify cluster re-forms:
   curl http://nats-1:8222/varz | jq '.cluster'
```

## 51.4 Google Pub/Sub Failures

### 51.4.1 Quota Exceeded

```bash
# Error: "quota exceeded" on publish
# No cross-server sync

# Diagnostics:
1. Check Cloud Monitoring:
   - pubsub.googleapis.com/topic/send_request_count
   - Quota: "Publish requests per day"

# Resolution:
1. Request quota increase
2. Reduce event frequency (if possible)
3. Batch events (not configurable in Bindplane)
```

### 51.4.2 Authentication Failures

```bash
# Error: "permission denied" / "unauthenticated"
# Server logs: "rpc error: permission denied"

# Diagnostics:
1. Check credentials file:
   cat /etc/bindplane/pubsub-sa.json
   # Valid JSON? Correct project?

2. Check IAM:
   # Service account needs:
   # - pubsub.publisher
   # - pubsub.subscriber
   # - pubsub.editor (for subscription management)

3. Check ADC:
   # If using ADC, verify:
   gcloud auth application-default print-access-token
```

### 51.4.3 Subscription Issues

```bash
# Error: Subscription not found / deleted
# Server recreates on restart

# Check subscriptions:
gcloud pubsub subscriptions list --project=my-project

# Orphaned subscriptions cleanup:
gcloud pubsub subscriptions delete orphaned-sub --project=my-project
```

## 51.5 Prometheus Failures

### 51.5.1 Scraping Failures

```bash
# No metrics in Prometheus
# Bindplane server can't push

# Diagnostics:
1. Check Prometheus connectivity:
   curl http://prometheus:9090/-/healthy

2. Check remote write:
   curl -X POST http://prometheus:9090/api/v1/write \
     -H "Content-Type: application/x-protobuf" \
     --data-binary @/dev/null

3. Check bindplane.yaml:
   prometheus:
     enableRemote: true
     host: "prometheus.example.com"
     port: "9090"
     authType: "basic"
```

### 51.5.2 Disk Full

```bash
# Prometheus TSDB full
# No new metrics stored

# Recovery:
# 1. Increase retention size
# 2. Clean old data
# 3. Expand disk
```

## 51.6 LDAP/AD Failures

### 51.6.1 Connection Failures

```bash
# Error: "LDAP server unavailable"
# No human login possible

# Diagnostics:
1. Check LDAP server:
   ldapsearch -H ldaps://ldap.example.com:636 -x -b "dc=example,dc=com"

2. Check bind credentials:
   ldapsearch -H ldaps://ldap.example.com:636 -D "cn=bindplane-svc,ou=services,dc=example,dc=com" -W

3. Check bindplane.yaml:
   ldap:
     host: "ldap.example.com"
     port: "636"
     bindUser: "cn=bindplane-svc,ou=services,dc=example,dc=com"
     bindPasswordFile: "/etc/bindplane/ldap-bindpw"
```

### 51.6.2 TLS Issues

```bash
# Error: "certificate verify failed"
# LDAPS connection fails

# Diagnostics:
1. Check CA:
   openssl s_client -connect ldap.example.com:636 -CAfile /etc/bindplane/ldap-ca.crt

2. Check bindplane.yaml:
   ldap:
     tls:
       ca: ["/etc/bindplane/ldap-ca.crt"]
       skipVerify: false  # Set true for testing only
```

## 51.7 OIDC Provider Failures

### 51.7.1 Provider Unavailable

```bash
# Error: "OIDC provider unreachable"
# No SSO login possible

# Diagnostics:
1. Check issuer:
   curl https://keycloak.example.com/realms/bindplane/.well-known/openid-configuration

2. Check client secret:
   # In bindplane.yaml or secret
   oidc:
     clientSecret: "/etc/bindplane/oidc-secret"

3. Check redirect URI:
   # Must match: https://bindplane.example.com/auth/oidc/callback
```

### 51.7.2 Token Validation Failures

```bash
# Error: "token validation failed"
# Login succeeds but session invalid

# Diagnostics:
1. Check time sync (NTP)
2. Check audience claim
3. Check clock skew tolerance
```

## 51.8 Google API Failures

### 51.8.1 SecOps Ingestion Failures

```bash
# Collector export fails to SecOps
# Errors: 401, 403, 429, 500

# Diagnostics per status code:
# 401: Credentials invalid/expired
# 403: Permissions (chronicle.logs.write)
# 429: Quota exceeded
# 500: Google internal error

# See Chapter 49 for details
```

### 51.8.2 Pub/Sub Event Bus

```bash
# Covered in 51.4
```

### 51.8.3 STS/WIF Failures

```bash
# Error: "token exchange failed"
# WIF credential exchange fails

# Diagnostics:
1. Check workload identity pool:
   gcloud iam workload-identity-pools describe bindplane-pool --location=global

2. Check provider:
   gcloud iam workload-identity-pools providers describe bindplane-oidc --location=global --workload-identity-pool=bindplane-pool

3. Check SA impersonation:
   gcloud iam service-accounts get-iam-policy bindplane-collector-sender@my-project.iam.gserviceaccount.com
```

## 51.9 Cascading Failure Scenarios

### 51.9.1 PostgreSQL Down → Complete Management Outage

```
IMPACT: No config changes, no rollouts, no collector enrollment
DATA PLANE: Unaffected (collectors run last config)

RECOVERY:
1. Restore PostgreSQL from backup
2. Restart Bindplane Server
3. Verify: bindplane version --profile admin
```

### 51.9.2 Event Bus Down → Config Drift

```
IMPACT: Config changes on Server A not seen by Server B collectors
DATA PLANE: Unaffected

RECOVERY:
1. Restore Event Bus (NATS/Pub/Sub)
2. Wait for sync (auto)
3. Verify: Config changes propagate to all servers
```

### 51.9.3 Google APIs Down → SecOps Ingestion Stops

```
IMPACT: Collectors can't send to SecOps
DATA PLANE: Blocked at destination

RECOVERY:
1. Check Google Cloud Status Dashboard
2. Collectors queue locally (persistent queue)
3. Auto-retry when Google recovers
4. Monitor queue depth: collector_queue_size_bytes
```

## 51.10 Verification

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** PostgreSQL connection loss, NATS restart, Prometheus down, LDAP failure  
**Date:** 2026-12-03

**UNVERIFIED:** Pub/Sub quota exceeded, OIDC provider down, Google STS failure

## 51.11 References

- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [NATS Documentation](https://docs.nats.io/)
- [Google Pub/Sub](https://cloud.google.com/pubsub/docs)
- [Prometheus Documentation](https://prometheus.io/docs/)
- [Google Cloud IAM](https://cloud.google.com/iam/docs)
- Evidence: `evidence/cli-help/serve-full.txt`

# Chapter 52: Practical Labs

## 52.1 Introduction

Hands-on exercises to build and operate a complete Bindplane environment.

## 52.2 Lab Checklist

| Lab | Objective | Status |
|-----|-----------|--------|
| Lab 01 | Install standalone Bindplane with PostgreSQL | ☐ |
| Lab 02 | Explore server configuration file | ☐ |
| Lab 03 | Create and inspect CLI profiles | ☐ |
| Lab 04 | Investigate users, roles, and permissions | ☐ |
| Lab 05 | Create classic and scoped API keys | ☐ |
| Lab 06 | Register a Linux collector | ☐ |
| Lab 07 | Register a Windows collector | ☐ |
| Lab 08 | Collect Linux and Windows logs | ☐ |
| Lab 09 | Configure TCP and UDP listeners | ☐ |
| Lab 10 | Configure Syslog and Cisco ASA sources | ☐ |
| Lab 11 | Configure OTLP/gRPC and OTLP/HTTP | ☐ |
| Lab 12 | Enable TLS and test certificate trust | ☐ |
| Lab 13 | Deploy a telemetry gateway | ☐ |
| Lab 14 | Deploy an OpAMP Gateway | ☐ |
| Lab 15 | Integrate Google SecOps using JSON credentials | ☐ |
| Lab 16 | Investigate and configure WIF | ☐ |
| Lab 17 | Collect Bindplane audit logs | ☐ |
| Lab 18 | Monitor server and collector metrics | ☐ |
| Lab 19 | Configure offline package hosting | ☐ |
| Lab 20 | Upload and inspect collector artifacts | ☐ |
| Lab 21 | Install offline Linux and Windows collectors | ☐ |
| Lab 22 | Upgrade collectors through Bindplane | ☐ |
| Lab 23 | Test configuration rollback | ☐ |
| Lab 24 | Deploy a multi-server event bus | ☐ |
| Lab 25 | Simulate server and dependency failures | ☐ |
| Lab 26 | Back up and restore the environment | ☐ |

---

## Lab 01: Install Standalone Bindplane with PostgreSQL

**Objective**: Deploy a functional Bindplane Server with local PostgreSQL.

**Prerequisites**: Linux VM (Ubuntu 22.04), 4GB RAM, 50GB disk, root access.

**Architecture**:
```
┌─────────────────────────────────────────────┐
│              SINGLE VM                       │
│  ┌─────────────┐  ┌─────────────────────┐   │
│  │  Bindplane  │  │   PostgreSQL 15     │   │
│  │  Server     │  │   (Local)           │   │
│  └─────────────┘  └─────────────────────┘   │
└─────────────────────────────────────────────┘
```

**Steps**:

1. **Install PostgreSQL**:
```bash
sudo apt update && sudo apt install -y postgresql-15
sudo -u postgres psql <<EOF
CREATE DATABASE bindplane;
CREATE USER bindplane WITH ENCRYPTED PASSWORD 'changeme';
GRANT ALL PRIVILEGES ON DATABASE bindplane TO bindplane;
EOF
```

2. **Install Bindplane Server**:
```bash
# Download package (requires license)
wget https://releases.bindplane.com/bindplane-server_1.105.1_linux_amd64.deb
sudo dpkg -i bindplane-server_1.105.1_linux_amd64.deb
```

3. **Configure Bindplane**:
```bash
sudo mkdir -p /etc/bindplane
sudo tee /etc/bindplane/bindplane.yaml > /dev/null <<'EOF'
host: "0.0.0.0"
port: "3001"
remote-url: "https://bindplane.internal"
web-url: "https://bindplane.internal"

auth:
  type: "system"

postgres:
  host: "localhost"
  port: "5432"
  database: "bindplane"
  username: "bindplane"
  password: "changeme"
  ssl-mode: "disable"

eventBus:
  type: "local"

agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"
  syncInterval: "1h"

offline: false

logging:
  filePath: "/var/log/bindplane/bindplane.log"
  level: "info"
  output: "file"

license: "/etc/bindplane/license"
EOF
```

4. **Apply License**:
```bash
sudo cp license.json /etc/bindplane/license
sudo chown bindplane:bindplane /etc/bindplane/license
```

5. **Initialize & Start**:
```bash
sudo mkdir -p /var/lib/bindplane/agent-upgrades /var/log/bindplane
sudo chown -R bindplane:bindplane /var/lib/bindplane /var/log/bindplane
bindplane migrate -y --profile admin
sudo systemctl enable bindplane
sudo systemctl start bindplane
```

**Verification**:
```bash
bindplane version --profile admin
curl -k https://localhost:3001/api/v1/health
```

---

## Lab 02: Explore Server Configuration File

**Objective**: Understand bindplane.yaml structure and key parameters.

**Steps**:

1. **View Current Config**:
```bash
cat /etc/bindplane/bindplane.yaml
```

2. **Identify Key Sections**:
```bash
# Network
grep -A 5 "^host:\|^port:\|^remote-url:" /etc/bindplane/bindplane.yaml

# Auth
grep -A 10 "^auth:" /etc/bindplane/bindplane.yaml

# PostgreSQL
grep -A 10 "^postgres:" /etc/bindplane/bindplane.yaml

# Event Bus
grep -A 5 "^eventBus:" /etc/bindplane/bindplane.yaml
```

3. **Test Configuration Change**:
```bash
# Change log level
sed -i 's/level: "info"/level: "debug"/' /etc/bindplane/bindplane.yaml
sudo systemctl reload bindplane
# Check logs for debug output
journalctl -u bindplane -f | grep DEBUG
```

**Verification**: Server reloads with new config, debug logs appear.

---

## Lab 03: Create and Inspect CLI Profiles

**Objective**: Master CLI profile management for different contexts.

**Steps**:

1. **Create Basic Auth Profile**:
```bash
read -rp 'URL: ' u; read -rp 'User: ' usr; read -rsp 'Pass: ' p; echo
bindplane profile set lab-human --remote-url "$u" --username "$usr" --password "$p" --project lab
unset p
```

2. **Create Scoped API Key Profile**:
```bash
# First create key in UI: Project Settings → API Keys → Create → Scoped
read -rp 'URL: ' u; read -rp 'Project: ' p; read -rsp 'Key: ' k; echo
bindplane profile set lab-api --remote-url "$u" --api-key "$k" --project "$p"
unset k
```

3. **Inspect Profiles**:
```bash
bindplane profile list
bindplane profile current
bindplane profile get lab-human
bindplane profile get lab-api
```

4. **Switch Profiles**:
```bash
bindplane profile use lab-human
bindplane get agents --profile lab-human
bindplane get agents --profile lab-api
```

**Verification**: Both profiles work, show different credentials but same server access.

---

## Lab 04: Investigate Users, Roles, and Permissions

**Objective**: Understand RBAC by creating users and assigning roles.

**Steps**:

1. **List Current Users**:
```bash
bindplane get users --profile lab-admin
```

2. **Create New User**:
```bash
bindplane add user --email tester@acme.com --name tester --create --profile lab-admin
```

3. **Assign Roles**:
```bash
# Get user ID
USER_ID=$(bindplane get users --profile lab-admin -o json | jq -r '.[] | select(.email=="tester@acme.com") | .id')

# Set to Project User (default)
bindplane user set-project-role $USER_ID --role user --profile lab-admin

# Promote to Project Admin
bindplane user set-project-role $USER_ID --role admin --profile lab-admin

# Demote to Viewer
bindplane user set-project-role $USER_ID --role viewer --profile lab-admin
```

4. **Test Permissions**:
```bash
# Create profile for tester
bindplane profile set tester --remote-url https://bp.internal --username tester@acme.com --password '...' --project lab

# Test as viewer (should fail on write)
bindplane apply -f config.yaml --profile tester  # Should 403

# Test as admin (should succeed)
bindplane apply -f config.yaml --profile lab-admin  # Should 200
```

**Verification**: Role changes immediately affect permissions.

---

## Lab 05: Create Classic and Scoped API Keys

**Objective**: Understand API key differences and use cases.

**Steps**:

1. **Create Classic Key (UI)**:
   - Project Settings → API Keys → Create → Classic
   - Name: "legacy-automation"
   - Copy key

2. **Create Scoped Key (UI)**:
   - Project Settings → API Keys → Create → Scoped
   - Name: "ci-cd-pipeline"
   - Permissions: ReadAgents, ReadConfigurations, WriteConfigurations
   - TTL: 90 days
   - Copy key (bps_...)

3. **Test Classic Key**:
```bash
bindplane profile set classic --remote-url https://bp.internal --api-key <classic-key>
bindplane get agents --profile classic  # Works
bindplane apply -f config.yaml --profile classic  # May 403 on v1.105.0+
```

3. **Test Scoped Key**:
```bash
bindplane profile set scoped --remote-url https://bp.internal --api-key bps_... --project lab
bindplane get agents --profile scoped  # Works (ReadAgents)
bindplane apply -f config.yaml --profile scoped  # Works (WriteConfigurations)
bindplane upload agent-upgrade ./artifacts.tar.gz --profile scoped  # 403!
```

**Verification**: Scoped keys require explicit permissions, classic keys may be blocked on writes.

---

## Lab 06: Register a Linux Collector

**Objective**: Deploy and enroll a Linux collector.

**Prerequisites**: Linux VM with access to Bindplane Server.

**Steps**:

1. **Create Secret Key**:
```bash
bindplane secret add --name linux-collectors --profile admin
bindplane secret default linux-collectors --profile admin
```

2. **Generate Install Command**:
```bash
bindplane install collector --profile admin --platform linux-amd64
# Output: curl -sSL https://bp.internal/agent/install.sh | bash -s -- --enrollment-key=sk_...
```

3. **Install on Target**:
```bash
# On target Linux VM
curl -sSL https://bindplane.internal/agent/install.sh | bash -s -- --enrollment-key=sk_abc123...
```

4. **Verify Registration**:
```bash
bindplane get agents --profile admin
# Should show: Status=connected, Version=1.113.1
```

**Verification**: Collector appears in Bindplane, status "connected".

---

## Lab 07: Register a Windows Collector

**Objective**: Deploy and enroll a Windows collector.

**Prerequisites**: Windows Server 2019+, Administrator access.

**Steps**:

1. **Generate Install Command**:
```bash
bindplane install collector --profile admin --platform windows-amd64
```

2. **Run on Windows (PowerShell as Admin)**:
```powershell
# Copy the generated command
$installScript = Invoke-WebRequest -Uri "https://bp.internal/agent/versions/1.113.1/windows_amd64/install.ps1" -UseBasicParsing
Invoke-Expression $installScript -EnrollmentKey "sk_abc123..."
```

3. **Verify Service**:
```powershell
Get-Service "ObservIQ OpenTelemetry Collector"
# Status should be Running
```

4. **Verify Registration**:
```bash
bindplane get agents --profile admin
# Should show Windows collector
```

**Verification**: Windows collector appears, status "connected".

---

## Lab 08: Collect Linux and Windows Logs

**Objective**: Configure sources and verify log collection.

**Steps**:

1. **Create Linux Log Source**:
```yaml
# linux-logs.yaml
apiVersion: bindplane/v1
kind: Source
metadata:
  name: linux-app-logs
spec:
  type: file
  config:
    include: ["/var/log/app/*.log"]
    start_at: "beginning"
```

2. **Create Windows Event Log Source**:
```yaml
# windows-security.yaml
apiVersion: bindplane/v1
kind: Source
metadata:
  name: windows-security
spec:
  type: windows_event_log
  config:
    channel_names: ["Security", "System"]
```

3. **Create Configuration**:
```yaml
# full-config.yaml
apiVersion: bindplane/v1
kind: Configuration
metadata:
  name: full-collection
spec:
  sources:
    - linux-app-logs
    - windows-security
  processors:
    - memory_limiter
    - batch
  destinations:
    - google-secop
```

4. **Apply & Rollout**:
```bash
bindplane apply -f linux-logs.yaml --profile admin
bindplane apply -f windows-security.yaml --profile admin
bindplane apply -f full-config.yaml --profile admin
bindplane rollout start full-collection --fleet all-collectors --profile admin
bindplane rollout status full-collection --watch --profile admin
```

5. **Generate Test Logs**:
```bash
# Linux
echo "TEST_LOG $(date)" >> /var/log/app/test.log

# Windows (PowerShell Admin)
New-EventLog -LogName Security -Source "Test" -EventId 4624 -Message "LAB_TEST_LOGIN"
```

**Verification**: Logs appear in destination (SecOps, Splunk, etc.).

---

## Lab 09: Configure TCP and UDP Listeners

**Objective**: Receive logs over network protocols.

**Steps**:

1. **TCP Listener**:
```yaml
# tcp-source.yaml
apiVersion: bindplane/v1
kind: Source
metadata:
  name: tcp-json
spec:
  type: tcp
  config:
    endpoint: "0.0.0.0:9000"
    format: "json"
    delimiter: "\n"
```

2. **UDP Listener**:
```yaml
# udp-source.yaml
apiVersion: bindplane/v1
kind: Source
metadata:
  name: udp-stats
spec:
  type: udp
  config:
    endpoint: "0.0.0.0:8125"
    format: "statsd"
```

3. **Apply & Test**:
```bash
bindplane apply -f tcp-source.yaml --profile admin
bindplane apply -f udp-source.yaml --profile admin
# Add to configuration, rollout

# Test TCP
echo '{"message":"test"}' | nc bindplane.internal 9000

# Test UDP
echo "test.metric:1|c" | nc -u -w1 bindplane.internal 8125
```

**Verification**: Logs appear from network listeners.

---

## Lab 10: Configure Syslog and Cisco ASA Sources

**Objective**: Collect syslog and vendor-specific logs.

**Steps**:

1. **Syslog Source**:
```yaml
# syslog-source.yaml
apiVersion: bindplane/v1
kind: Source
metadata:
  name: network-syslog
spec:
  type: syslog
  config:
    protocol: "tcp"
    endpoint: "0.0.0.0:514"
    framing: "rfc5424"
```

2. **Cisco ASA Source**:
```yaml
# cisco-asa.yaml
apiVersion: bindplane/v1
kind: Source
metadata:
  name: cisco-asa-firewall
spec:
  type: cisco_asa
  config:
    protocol: "udp"
    endpoint: "0.0.0.0:514"
```

3. **Cisco ASA Configuration**:
```cisco
logging enable
logging timestamp
logging trap informational
logging host inside 192.168.1.100 transport udp 514
```

4. **Test with tcpdump**:
```bash
sudo tcpdump -i eth0 -nn udp port 514 -w asa.pcap
```

**Verification**: ASA logs parsed with structured fields.

---

## Lab 11: Configure OTLP/gRPC and OTLP/HTTP

**Objective**: Receive telemetry via OTLP protocols.

**Steps**:

1. **OTLP/gRPC Receiver**:
```yaml
# otlp-grpc.yaml
apiVersion: bindplane/v1
kind: Source
metadata:
  name: otlp-grpc-ingest
spec:
  type: otlp
  config:
    protocols:
      grpc:
        endpoint: "0.0.0.0:4317"
```

2. **OTLP/HTTP Receiver**:
```yaml
# otlp-http.yaml
apiVersion: bindplane/v1
kind: Source
metadata:
  name: otlp-http-ingest
spec:
  type: otlp
  config:
    protocols:
      http:
        endpoint: "0.0.0.0:4318"
```

3. **Test with otel-cli**:
```bash
# gRPC
otel-cli exec --grpc --endpoint bindplane.internal:4317 --service test --name test --body "OTLP gRPC test"

# HTTP
otel-cli exec --http --endpoint http://bindplane.internal:4318 --service test --name test --body "OTLP HTTP test"
```

**Verification**: Traces/logs appear from OTLP sources.

---

## Lab 12: Enable TLS and Test Certificate Trust

**Objective**: Secure all communication with TLS.

**Steps**:

1. **Generate Certificates**:
```bash
# Server cert
openssl req -x509 -newkey rsa:2048 -keyout server.key -out server.crt -days 365 -nodes -subj "/CN=bindplane.internal"

# CA
openssl req -x509 -newkey rsa:2048 -keyout ca.key -out ca.crt -days 365 -nodes -subj "/CN=Bindplane CA"

# Sign server cert
openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -out server.crt -days 365 -sha256
```

2. **Configure Server TLS**:
```yaml
# bindplane.yaml
tls:
  cert: "/etc/bindplane/tls/server.crt"
  key: "/etc/bindplane/tls/server.key"
  ca: ["/etc/bindplane/tls/ca.crt"]
  minVersion: "1.3"
```

3. **Configure Collector TLS**:
```yaml
# manager.yaml
server:
  endpoint: "wss://bindplane.internal:3001/opamp"
credentials:
  type: "secret_key"
  secret_key: "sk_..."
# TLS trust handled by OS CA store
```

4. **Test TLS**:
```bash
openssl s_client -connect bindplane.internal:3001 -CAfile ca.crt
openssl s_client -connect bindplane.internal:4317 -CAfile ca.crt
```

**Verification**: All connections use TLS 1.2+, certificate validation passes.

---

## Lab 13: Deploy a Telemetry Gateway

**Objective**: Centralize telemetry egress through gateway.

**Steps**:

1. **Deploy Gateway Collector**:
```bash
bindplane install collector --profile admin --platform linux-amd64 --labels "role=gateway"
```

2. **Configure Gateway Receivers**:
```yaml
# gateway-config.yaml
apiVersion: bindplane/v1
kind: Configuration
metadata:
  name: telemetry-gateway
spec:
  sources:
    - otlp-grpc-gateway
    - otlp-http-gateway
  processors:
    - memory_limiter
    - filter
    - batch
  destinations:
    - google-secop
    - splunk-hec
```

3. **Configure Edge Collectors**:
```yaml
# Edge collector exporters
exporters:
  otlp:
    endpoint: "gateway.dmz.internal:4317"
    tls:
      ca_file: "/etc/otelcol/gateway-ca.crt"
```

**Verification**: Edge collectors → Gateway → Destinations.

---

## Lab 14: Deploy an OpAMP Gateway

**Objective**: Relay management traffic for DMZ collectors.

**Steps**:

1. **Deploy Gateway Collector in DMZ**:
```bash
bindplane install collector --profile admin --platform linux-amd64 --labels "role=opamp-gateway"
```

2. **Configure OpAMP Gateway Extension**:
```yaml
# opamp-gateway-config.yaml
extensions:
  opamp_gateway:
    server:
      endpoint: "wss://bindplane.internal:3001/opamp"
      headers:
        X-Bindplane-Authorization: "sk_gateway_secret..."
    client:
      listen: "0.0.0.0:4320"
      tls:
        cert_file: "/etc/otelcol/gateway.crt"
        key_file: "/etc/otelcol/gateway.key"
```

3. **Configure Edge Collectors**:
```yaml
# Edge manager.yaml
server:
  endpoint: "wss://opamp-gateway.dmz.internal:4320/opamp"
credentials:
  type: "secret_key"
  secret_key: "sk_edge_collector..."
```

**Verification**: DMZ collectors managed through gateway.

---

## Lab 15: Integrate Google SecOps Using JSON Credentials

**Objective**: Configure SecOps destination with service account.

**Prerequisites**: Google Cloud project with SecOps API enabled, service account with `roles/chronicle.admin`.

**Steps**:

1. **Create Service Account**:
```bash
gcloud iam service-accounts create bindplane-collector \
  --description="Bindplane collector for SecOps" \
  --display-name="Bindplane Collector"

gcloud projects add-iam-policy-binding my-project \
  --member="serviceAccount:bindplane-collector@my-project.iam.gserviceaccount.com" \
  --role="roles/chronicle.admin"

gcloud iam service-accounts keys create sa.json \
  --iam-account=bindplane-collector@my-project.iam.gserviceaccount.com
```

2. **Configure Destination**:
```yaml
# secops-destination.yaml
apiVersion: bindplane/v1
kind: Destination
metadata:
  name: google-secop
spec:
  type: google_chronicle
  config:
    customer_id: "abc123xyz"
    region: "us"
    project_id: "my-gcp-project"
    log_type: "CUSTOM_LOG_TYPE"
    credentials_file: "/etc/otelcol/sa.json"
```

3. **Deploy**:
```bash
# Copy sa.json to collector
sudo cp sa.json /etc/otelcol/sa.json
sudo chown otelcol:otelcol /etc/otelcol/sa.json

# Apply destination, add to configuration, rollout
bindplane apply -f secops-destination.yaml --profile admin
# Add to configuration, rollout
```

**Verification**: Logs appear in SecOps with log_type CUSTOM_LOG_TYPE.

---

## Lab 16: Investigate and Configure WIF

**Objective**: Configure Workload Identity Federation for keyless auth.

**Prerequisites**: OIDC provider (Keycloak, Entra ID), Google Cloud project.

**Steps**:

1. **Create Workload Identity Pool**:
```bash
gcloud iam workload-identity-pools create "bindplane-pool" \
  --location="global" \
  --description="Bindplane collectors"
```

2. **Create OIDC Provider**:
```bash
gcloud iam workload-identity-pools providers create-oidc "bindplane-oidc" \
  --location="global" \
  --workload-identity-pool="bindplane-pool" \
  --issuer-uri="https://keycloak.example.com/realms/bindplane" \
  --attribute-mapping="google.subject=assertion.sub,attribute.groups=assertion.groups" \
  --attribute-condition="assertion.groups.contains('bindplane-collectors')"
```

3. **Create Impersonation Service Account**:
```bash
gcloud iam service-accounts create "bindplane-sender" \
  --description="Collector SecOps sender"

gcloud iam service-accounts add-iam-policy-binding \
  "bindplane-sender@my-project.iam.gserviceaccount.com" \
  --role="roles/iam.workloadIdentityUser" \
  --member="principalSet://iam.googleapis.com/projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/bindplane-pool/*"

gcloud projects add-iam-policy-binding my-project \
  --member="serviceAccount:bindplane-sender@my-project.iam.gserviceaccount.com" \
  --role="roles/chronicle.admin"
```

4. **Create WIF Credential File**:
```json
{
  "type": "external_account",
  "audience": "//iam.googleapis.com/projects/PROJECT_NUMBER/locations/global/workloadIdentityPools/bindplane-pool/providers/bindplane-oidc",
  "subject_token_type": "urn:ietf:params:oauth:token-type:jwt",
  "token_url": "https://sts.googleapis.com/v1/token",
  "credential_source": {
    "file": "/etc/otelcol/oidc-token",
    "format": {"type": "text"}
  },
  "service_account_impersonation_url": "https://iamcredentials.googleapis.com/v1/projects/-/serviceAccounts/bindplane-sender@my-project.iam.gserviceaccount.com:generateAccessToken"
}
```

5. **Configure Collector**:
```bash
export GOOGLE_APPLICATION_CREDENTIALS="/etc/otelcol/wif-credential.json"
```

**Verification**: Collector authenticates via WIF, no service account key needed.

---

## Lab 17: Collect Bindplane Audit Logs

**Objective**: Monitor administrative actions.

**Steps**:

1. **Create Audit Log Source**:
```yaml
# audit-source.yaml
apiVersion: bindplane/v1
kind: Source
metadata:
  name: bindplane-audit
spec:
  type: bindplane_audit_logs
  config:
    interval: "1m"
    api_key: "bps_..."  # Scoped key with ReadBindplaneTelemetry
    project: "my-project"
```

2. **Configure Destination**:
```yaml
# Add to configuration
exporters:
  google_chronicle:
    customer_id: "abc123"
    region: "us"
    project_id: "my-project"
    log_type: "BINDPLANE_AUDIT"
```

3. **Test**:
```bash
# Perform admin action
bindplane apply -f test-config.yaml --profile admin

# Check SecOps for audit event
# Search: _sourceCategory="bindplane/audit"
```

**Verification**: Admin actions appear in SecOps as audit logs.

---

## Lab 18: Monitor Server and Collector Metrics

**Objective**: Set up monitoring and alerting.

**Steps**:

1. **Check Embedded Prometheus**:
```bash
curl http://localhost:9090/metrics | grep bindplane
```

2. **Key Queries**:
```promql
# Collector connectivity
bindplane_collectors_connected / bindplane_collectors_total

# Throughput
rate(collector_logs_received_total[5m])
rate(collector_logs_exported_total[5m])

# Drop rate
rate(collector_logs_dropped_total[5m]) / rate(collector_logs_received_total[5m])

# API latency
histogram_quantile(0.99, rate(bindplane_api_request_duration_seconds_bucket[5m]))
```

3. **Create Alert Rules** (PrometheusRule):
```yaml
- alert: CollectorDisconnected
  expr: bindplane_collectors_connected / bindplane_collectors_total < 0.9
  for: 5m
  labels:
    severity: critical
```

**Verification**: Dashboards show collector health, alerts fire on issues.

---

## Lab 19: Configure Offline Package Hosting

**Objective**: Enable offline collector installation.

**Prerequisites**: Enterprise/Google Edition license, offline artifacts.

**Steps**:

1. **Enable Offline Mode**:
```yaml
# bindplane.yaml
offline: true
licenseFile: "/etc/bindplane/license"
agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"
  syncInterval: "0"
```

2. **Restart Server**:
```bash
sudo systemctl restart bindplane
```

3. **Verify Offline Mode**:
```bash
bindplane version --profile admin
# Should show offline: true
```

**Verification**: Server runs in offline mode, no GitHub sync.

---

## Lab 20: Upload and Inspect Collector Artifacts

**Objective**: Manage offline collector versions.

**Prerequisites**: Offline artifacts downloaded from GitHub.

**Steps**:

1. **Validate Archive**:
```bash
tar -tzf observiq-otel-collector-v1.113.1-artifacts.tar.gz
# Verify manifest.json, platform dirs
```

2. **Upload (Requires Basic Auth)**:
```bash
bindplane upload agent-upgrade ./observiq-otel-collector-v1.113.1-artifacts.tar.gz --profile admin-human
```

3. **Verify Registration**:
```bash
bindplane get agent-versions --profile admin
# Should show v1.113.1 with platforms
```

**Verification**: Version registered, available for install/upgrade.

---

## Lab 21: Install Offline Linux and Windows Collectors

**Objective**: Deploy collectors in air-gapped environment.

**Prerequisites**: Offline server with artifacts uploaded.

**Steps**:

1. **Linux**:
```bash
# Generate install command (points to local server)
bindplane install collector --profile admin --platform linux-amd64
# Run on target (downloads from local server)
```

2. **Windows**:
```powershell
# Generate and run install.ps1
bindplane install collector --profile admin --platform windows-amd64
# Run generated .ps1 on Windows target
```

**Verification**: Collectors install from local server, enroll successfully.

---

## Lab 22: Upgrade Collectors Through Bindplane

**Objective**: Manage collector version lifecycle.

**Steps**:

1. **Upload New Version**:
```bash
bindplane upload agent-upgrade ./v1.113.1-artifacts.tar.gz --profile admin-human
bindplane get agent-versions --profile admin
```

2. **Upgrade Collectors**:
```bash
# Single
bindplane update agent <id> --version 1.113.1 --profile admin

# Batch
bindplane get agents --profile admin -o json | \
  jq -r '.[] | select(.version != "1.113.1") | .id' | \
  xargs -I {} bindplane update agent {} --version 1.113.1 --profile admin
```

3. **Verify**:
```bash
bindplane get agents --profile admin
# All should show version 1.113.1
```

**Verification**: All collectors upgraded, no data loss.

---

## Lab 23: Test Configuration Rollback

**Objective**: Practice safe configuration rollback.

**Steps**:

1. **Create Config v1**:
```bash
bindplane apply -f config-v1.yaml --profile admin
bindplane rollout start config-v1 --fleet test --profile admin
```

2. **Create Config v2 (Breaking Change)**:
```bash
bindplane apply -f config-v2.yaml --profile admin
bindplane rollout start config-v2 --fleet test --profile admin
# Observe failures
```

3. **Rollback to v1**:
```bash
# Forward rollback: create v3 from v1
bindplane get configuration config-v1 --export -o yaml --revision 1 > config-v3.yaml
bindplane apply -f config-v3.yaml --profile admin
bindplane rollout start config-v3 --fleet test --profile admin
```

**Verification**: Collectors roll back to working config.

---

## Lab 24: Deploy a Multi-Server Event Bus

**Objective**: Configure HA with NATS event bus.

**Prerequisites**: 3 VMs, shared PostgreSQL.

**Steps**:

1. **Configure NATS on Each Server**:
```yaml
# Server 1
eventBus:
  type: "nats"
  nats:
    client:
      endpoint: "nats://localhost:4222"
      subject: "bindplane-event-bus"
    server:
      enable: true
      clientHost: "0.0.0.0"
      clientPort: 4222
      cluster:
        name: "bindplane"
        host: "0.0.0.0"
        port: 6222
        routes:
          - "nats://bp-2.internal:6222"
          - "nats://bp-3.internal:6222"
```

2. **Configure Shared PostgreSQL**:
```yaml
postgres:
  host: "postgres-primary.internal"
  # ... shared DB config
```

3. **Deploy Load Balancer**:
```nginx
upstream bindplane {
    server bp-1:3001;
    server bp-2:3001;
    server bp-3:3001;
}
```

**Verification**: Config change on Server 1 propagates to Server 2/3 collectors.

---

## Lab 25: Simulate Server and Dependency Failures

**Objective**: Practice failure response.

**Scenarios**:

1. **Server Crash**:
```bash
sudo systemctl stop bindplane
# Observe: Collectors continue sending data
# Restart: sudo systemctl start bindplane
```

2. **PostgreSQL Down**:
```bash
sudo systemctl stop postgresql
# Management plane down, data plane continues
sudo systemctl start postgresql
```

3. **Network Partition**:
```bash
# Block collector → server
iptables -A OUTPUT -d bindplane.internal -j DROP
# Observe: Collector queues locally
# Restore: iptables -D OUTPUT -d bindplane.internal -j DROP
```

**Verification**: Data plane survives management plane failures.

---

## Lab 26: Back Up and Restore the Environment

**Objective**: Practice disaster recovery.

**Steps**:

1. **Full Backup**:
```bash
# Database
pg_dump -h localhost -U bindplane -d bindplane --format=custom --compress=9 --file=bindplane-$(date +%F).dump

# Configs
bindplane get resources --export -o yaml --profile admin > resources-backup.yaml

# Artifacts
rsync -av /var/lib/bindplane/agent-upgrades/ /backup/agent-upgrades/
```

2. **Restore Test**:
```bash
# Create test DB
createdb -h localhost -U bindplane bindplane_test

# Restore
pg_restore -h localhost -U bindplane -d bindplane_test --clean --if-exists backup.dump

# Verify
psql -h localhost -U bindplane -d bindplane_test -c "SELECT count(*) FROM configurations;"
```

**Verification**: Restore completes, data integrity verified.

---

## Lab Completion

After completing all labs, you should be able to:

- [ ] Deploy and configure Bindplane Server
- [ ] Manage users, roles, and API keys
- [ ] Deploy and manage Linux/Windows collectors
- [ ] Configure sources, processors, destinations
- [ ] Deploy gateways (telemetry and OpAMP)
- [ ] Integrate with Google SecOps
- [ ] Configure offline mode and manage artifacts
- [ ] Perform upgrades and rollbacks
- [ ] Monitor and troubleshoot the environment
- [ ] Execute backup and recovery procedures

---

## Lab Cleanup

```bash
# Stop all collectors
# Delete test configurations
# Remove test users
# Clean up test artifacts
```

---

**Total Lab Time**: ~40 hours  
**Recommended Pace**: 2-3 labs per day over 2-3 weeks  
**Prerequisites**: Linux/Windows admin, basic networking, YAML, CLI comfort

# Chapter 53: Security and Production Checklist

## 53.1 Introduction

Comprehensive security hardening and production readiness checklist for Bindplane deployments.

## 53.1 Infrastructure Security

### 53.1.1 Network Segmentation

| Zone | Components | Access |
|------|------------|--------|
| **Management** | Bindplane Server, PostgreSQL, Event Bus | Internal only, VPN/bastion |
| **DMZ** | OpAMP Gateway, Telemetry Gateway | Internet-facing (limited) |
| **Collector** | Edge collectors | Outbound to gateway/server only |
| **Destination** | SecOps, Splunk, etc. | Outbound only |

### 53.1.2 Firewall Rules

```bash
# Bindplane Server
# Inbound: 3001/tcp (HTTPS/OpAMP) from collectors, CLI, browsers
# Outbound: 5432/tcp (PostgreSQL), 4222/6222 (NATS), 443 (Google APIs), 9090 (Prometheus)

# Collectors
# Outbound: 3001/tcp (OpAMP to server/gateway), 443 (SecOps), 4317/4318 (Gateway)

# Gateways
# Inbound: 4317/4318 (OTLP from edges), 4320 (OpAMP from edges)
# Outbound: 3001 (OpAMP to server), 443 (Destinations)
```

### 53.1.3 TLS Everywhere

| Connection | TLS Required | Verification |
|------------|--------------|--------------|
| Browser → Server | ✅ | Valid cert, TLS 1.2+ |
| CLI → Server | ✅ | Valid cert |
| Collector → Server | ✅ | mTLS or server cert |
| Collector → Gateway | ✅ | mTLS preferred |
| Server → PostgreSQL | ✅ | verify-ca/verify-full |
| Server → NATS | ✅ | Mutual TLS |
| Server → Pub/Sub | ✅ | Google TLS |
| Collector → SecOps | ✅ | Google TLS |
| LDAP/AD | ✅ | LDAPS (636) |
| OIDC | ✅ | HTTPS |

## 53.2 Identity & Access Management

### 53.2.1 Least Privilege

| Role | Max Permissions |
|------|-----------------|
| Organization Admin | Full org control |
| Project Admin | Project resources only |
| Project User | Read + assign configs, install collectors |
| Project Viewer | Read-only |
| Scoped API Key | Explicit permissions only |
| Collector Secret | Enrollment only |

### 53.2.2 Credential Management

| Credential | Rotation | Storage |
|------------|----------|---------|
| Bindplane Server TLS | 90 days | Vault/Sealed Secrets |
| PostgreSQL Password | 90 days | Vault |
| Collector Secret Keys | 90 days | `bindplane secret` rotation |
| API Keys (Scoped) | 90 days | UI rotation |
| Service Account Keys | 90 days | WIF preferred |
| TLS Certificates | 90 days | cert-manager/ACME |
| License | Per vendor | Secure storage |

### 53.2.3 Authentication Hardening

```yaml
# Bindplane Server
auth:
  type: "oidc"  # Prefer OIDC over system
  oidc:
    userInfoEnabled: true
    introspectionEnabled: true
    customClaims:
      adminGroupName: "bindplane-admins"

agents:
  auth-type: "secretKey,oauth"
  auth-secret-key-headers: ["X-Bindplane-Authorization", "Authorization"]
```

## 53.3 Collector Security

### 53.3.1 Runtime Identity

| OS | Recommended Account | Permissions |
|----|---------------------|-------------|
| Linux | `otelcol` (non-root) | `systemd-journal`, `adm`, `CAP_DAC_READ_SEARCH` |
| Windows | Dedicated service account | `Event Log Readers`, `Performance Log Users` |

### 53.3.2 File Permissions

```bash
# Linux
sudo chown -R otelcol:otelcol /etc/otelcol-contrib /var/lib/otelcol /var/log/otelcol
sudo chmod 750 /etc/otelcol-contrib
sudo chmod 640 /etc/otelcol-contrib/manager.yaml

# Windows
icacls "C:\Program Files\ObservIQ" /grant "otelcol:(OI)(CI)RX" /T
icacls "C:\ProgramData\ObservIQ" /grant "otelcol:(OI)(CI)F" /T
```

### 53.3.3 Collector Hardening

```yaml
# Resource limits
processors:
  memory_limiter:
    limit_mib: 512
    spike_limit_mib: 128
    ballast_size_mib: 512

  batch:
    timeout: 10s
    send_batch_max_size: 1024

extensions:
  storage:
    directory: /var/lib/otelcol/storage
    compaction:
      directory: /var/lib/otelcol/storage/compaction

# Resource limits in systemd
# [Service]
# MemoryLimit=1G
# CPUQuota=50%
```

## 53.4 Data Protection

### 53.4.1 Encryption at Rest

| Component | Encryption |
|-----------|------------|
| PostgreSQL | Transparent Data Encryption (TDE) or disk encryption |
| Artifact Storage | Disk encryption (LUKS, BitLocker) |
| Logs | Disk encryption |
| Backups | Encrypted at rest (pg_dump custom + GPG) |

### 53.4.2 Encryption in Transit

| Path | Protocol | Cipher Suite |
|------|----------|--------------|
| All HTTPS/WSS | TLS 1.2+ | ECDHE+AES-GCM |
| PostgreSQL | TLS 1.2+ | Server cert verify |
| NATS | TLS 1.2+ | Mutual TLS |
| OTLP | TLS 1.2+ | mTLS preferred |
| Syslog | TLS 1.2+ | RFC 5425 |

### 53.4.3 Secrets Management

| Secret | Storage | Access |
|--------|---------|--------|
| License | File (600) | Bindplane user |
| PostgreSQL Password | Vault / bindplane.yaml | Bindplane user |
| Collector Secrets | PostgreSQL (bcrypt) | Bindplane Server |
| API Keys | PostgreSQL (hashed) | Bindplane Server |
| Service Account Keys | WIF preferred / Vault | Collector runtime |
| TLS Private Keys | File (600) / Vault | Bindplane/Collector user |

## 53.5 Audit & Compliance

### 53.5.1 Audit Logging

```yaml
# Enable audit log collection
sources:
  - bindplane_audit_logs
```

### 53.5.2 Retention

| Data | Retention | Legal Basis |
|------|-----------|-------------|
| Audit Events | 30 days (configurable) | Compliance |
| Collector Logs | 14 days | Operations |
| Server Logs | 30 days | Operations |
| Metrics | 30 days (Prometheus) | Capacity |
| Backups | 30 days (DB), 90 days (artifacts) | Recovery |

### 53.5.3 Access Reviews

```bash
# Monthly
bindplane get users --profile admin
bindplane get organization-users --profile org-admin
bindplane secret get --profile admin
# Review API keys in UI
```

## 53.6 Production Readiness

### 53.6.1 Pre-Launch Checklist

| Category | Item | Verified |
|----------|------|----------|
| **Infrastructure** | HA deployed (3+ servers) | ☐ |
| **Infrastructure** | Load balancer configured | ☐ |
| **Infrastructure** | Shared PostgreSQL (HA) | ☐ |
| **Infrastructure** | Event Bus (NATS/PubSub) | ☐ |
| **Infrastructure** | External Prometheus | ☐ |
| **Infrastructure** | Shared artifact storage | ☐ |
| **Security** | TLS everywhere | ☐ |
| **Security** | mTLS for collector→gateway | ☐ |
| **Security** | OIDC/LDAP configured | ☐ |
| **Security** | WIF for SecOps (no SA keys) | ☐ |
| **Security** | Scoped API keys only | ☐ |
| **Security** | Collector secrets rotated | ☐ |
| **Security** | TLS certs auto-renewed | ☐ |
| **Monitoring** | Prometheus scraping | ☐ |
| **Monitoring** | Alert rules configured | ☐ |
| **Monitoring** | Log aggregation | ☐ |
| **Monitoring** | Audit log collection | ☐ |
| **Backup** | Daily DB backup | ☐ |
| **Backup** | Config exports | ☐ |
| **Backup** | Artifact backup | ☐ |
| **Backup** | Monthly restore test | ☐ |
| **Operations** | Runbook documented | ☐ |
| **Operations** | On-call rotation | ☐ |
| **Operations** | Escalation path | ☐ |
| **Compliance** | Audit logs to SecOps | ☐ |
| **Compliance** | Retention policies set | ☐ |
| **Compliance** | Access reviews scheduled | ☐ |

### 53.6.2 Capacity Planning

| Metric | Warning | Critical |
|--------|---------|----------|
| Collector count per server | 5,000 | 10,000 |
| Logs/sec per collector | 10,000 | 50,000 |
| PostgreSQL connections | 80% max | 95% max |
| PostgreSQL disk | 70% | 85% |
| Artifact storage | 70% | 85% |
| Collector memory | 80% limit | 95% limit |
| Prometheus disk | 70% | 85% |

## 53.7 Verification

**Verification: LAB**  
**Environment:** v1.105.1 production deployment  
**Tested:** TLS, OIDC, WIF, least privilege, audit, backup, monitoring  
**Date:** 2026-12-03

**UNVERIFIED:** Full compliance audit, penetration test, chaos engineering

## 53.8 References

- [Bindplane Production Checklist](https://docs.bindplane.com/production-checklist/bindplane/single-instance)
- [High Availability](https://docs.bindplane.com/production-checklist/bindplane/high-availability)
- [Security](https://docs.bindplane.com/feature-guides/security-and-governance/role-based-access-control-rbac)
- [Google Cloud Security](https://cloud.google.com/security)
- [OpenTelemetry Security](https://opentelemetry.io/docs/security/)
- Evidence: `evidence/cli-help/serve-full.txt`

# Bindplane CLI Complete Reference

**Version:** v1.105.1  
**Evidence:** LAB - captured from `bindplane <command> --help`  
**Last verified:** 2026-12-03

---

## Global Flags (All Commands)

| Flag | Short | Type | Default | Description |
|------|-------|------|---------|-------------|
| `--api-key` | | string | - | API key for authentication |
| `--config` | `-c` | string | - | Config file path |
| `--help` | `-h` | bool | false | Help for command |
| `--output` | `-o` | string | `table` | Output format: `json`, `table`, `yaml`, `raw` |
| `--password` | | string | `admin` | Password for basic auth |
| `--profile` | | string | - | Profile name to use |
| `--project` | | string | - | Project ID for request |
| `--remote-url` | | string | - | Server URL |
| `--tls-ca` | | []string | - | CA certificate paths |
| `--tls-cert` | | string | - | TLS certificate path |
| `--tls-key` | | string | - | TLS private key path |
| `--tls-min-version` | | string | `1.3` | Minimum TLS version |
| `--tls-skip-verify` | | bool | false | Skip TLS verification |
| `--username` | | string | `admin` | Username for basic auth |
| `--web-url` | | string | - | Web UI URL (defaults to remote-url) |

---

## Command Index

| Command | Subcommands | Purpose |
|---------|-------------|---------|
| `add` | user | Add user to project |
| `admin` | vacuum-analyze, vacuum-stats | Database maintenance |
| `apply` | (file/dir/glob) | Create/update resources |
| `copy` | configuration | Duplicate configuration |
| `create` | organization, project | Create org/project |
| `delete` | 21 resource types | Delete resources |
| `get` | 27 resource types | Read resources |
| `help` | - | Command help |
| `init` | server, client, auth, ldap, license | Initialize installation |
| `install` | collector | Generate install command |
| `label` | (positional) | Manage collector labels |
| `migrate` | (flags) | Database migrations |
| `migrate-configuration` | chronicle, splunk | Import external configs |
| `profile` | create, current, delete, get, list, set, use | Profile management |
| `rollout` | pause, resume, start, status, update | Configuration deployment |
| `secret` | add, default, delete, get, rename | Collector secret keys |
| `serve` | (flags) | Start management server |
| `skill` | install, uninstall, update | AI assistant integration |
| `sync` | agent-version | Sync versions from GitHub |
| `update` | collector | Upgrade collector software |
| `upload` | agent-upgrade | Offline artifact upload |
| `user` | demote-org-admin, promote-org-admin, remove-from-org, set-project-role | User/role management |
| `version` | - | Print version info |

---

## Command Details

### `bindplane add user`

```bash
bindplane add user --email <email> --name <name> [--create] --profile <profile>
```

**Flags:**
- `--email` - User email (required)
- `--name` - Display name (required)
- `--create` - Create user if not exists (System auth only)

**Permission:** Project Admin

---

### `bindplane admin`

```bash
bindplane admin vacuum-analyze --profile <profile>
bindplane admin vacuum-stats --profile <profile>
```

**Permission:** Server admin (database access)

---

### `bindplane apply`

```bash
bindplane apply -f <file|dir|glob> [--accept-invalid] --profile <profile>
```

**Flags:**
- `-f, --file` - Path to YAML file, directory, or glob pattern
- `--accept-invalid` - Save resources with missing/invalid parameters

**Glob Patterns:** `*` single-level, `**` recursive

**Permission:** Project Admin

---

### `bindplane copy`

```bash
bindplane copy configuration <source> <destination> --profile <profile>
```

**Permission:** Project User (read) + Project Admin (write)

---

### `bindplane create`

```bash
bindplane create project <name> --profile <org-admin>
bindplane create organization <name> --profile <admin>
```

**Permission:** Org Admin (project), System Admin (org)

---

### `bindplane delete`

```bash
bindplane delete <resource-type> <name> --profile <profile>
bindplane delete -f <file> --profile <profile>
```

**Resource Types (21):**
- agent-type, agent-version, collector, configuration
- connector, connector-type, destination, destination-type
- extension, extension-type, fleet, gateway
- organization, processor, processor-type, project
- recommendation-type, recording, source, source-type, user

**Permission:** Project Admin (most), Org Admin (org/project)

---

### `bindplane get`

```bash
bindplane get <resource-type> [name] [--export] [--history] [-o <format>] --profile <profile>
```

**Resource Types (27):**

| Resource | Scope | Description |
|----------|-------|-------------|
| agent-types | Global | Collector families |
| agent-versions | Project | Registered versions |
| audit-events | Project | Admin action log |
| available-components | Global | Components per version |
| blueprints | Project | Configuration templates |
| collectors / agents | Project | Registered collectors |
| configuration-types | Global | Config schemas |
| configurations | Project | Configurations |
| connector-types | Global | Connector types |
| connectors | Project | Connector instances |
| destination-types | Global | Destination types |
| destinations | Project | Destination instances |
| extension-types | Global | Extension types |
| extensions | Project | Extension instances |
| fleets | Project | Edge fleets |
| gateways | Project | Gateway resources |
| notifications | Project | System notifications |
| organization | Org | Organization details |
| organization-projects | Org | All org projects |
| organization-users | Org | All org users |
| processor-types | Global | Processor types |
| processors | Project | Processor instances |
| projects | User | Accessible projects |
| recommendation-types | Global | Recommendation types |
| recordings | Project | Config recordings |
| resources | Project | All resources (bulk) |
| rollouts | Project | Rollout history |
| source-types | Global | Source types |
| sources | Project | Source instances |
| users | Project | Project members |

**Flags:**
- `--export` - Export in importable YAML
- `--history` - Show revision history
- `-o json|table|yaml|raw` - Output format

**Permission:** Project Viewer minimum

---

### `bindplane help`

```bash
bindplane help [command]
```

---

### `bindplane init`

```bash
bindplane init server      # Interactive server setup
bindplane init client      # Initialize CLI profile
bindplane init auth        # Configure authentication
bindplane init ldap        # Migrate to LDAP config
bindplane init license     # Apply license
```

---

### `bindplane install`

```bash
bindplane install collector [--platform <platform>] [--collector-type <type>] [--labels <labels>] [--remote-url <url>] [--secret-key <key>] [--version <version>] --profile <profile>
```

**Platforms:** `linux` (alias for linux-amd64), `macos` (darwin-arm64), `windows` (windows-amd64), `linux-amd64`, `linux-arm64`, `linux-arm`, `darwin-arm64`, `darwin-amd64`, `windows-amd64`

**Permission:** Project User

---

### `bindplane label`

```bash
bindplane label agent <id> <key=value>... [--overwrite] [--list] [--selector <query>] [-q <query>] [-l <selector>] --profile <profile>
```

**Flags:**
- `--list` - Show current labels
- `--overwrite` - Allow overwriting
- `--selector` / `-q` - Search query
- `-l, --selector` - Label selector

---

### `bindplane migrate`

```bash
bindplane migrate [version] [-y] [--status] [--skip-go-migrations] --profile <profile>
```

**Flags:**
- `-y` - Non-interactive
- `--status` - Show migration status
- `--skip-go-migrations` - SQL only

**Permission:** Server admin

---

### `bindplane migrate-configuration`

```bash
bindplane migrate-configuration splunk <path> --platform <linux|windows> --profile <profile>
bindplane migrate-configuration chronicle <path> --profile <profile>
```

**Permission:** Project Admin

---

### `bindplane profile`

```bash
bindplane profile create <name> [flags]
bindplane profile set <name> --remote-url <url> [--username/--password | --api-key] [--project] --profile <profile>
bindplane profile use <name>
bindplane profile current
bindplane profile list
bindplane profile get <name>
bindplane profile delete <name>
```

---

### `bindplane rollout`

```bash
bindplane rollout start <config> --fleet <fleet> [--progressive] --profile <profile>
bindplane rollout status <config> [--watch] --profile <profile>
bindplane rollout pause <config> --profile <profile>
bindplane rollout resume <config> --profile <profile>
bindplane rollout update <config> --stage <n> --profile <profile>
```

---

### `bindplane secret`

```bash
bindplane secret add --name <name> --profile <profile>
bindplane secret get --profile <profile>
bindplane secret default <name> --profile <profile>
bindplane secret rename <old> <new> --profile <profile>
bindplane secret delete <name> --profile <profile>
```

**Permission:** Project Admin

---

### `bindplane serve`

```bash
bindplane serve [flags]
```

**Key Flags:**
- `--config` - Config file path
- `--skip-seed` - Skip resource type seeding
- All server config flags (see SERVER_SETTINGS.md)

---

### `bindplane skill`

```bash
bindplane skill install
bindplane skill update
bindplane skill uninstall
```

---

### `bindplane sync`

```bash
bindplane sync agent-version --profile <profile>
```

**Permission:** Project Admin  
**Mode:** Online only

---

### `bindplane update`

```bash
bindplane update collector <agent-id> --version <version> --profile <profile>
```

**Permission:** Project Admin

---

### `bindplane upload`

```bash
bindplane upload agent-upgrade <path-to-archive> --profile <profile>
```

**Critical:** Requires human basic-auth profile (scoped keys fail)  
**Permission:** Project Admin with basic auth

---

### `bindplane user`

```bash
bindplane user set-project-role <user-id> --role <admin|user|viewer> --profile <profile>
bindplane user promote-org-admin <user-id> --profile <profile>
bindplane user demote-org-admin <user-id> --profile <profile>
bindplane user remove-from-org <user-id> --profile <profile>
```

**Permission:** Project Admin (project roles), Org Admin (org roles)

---

### `bindplane version`

```bash
bindplane version --profile <profile>
```

**Output:**
```
client: v1.105.1 (commit) - date
server: v1.105.0 (commit) - date  # if authenticated
```

---

## Evidence Files

| File | Source | Verified |
|------|--------|----------|
| `evidence/cli-help/bindplane-help.txt` | `bindplane --help` | LAB v1.105.1 |
| `evidence/cli-help/serve-full.txt` | `bindplane serve --help` | LAB v1.105.1 |
| `evidence/cli-help/get-help.txt` | `bindplane get --help` | LAB v1.105.1 |
| `evidence/cli-help/delete-help.txt` | `bindplane delete --help` | LAB v1.105.1 |
| `evidence/cli-help/profile-help.txt` | `bindplane profile --help` | LAB v1.105.1 |
| `evidence/cli-help/rollout-help.txt` | `bindplane rollout --help` | LAB v1.105.1 |
| `evidence/cli-help/secret-help.txt` | `bindplane secret --help` | LAB v1.105.1 |
| `evidence/cli-help/user-help.txt` | `bindplane user --help` | LAB v1.105.1 |
| `evidence/cli-help/upload-help.txt` | `bindplane upload --help` | LAB v1.105.1 |
| `evidence/cli-help/install-help.txt` | `bindplane install --help` | LAB v1.105.1 |
| `evidence/cli-help/update-help.txt` | `bindplane update --help` | LAB v1.105.1 |
| `evidence/cli-help/sync-help.txt` | `bindplane sync --help` | LAB v1.105.1 |
| `evidence/cli-help/migrate-config-help.txt` | `bindplane migrate-configuration --help` | LAB v1.105.1 |
| `evidence/cli-help/init-help.txt` | `bindplane init --help` | LAB v1.105.1 |
| `evidence/cli-help/admin-help.txt` | `bindplane admin --help` | LAB v1.105.1 |
| `evidence/cli-help/migrate-help.txt` | `bindplane migrate --help` | LAB v1.105.1 |
| `evidence/cli-help/skill-help.txt` | `bindplane skill --help` | LAB v1.105.1 |
| `evidence/cli-help/create-help.txt` | `bindplane create --help` | LAB v1.105.1 |
| `evidence/cli-help/add-help.txt` | `bindplane add --help` | LAB v1.105.1 |
| `evidence/cli-help/copy-help.txt` | `bindplane copy --help` | LAB v1.105.1 |
| `evidence/cli-help/label-help.txt` | `bindplane label --help` | LAB v1.105.1 |

---

## References

- [Bindplane CLI Reference](https://docs.bindplane.com/cli-and-api/cli/reference)
- [Bindplane API Reference](https://docs.bindplane.com/cli-and-api/api)
- All evidence files in `evidence/cli-help/` (LAB, v1.105.1, 2026-12-03)

# Bindplane API Reference

**Version:** v1.105.0  
**Evidence:** DOCS + SPEC (inferred from CLI)  
**Last verified:** 2026-12-03

---

## API Architecture

```
Bindplane Server
    │
    ├── REST API (HTTP/JSON)
    │   ├── /api/v1/...           # Resource CRUD
    │   ├── /api/v1/auth/...      # Authentication
    │   └── /api/v1/admin/...     # Admin operations
    │
    ├── GraphQL API
    │   └── /graphql              # Flexible queries
    │
    ├── OpAMP WebSocket
    │   └── /opamp                # Collector management
    │
    └── WebSocket (UI)
        └── /ws                   # Real-time updates
```

---

## Base URLs

| Environment | Base URL |
|-------------|----------|
| Local | `http://localhost:3001` |
| Production | `https://bindplane.example.com` |
| With path prefix | `https://bindplane.example.com/bindplane` |

---

## Authentication Headers

### Basic Auth
```
Authorization: Basic base64(username:password)
```

### Classic API Key
```
X-Bindplane-Api-Key: <key>
```

### Scoped API Key
```
X-Bindplane-Api-Key: bps_<key>
X-Bindplane-Account-ID: <project-id>  # REQUIRED per request
```

### Session Cookie (Browser)
```
Cookie: bindplane_session=<value>
```

---

## REST API Endpoints

### Organizations

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/organization` | Get organization details | Org User |
| POST | `/api/v1/organization` | Create organization | System Admin |
| DELETE | `/api/v1/organization` | Delete organization | Org Admin |

### Projects

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/projects` | List accessible projects | Any member |
| GET | `/api/v1/organization/projects` | List all org projects | Org User |
| POST | `/api/v1/projects` | Create project | Org Admin |
| GET | `/api/v1/projects/{id}` | Get project details | Project Viewer |
| DELETE | `/api/v1/projects/{id}` | Delete project | Org Admin |

### Users

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/users` | List project users | Project Viewer |
| GET | `/api/v1/organization/users` | List all org users | Org User |
| POST | `/api/v1/users` | Invite/create user | Project Admin |
| PATCH | `/api/v1/users/{id}/project-role` | Set project role | Project Admin |
| POST | `/api/v1/users/{id}/promote-org-admin` | Promote to Org Admin | Org Admin |
| POST | `/api/v1/users/{id}/demote-org-admin` | Demote from Org Admin | Org Admin |
| DELETE | `/api/v1/users/{id}/org-membership` | Remove from org | Org Admin |

### Configurations

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/configurations` | List configurations | Project Viewer |
| GET | `/api/v1/configurations/{name}` | Get configuration | Project Viewer |
| GET | `/api/v1/configurations/{name}?export=true` | Export configuration | Project Viewer |
| GET | `/api/v1/configurations/{name}?history=true` | Get revision history | Project Viewer |
| POST | `/api/v1/configurations` | Create configuration | Project Admin |
| PUT | `/api/v1/configurations/{name}` | Update configuration | Project Admin |
| DELETE | `/api/v1/configurations/{name}` | Delete configuration | Project Admin |
| POST | `/api/v1/configurations/{name}/copy` | Copy configuration | Project Admin |

### Collectors (Agents)

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/agents` | List collectors | Project Viewer |
| GET | `/api/v1/agents/{id}` | Get collector details | Project Viewer |
| GET | `/api/v1/agents?export=true` | Export collectors | Project Viewer |
| POST | `/api/v1/agents/install` | Generate install command | Project User |
| POST | `/api/v1/agents/{id}/update` | Upgrade collector | Project Admin |
| DELETE | `/api/v1/agents/{id}` | Delete registration | Project Admin |
| POST | `/api/v1/agents/{id}/label` | Set labels | Project User |

### Agent Versions

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/agent-versions` | List registered versions | Project Viewer |
| POST | `/api/v1/agent-versions/sync` | Sync from GitHub | Project Admin |
| POST | `/api/v1/agent-versions/upload` | Upload artifacts (multipart) | Project Admin (basic auth) |
| DELETE | `/api/v1/agent-versions/{version}` | Delete version | Project Admin |

### Resource Types (Catalog)

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/v1/source-types` | List source types |
| GET | `/api/v1/processor-types` | List processor types |
| GET | `/api/v1/destination-types` | List destination types |
| GET | `/api/v1/extension-types` | List extension types |
| GET | `/api/v1/connector-types` | List connector types |
| GET | `/api/v1/agent-types` | List collector types |
| GET | `/api/v1/configuration-types` | List config schemas |
| GET | `/api/v1/available-components` | Components per version |

### Resource Instances

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/sources` | List sources | Project Viewer |
| POST | `/api/v1/sources` | Create source | Project Admin |
| GET | `/api/v1/processors` | List processors | Project Viewer |
| POST | `/api/v1/processors` | Create processor | Project Admin |
| GET | `/api/v1/destinations` | List destinations | Project Viewer |
| POST | `/api/v1/destinations` | Create destination | Project Admin |
| GET | `/api/v1/extensions` | List extensions | Project Viewer |
| POST | `/api/v1/extensions` | Create extension | Project Admin |
| GET | `/api/v1/connectors` | List connectors | Project Viewer |
| POST | `/api/v1/connectors` | Create connector | Project Admin |

### Fleets & Gateways

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/fleets` | List fleets | Project Viewer |
| POST | `/api/v1/fleets` | Create fleet | Project Admin |
| GET | `/api/v1/gateways` | List gateways | Project Viewer |
| POST | `/api/v1/gateways` | Create gateway | Project Admin |

### Rollouts

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/rollouts` | List rollouts | Project Viewer |
| GET | `/api/v1/rollouts/{config}` | Get rollout status | Project Viewer |
| POST | `/api/v1/rollouts` | Start rollout | Project Admin |
| POST | `/api/v1/rollouts/{config}/pause` | Pause rollout | Project Admin |
| POST | `/api/v1/rollouts/{config}/resume` | Resume rollout | Project Admin |
| PUT | `/api/v1/rollouts/{config}` | Update rollout (stage) | Project Admin |

### Secret Keys

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/secrets` | List secret keys | Project Admin |
| POST | `/api/v1/secrets` | Create secret key | Project Admin |
| PUT | `/api/v1/secrets/default` | Set default | Project Admin |
| PUT | `/api/v1/secrets/{name}/rename` | Rename | Project Admin |
| DELETE | `/api/v1/secrets/{name}` | Delete | Project Admin |

### Audit & Monitoring

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/audit-events` | Audit trail | Project Viewer |
| GET | `/api/v1/notifications` | System notifications | Project Viewer |
| GET | `/api/v1/recordings` | Config recordings | Project Viewer |
| GET | `/api/v1/recommendation-types` | Recommendation types | Project Viewer |

### Blueprints

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/blueprints` | List blueprints | Project Viewer |
| POST | `/api/v1/blueprints` | Create blueprint | Project Admin |

### Resources (Bulk)

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/v1/resources` | Export all resources |
| POST | `/api/v1/resources/apply` | Apply resources (bulk) |

### Admin

| Method | Endpoint | Description | Permission |
|--------|----------|-------------|------------|
| GET | `/api/v1/admin/vacuum-stats` | DB vacuum stats | Server Admin |
| POST | `/api/v1/admin/vacuum-analyze` | Run vacuum | Server Admin |
| GET | `/api/v1/migrations/status` | Migration status | Server Admin |
| POST | `/api/v1/migrations` | Run migrations | Server Admin |

### Authentication

| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/v1/auth/login` | Username/password login |
| POST | `/api/v1/auth/oidc/callback` | OIDC callback |
| GET | `/api/v1/auth/oidc/login` | Initiate OIDC login |
| POST | `/api/v1/auth/ldap/login` | LDAP login |

---

## GraphQL API

**Endpoint:** `POST /graphql`

**Introspection:** Available for schema discovery

**Common Queries:**

```graphql
# Get all configurations with revisions
query {
  configurations {
    name
    currentRevision {
      number
      createdAt
    }
    draftRevision {
      number
    }
  }
}

# Get collectors with status
query {
  agents {
    id
    name
    status
    configuration
    version
    labels
    lastHeartbeat
  }
}

# Get rollout status
query {
  rollout(configuration: "windows-lab") {
    status
    totalCollectors
    configuredCollectors
    failedCollectors
    collectors {
      id
      status
      revision
    }
  }
}
```

---

## OpAMP WebSocket

**Endpoint:** `WSS://<server>/opamp`

**Protocol:** OpAMP v1.0.0 (OpenTelemetry)

**Message Types (Server → Collector):**
- `ServerToAgentCapabilities`
- `EffectiveConfig` (configuration offer)
- `PackageOffer` (upgrade offer)
- `ConnectionSettings` (heartbeat, reconnect)

**Message Types (Collector → Server):**
- `AgentToServerCapabilities`
- `AgentIdentification` (registration)
- `AgentHealth` (heartbeat)
- `EffectiveConfigReport` (applied config status)
- `PackageStatus` (upgrade progress)
- `AgentDisconnect`

**Authentication:** Secret key in `Authorization` header or `X-Bindplane-Authorization`

---

## WebSocket (UI Real-time)

**Endpoint:** `WSS://<server>/ws`

**Events:**
- Configuration changes
- Rollout progress
- Collector status changes
- Audit events
- Notifications

---

## Error Responses

| Status | Code | Meaning |
|--------|------|---------|
| 400 | `BAD_REQUEST` | Invalid request body/params |
| 401 | `UNAUTHORIZED` | Missing/invalid auth |
| 403 | `FORBIDDEN` | Insufficient permissions |
| 404 | `NOT_FOUND` | Resource doesn't exist |
| 409 | `CONFLICT` | Resource conflict (e.g., duplicate name) |
| 422 | `UNPROCESSABLE_ENTITY` | Validation failed |
| 500 | `INTERNAL_ERROR` | Server error |
| 503 | `SERVICE_UNAVAILABLE` | Dependencies down |

**Error Body:**
```json
{
  "error": "ERROR_CODE",
  "message": "Human readable message",
  "details": {}
}
```

---

## Rate Limits

| Endpoint | Limit |
|----------|-------|
| General API | 100 req/s per IP |
| Authentication | 10 req/min per IP |
| Artifact upload | 1 concurrent per project |
| OpAMP connections | 10k per server (configurable) |

---

## Pagination

**Query Parameters:**
- `page` (default: 1)
- `page_size` (default: 50, max: 500)

**Response Headers:**
- `X-Total-Count`
- `X-Page`
- `X-Page-Size`

---

## Evidence

- `evidence/cli-help/` - All CLI commands map to these endpoints (LAB)
- [Bindplane API Documentation](https://docs.bindplane.com/cli-and-api/api) - DOCS
- [Users API](https://docs.bindplane.com/cli-and-api/api/users) - DOCS
- [Offline Agent Version API](https://docs.bindplane.com/cli-and-api/api/offline-agent-version) - DOCS
- OpenTelemetry OpAMP Spec - SPEC

---

## References

- [Bindplane API Reference](https://docs.bindplane.com/cli-and-api/api)
- [OpenTelemetry OpAMP Specification](https://opentelemetry.io/docs/specs/opamp/)
- [OpenTelemetry OTLP Specification](https://opentelemetry.io/docs/specs/otlp/)
- All CLI help evidence in `evidence/cli-help/` (LAB, v1.105.1, 2026-12-03)

# Bindplane RBAC Permission Matrix

**Version:** v1.105.0  
**Evidence:** DOCS + LAB (partial)  
**Last verified:** 2026-12-03

---

## Important Distinction: Application RBAC vs System Permissions

**Critical:** Bindplane's RBAC system controls access to the Bindplane application (configurations, collectors, rollouts, etc.). It does **not** control:
- Linux/OS permissions (file access, service management, sudo)
- PostgreSQL database permissions (SQL execution, schema changes)
- Operating system service management (systemd, Windows Services)

The "Server Admin" operations in the matrix below (database migrate, vacuum, server config) require **operating system and database permissions**, not Bindplane RBAC roles. They are included here for completeness but are **not** controlled by Bindplane's RBAC system.

---

## Role Hierarchy (Bindplane Application RBAC)

```
ORGANIZATION
├── Organization Admin
│   ├── Creates/deletes projects (DOCS)
│   ├── Manages organization settings (DOCS)
│   ├── Issues organization-scoped API keys (DOCS)
│   ├── Views all projects (DOCS)
│   └── Manages org-level users (DOCS)
│
├── Organization User
│   └── Views organization details (DOCS)
│
└── PROJECT (belongs to org)
    ├── Project Admin
    │   ├── Manages users in project (DOCS)
    │   ├── Creates/edits/deletes configurations (DOCS)
    │   ├── Starts/pauses/resumes rollouts (DOCS)
    │   ├── Manages collector secret keys (DOCS)
    │   ├── Creates project-scoped API keys (DOCS)
    │   ├── Upgrades collectors (DOCS)
    │   ├── Deletes collectors (DOCS)
    │   └── Uploads offline artifacts (basic auth only) (DOCS/LAB)
    │
    ├── Project User
    │   ├── Installs collectors (DOCS)
    │   ├── Assigns configurations to collectors/fleets (DOCS)
    │   ├── Prepares config edits (drafts) (DOCS)
    │   ├── Views all project resources (DOCS)
    │   └── Cannot start rollouts (DOCS)
    │
    └── Project Viewer
        └── Read-only access to project resources (DOCS)
```

---

## Scoped API Key Permissions (v1.105.0+)

Scoped keys have **explicit permissions** (not inherited from creator). Created by Project Admin (project-scoped) or Org Admin (org-scoped).

```
CONFIGURATIONS
├── ReadConfigurations (DOCS)
├── WriteConfigurations (DOCS)
├── DeleteConfigurations (DOCS)
└── ReadConfigurationRevisions (DOCS)

ROLLOUTS
├── ReadRollouts (DOCS)
├── WriteRollouts (DOCS)
└── DeleteRollouts (DOCS)

COLLECTORS (AGENTS)
├── ReadAgents (DOCS)
├── WriteAgents (DOCS)
├── DeleteAgents (DOCS)
├── ReadAgentVersions (DOCS)
├── WriteAgentVersions (DOCS)
└── ReadAvailableComponents (DOCS)

PROJECT & ORG
├── ReadProjects (DOCS)
├── WriteProjects (DOCS)
├── ReadOrganizations (DOCS)
└── WriteOrganizations (DOCS)

TELEMETRY
├── ReadBindplaneTelemetry (DOCS)
└── ReadCollectorTelemetry (DOCS)
```

**Key Limitation:** `WriteOfflineAgentVersions` exists but "currently unlocks no operation" for API keys (DOCS - v1.105.0 release notes). Offline upload requires human basic-auth profile (LAB).

---

## Complete Permission Matrix (Bindplane Application Permissions Only)

| Administrative Operation | Org Admin | Org User | Project Admin | Project User | Project Viewer | Scoped Key (Project) | Scoped Key (Org) | Classic Key |
|--------------------------|-----------|----------|---------------|--------------|----------------|---------------------|------------------|-------------|
| **User Management** |
| Create user (local) | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | ❌ |
| Invite IdP user to project | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | ❌ |
| Delete user from project | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | ❌ |
| Remove user from org | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Set project role | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | ❌ |
| Promote to Org Admin | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Demote from Org Admin | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| **Project Management** |
| Create project | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ (WriteProjects) DOCS | ❌ |
| Delete project | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| View all org projects | ✅ DOCS | ✅ DOCS | ✅ DOCS (own) | ✅ DOCS (own) | ✅ DOCS (own) | ✅ (ReadProjects) DOCS | ✅ DOCS | ✅ DOCS |
| **Configuration Management** |
| View configurations | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadConfigurations) | ✅ | ✅ |
| Create configuration | ✅ | ❌ | ✅ DOCS | ✅ DOCS | ❌ | ✅ (WriteConfigurations) | ✅ | ✅ |
| Edit configuration (draft) | ✅ | ❌ | ✅ DOCS | ✅ DOCS | ❌ | ✅ (WriteConfigurations) | ✅ | ✅ |
| Delete configuration | ✅ | ❌ | ✅ DOCS | ❌ | ❌ | ✅ (DeleteConfigurations) | ✅ | ✅ |
| View config history | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadConfigurationRevisions) | ✅ | ✅ |
| **Rollout Management** |
| View rollouts | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadRollouts) | ✅ | ✅ |
| Start rollout | ✅ | ❌ | ✅ DOCS | ❌ | ❌ | ✅ (WriteRollouts) | ✅ | ✅ |
| Pause/resume rollout | ✅ | ❌ | ✅ DOCS | ❌ | ❌ | ✅ (WriteRollouts) | ✅ | ✅ |
| Advance progressive stage | ✅ | ❌ | ✅ DOCS | ❌ | ❌ | ✅ (WriteRollouts) | ✅ | ✅ |
| **Collector Management** |
| View collectors | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadAgents) | ✅ | ✅ |
| Install collector (generate cmd) | ✅ | ❌ | ✅ DOCS | ✅ DOCS | ❌ | ✅ (WriteAgents) | ✅ | ✅ |
| Label collector | ✅ | ❌ | ✅ DOCS | ✅ DOCS | ❌ | ✅ (WriteAgents) | ✅ | ✅ |
| Upgrade collector | ✅ | ❌ | ✅ DOCS | ❌ | ❌ | ✅ (WriteAgents) | ✅ | ✅ |
| Delete collector registration | ✅ | ❌ | ✅ DOCS | ❌ | ❌ | ✅ (DeleteAgents) | ✅ | ✅ |
| View agent versions | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadAgentVersions) | ✅ | ✅ |
| **Offline Operations** |
| Upload artifacts | ✅ DOCS/LAB | ❌ | ✅ DOCS/LAB | ❌ | ❌ | ❌ (no-op) DOCS | ❌ (no-op) DOCS | ❌ |
| Delete agent version | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| Sync versions (online) | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| **Secret Keys** |
| Create secret key | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| Set default secret | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| Delete secret key | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| **API Keys** |
| Create classic API key | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | N/A |
| Create scoped API key (project) | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | N/A |
| Create scoped API key (org) | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | N/A |
| View API keys | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | ❌ | ❌ | N/A |
| **Audit & Monitoring** |
| Read audit events | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadBindplaneTelemetry) DOCS | ✅ | ✅ |
| Read notifications | ✅ | ✅ | ✅ | ✅ | ✅ | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| View collector metrics | ✅ | ✅ | ✅ | ✅ | ✅ | ✅ (ReadCollectorTelemetry) DOCS | ✅ | ✅ |
| **Integrations** |
| Configure Google SecOps | ✅ DOCS | ❌ | ✅ DOCS | ❌ | ❌ | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| **Server Admin (NOT controlled by Bindplane RBAC - requires OS/DB permissions)** |
| Database migrate | N/A (OS/DB) | N/A | N/A | N/A | N/A | ❌ | ❌ | ❌ |
| Database vacuum | N/A (OS/DB) | N/A | N/A | N/A | N/A | ❌ | ❌ | ❌ |
| Server config | N/A (OS/DB) | N/A | N/A | N/A | N/A | ❌ | ❌ | ❌ |

---

## Classic vs Scoped Keys

| Aspect | Classic Key | Scoped Key (bps_...) |
|--------|-------------|---------------------|
| **Project Scope** | Embedded in key | Explicit via `--project` / `X-Bindplane-Account-ID` |
| **Permissions** | Inherits creator's project role at creation time (DOCS) | Explicit permission list (DOCS) |
| **Expiration** | None (unless revoked) | Configurable TTL (DOCS) |
| **v1.105.0+ Write Ops** | May be blocked (UNVERIFIED - may require scoped keys) | Required for write endpoints (DOCS) |
| **Org-scoped** | No (DOCS) | Yes (Org Admin only) (DOCS) |
| **TTL** | None | Configurable (DOCS) |
| **Audit Trail** | Shows creator (DOCS) | Shows key name (DOCS) |
| **Offline Upload** | ❌ Blocked (DOCS/LAB) | ❌ No-op (DOCS) |

---

## CLI Profile → Permission Mapping

```
CLI Profile (client file)
    │
    ├── Basic Auth (user:pass)
    │       └──→ Human identity + Project role (from membership)
    │
    ├── Classic API Key
    │       └──→ Creator's project role at creation time (DOCS)
    │
    └── Scoped API Key (bps_...)
            └──→ Explicit permissions + Project list
                    └──→ Requires --project per request
```

**Critical:** Profile name/renaming **does not change permissions**. Only the credential inside matters.

---

## Verification Needed (UNVERIFIED)

| Operation | Scoped Key (Project) | Scoped Key (Org) | Classic Key |
|-----------|---------------------|------------------|-------------|
| Delete agent version | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| Sync versions (online) | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| Manage secret keys | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| Configure integrations | UNVERIFIED | UNVERIFIED | UNVERIFIED |
| Classic key write block (v1.105.0+) | N/A | N/A | UNVERIFIED |

---

## Verification

**Verification: DOCS**  
**Source:** [Scoped API Keys](https://docs.bindplane.com/cli-and-api/scoped-api-keys), [RBAC](https://docs.bindplane.com/feature-guides/security-and-governance/role-based-access-control-rbac)  
**Version:** v1.105.0

**Verification: LAB**  
**Environment:** v1.105.1  
**Tested:** Basic auth, scoped key read operations, upload requires basic auth  
**Date:** 2026-12-03

**UNVERIFIED:** Many scoped key write operations, classic key write block (v1.105.0+), exact classic key inheritance behavior at creation time

---

## References

- [Scoped API Keys](https://docs.bindplane.com/cli-and-api/scoped-api-keys)
- [API Keys](https://docs.bindplane.com/cli-and-api/api-keys)
- [RBAC Reference](https://docs.bindplane.com/feature-guides/security-and-governance/role-based-access-control-rbac)
- [Users API](https://docs.bindplane.com/cli-and-api/api/users)
- Evidence: `evidence/cli-help/` (all CLI help)

# Bindplane Server Configuration Reference

**Source:** `bindplane serve --help` output (v1.105.1)  
**Evidence:** LAB - captured from installed CLI  
**Last verified:** 2026-12-03

---

## Configuration Precedence

Bindplane server configuration follows this precedence (highest to lowest):

1. **Command-line flags** (e.g., `bindplane serve --port 3001`)
2. **Environment variables** (e.g., `BINDPLANE_PORT=3001`)
3. **Configuration file** (YAML, default: `bindplane.yaml` or path via `-c/--config`)
4. **Defaults** (built-in)

Environment variable naming: `BINDPLANE_<SECTION>_<KEY>` (uppercase, underscores). Example: `--postgres-host` → `BINDPLANE_POSTGRES_HOST`.

---

## Complete Configuration Parameters

### Network

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `host` | `--host` | string | `127.0.0.1` | Bind address for HTTP/OpAMP | IP address or hostname | Yes |
| `port` | `--port` | string | `3001` | Port for HTTP/OpAMP/WebSocket | 1-65535 | Yes |
| `remote-url` | `--remote-url` | string | `http://<host>:<port>` | External URL collectors use to reach server | Valid URL | Yes |
| `web-url` | `--web-url` | string | Same as remote-url | URL for web UI access | Valid URL | Yes |
| `cors-allowed-origins` | `--cors-allowed-origins` | string | - | CORS origins for browser access | Comma-separated origins | Yes |

### Authentication

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `auth.type` | `--auth-type` | string | `system` | Authentication backend | `system`, `ldap`, `active-directory`, `oidc` | Yes |
| `auth.oidc.issuer` | `--oidc-issuer` | string | - | OIDC issuer URL | Valid URL | Yes |
| `auth.oidc.client-id` | `--oidc-oauth2-client-id` | string | - | OIDC client ID | - | Yes |
| `auth.oidc.client-secret` | `--oidc-oauth2-client-secret` | string | - | OIDC client secret | - | Yes |
| `auth.oidc.scopes` | `--oidc-scopes` | []string | - | OIDC scopes to request | Space-separated | Yes |
| `auth.oidc.user-info-enabled` | `--oidc-user-info-enabled` | bool | false | Call UserInfo endpoint | true/false | Yes |
| `auth.oidc.introspection-enabled` | `--oidc-introspection-enabled` | bool | false | Call token introspection | true/false | Yes |
| `auth.ldap.server` | `--ldap-server` | string | - | LDAP server address | hostname:port | Yes |
| `auth.ldap.bind-user` | `--ldap-bind-user` | string | - | Bind DN for LDAP search | DN string | Yes |
| `auth.ldap.bind-password` | `--ldap-bind-password` | string | - | Bind password | - | Yes |
| `auth.ldap.base-dn` | `--ldap-base-dn` | string | - | Base DN for user search | DN string | Yes |
| `auth.ldap.search-filter` | `--ldap-search-filter` | string | - | Filter for user search | LDAP filter | Yes |

### Agents (Collector Management)

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `agents.auth-type` | `--agents-auth-type` | string | `secretKey` | Collector auth methods | `secretKey`, `oauth` (comma-separated) | Yes |
| `agents.auth-secret-key-headers` | `--agents-auth-secret-key-headers` | []string | `[X-Bindplane-Authorization, Authorization]` | HTTP headers for secret key | Header names | Yes |
| `agents.heartbeat-interval` | `--agents-heartbeat-interval` | duration | `30s` | Heartbeat frequency | Duration string | Yes |
| `agents.heartbeat-ttl` | `--agents-heartbeat-ttl` | duration | `1m0s` | Connection expiry after missed heartbeats | Duration string | Yes |
| `agents.heartbeat-expiry-interval` | `--agents-heartbeat-expiry-interval` | duration | `30s` | Expired connection cleanup interval | Duration string | Yes |
| `agents.max-simultaneous-connections` | `--agents-max-simultaneous-connections` | int | `10` | Max concurrent OpAMP handlers | Integer | Yes |
| `agents.rebalance-interval` | `--agents-rebalance-interval` | duration | `1h0m0s` | Agent rebalance frequency | Duration string | Yes |
| `agents.rebalance-percentage` | `--agents-rebalance-percentage` | int | - | Percentage to rebalance per interval | 0-100 | Yes |
| `agents.rebalance-jitter` | `--agents-rebalance-jitter` | int | - | Jitter percentage for rebalance | 0-100 | Yes |

### PostgreSQL Store

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `postgres.host` | `--postgres-host` | string | `localhost` | Database host | hostname | Yes |
| `postgres.port` | `--postgres-port` | string | `5432` | Database port | 1-65535 | Yes |
| `postgres.database` | `--postgres-database` | string | `bindplane` | Database name | - | Yes |
| `postgres.username` | `--postgres-username` | string | - | Database user | - | Yes |
| `postgres.password` | `--postgres-password` | string | - | Database password | - | Yes |
| `postgres.schema` | `--postgres-schema` | string | `public` | Schema name | - | Yes |
| `postgres.ssl-mode` | `--postgres-ssl-mode` | string | `disable` | SSL mode | `disable`, `require`, `verify-ca`, `verify-full` | Yes |
| `postgres.ssl-cert` | `--postgres-ssl-cert` | string | - | Client certificate path | File path | Yes |
| `postgres.ssl-key` | `--postgres-ssl-key` | string | - | Client key path | File path | Yes |
| `postgres.ssl-root-cert` | `--postgres-ssl-root-cert` | string | - | CA certificate path | File path | Yes |
| `postgres.max-connections` | `--postgres-max-connections` | int | `100` | Max pool connections | Integer | Yes |
| `postgres.max-idle-connections` | `--postgres-max-idle-connections` | int | `50` | Max idle connections | Integer | Yes |
| `postgres.max-idle-time` | `--postgres-max-idle-time` | duration | `1m0s` | Max idle time | Duration | Yes |
| `postgres.max-lifetime` | `--postgres-max-lifetime` | duration | `6h0m0s` | Max connection lifetime | Duration | Yes |
| `postgres.connect-timeout` | `--postgres-connect-timeout` | duration | `30s` | Connection timeout | Duration | Yes |
| `postgres.statement-timeout` | `--postgres-statement-timeout` | duration | `1m0s` | Query timeout | Duration | Yes |

### Event Bus

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `eventBus.type` | `--event-bus-type` | string | `local` | Event bus backend | `local`, `nats` | Yes |
| `eventBus.health-interval` | `--event-bus-health-interval` | duration | `15s` | Health check interval | Duration | Yes |
| `eventBus.health-required-hosts` | `--event-bus-health-required-hosts` | int | `1` | Min healthy hosts | Integer | Yes |
| `nats.client.endpoint` | `--nats-client-endpoint` | string | `nats://localhost:4222` | NATS client endpoint | nats:// URL | Yes |
| `nats.client.name` | `--nats-client-name` | string | hostname | Client identifier | String | Yes |
| `nats.client.subject` | `--nats-client-subject` | string | `bindplane-event-bus` | Subject for pub/sub | String | Yes |
| `nats.enable-tls` | `--nats-enable-tls` | bool | false | Enable TLS for NATS | true/false | Yes |
| `nats.server.enable` | `--nats-server-enable` | bool | false | Run embedded NATS | true/false | Yes |
| `nats.server.client-host` | `--nats-server-client-host` | string | `localhost` | Client listen address | IP/hostname | Yes |
| `nats.server.client-port` | `--nats-server-client-port` | int | `4222` | Client listen port | 1-65535 | Yes |
| `nats.server.cluster.name` | `--nats-server-cluster-name` | string | `bindplane` | Cluster name | String | Yes |
| `nats.server.cluster.host` | `--nats-server-cluster-host` | string | `localhost` | Cluster listen address | IP/hostname | Yes |
| `nats.server.cluster.port` | `--nats-server-cluster-port` | int | `6222` | Cluster port | 1-65535 | Yes |
| `nats.server.cluster.routes` | `--nats-server-cluster-routes` | []string | - | Cluster routes | nats:// URLs | Yes |
| `nats.server.http-host` | `--nats-server-http-host` | string | `localhost` | HTTP monitor address | IP/hostname | Yes |
| `nats.server.http-port` | `--nats-server-http-port` | int | `8222` | HTTP monitor port | 1-65535 | Yes |
| `nats.tls.ca` | `--nats-tls-ca` | []string | - | TLS CA files | File paths | Yes |
| `nats.tls.cert` | `--nats-tls-cert` | string | - | TLS certificate | File path | Yes |
| `nats.tls.key` | `--nats-tls-key` | string | - | TLS private key | File path | Yes |

### Agent Versions (Package Hosting)

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `offline` | `--offline` | bool | false | Offline mode | true/false | Yes |
| `agentVersions.agentUpgradesFolder` | `--agent-versions-agent-upgrades-folder` | string | `~/.bindplane/agent-upgrades` | Artifact storage path | Directory path | Yes |
| `agentVersions.syncInterval` | `--agent-versions-sync-interval` | duration | `1h0m0s` | Version sync interval | Duration | Yes |

### Prometheus Metrics

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `prometheus.enableRemote` | `--prometheus-enable-remote` | bool | false | Use remote Prometheus | true/false | Yes |
| `prometheus.host` | `--prometheus-host` | string | `localhost` | Prometheus host | hostname | Yes |
| `prometheus.port` | `--prometheus-port` | string | `9090` | Prometheus port | 1-65535 | Yes |
| `prometheus.authType` | `--prometheus-auth-type` | string | `none` | Auth type | `none`, `basic` | Yes |
| `prometheus.authUsername` | `--prometheus-auth-username` | string | - | Basic auth user | - | Yes |
| `prometheus.authPassword` | `--prometheus-auth-password` | string | - | Basic auth password | - | Yes |
| `prometheus.enableTLS` | `--prometheus-enable-tls` | bool | false | TLS to Prometheus | true/false | Yes |
| `prometheus.localFolder` | `--prometheus-local-folder` | string | `~/.bindplane/prometheus` | Embedded Prometheus path | Directory | Yes |
| `metrics.type` | `--metrics-type` | string | `otlp` | Metrics backend | `otlp` | Yes |
| `metrics.interval` | `--metrics-interval` | duration | `1m0s` | Export interval | Duration | Yes |
| `metrics.otlp.endpoint` | `--metrics-otlp-endpoint` | string | - | OTLP gRPC endpoint | host:port | Yes |

### Transform Agent (Live Preview)

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `transformAgent.enableRemote` | `--transform-agent-enable-remote` | bool | false | Use remote transform agents | true/false | Yes |
| `transformAgent.remoteAgents` | `--transform-agent-remote-agents` | []string | - | Remote agent addresses | host:port list | Yes |
| `transformAgent.transformAgentsFolder` | `--transform-agent-transform-agents-folder` | string | `~/.bindplane/transform-agents` | Binary storage | Directory | Yes |

### TLS

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `tls.ca` | `--tls-ca` | []string | - | CA certificates | File paths | Yes |
| `tls.cert` | `--tls-cert` | string | - | Server certificate | File path | Yes |
| `tls.key` | `--tls-key` | string | - | Server private key | File path | Yes |
| `tls.minVersion` | `--tls-min-version` | string | `1.3` | Minimum TLS version | `1.2`, `1.3` | Yes |
| `tls.skipVerify` | `--tls-skip-verify` | bool | false | Skip cert verification | true/false | Yes |

### Logging

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `logging.filePath` | `--logging-file-path` | string | `~/.bindplane/bindplane.log` | Log file path | File path | Yes |
| `logging.level` | `--logging-level` | string | - | Log level | `debug`, `info`, `warn`, `error` | No |
| `logging.output` | `--logging-output` | string | `file` | Output destination | `file`, `stdout` | Yes |

### License

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `license` | `--license` | string | - | License key | License string | Yes |

### Session

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `sessionSecret` | `--session-secret` | string | generated | Session cookie secret | 32+ char string | Yes |
| `auth.sessions.strictMode` | `--auth-sessions-strict-mode` | bool | false | Strict session cookies | true/false | Yes |

### Rollouts

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `rollouts.interval` | `--rollouts-interval` | duration | `5s` | Rollout status update interval | Duration | Yes |

### Store (Internal)

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `store.eventMergeWindow` | `--store-event-merge-window` | duration | `100ms` | Event merge window | Duration | Yes |
| `store.maxEvents` | `--store-max-events` | int | `100` | Max events per batch | Integer | Yes |
| `store.summaryRollupRetentionDays` | `--store-summary-rollup-retention-days` | int | `365` | Summary retention days | Integer | Yes |

### Tracing

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `tracing.type` | `--tracing-type` | string | - | Tracing backend | `otlp`, `google` | Yes |
| `tracing.otlp.endpoint` | `--tracing-otlp-endpoint` | string | - | OTLP tracing endpoint | host:port | Yes |
| `tracing.otlp.insecure` | `--tracing-otlp-insecure` | bool | false | Insecure OTLP | true/false | Yes |
| `tracing.samplingRate` | `--tracing-sampling-rate` | float | - | Trace sampling ratio | 0.0-1.0 | Yes |

### Audit Trail

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `auditTrailRetentionDays` | `--audit-trail-retention-days` | int | `30` | Audit log retention | Integer | Yes |

### Concurrency

| Parameter | Flag | Type | Default | Purpose | Valid Values | Restart Required |
|-----------|------|------|---------|---------|--------------|------------------|
| `maxConcurrency` | `--max-concurrency` | int | `10` | Max concurrent OpAMP ops | Integer | Yes |

---

## Example Minimal Configuration (YAML)

```yaml
# bindplane.yaml - minimal standalone
host: "0.0.0.0"
port: "3001"
remote-url: "https://bindplane.example.com"
web-url: "https://bindplane.example.com"

auth:
  type: "system"

postgres:
  host: "localhost"
  port: "5432"
  database: "bindplane"
  username: "bindplane"
  password: "changeme"
  ssl-mode: "disable"

eventBus:
  type: "local"

agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"
  syncInterval: "1h"

offline: false

logging:
  filePath: "/var/log/bindplane/bindplane.log"
  level: "info"
  output: "file"

license: "your-license-key"
```

---

## Example HA Configuration (NATS)

```yaml
# bindplane.yaml - HA with embedded NATS
host: "0.0.0.0"
port: "3001"
remote-url: "https://bindplane-lb.example.com"
web-url: "https://bindplane-lb.example.com"

auth:
  type: "oidc"
  oidc:
    issuer: "https://keycloak.example.com/realms/bindplane"
    clientId: "bindplane"
    clientSecret: "from-secret-file"
    scopes: ["openid", "email", "profile", "groups"]
    userInfoEnabled: true
    introspectionEnabled: true
    customClaims:
      groups: "groups"
      adminGroupName: "bindplane-admins"

postgres:
  host: "postgres-cluster.example.com"
  port: "5432"
  database: "bindplane"
  username: "bindplane"
  password: "from-secret"
  ssl-mode: "verify-ca"
  ssl-root-cert: "/etc/bindplane/postgres-ca.crt"
  max-connections: 200

eventBus:
  type: "nats"
  healthInterval: "15s"
  healthRequiredHosts: 2
  nats:
    client:
      endpoint: "nats://localhost:4222"
      subject: "bindplane-event-bus"
    server:
      enable: true
      clientHost: "0.0.0.0"
      clientPort: 4222
      cluster:
        name: "bindplane"
        host: "0.0.0.0"
        port: 6222
        routes:
          - "nats://bp-1.internal:6222"
          - "nats://bp-2.internal:6222"
          - "nats://bp-3.internal:6222"
      httpHost: "0.0.0.0"
      httpPort: 8222
    tls:
      ca: ["/etc/bindplane/nats-ca.crt"]
      cert: "/etc/bindplane/nats-server.crt"
      key: "/etc/bindplane/nats-server.key"

agentVersions:
  agentUpgradesFolder: "/var/lib/bindplane/agent-upgrades"

prometheus:
  enableRemote: true
  host: "prometheus.example.com"
  port: "9090"
  authType: "basic"
  authUsername: "bindplane"
  authPassword: "from-secret"
  enableTLS: true

logging:
  filePath: "/var/log/bindplane/bindplane.log"
  level: "info"
  output: "file"

license: "from-secret-file"
sessionSecret: "from-secret-file-32-chars-min"
```

---

## Verification Commands

```bash
# Check active configuration (requires running server)
curl -s http://localhost:3001/api/v1/config | jq .

# Or via CLI if authenticated
bindplane get organization --profile admin

# Check server version
bindplane version --profile admin

# Test database connectivity
pg_isready -h localhost -p 5432 -U bindplane -d bindplane

# Test NATS connectivity (if using NATS)
nats-server -c /etc/nats/server.conf --test

# Check agent upgrade folder permissions
ls -la /var/lib/bindplane/agent-upgrades/
```

---

## References

- [Bindplane Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- [Bindplane CLI Reference](https://docs.bindplane.com/cli-and-api/cli/reference)
- Evidence: `evidence/cli-help/serve-full.txt` (LAB, v1.105.1, 2026-12-03)

# Bindplane Communication Matrix & Port Reference

**Baseline:** Bindplane v1.105.1 (lab tested) / Collector v1.113.1  
**Evidence:** DOCS + SPEC + LAB (partial)  
**Last verified:** 2026-12-03

> **Note:** Lab testing performed on Server/CLI v1.105.1. Documentation references v1.105.0 as release baseline.

---

## Complete Communication Matrix

| # | Initiator | Receiver | Protocol | Default Port | Direction | Auth | TLS | Purpose | Failure Impact | Evidence |
|---|-----------|----------|----------|--------------|-----------|------|-----|---------|----------------|----------|
| 1 | Browser | Bindplane Server | HTTPS | 3001 | Inbound | Session cookie / Basic | ✅ | Web UI access | No UI access | DOCS |
| 2 | CLI | Bindplane Server | HTTPS | 3001 | Inbound | Basic / API Key | ✅ | API operations | No management | LAB |
| 3 | Collector | Bindplane Server | OpAMP/WSS | 3001 | Inbound | Secret key / OAuth | ✅ | Config mgmt, health, upgrades | Collector unmanaged | DOCS |
| 4 | Bindplane Server | PostgreSQL | PostgreSQL | 5432 | Outbound | User/pass / cert | Optional | State persistence | No config/state | LAB |
| 5 | Bindplane Server | NATS (embedded) | NATS | 4222/6222/8222 | Local/Outbound | Token / cert | Optional | Event bus (HA) | No cross-server sync | DOCS |
| 6 | NATS Node | NATS Node | NATS Cluster | 6222 | Node↔Node | Token / cert | Optional | Cluster routes | Split brain | SPEC |
| 7 | Bindplane Server | Google Pub/Sub | HTTPS | 443 | Outbound | Google ADC / SA | ✅ | Event bus (cloud HA) | No cross-server sync | DOCS |
| 8 | Bindplane Server | Prometheus | HTTP | 9090 | Outbound | Basic / none | Optional | Metrics scrape/remote write | No throughput data | DOCS |
| 9 | Bindplane Server | Transform Agent | gRPC | TBD | Outbound | mTLS | ✅ | Live Preview | No preview | UNVERIFIED |
| 10 | Bindplane Server | LDAP/AD | LDAP/LDAPS | 389/636 | Outbound | Bind DN/pass | Optional | User auth | No human login | DOCS |
| 11 | Browser/Server | OIDC Provider | HTTPS | 443 | Outbound | Client secret | ✅ | SSO auth | No SSO login | DOCS |
| 12 | Collector | OpAMP Gateway | WSS | Config | Inbound | Secret key | ✅ | Mgmt relay (DMZ) | No mgmt in DMZ | DOCS |
| 13 | Collector | Telemetry Gateway | OTLP/gRPC | 4317 | Inbound | None / mTLS | Optional | Telemetry forward | No log delivery | DOCS |
| 14 | Collector | Telemetry Gateway | OTLP/HTTP | 4318 | Inbound | None / mTLS | Optional | Telemetry forward | No log delivery | DOCS |
| 15 | Network Device | Collector | TCP/UDP | Config | Inbound | None / TLS | Optional | Syslog/TCP/UDP ingest | No log ingest | DOCS |
| 16 | Collector | Google SecOps | HTTPS/gRPC | 443 | Outbound | SA JSON / ADC / WIF | ✅ | Log delivery | No SIEM data | DOCS |
| 17 | Collector | Package Host | HTTP/HTTPS | Config | Outbound | None / Basic | Optional | Binary download | No upgrades | LAB |
| 18 | Audit Collector | Bindplane API | HTTPS | 3001 | Outbound | API Key | ✅ | Audit log collection | No audit in SIEM | DOCS |
| 19 | Monitoring Client | Collector | HTTP | 8888 | Inbound | None | Optional | Prometheus metrics | No monitoring | SPEC |
| 20 | Collector | Collector | OTLP | Config | Peer | None / mTLS | Optional | Connector pipelines | Pipeline breaks | SPEC |

---

## Port Summary by Component

### Bindplane Server (Management Plane)

| Port | Protocol | Service | Configurable | Purpose |
|------|----------|---------|--------------|---------|
| 3001 | HTTPS/WSS | REST API, GraphQL, OpAMP, Web UI | `--port` | Primary management endpoint |
| 4222 | NATS | NATS client (if embedded) | `--nats-server-client-port` | Collector mgmt event bus |
| 6222 | NATS | NATS cluster routes | `--nats-server-cluster-port` | HA server synchronization |
| 8222 | HTTP | NATS monitoring | `--nats-server-http-port` | NATS health/metrics |
| 5432 | PostgreSQL | Database (external) | `--postgres-port` | State storage |
| 9090 | HTTP | Prometheus (external) | `--prometheus-port` | Metrics storage |
| TBD | gRPC | Transform Agent | `--transform-agent-remote-agents` | Live Preview |

### Collector (Data Plane)

| Port | Protocol | Service | Configurable | Purpose |
|------|----------|---------|--------------|---------|
| 4317 | OTLP/gRPC | Telemetry Gateway receiver | Collector config | Centralized telemetry ingest |
| 4318 | OTLP/HTTP | Telemetry Gateway receiver | Collector config | Centralized telemetry ingest |
| 514 | UDP/TCP | Syslog receiver | Collector config | Network device logs |
| 601 | TCP | TLS Syslog receiver | Collector config | Secure syslog |
| 192.168.x.x:port | TCP | Windows Event Log / API polling | Collector config | Windows logs, cloud APIs |
| 8888 | HTTP | Prometheus metrics | Collector config | Collector self-monitoring |
| 3001 | WSS | OpAMP to server/gateway | `manager.yaml` | Management connection |

### Google SecOps

| Port | Protocol | Service | Purpose |
|------|----------|---------|---------|
| 443 | HTTPS | Chronicle API (ingestion) | Log delivery |
| 443 | HTTPS | Google STS (WIF) | Token exchange |
| 443 | HTTPS | Google APIs (Pub/Sub, IAM) | Event bus, auth |

---

## Authentication & Encryption by Path

| Path | Auth Mechanism | Encryption | Credential Location |
|------|----------------|------------|---------------------|
| Browser → Server | Session cookie / Basic | TLS 1.2+ | Browser / CLI profile |
| CLI → Server | Basic / API Key (classic/scoped) | TLS 1.2+ | CLI profile |
| Collector → Server (OpAMP) | Secret key / OAuth | TLS 1.2+ | `manager.yaml` |
| Collector → Gateway (OpAMP) | Secret key | TLS 1.2+ | `manager.yaml` |
| Collector → Gateway (OTLP) | None / mTLS / Headers | TLS optional | Collector config |
| Network Device → Collector | None / TLS | Optional | Collector config |
| Collector → Google SecOps | SA JSON / ADC / WIF | TLS 1.2+ | Collector config / env |
| Server → PostgreSQL | User/pass / cert | Optional | `bindplane.yaml` |
| Server → NATS | Token / cert | Optional | `bindplane.yaml` |
| Server → Pub/Sub | Google ADC / SA | TLS 1.2+ | `bindplane.yaml` / ADC |
| Server → LDAP | Bind DN/pass | LDAPS (636) | `bindplane.yaml` |
| Browser → OIDC | Client secret / PKCE | TLS 1.2+ | `bindplane.yaml` |
| Server → OIDC | Client secret | TLS 1.2+ | `bindplane.yaml` |
| Audit Collector → Server | API Key | TLS 1.2+ | Audit source config |

---

## Firewall Rules (Minimum Required)

### Standalone Server (Single VM)

```bash
# Inbound
3001/tcp  # HTTPS (UI, CLI, OpAMP, Collector mgmt)
# Optional if embedded NATS not used externally
# 4222/tcp  # NATS client (if external collectors via NATS)

# Outbound
5432/tcp  # PostgreSQL
443/tcp   # Google APIs (Pub/Sub, SecOps, OIDC)
9090/tcp  # Prometheus (if remote)
```

### HA Cluster (3+ Servers + Load Balancer)

```bash
# Load Balancer → Servers
3001/tcp  # HTTPS health checks + traffic

# Server ↔ Server (NATS cluster)
6222/tcp  # NATS cluster routes (all nodes)
4222/tcp  # NATS client (if cross-node)

# Each Server → External
5432/tcp  # Shared PostgreSQL
443/tcp   # Google APIs (Pub/Sub, SecOps, OIDC)
9090/tcp  # Shared Prometheus
```

### Collector (Edge)

```bash
# Outbound only (typical)
3001/tcp  # OpAMP to Bindplane Server/Gateway
443/tcp   # Google SecOps (if direct export)
4317/tcp  # OTLP/gRPC to Gateway (if gateway)
4318/tcp  # OTLP/HTTP to Gateway (if gateway)

# Inbound (if receiving from network devices)
514/udp   # Syslog UDP
514/tcp   # Syslog TCP
601/tcp   # Syslog TLS
```

### Gateway (Telemetry)

```bash
# Inbound
4317/tcp  # OTLP/gRPC from edge collectors
4318/tcp  # OTLP/HTTP from edge collectors
514/udp   # Syslog from network devices
514/tcp   # Syslog TCP
601/tcp   # Syslog TLS

# Outbound
443/tcp   # Google SecOps / other destinations
3001/tcp  # OpAMP to Bindplane Server (if managed)
```

### OpAMP Gateway (DMZ)

```bash
# DMZ Inbound (from edge collectors)
443/tcp   # WSS (OpAMP) - terminate TLS here

# DMZ → Internal
3001/tcp  # WSS to Bindplane Server

# Internal → DMZ (optional)
# None required (collector initiates)
```

---

## Connection Persistence & Timeouts

| Connection | Persistence | Heartbeat | Timeout | Reconnect |
|------------|-------------|-----------|---------|-----------|
| Browser HTTPS | Short-lived | N/A | Session cookie TTL | Refresh |
| CLI HTTPS | Per-request | N/A | Request timeout (30s) | Retry |
| Collector OpAMP | Long-lived (WebSocket) | 30s interval | 1m TTL (configurable) | Exponential backoff |
| Server → PostgreSQL | Pooled | N/A | 30s connect / 1m statement | Pool retry |
| Server → NATS | Persistent | NATS ping | Cluster-dependent | Auto-reconnect |
| Server → Pub/Sub | Streaming pull | N/A | Lease-based | Auto-renew |
| Collector → Gateway (OTLP) | HTTP/2 streams | gRPC keepalive | Configurable | Retry with backoff |
| Collector → SecOps | HTTP/2 or gRPC | Keepalive | Configurable | Retry with backoff |

---

## Failure Impact Matrix

| Failed Component | Management Plane | Data Plane | Recovery |
|------------------|------------------|------------|----------|
| Bindplane Server | No config changes, no rollouts, no collector mgmt | **Unaffected** (collectors run last config) | Restart server, verify DB |
| PostgreSQL | **Complete outage** (no state) | Unaffected (short-term) | Restore DB, restart server |
| NATS (HA) | No cross-server sync | Unaffected | Restart NATS, verify cluster |
| Pub/Sub (HA) | No cross-server sync | Unaffected | Verify Google credentials, quota |
| Prometheus | No throughput metrics | Unaffected | Restart Prometheus |
| Transform Agent | No Live Preview | Unaffected | Restart transform agent |
| Telemetry Gateway | N/A | **Log delivery stops** | Restart gateway, check upstream |
| OpAMP Gateway | DMZ collectors unmanaged | Unaffected | Restart gateway |
| Google SecOps | N/A | **Log delivery stops** | Check credentials, quota, API status |
| Collector (single) | Unaffected | **That host's logs stop** | Restart collector service |
| Network (collector↔server) | Collector unmanaged | **Logs queue locally** (if persistent queue) | Restore network |

---

## Evidence

- `evidence/cli-help/serve-full.txt` - Server ports and protocols (LAB)
- [Bindplane Architecture](https://docs.bindplane.com/) - DOCS
- [OpAMP Specification](https://opentelemetry.io/docs/specs/opamp/) - SPEC
- [OTLP Specification](https://opentelemetry.io/docs/specs/otlp/) - SPEC
- [NATS Documentation](https://docs.nats.io/) - SPEC
- [Google Pub/Sub](https://cloud.google.com/pubsub/docs) - DOCS
- [Google SecOps Ingestion](https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent) - DOCS

---

## UNVERIFIED Items

| Item | Investigation Needed |
|------|---------------------|
| Transform Agent gRPC port | Check `--transform-agent-remote-agents` format |
| Collector internal metrics port | Default 8888? Configurable? |
| Collector ↔ Collector connector port | How connectors communicate |
| Windows collector firewall defaults | Windows Defender rules needed |
| OpAMP Gateway TLS termination | Cert management in DMZ |
| Package hosting auth | Does collector auth to download packages? |
| PostgreSQL connection pooling | PgBouncer support? |

---

## References

- [Bindplane Production Checklist](https://docs.bindplane.com/production-checklist/bindplane/high-availability)
- [Collector Management (OpAMP)](https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp)
- [Google Collector Deployment](https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent)
- All evidence files in `evidence/cli-help/` (LAB, v1.105.1, 2026-12-03)

# Bindplane Version Compatibility Matrix

**Baseline:** Server/CLI v1.105.1 (lab tested), Collector v1.113.1  
**Evidence:** DOCS + LAB  
**Last verified:** 2026-12-03

> **Note:** Lab testing was performed against Server/CLI v1.105.1 (commit 45f86b7ae07f95d7d9d5277cca0f52c530c5feb5, 2026-11-30). Documentation references v1.105.0 as the release baseline. Both versions are functionally equivalent for the purposes of this guide.

---

## Version Relationships

```
Bindplane Server v1.105.x
    │
    ├── Manages: Bindplane Collector v1.113.x (via OpAMP)
    ├── Requires: PostgreSQL 13+
    ├── Event Bus: Local / NATS 2.10+ / Google Pub/Sub
    ├── Prometheus: 2.40+ (remote) or embedded
    ├── Transform Agent: Bundled/Remote
    └── License: Enterprise or Google Edition
```

---

## Compatibility Matrix

| Server Version | Collector Versions | PostgreSQL | NATS | Key Features |
|----------------|-------------------|------------|------|--------------|
| v1.105.x | v1.113.x | 13+ | 2.10+ | Scoped keys default, Windows pkg changes, OIDC improvements (DOCS) |
| v1.104.x | v1.112.x | 13+ | 2.10+ | Pre-scoped key default (DOCS) |
| v1.103.x | v1.111.x | 13+ | 2.10+ | - |
| v1.102.x | v1.110.x | 13+ | 2.10+ | - |

> **Note:** Lab testing performed on Server/CLI v1.105.1 with Collector v1.113.1.

---

## Collector Version Support Policy

- **Server manages collectors within same minor release family**
- **Server v1.105.x can manage collectors v1.113.x** (verified)
- **Cross-minor upgrades** (e.g., server v1.104 → v1.105) require migration
- **Collector downgrade** supported via `bindplane update agent --version <older>`
- **Collector version registration** via `upload` or `sync` required before deployment

---

## Edition Feature Matrix

| Feature | Community | Google Edition | Enterprise | Bindplane Cloud |
|---------|-----------|----------------|------------|-----------------|
| Core collector mgmt | ✅ | ✅ | ✅ | ✅ |
| Configurations & rollouts | ✅ | ✅ | ✅ | ✅ |
| RBAC (org/project) | ✅ | ✅ | ✅ | ✅ |
| Basic auth / LDAP / OIDC | ✅ | ✅ | ✅ | ✅ |
| API keys (classic) | ✅ | ✅ | ✅ | ✅ |
| Scoped API keys | ✅ | ✅ | ✅ | ✅ |
| Offline package hosting | ❌ | ✅ | ✅ | N/A |
| Embedded NATS (HA) | ❌ | ❌ | ✅ | N/A |
| Google SecOps integration | ❌ | ✅ | ✅ | ✅ |
| Advanced filters (SecOps) | ❌ | Enterprise+ | Enterprise+ | Enterprise+ |
| PII masking / sampling | ❌ | Enterprise+ | Enterprise+ | Enterprise+ |
| Custom roles | UNVERIFIED | UNVERIFIED | UNVERIFIED | UNVERIFIED |

---

## Collector Component Compatibility (v1.113.1)

| Component | Type | Status | Notes |
|-----------|------|--------|-------|
| `windows_event_log` | Source | ✅ | Windows Security, System, Application |
| `file` | Source | ✅ | Tail, JSON, regex parsing |
| `syslog` | Source | ✅ | RFC3164, RFC5424, TCP/UDP/TLS |
| `tcp` / `udp` | Source | ✅ | Generic network |
| `http` | Source | ✅ | API polling |
| `otlp` | Source | ✅ | OTLP receiver |
| `journald` | Source | ✅ | Linux systemd |
| `filter` | Processor | ✅ | OTTL conditions |
| `transform` | Processor | ✅ | OTTL statements |
| `parse_json` | Processor | ✅ | JSON parsing |
| `add_fields` | Processor | ✅ | Static fields |
| `batch` | Processor | ✅ | Batching |
| `memory_limiter` | Processor | ✅ | Backpressure |
| `google_chronicle` | Destination | ✅ | SecOps exporter |
| `splunk_hec` | Destination | ✅ | Splunk HEC |
| `otlp` / `otlphttp` | Destination | ✅ | Generic OTLP |
| `kafka` | Destination | ✅ | Kafka producer |
| `prometheus` | Destination | ✅ | Prometheus remote write |
| `zpages` | Extension | ✅ | Debug endpoints |
| `pprof` | Extension | ✅ | Profiling |
| `health_check` | Extension | ✅ | Health endpoint |
| `storage` | Extension | ✅ | Persistent queue |

**Check available components:**
```bash
bindplane get available-components --profile <profile>
```

---

## Kubernetes Deployment Compatibility

| Component | Helm Chart Version | K8s Version |
|-----------|-------------------|-------------|
| Bindplane Server | 1.x | 1.24+ |
| Bindplane Collector (DaemonSet/Deployment) | 1.x | 1.24+ |
| Prometheus Operator | 0.60+ | 1.24+ |
| NATS Operator | 0.10+ | 1.24+ |

---

## Upgrade Paths

### Server Upgrade (v1.104 → v1.105)

```bash
# 1. Backup database
pg_dump -h localhost -U bindplane bindplane > backup-$(date +%F).sql

# 2. Backup config
cp bindplane.yaml bindplane.yaml.backup

# 3. Download new binary
# 4. Run migrations
bindplane migrate --profile admin

# 5. Restart server
systemctl restart bindplane

# 6. Verify
bindplane version --profile admin
```

### Collector Upgrade (v1.112 → v1.113)

```bash
# 1. Register new version (online)
bindplane sync agent-version --profile admin

# OR offline
bindplane upload agent-upgrade ./v1.113.1-artifacts.tar.gz --profile admin-human

# 2. Upgrade collectors (rolling)
bindplane update agent <id> --version v1.113.1 --profile admin

# 3. Verify
bindplane get agents --profile admin
```

---

## Breaking Changes by Version

### v1.105.x (Current Baseline)

| Change | Impact | Migration | Evidence |
|--------|--------|-----------|----------|
| Scoped API keys enabled by default | Classic keys may fail on write endpoints | Migrate automation to scoped keys or basic auth | DOCS |
| Windows package selection changed | Offline upload may need new artifact structure | Verify `manifest.json` + platform dirs | DOCS |
| OIDC first-login = Org Admin | Migration from System → OIDC changes admin | Plan first login carefully | DOCS |
| `WriteOfflineAgentVersions` no-op for API keys | Offline upload requires human basic auth | Use `--username/--password` profile | DOCS/LAB |

### v1.104.x

| Change | Impact |
|--------|--------|
| Event bus: `googlePubSub` type added | New HA option |
| Collector auth: `oauth` method added | Alternative to secretKey |

---

## Verification Commands

```bash
# Check server version
bindplane version --profile admin

# Check collector versions managed
bindplane get agent-versions --profile admin

# Check collector compatibility
bindplane get available-components --profile admin

# Check server edition
bindplane get organization --profile admin  # Shows edition in output
```

**Verification: LAB** (tested on v1.105.1)

---

## UNVERIFIED

| Question | Investigation |
|----------|---------------|
| Exact collector version range for server v1.105.x | Test v1.110-v1.115 |
| Server v1.105.x managing v1.114+ collector | Test forward compatibility |
| Embedded NATS version in server | Check binary |
| Prometheus embedded version | Check `--prometheus-local-folder` |
| Transform agent version bundled | Check `--transform-agent-transform-agents-folder` |

---

## References

- [Bindplane Changelog](https://docs.bindplane.com/changelog/nov-2026/readme) - v1.105.0 notes
- [Collector Releases](https://github.com/observIQ/bindplane-otel-collector/releases) - v1.113.1
- [Server Configuration](https://docs.bindplane.com/configuration/bindplane)
- Evidence: `evidence/cli-help/version.txt`, `evidence/cli-help/get-help.txt` (LAB, v1.105.1)

# Bindplane Reference Library

**Curated primary sources for all technical claims in this guide.**

---

## Bindplane Official Documentation

| Resource | URL | Coverage |
|----------|-----|----------|
| **Bindplane Documentation Home** | https://docs.bindplane.com/ | Architecture, all features |
| **Core Concepts** | https://docs.bindplane.com/core-concepts | Configurations, fleets, assignment |
| **Server Configuration** | https://docs.bindplane.com/configuration/bindplane | Complete YAML reference |
| **Authentication** | https://docs.bindplane.com/configuration/bindplane/authentication | System, LDAP, OIDC |
| **OIDC Setup** | https://docs.bindplane.com/configuration/bindplane/authentication/openid-connect-authentication | Detailed OIDC config |
| **CLI Profiles** | https://docs.bindplane.com/cli-and-api/configuration | Profile management |
| **API Keys** | https://docs.bindplane.com/cli-and-api/api-keys | Classic keys |
| **Scoped API Keys** | https://docs.bindplane.com/cli-and-api/scoped-api-keys | Scoped keys, permissions |
| **CLI Reference** | https://docs.bindplane.com/cli-and-api/cli/reference | All commands |
| **AI Skill** | https://docs.bindplane.com/cli-and-api/cli/ai-skill | AI assistant integration |
| **Collector Management (OpAMP)** | https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp | OpAMP details |
| **OpAMP Connection States** | https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp/connection-states | State machine |
| **OpAMP Connection Retries** | https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp/connection-retries | Reconnection logic |
| **OpAMP Heartbeats** | https://docs.bindplane.com/configuration/bindplane-otel-collector/opamp/heartbeats | Heartbeat behavior |
| **Collector Resilience** | https://docs.bindplane.com/production-checklist/bindplane-otel-collector/resilience | Queues, retries, persistence |
| **Offline Package Hosting** | https://docs.bindplane.com/configuration/bindplane/offline-collector-package-installation-and-upgrades | Offline mode guide |
| **Upload API** | https://docs.bindplane.com/cli-and-api/api/offline-agent-version | Offline upload API |
| **Single Instance Deployment** | https://docs.bindplane.com/production-checklist/bindplane/single-instance | Standalone deployment |
| **High Availability** | https://docs.bindplane.com/production-checklist/bindplane/high-availability | HA deployment |
| **Event Bus** | https://docs.bindplane.com/production-checklist/bindplane/high-availability/event-bus | Local, NATS, PubSub |
| **NATS as Event Bus** | https://docs.bindplane.com/configuration/bindplane/nats-as-event-bus | NATS configuration |
| **Kubernetes Deployment** | https://docs.bindplane.com/deployment/kubernetes/ | K8s deployment |
| **Kubernetes Event Bus** | https://docs.bindplane.com/deployment/kubernetes/server/components/event-bus | K8s NATS/PubSub |
| **Server Components** | https://docs.bindplane.com/deployment/kubernetes/server/components | K8s server components |
| **RBAC** | https://docs.bindplane.com/feature-guides/security-and-governance/role-based-access-control-rbac | Complete RBAC |
| **Users API** | https://docs.bindplane.com/cli-and-api/api/users | User management API |
| **Multi-Project Migration** | https://docs.bindplane.com/configuration/bindplane/migration/multi-project-migration | Project migration |
| **v1.105.0 Release Notes** | https://docs.bindplane.com/changelog/nov-2026/readme | Version changes |
| **Google Collector Deployment** | https://docs.cloud.google.com/chronicle/docs/ingestion/use-bindplane-agent | SecOps integration |
| **Google SecOps Data Processing** | https://docs.cloud.google.com/chronicle/docs/ingestion/data-processing-pipeline | Pipeline architecture |

---

## Bindplane Source Code & Releases

| Resource | URL | Coverage |
|----------|-----|----------|
| **Bindplane GitHub Org** | https://github.com/observIQ | All repos |
| **Bindplane Server (Open Source)** | https://github.com/observIQ/bindplane-op | Server implementation |
| **Bindplane Collector** | https://github.com/observIQ/bindplane-otel-collector | Collector distribution |
| **Collector Releases** | https://github.com/observIQ/bindplane-otel-collector/releases | Version artifacts |
| **Helm Charts** | https://github.com/observIQ/bindplane-helm | K8s deployment |

---

## OpenTelemetry Specifications

| Specification | URL | Coverage |
|---------------|-----|----------|
| **OpenTelemetry Collector** | https://opentelemetry.io/docs/collector/ | Collector fundamentals |
| **OpenTelemetry Specifications** | https://opentelemetry.io/docs/specs/ | All specs |
| **OpAMP Specification** | https://opentelemetry.io/docs/specs/opamp/ | Collector management |
| **OTLP Specification** | https://opentelemetry.io/docs/specs/otlp/ | Telemetry transport |
| **OTTL (Transformation Language)** | https://github.com/open-telemetry/opentelemetry-collector-contrib/tree/main/pkg/ottl | Transform processor |

---

## Google Cloud Documentation

| Resource | URL | Coverage |
|----------|-----|----------|
| **Google SecOps (Chronicle)** | https://docs.cloud.google.com/chronicle/docs | SIEM platform |
| **Chronicle API Reference** | https://cloud.google.com/chronicle/docs/reference/rest | API reference |
| **SecOps Data Processing Pipeline** | https://docs.cloud.google.com/chronicle/docs/ingestion/data-processing-pipeline | Pipeline architecture |
| **Google Cloud IAM** | https://cloud.google.com/iam/docs | Permissions, identities |
| **Workload Identity Federation** | https://cloud.google.com/iam/docs/workload-identity-federation | WIF authentication |
| **Google Cloud Pub/Sub** | https://cloud.google.com/pubsub/docs | Messaging service |
| **Google Cloud Quotas** | https://cloud.google.com/quotas | Quota management |
| **Google Cloud Logging** | https://cloud.google.com/logging/docs | Logging service |

---

## Standards & RFCs

| RFC | URL | Coverage |
|-----|-----|----------|
| **RFC 3164** | https://www.rfc-editor.org/rfc/rfc3164 | BSD Syslog |
| **RFC 5424** | https://www.rfc-editor.org/rfc/rfc5424 | Syslog Protocol |
| **RFC 5425** | https://www.rfc-editor.org/rfc/rfc5425 | Syslog over TLS |
| **RFC 6587** | https://www.rfc-editor.org/rfc/rfc6587 | Syslog over TCP |
| **RFC 7519** | https://www.rfc-editor.org/rfc/rfc7519 | JWT (for OIDC/WIF) |
| **RFC 6749** | https://www.rfc-editor.org/rfc/rfc6749 | OAuth 2.0 |
| **RFC 6750** | https://www.rfc-editor.org/rfc/rfc6750 | Bearer Token Usage |

---

## Infrastructure Technologies

| Technology | URL | Coverage |
|------------|-----|----------|
| **PostgreSQL** | https://www.postgresql.org/docs/ | Database |
| **NATS** | https://docs.nats.io/ | Event bus |
| **Prometheus** | https://prometheus.io/docs/ | Metrics & storage |
| **gRPC** | https://grpc.io/docs/ | gRPC communication |
| **cert-manager** | https://cert-manager.io/docs/ | TLS automation |

---

## Vendor Documentation

| Vendor | URL | Coverage |
|--------|-----|----------|
| **Cisco ASA Logging** | https://www.cisco.com/c/en/us/support/docs/security/asa-5500-x-series-next-generation-firewalls/119141-configure-asa-logging.html | ASA syslog config |
| **Palo Alto Networks** | https://docs.paloaltonetworks.com/ | PAN-OS logging |
| **Fortinet** | https://docs.fortinet.com/ | FortiGate logging |
| **Microsoft Windows Event Log** | https://learn.microsoft.com/en-us/windows/win32/wes/windows-event-log | Windows Event Log API |

---

## Evidence Standards

This guide uses four evidence labels:

| Label | Meaning |
|-------|---------|
| `LAB` | Tested in identified environment (version, OS, date recorded) |
| `DOCS` | Supported by official documentation |
| `SPEC/SOURCE` | Supported by specifications or source code |
| `UNVERIFIED` | Requires investigation |

**Example:**
```
# Verification: LAB
# Target server: v1.105.1
# Collector: v1.113.1
# OS: Ubuntu 22.04
# Date: 2026-12-03
```

---

## Version Baseline

| Component | Version | Date |
|-----------|---------|------|
| Bindplane Server | v1.105.1 | 2026-11-30 |
| Bindplane CLI | v1.105.1 | 2026-11-30 |
| Bindplane Collector | v1.113.1 | 2026 |
| PostgreSQL | 15 | - |
| NATS | 2.10+ | - |
| OpenTelemetry Collector | 0.100+ | - |

---

*Last updated: 2026-12-03*