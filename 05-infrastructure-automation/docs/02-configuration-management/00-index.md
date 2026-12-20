# Configuration Management — Ansible

Agentless configuration management and application deployment for servers and network
devices. Ansible runs procedural playbooks — the steps to execute, in order — rather than
declaring infrastructure state, which is what separates it from the provisioning/IaC side.

## Guides

| # | Guide | Status |
|---|---|---|
| 01 | Basics — inventory, playbooks, tasks, handlers | planned |
| 02 | Roles and modules — structure, reuse, collections | planned |
| 03 | Network automation — Cisco IOS modules, backups, config push | planned |

## Configs

- `05-infrastructure-automation/configs/ansible/site.yml` — baseline Linux playbook

## Related

- [Provisioning — Terraform](../01-provisioning/00-index.md)
- [Cisco IOS](../../03-networking/02-cisco-ios/00-index.md)