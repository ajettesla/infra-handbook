# Security

Hardening, identity, secrets and detection for the infrastructure stack.

## Sections

| # | Section | Focus | Status |
|---|---|---|---|
| 01 | [SIEM and Detection Engineering](01-siem/00-index.md) | Telemetry collection, normalization, search and detection — Bindplane, YARA-L, Splunk SPL, CrowdStrike CQL | done |

## Planned guides

These are listed so the shape of the category is clear; they are not written yet.

| Guide | Focus | Status |
|---|---|---|
| Hardening baselines | Linux, Windows and network-device hardening | planned |
| PKI and TLS | CAs, certificates, rotation | planned |
| Secrets management | Vault, SOPS, cloud KMS | planned |

## Related

- [Monitoring](../09-monitoring/00-index.md) — observability logs often double as security telemetry
- [Linux](../01-linux/00-index.md) and [Windows](../02-windows/00-index.md) — the systems hardening targets
- [Networking firewalls](../03-networking/03-firewalls/00-index.md) — perimeter and segmentation controls