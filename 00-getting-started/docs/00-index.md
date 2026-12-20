# Getting Started

This handbook is a single place for infrastructure knowledge. It is written to be **useful six months from now**, not just today — so everything follows the same rules.

## Reading order

1. Skim the [home page](../index.md) and pick your section.
2. Read the section's `00-index.md` — it lists guides in learning order.
3. Follow a guide top to bottom: goal, prerequisites, steps, verification, troubleshooting.

## Conventions

| Rule | Why |
|---|---|
| Numbered category folders (`01-linux/`, `02-windows/`) | Stable, obvious ordering |
| Category-first layout: `docs/`, `configs/`, `scripts/` inside each category | Guides, ready-to-use configs and runnable scripts live side by side |
| `00-index.md` in every docs folder | One entry point per section |
| Numbered files (`01-basics.md`) | Reading order inside a section |
| `templates/guide-template.md` for every guide | Predictable structure |
| Real configs in `<category>/configs/`, scripts in `<category>/scripts/` | Copy-paste ready, single source of truth |
| Status column in index tables | `planned` / `draft` / `done` — know what exists |

### Category layout

```text
01-linux/
├── mkdocs.yml     # nav for this category (included by the root mkdocs.yml)
├── docs/          # guides only
├── configs/       # sample configs (units, manifests, device configs, SQL)
└── scripts/       # runnable bash helpers
```

Docs refer to configs and scripts by their repo-relative path in backticks, for example
`` `03-networking/configs/cisco-ios/01-aaa/r1-tacacs.cfg` ``. They stay outside the
category's `docs/` folder so `mkdocs build --strict` only validates Markdown pages.

## Writing a guide

1. Copy `templates/guide-template.md` → `<category>/docs/NN-topic.md`.
2. Fill in the sections; keep commands copy-pasteable and tested.
3. Put any full config in `<category>/configs/` and scripts in `<category>/scripts/`; add a `> **Files:**` line to the guide.
4. Add the file to the category's `docs/00-index.md` table and its `mkdocs.yml` nav.
5. Run `mkdocs build --strict` and fix warnings.

## Labels

- `planned` — listed, not written yet
- `draft` — usable but incomplete
- `done` — reviewed and tested
