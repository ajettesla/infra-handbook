---
title: "Deployment Architecture"
description: "LND deployment patterns and step-by-step tutorials for each cloud platform"
---

# Deployment Architecture — Reading Order

| Order | File | Purpose |
|-------|------|---------|
| 1 | [01-patterns.md](01-patterns.md) | **LND deployment patterns**: Standalone VM, Active-Passive HA, Active-Active Multi-Node, Kubernetes Native (EKS/GKE/AKS), Serverless/Event-Driven, Hybrid/Multi-Cloud. Decision matrix, trade-offs, cross-references to cloud architecture |
| 2 | [02-aws.md](02-aws.md) | **Step-by-step AWS**: EC2 + EBS + NLB deployment. Prerequisites, Terraform variables, verification, monitoring, backup, channel opening, cleanup, troubleshooting |
| 3 | [03-gcp.md](03-gcp.md) | **Step-by-step GCP**: Compute Engine + Persistent Disk + ILB deployment. Architecture, validation checklist |
| 4 | [04-azure.md](04-azure.md) | **Step-by-step Azure**: VM + Managed Disks + Load Balancer deployment. Architecture, validation checklist |

**Prerequisites**: Complete [Cloud Overview](../../cloud-architecture/docs/01-cloud-overview.md) and [Cloud Architecture](../../cloud-architecture/docs/00-index.md) first

**Next**: [Identity Fundamentals](../../identity-fundamentals/docs/00-index.md) — SAML/OIDC deep dive for federation setup