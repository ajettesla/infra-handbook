# Getting started

## Reading order

Choose a section on the [home page](../../../docs/index.md), follow its overview in order and open the matching sample alongside each lesson. Run repository commands from the checkout root. A draft has practice steps that still need a live test on the stated target.

## Conventions

Choose a topic first. The same structure applies across all platforms.

### Category layout

| File | Location |
|---|---|
| Category reading order | `01-linux/overview/docs/00-index.md` |
| Guide | `02-windows/storage/docs/06-storage-and-shares.md` |
| Complete example | `04-kubernetes/helm/config/demo-app/Chart.yaml` |
| Helper | `04-kubernetes/helm/scripts/helm-lab.sh` |
| Nested exercise | `03-networking/cisco-ios/aaa/config/r1-tacacs.cfg` |

Keep a chart, role or Terraform project together under its topic's `config/`. Add folders only when they contain files. The root `docs/index.md` is the site entrance. The category `mkdocs.yml` files hold their own menus.

## Writing a guide

1. Copy `templates/guide-template.md` to `<category>/<topic>/docs/NN-name.md`. Use short lowercase names separated by hyphens.
2. Describe the result, versions, required rights and a safe lab boundary. Explain how the components interact. Include working steps and enough output to recognize success.
3. Add the matching sample under `config/` or helper under `scripts/`. Give the full repository path. Use relative links between Markdown files so they work directly on GitHub.
4. Include the relevant log, a small failure to diagnose, a way to undo changes and primary sources. Record tests separately from expected results. Remove real names, keys and private log data.
5. Add the local path including `docs/` to the category menu and link it from the overview or course index. Use **planned** for future coverage, **draft** for a written lab awaiting testing and **done** for reviewed coverage.
6. Run `python tools/check.py` and `python -m mkdocs build --strict` at the root. Preview with `python -m mkdocs serve` and check the lesson, its links and its edit button.

## Labels

A draft separates expected results from live evidence. For a completed exercise, record the operating system, tool versions, privileges, start time, observed events, controlled failure and restored state. See [the Linux lab report](../../../01-linux/overview/docs/00-index.md#lab-report).

## Preserve published links

`tools/topics.py` reads the category menus and presents Markdown to MkDocs. New site addresses drop the `docs/` segment. `tools/routes.json` preserves earlier site paths. When moving an existing page, keep its old site route, update the physical key and fix incoming source links. Old GitHub file links still refer to the old tree and should be updated. Keep private configurations and real credentials out of the repository.
