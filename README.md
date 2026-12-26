# Infra Handbook

A lab handbook for building infrastructure, operating it and understanding the logs it produces.

| Start here | First exercise |
|---|---|
| [Linux](01-linux/overview/docs/00-index.md) | Identify the host, check package sources and build a private virtual network. |
| [Windows — numbered reading order](02-windows/README.md) | [67-module course map](02-windows/overview/docs/overview-complete.md) · [Windows logging book](02-windows/logging/docs/logging.md) and [audit settings by event ID](02-windows/logging/docs/logging.md#72-windows-logging-settings-by-event-id) for AD, AD FS and member servers. |
| [Windows networking](02-windows/networking/docs/networking.md) | Observe a local connection, build a domain lab and trace a file request from client to server. |
| [PowerShell](02-windows/powershell/docs/powershell-complete.md) | Turn event records into a report, then check whether a machine is ready to collect them. |
| [Networking book](03-networking/overview/docs/00-index.md) | Follow a web request, [build the private network](03-networking/overview/docs/00-index.md#part-4-build), then break and repair the return path. |
| [Helm](04-kubernetes/helm/docs/00-start.md) | Inspect the local example before installing anything in Minikube. |
| [Databases](12-databases/overview/docs/00-index.md) | [Investigate nine sign-ins offline](12-databases/labs/docs/01-event-lab.md), then test database access, logging and restores. |
| [Version Control](13-version-control/overview/docs/00-index.md) | [Practice a rejected push and restore a backup](13-version-control/labs/docs/01-team-lab.md) using two local Git copies. |
| [All sections](docs/index.md) | Browse the 15 subject areas. |

## Find the files

Choose a category, then a topic. For example, `02-windows/storage/docs/` holds the lessons and `02-windows/storage/scripts/` holds the inventory script. Read `01-linux/networking/docs/` alongside `01-linux/networking/config/` for the DNS and DHCP labs. Larger subjects can contain narrower topics before the file type.

Start in `overview/docs/00-index.md` inside any category. The [writing guide](00-getting-started/overview/docs/00-index.md) explains navigation, stable site addresses and lab checks.

## Preview from the repository root

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
python tools/check.py
python -m mkdocs build --strict
python -m mkdocs serve
```

Open <http://127.0.0.1:8000/>. A push to `main` runs the checks in `.github/workflows/docs.yml`. To publish the build, enable **GitHub Actions** in **Settings → Pages** and rerun the docs workflow. Until then, use the Markdown links above or the local preview.
