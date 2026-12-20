# Provisioning — Terraform (Infrastructure as Code)

Declarative provisioning for cloud and on-prem: you declare the desired state of resources
and Terraform creates, updates or destroys them to match. This is the *Infrastructure as
Code* discipline — state is declared, not scripted step by step.

## Guides

| # | Guide | Status |
|---|---|---|
| 01 | [Terraform Basics — Installation and AWS CLI](01-basics.md) | done |
| 02 | Modules — inputs, outputs, composition, registries | planned |
| 03 | Cloud — AWS, Azure, GCP patterns | planned |

## Configs and scripts

- `05-infrastructure-automation/configs/terraform/main.tf` — minimal Terraform config
- `05-infrastructure-automation/scripts/install-terraform-awscli.sh` — install Terraform + AWS CLI v2 on Ubuntu/Debian

## Related

- [Cloud](../../07-cloud/00-index.md) — the resources provisioned here
- [Configuration Management — Ansible](../02-configuration-management/00-index.md)