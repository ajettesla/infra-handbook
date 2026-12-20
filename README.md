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

The [Windows section](02-windows/docs/00-index.md) includes a staged lab and separate guides for PowerShell, identity and security logging.

Pushing to `main` runs the strict documentation build in `.github/workflows/docs.yml`.
For deployment, open **Settings → Pages → Build and deployment**, select **GitHub Actions** as the source, then run **Actions → docs → Run workflow** on `main`. A successful build alone does not publish the site.

## Structure

Each category is self-contained and comes first, then its `docs/`, `configs/` and
`scripts/`:

```
infra-handbook/
├── mkdocs.yml                      # Root MkDocs Material config + monorepo nav
├── requirements.txt
├── docs/index.md                   # Landing page
├── templates/                      # guide / runbook / cheatsheet templates
├── 00-getting-started/
│   ├── mkdocs.yml                  # category nav (included by root mkdocs.yml)
│   └── docs/00-index.md
├── 01-linux/
│   ├── mkdocs.yml
│   ├── docs/
│   ├── configs/systemd/            # sample unit files
│   └── scripts/                    # LVM helper scripts
├── 02-windows/
│   ├── mkdocs.yml
│   ├── docs/                       # administration, AD DS, AD FS, PKI, audit labs
│   ├── configs/                    # Sysmon, WEF, Splunk
│   └── scripts/                    # PowerShell lab helpers
├── 03-networking/
│   ├── mkdocs.yml
│   ├── configs/cisco-ios/          # per-guide device configs
│   ├── configs/vpn/
│   └── docs/
│       ├── 02-cisco-ios/
│       ├── 03-firewalls/
│       └── 04-vpn/
├── 04-kubernetes/
│   ├── mkdocs.yml
│   ├── configs/                    # manifests: app, networking, storage, rbac, scheduling
│   ├── scripts/deploy-lab.sh
│   └── docs/
├── 05-infrastructure-automation/
│   ├── mkdocs.yml
│   ├── configs/{ansible,terraform}/
│   ├── scripts/install-terraform-awscli.sh
│   └── docs/{01-provisioning,02-configuration-management}/
├── 06-containers/
│   ├── scripts/docker-networking-lab.sh
│   └── docs/
├── 07-cloud/
│   ├── mkdocs.yml
│   └── docs/
│       ├── 01-cloud-architecture/     # start here: overview, prerequisites, hierarchy, mapping
│       ├── 02-networking/ 03-iam/ 04-security/
│       ├── 05-compute/ 06-storage/ 07-billing/
│       ├── 08-deployment/ 09-identity-fundamentals/
│       └── 10-cross-cutting/ 11-reference/
├── 08-security/
│   ├── mkdocs.yml
│   └── docs/
│       └── 01-siem/               # Bindplane, YARA-L, Splunk SPL, CrowdStrike CQL
├── 12-databases/
│   ├── configs/*.sql
│   ├── scripts/load-demo.sh
│   └── docs/
├── 13-version-control/
│   └── docs/
├── 99-reference/
│   └── docs/{cheatsheets,command-index.md,glossary.md}
├── 09-monitoring/ 10-virtualization/ 11-scripting/
└── .github/workflows/docs.yml      # build + deploy to GitHub Pages
```

## Conventions

1. **Category-first layout** — every numbered category folder holds its own `docs/`, `configs/` and `scripts/` side by side (`configs/` and `scripts/` only where needed).
2. **Every docs folder has a `00-index.md`** with reading order and a table of planned guides.
3. **Every guide uses `templates/guide-template.md`** — same sections everywhere.
4. **Configs live in `<category>/configs/` and scripts in `<category>/scripts/`** — docs reference them by repo-relative path in backticks, not pasted inline (short snippets are fine).
5. **Each category has its own `mkdocs.yml`** and is pulled into the root site with `mkdocs-monorepo-plugin`.
6. **Status labels** in index tables: `planned`, `draft`, `done`.

## Adding a guide

1. Copy `templates/guide-template.md` to `<category>/docs/NN-topic.md`.
2. Add it to that category's `docs/00-index.md` table and `mkdocs.yml` nav.
3. Put full configs in `<category>/configs/` and scripts in `<category>/scripts/`; add a `> **Files:**` line to the guide.
4. `mkdocs build --strict` before committing.
