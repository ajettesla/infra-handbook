"""Expose topic documents to MkDocs without publishing scripts or configurations."""
import json
from pathlib import Path
import posixpath as paths
import re

import yaml
from mkdocs.exceptions import PluginError
from mkdocs.structure.files import File

ROOT = Path(__file__).resolve().parents[1]
LEGACY = ROOT / "tools/routes.json"
pages = {}
sources = {}
categories = []


def on_config(config):
    """Read category nav from disk on every build, including live reloads."""
    categories.clear()
    pages.clear()
    sources.clear()
    aliases = json.loads(LEGACY.read_text(encoding="utf-8"))

    def register(path):
        key = path.relative_to(ROOT).as_posix()
        route = "index.md" if key == "docs/index.md" else aliases.get(key, key.replace("/docs/", "/"))
        if route.casefold() in sources:
            raise PluginError(f"Duplicate page route {route} for {key}")
        pages[key] = route
        sources[route.casefold()] = key

    register(ROOT / "docs/index.md")

    def expand(directory, value):
        if isinstance(value, list):
            return [expand(directory, item) for item in value]
        if isinstance(value, dict):
            return {label: expand(directory, target) for label, target in value.items()}
        key = f"{directory}/{value}"
        if key not in pages:
            raise PluginError(f"Unknown topic page in navigation: {key}")
        return pages[key]

    # The original navigation must stay available when config is reused by serve.
    nav = []
    for section in yaml.safe_load((ROOT / "mkdocs.yml").read_text(encoding="utf-8"))["nav"]:
        label, target = next(iter(section.items()))
        if not target.startswith("!include "):
            nav.append(section)
            continue
        filename = ROOT / target.split(" ", 1)[1]
        folder = filename.parent
        categories.append(folder)
        for path in sorted(folder.rglob("docs/*.md")):
            if "config" in path.relative_to(folder).parts or "scripts" in path.parts:
                continue
            if path.is_symlink() or not path.resolve().is_relative_to(folder.resolve()):
                raise PluginError(f"Unexpected document path {path}")
            register(path)
        category = yaml.safe_load(filename.read_text(encoding="utf-8"))
        nav.append({label: expand(folder.name, category["nav"])})
    missing = aliases.keys() - pages.keys()
    if missing:
        raise PluginError(f"Missing original page(s): {sorted(missing)}")
    config.nav = nav
    return config


def on_files(files, *, config):
    for name, route in pages.items():
        if name != "docs/index.md":
            files.append(File.generated(config, route, abs_src_path=str(ROOT / name)))


def on_page_markdown(markdown, *, page, config, files):
    """Resolve repository-relative Markdown links against the stable site URLs."""
    route = page.file.src_uri
    source = sources[route.casefold()]
    page.edit_url = f"{config.repo_url.rstrip('/')}/edit/main/{source}"

    def resolve(match):
        physical = paths.normpath(paths.join(paths.dirname(source), match[1]))
        if physical not in pages:
            raise PluginError(f"{source}: missing local guide {match[1]}")
        return "](" + paths.relpath(pages[physical], paths.dirname(route) or ".")

    return re.sub(r"\]\(([^()#\s:]+\.md)(?=[#)])", resolve, markdown)


def on_serve(server, *, config, builder):
    for folder in categories:
        server.watch(str(folder))
    server.watch(str(LEGACY))
    return server

