# Infra Handbook

Practical guides for the whole infrastructure stack — from a fresh Linux box to Cisco switches to Kubernetes clusters, all automated with Ansible and Terraform.

## Sections

| Section | What's inside |
|---|---|
| [Getting Started](../00-getting-started/overview/docs/00-index.md) | How this handbook is organized, conventions, templates |
| [Linux](../01-linux/overview/docs/00-index.md) | Users, storage, systemd, networking, hardening, troubleshooting |
| [Windows](../02-windows/overview/docs/overview-complete.md) | [67-module course map](../02-windows/overview/docs/overview-complete.md#windows-course-map) · Server basics, [Windows networking book](../02-windows/networking/docs/networking.md), [PowerShell](../02-windows/powershell/docs/powershell-complete.md), [AD and Group Policy](../02-windows/active-directory/docs/active-directory-complete.md), AD FS, certificates, [Windows logging book](../02-windows/logging/docs/logging.md), [event ID table](../02-windows/logging/docs/logging.md#72-windows-logging-settings-by-event-id) and log collection |
| [Networking](../03-networking/overview/docs/00-index.md) | One book from your first packet to a working lab, switching, routing, firewalls, VPNs and troubleshooting |
| [Kubernetes](../04-kubernetes/overview/docs/00-index.md) | Architecture, install, workloads, ingress, storage, [Helm](../04-kubernetes/helm/docs/00-start.md), [Kustomize](../04-kubernetes/kustomize/docs/01-overlays.md) |
| [Infrastructure Automation](../05-infrastructure-automation/overview/docs/00-index.md) | [Terraform (provisioning/IaC)](../05-infrastructure-automation/terraform/docs/00-index.md), [Ansible (configuration management)](../05-infrastructure-automation/ansible/docs/00-index.md) |
| [Containers](../06-containers/overview/docs/00-index.md) | Docker/Podman, registries, compose |
| [Cloud](../07-cloud/overview/docs/00-index.md) | AWS/GCP/Azure architecture, networking, IAM, security, billing, deployment |
| [Security](../08-security/overview/docs/00-index.md) | SIEM & detection (Bindplane, YARA-L, Splunk, CrowdStrike CQL); hardening, PKI, secrets |
| [Monitoring](../09-monitoring/overview/docs/00-index.md) | Prometheus/Grafana, Zabbix, logging |
| [Virtualization](../10-virtualization/overview/docs/00-index.md) | Proxmox, VMware, Hyper-V |
| [Scripting](../11-scripting/overview/docs/00-index.md) | Bash, Python, PowerShell |
| [Databases](../12-databases/overview/docs/00-index.md) | [Offline SQL lab](../12-databases/labs/docs/01-event-lab.md), PostgreSQL, MySQL, MariaDB, SQL Server, Oracle, NoSQL, analytics, [audit logs](../12-databases/logging/docs/01-audit-pipeline.md) and recovery |
| [Version Control](../13-version-control/overview/docs/00-index.md) | [First Git commit](../13-version-control/git/docs/00-first-repository.md), collaboration, recovery, GitHub, GitLab, [audit logs](../13-version-control/logging/docs/01-audit-and-detection.md) and releases |
| [Reference](../99-reference/overview/docs/00-index.md) | Cheatsheets, command index, glossary |

## How to use this

- New here? Start with [Getting Started](../00-getting-started/overview/docs/00-index.md).
- Looking for a command? Jump to the [Command Index](../99-reference/commands/docs/command-index.md).
- Building something? Copy `templates/guide-template.md` into `<category>/<topic>/docs/` and follow the conventions in [Getting Started](../00-getting-started/overview/docs/00-index.md).
