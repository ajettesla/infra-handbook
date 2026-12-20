# Infra Handbook

Practical, copy-paste-friendly guides for the infrastructure stack: **Linux, Windows, networking (Cisco IOS), Kubernetes, containers, cloud, Ansible, Terraform, security, monitoring and scripting** — all in one place.

> One handbook to find, learn and operate the stack. Every guide follows the same shape: goal → prerequisites → steps → verify → troubleshoot → references.

## Quick start

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
mkdocs serve          # http://127.0.0.1:8000
mkdocs build --strict # production build into site/
```

Pushing to `main` builds and deploys the site to GitHub Pages via `.github/workflows/docs.yml`.

## Structure

```
infra-handbook/
├── mkdocs.yml                      # MkDocs Material config + nav
├── requirements.txt
├── docs/
│   ├── index.md                    # Landing page
│   ├── 00-getting-started/         # How to use this handbook, conventions
│   ├── 01-linux/
│   ├── 02-windows/
│   ├── 03-networking/
│   │   ├── 02-cisco-ios/           # Switches, routers, routing, ACL/NAT, hardening
│   │   ├── 03-firewalls/
│   │   └── 04-vpn/
│   ├── 04-kubernetes/
│   ├── 05-infrastructure-as-code/
│   │   ├── 01-ansible/
│   │   └── 02-terraform/
│   ├── 06-containers/
│   ├── 07-cloud/
│   ├── 08-security/
│   ├── 09-monitoring/
│   ├── 10-virtualization/
│   ├── 11-scripting/
│   ├── 12-databases/
│   ├── 13-version-control/
│   └── 99-reference/
│       └── cheatsheets/
├── templates/                      # guide / runbook / cheatsheet templates
├── examples/                       # real, copy-paste-ready configs
│   ├── ansible/
│   ├── terraform/
│   └── cisco/
└── .github/workflows/docs.yml      # build + deploy to GitHub Pages
```

## Conventions

1. **Numbered, category-first folders** — `01-linux/`, `02-windows/`, ... so ordering is stable and obvious.
2. **Every folder has a `00-index.md`** with reading order and a table of planned guides.
3. **Every guide uses `templates/guide-template.md`** — same sections everywhere.
4. **Configs live in `examples/`** and are linked from the docs, not pasted inline (short snippets are fine).
5. **Status labels** in index tables: `planned`, `draft`, `done`.

## Adding a guide

1. Copy `templates/guide-template.md` to the right folder as `NN-topic.md`.
2. Add it to that folder's `00-index.md` table and to `nav:` in `mkdocs.yml`.
3. Put any real config files in `examples/` and link them.
4. `mkdocs build --strict` before committing.
