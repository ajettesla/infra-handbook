# Infrastructure as Code

Automate everything: configuration management with Ansible, provisioning with Terraform.

## Sections

| Tool | Use for |
|---|---|
| [Ansible](01-ansible/00-index.md) | Config management, app deployment, network device automation |
| [Terraform](02-terraform/00-index.md) | Provisioning cloud and on-prem resources |

## Files in this category

- `05-infrastructure-as-code/configs/terraform/main.tf` — minimal Terraform config
- `05-infrastructure-as-code/configs/ansible/site.yml` — baseline Linux playbook
- `05-infrastructure-as-code/scripts/install-terraform-awscli.sh` — install Terraform and AWS CLI v2

## Rule of thumb

- **Terraform** creates and destroys infrastructure (VMs, networks, clusters).
- **Ansible** configures what exists (packages, services, device configs).
- They compose: Terraform provisions, Ansible configures.
