# SIEM and Detection Engineering

For new Kubernetes installations use the [single-instance Helm lab](../../../04-kubernetes/helm/docs/21-bindplane.md) and its vendor reference. The earlier field guide includes a different chart repository. Verify the approved source and chart version before installation.

Collect, normalize and correlate security telemetry so threats are detected, investigated
and responded to — and write the rules and queries that turn raw events into alerts.

## Why this matters

Every endpoint, server, cloud account, firewall and application emits logs. On their own
those logs are noise. A SIEM (Security Information and Event Management) pipeline does the
heavy lifting:

- **Collects** telemetry from everywhere — agents, syslog, cloud audit APIs, network sensors.
- **Normalizes** vendor-specific fields into one schema, so a "login failure" means the same
  thing on every source.
- **Stores and indexes** it for fast time-range search.
- **Detects** — rules and correlations raise alerts on suspicious patterns.
- **Investigates** — analysts pivot from an alert back to the raw events and respond.

Without it, an intrusion stays invisible until someone stumbles over it. With it, detection
becomes a measurable engineering discipline: you write rules, test them against known-bad and
known-good data, tune false positives, and measure coverage against frameworks like MITRE
ATT&CK.

## The telemetry-to-alert pipeline

```text
sources → collection → normalization → storage/index → search → detection → alert → investigate
```

| Stage | What happens | Example in this section |
|---|---|---|
| Sources | Endpoint, OS, application, cloud audit, network and identity logs | Bindplane sources / syslog |
| Collection | Agents, syslog, APIs and collectors ship events onward | Bindplane / OpenTelemetry Collector |
| Normalization | Map vendor fields to a common schema | Google SecOps UDM |
| Storage / index | Time-series log store | Bindplane (PostgreSQL/NATS), Splunk index, LogScale |
| Search / query | Ad-hoc and investigative queries | SPL, CQL, SecOps search |
| Detection | Rules that fire on patterns | YARA-L rules |
| Alert / investigate | Triage, pivot, respond | — |

## What's covered

These are four large, single-file references. Treat them as lookup manuals with their own
tables of contents, not read-throughs.

| Guide | Tool / language | Role | Use when |
|---|---|---|---|
| [Bindplane Field Guide](../bindplane/docs/01-bindplane-field-guide.md) | Bindplane — self-hosted SIEM/telemetry collection that feeds Google SecOps | Collection, normalization and platform | You collect/forward telemetry or run a self-hosted, SecOps-backed SIEM |
| [YARA-L 2.0](../yara-l/docs/02-yara-l.md) | Google SecOps detection-rule language | Write detection rules | You detect in Google SecOps / Chronicle |
| [Splunk SPL + SPL2](../splunk/docs/03-splunk.md) | Splunk query and processing language | Search, dashboards, alerts | You operate Splunk |
| [CrowdStrike CQL](../crowdstrike-cql/docs/04-crowdstrike-cql.md) | Falcon LogScale query language | Search, hunting, alerts | You operate CrowdStrike LogScale / Falcon |

## Suggested reading order

1. **Bindplane** — understand collection, normalization (UDM) and how events reach Google
   SecOps. This is the plumbing the detection pieces sit on.
2. **YARA-L** — write detection rules against the normalized events; the natural next step
   when Bindplane feeds SecOps.
3. **Splunk SPL** or **CrowdStrike CQL** — pick based on the SIEM you actually operate; both
   cover search, statistics and alerting.

## Related

- [Security](../../overview/docs/00-index.md) — hardening, PKI and secrets reduce what you need to detect
- [Monitoring](../../../09-monitoring/overview/docs/00-index.md) — observability logs often double as security telemetry
- [Kubernetes](../../../04-kubernetes/overview/docs/00-index.md) — audit logs and workload telemetry are a common source