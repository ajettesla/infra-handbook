# Cloud

Cross-cloud platform guides for **AWS, GCP and Azure**, organised category-first: each
topic is explained by function, then compared across the three clouds. The content is
written around a consistent running example (an "Acme Corp" workload using Microsoft Entra
ID as the identity provider) so the same scenario can be traced through every cloud.

> Imported from a standalone cloud-platform guide repository (`cloud-plaform-lnd-guide`)
> and folded into this handbook. Guides use a standardized cross-reference notation:
> `[§XX.Y]` section, `[Figure N]`, `[Table N]`, `[Listing N]`.

## Sections

| # | Section | Focus | Status |
|---|---|---|---|
| 01 | [Cloud Architecture](../../cloud-architecture/docs/00-index.md) | Cloud basics, service models, global infrastructure, prerequisites, resource hierarchy, service mapping, comparison — **start here** | done |
| 02 | [Networking](../../networking/docs/networking.md) | Backbone, network security (VPN/SD-WAN/peering), components, DNS, load balancing, VPC peering | done |
| 03 | [IAM](../../iam/docs/00-index.md) | IAM at each governance level, then AWS IAM, GCP IAM, Azure IAM/Entra ID | done |
| 04 | [Security](../../security/docs/00-index.md) | DDoS, WAF, NGFW, bastion/IAP, CSPM, security vendors | done |
| 05 | [Compute](../../compute/docs/00-index.md) | VM, Kubernetes, serverless, specialized compute | planned |
| 06 | [Storage](../../storage/docs/00-index.md) | Block, object, file storage, backup/DR | planned |
| 07 | [Billing](../../billing/docs/00-index.md) | Data transfer costs (done); compute/storage pricing, cost optimization, free trials | partial |
| 08 | [Deployment](../../deployment/docs/00-index.md) | Deployment patterns plus step-by-step AWS/GCP/Azure tutorials | done |
| 09 | [Identity Fundamentals](../../identity-fundamentals/docs/00-index.md) | SAML 2.0 and OIDC architecture, flows, certificates, tokens, mapping | done |
| 10 | [Cross-Cutting](../../cross-cutting/docs/00-index.md) | Cross-cloud federation patterns (done); compliance, cost optimization | partial |
| 11 | [Reference](../../reference/docs/00-index.md) | Unified AWS/GCP/Azure CLI cheatsheet | done |

## Recommended reading order

| Phase | Section | Start with |
|---|---|---|
| 1. Cloud basics | [01 Cloud Architecture](../../cloud-architecture/docs/00-index.md) | `01-cloud-overview.md` → `02-prerequisites.md` |
| 2. Category deep dives | [02 Networking](../../networking/docs/networking.md) → [03 IAM](../../iam/docs/00-index.md) → [04 Security](../../security/docs/00-index.md) → [07 Billing](../../billing/docs/00-index.md) | Each section's `00-index.md` |
| 3. Identity fundamentals | [09 Identity Fundamentals](../../identity-fundamentals/docs/00-index.md) | `01-saml-oidc.md` |
| 4. Cloud-specific IAM | [03 IAM](../../iam/docs/00-index.md) | `02-aws.md` → `03-gcp.md` → `04-azure.md` |
| 5. Deployment | [08 Deployment](../../deployment/docs/00-index.md) | `01-patterns.md` → per-cloud tutorials |
| 6. Cross-cutting | [10 Cross-Cutting](../../cross-cutting/docs/00-index.md) | `01-federation-patterns.md` |

## Status legend

- `done` — written and linked.
- `partial` — some guides written, others listed as planned.
- `planned` — the section index exists and describes the intended guides, but the content
  pages are not written yet (shown as *(planned)* in the section index).

## Related

- [Kubernetes](../../../04-kubernetes/overview/docs/00-index.md) — managed Kubernetes (EKS/GKE/AKS) referenced from compute and deployment
- [Terraform](../../../05-infrastructure-automation/terraform/docs/00-index.md) — infrastructure as code for the deployment tutorials
- [Security](../../../08-security/overview/docs/00-index.md) — hardening and secrets that complement the cloud security section