---
title: "Cloud Architecture"
description: "Cloud architecture category — cloud basics, service models, global infrastructure, prerequisites, resource hierarchy, service mapping, and cross-cloud comparison"
---

# Cloud Architecture — Reading Order

This is the starting point for the cloud section. It explains how AWS, GCP and Azure are
structured before the category deep dives (networking, IAM, security, billing, deployment).

| Order | File | Purpose |
|-------|------|---------|
| 1 | [01-cloud-overview.md](01-cloud-overview.md) | Cloud basics: service models (IaaS/PaaS/SaaS), global infrastructure (regions, zones, edge), high availability, shared responsibility |
| 2 | [02-prerequisites.md](02-prerequisites.md) | Free trials (AWS/GCP/Azure), required knowledge, CLI setup for each cloud |
| 3 | [02-resource-hierarchy.md](02-resource-hierarchy.md) | Resource hierarchy per cloud: Azure (Entra ID → Management Group → Subscription → Resource Group), GCP (Workspace → Org → Folder → Project), AWS (Management → OU → Account) |
| 4 | [03-service-mapping.md](03-service-mapping.md) | Service mapping across clouds: compute, storage, networking, IAM and managed Kubernetes equivalents |
| 5 | [04-architecture-comparison.md](04-architecture-comparison.md) | Cross-cloud comparison: CSPM, productivity suites (M365 vs Workspace), governance, compliance |

**Cross-references**: Networking in [02-networking](../../networking/docs/networking.md), IAM in
[03-iam](../../iam/docs/00-index.md), Security in [04-security](../../security/docs/00-index.md),
Billing in [07-billing](../../billing/docs/00-index.md), Deployment in
[08-deployment](../../deployment/docs/00-index.md)