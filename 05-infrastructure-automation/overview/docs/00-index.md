# Infrastructure Automation

Automate infrastructure instead of clicking through consoles or typing commands by hand.
This category groups the two complementary disciplines that are often — loosely — lumped
together as "Infrastructure as Code", and keeps each in its proper place.

## How the two disciplines differ

| Discipline | Tool | What it does | Model |
|---|---|---|---|
| **Provisioning / IaC** | [Terraform](../../terraform/docs/00-index.md) | Creates and destroys infrastructure: VMs, networks, clusters, DNS, cloud resources | **Declarative** — declare the desired state; Terraform reconciles reality to match |
| **Configuration management** | [Ansible](../../ansible/docs/00-index.md) | Configures what already exists: packages, services, files, users, network device configs; deploys apps | **Procedural** — list the steps to run, in order |

> **Terminology note.** Strictly, *Infrastructure as Code* means declarative provisioning
> (Terraform, CloudFormation, Pulumi, Bicep). Ansible is *configuration management* and
> orchestration. They live in one category because they compose — Terraform builds the
> infrastructure, Ansible configures it — and are commonly automated as a single practice.

## Sections

| # | Section | Focus | Status |
|---|---|---|---|
| 01 | [Provisioning — Terraform](../../terraform/docs/00-index.md) | Declarative IaC: installation, basics, modules, cloud patterns | partial |
| 02 | [Configuration Management — Ansible](../../ansible/docs/00-index.md) | Agentless config: inventory, playbooks, roles, network automation | planned |

## Files in this category

- `05-infrastructure-automation/terraform/config/` — complete AWS example (VPC, subnets, security groups, EC2 bastion)
- `05-infrastructure-automation/ansible/config/` — complete example project (`site.yaml` + `system`/`haproxy`/`flask` roles)
- `05-infrastructure-automation/terraform/scripts/install-terraform-awscli.sh` — install Terraform and AWS CLI v2

## Rule of thumb

- **Terraform** creates and destroys infrastructure (VMs, networks, clusters).
- **Ansible** configures what exists (packages, services, device configs).
- They compose: Terraform provisions, Ansible configures.

## Related

- [Cloud](../../../07-cloud/overview/docs/00-index.md) — the resources Terraform provisions
- [Linux](../../../01-linux/overview/docs/00-index.md) and [Networking](../../../03-networking/overview/docs/00-index.md) — what Ansible configures