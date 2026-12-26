"""Check topic layout, navigation coverage and local examples before MkDocs runs."""
import configparser
import json
from pathlib import Path
import re
import xml.etree.ElementTree as ET

import yaml

ROOT = Path(__file__).resolve().parents[1]


def leaves(nav):
    if isinstance(nav, list):
        for item in nav:
            yield from leaves(item)
    elif isinstance(nav, dict):
        for item in nav.values():
            yield from leaves(item)
    else:
        yield nav


def read(path):
    return path.read_text(encoding="utf-8")


def check():
    errors = []
    pages = [ROOT / "docs/index.md"]
    categories = sorted(ROOT.glob("[0-9][0-9]-*/mkdocs.yml"))
    includes = set(leaves(yaml.safe_load(read(ROOT / "mkdocs.yml"))["nav"]))
    for menu in categories:
        base = menu.parent
        if f"!include {base.name}/mkdocs.yml" not in includes:
            errors.append(f"Missing root menu entry for {base}")
        nav = list(leaves(yaml.safe_load(read(menu))["nav"]))
        docs = {p.relative_to(base).as_posix() for p in base.rglob("docs/*.md")
                if "config" not in p.parts and "scripts" not in p.parts}
        if len(nav) != len(set(nav)) or docs != set(nav):
            errors.append(f"{base.name} menu mismatch or duplicate: {docs ^ set(nav)}")
        pages.extend(base / key for key in docs)
        for p in base.rglob("*"):
            if not p.is_file() or p == menu or (base.name == "02-windows" and p == base / "README.md"):
                continue
            parts = p.relative_to(base).parts
            if base.name == "02-windows" and len(parts) == 2 and parts[1] == "README.md" and re.fullmatch(r"\d{2}-[a-z][a-z-]+", parts[0]):
                continue  # GitHub reading-order entry, not a second copy of the lesson.
            if len(parts) < 3 or parts[0] in ("config", "docs", "scripts", "configs") or not set(parts[1:-1]) & {"config", "docs", "scripts"}:
                errors.append(f"Choose a topic and file type for {p}")
            if p.suffix == ".xml":
                ET.parse(p)
            if p.suffix in (".repo", ".sources"):
                parser = configparser.ConfigParser(interpolation=None)
                if p.suffix == ".repo":
                    parser.read_string(read(p))
                    if not all(parser.getboolean("handbook", k) for k in ("gpgcheck", "repo_gpgcheck", "sslverify")):
                        errors.append(f"Unverified RPM source in {p}")
                else:
                    # A single deb822 stanza with one value line per field.
                    parser.read_string("[source]" + chr(10) + read(p))
                    if not parser.get("source", "Signed-By", fallback=""):
                        errors.append(f"Missing APT signing key path in {p}")
            if p.name == "kea-dhcp4.conf":
                source = json.loads(read(p))["Dhcp4"]
                if source["interfaces-config"]["interfaces"] != ["br-lab"]:
                    errors.append(f"DHCP sample must bind only the lab interface: {p}")
            if p.suffix == ".json":
                json.loads(read(p))
            if p.suffix in (".yaml", ".yml") and "templates" not in parts and "{{" not in read(p):
                list(yaml.safe_load_all(read(p)))
    for page in [*pages, ROOT / "README.md"]:
        for ref in re.findall(r"(?<![\w/])(\d\d-[\w-]+/[\w./-]+)", read(page).replace("\\", "/")):
            if not (ROOT / ref.split("/")[0]).is_dir() or ref.endswith("."):
                continue
            if not (ROOT / ref).exists() and "..." not in ref:
                errors.append(f"{page.name} references missing {ref}")
    if errors:
        raise SystemExit("\n".join(sorted(set(errors))))
    print(f"Checked {len(categories)} categories and {len(pages)} pages")


if __name__ == "__main__":
    check()
