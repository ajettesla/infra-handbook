# Getting Started

This handbook is a single place for infrastructure knowledge. It is written to be **useful six months from now**, not just today — so everything follows the same rules.

## Reading order

1. Skim the [home page](../index.md) and pick your section.
2. Read the section's `00-index.md` — it lists guides in learning order.
3. Follow a guide top to bottom: goal, prerequisites, steps, verification, troubleshooting.

## Conventions

| Rule | Why |
|---|---|
| Numbered folders (`01-linux/`, `02-windows/`) | Stable, obvious ordering |
| `00-index.md` in every folder | One entry point per section |
| Numbered files (`01-basics.md`) | Reading order inside a section |
| `templates/guide-template.md` for every guide | Predictable structure |
| Real configs in `examples/`, linked from docs | Copy-paste ready, single source of truth |
| Status column in index tables | `planned` / `draft` / `done` — know what exists |

## Writing a guide

1. Copy `templates/guide-template.md` → `NN-topic.md`.
2. Fill in the sections; keep commands copy-pasteable and tested.
3. Add the file to the folder's `00-index.md` table.
4. Add it to `nav:` in `mkdocs.yml` (explicit nav = no surprises).
5. Run `mkdocs build --strict` and fix warnings.

## Labels

- `planned` — listed, not written yet
- `draft` — usable but incomplete
- `done` — reviewed and tested
