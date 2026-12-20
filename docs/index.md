# Infra Handbook

Practical guides for the whole infrastructure stack — from a fresh Linux box to Cisco switches to Kubernetes clusters, all automated with Ansible and Terraform.

## Sections

| Section | What's inside |
|---|---|
| [Getting Started](00-getting-started/00-index.md) | How this handbook is organized, conventions, templates |
| [Linux](01-linux/00-index.md) | Users, storage, systemd, networking, hardening, troubleshooting |
| [Windows](02-windows/00-index.md) | Server basics, Active Directory, PowerShell, Group Policy |
| [Networking](03-networking/00-index.md) | Fundamentals, [Cisco IOS](03-networking/02-cisco-ios/00-index.md), firewalls, VPN |
| [Kubernetes](04-kubernetes/00-index.md) | Architecture, install, workloads, ingress, storage, Helm |
| [Infrastructure as Code](05-infrastructure-as-code/00-index.md) | [Ansible](05-infrastructure-as-code/01-ansible/00-index.md), [Terraform](05-infrastructure-as-code/02-terraform/00-index.md) |
| [Containers](06-containers/00-index.md) | Docker/Podman, registries, compose |
| [Cloud](07-cloud/00-index.md) | AWS/GCP/Azure architecture, networking, IAM, security, billing, deployment |
| [Security](08-security/00-index.md) | Hardening, PKI, secrets, SIEM basics |
| [Monitoring](09-monitoring/00-index.md) | Prometheus/Grafana, Zabbix, logging |
| [Virtualization](10-virtualization/00-index.md) | Proxmox, VMware, Hyper-V |
| [Scripting](11-scripting/00-index.md) | Bash, Python, PowerShell |
| [Databases](12-databases/00-index.md) | DBMS basics, SQL |
| [Version Control](13-version-control/00-index.md) | Git and GitHub, Git internals |
| [Reference](99-reference/00-index.md) | Cheatsheets, command index, glossary |

## How to use this

- New here? Start with [Getting Started](00-getting-started/00-index.md).
- Looking for a command? Jump to the [Command Index](99-reference/command-index.md).
- Building something? Copy `templates/guide-template.md` into `<category>/docs/` and follow the conventions in [Getting Started](00-getting-started/00-index.md).
