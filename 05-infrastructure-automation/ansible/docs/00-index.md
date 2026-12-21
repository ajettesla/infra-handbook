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

- `05-infrastructure-automation/ansible/config/` — a complete example project: `site.yaml`
  plus reusable `system`, `haproxy` and `flask` roles, with `hosts` / `environments/` inventory
  and `ansible.cfg`

## Related

- [Provisioning — Terraform](../../terraform/docs/00-index.md)
- [Cisco IOS](../../../03-networking/overview/docs/00-index.md#part-5-switch)