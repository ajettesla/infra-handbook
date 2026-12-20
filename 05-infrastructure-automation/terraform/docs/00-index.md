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

- `05-infrastructure-automation/terraform/config/` — a complete AWS example (VPC, subnets,
  security groups and an EC2 bastion): `provider.tf`, `variable.tf`, `var.auto.tfvars`,
  `Networking.tf`, `ec2.tf`, `data.tf`
- `05-infrastructure-automation/terraform/scripts/install-terraform-awscli.sh` — install Terraform + AWS CLI v2 on Ubuntu/Debian

> **Note:** the example security group opens SSH (22) and HTTP (80) to `0.0.0.0/0` for lab
> simplicity. Restrict the CIDR ranges (or use a bastion/Session Manager) before using this
> pattern anywhere real.

## Related

- [Cloud](../../../07-cloud/overview/docs/00-index.md) — the resources provisioned here
- [Configuration Management — Ansible](../../ansible/docs/00-index.md)