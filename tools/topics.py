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
BOOKS = {
    "02-windows/powershell/index.md": (ROOT / "tools/windows-powershell-redirects.json", "PowerShell book"),
    "02-windows/networking/index.md": (ROOT / "tools/windows-network-redirects.json", "Windows networking book"),
    "02-windows/logging/index.md": (ROOT / "tools/logging-redirects.json", "Windows logging book"),
    "03-networking/index.md": (ROOT / "tools/networking-redirects.json", "Networking book"),
}
book_headings = {}
pages = {}
sources = {}
categories = []
reading_guides = {}


def on_config(config):
    """Read category nav from disk on every build, including live reloads."""
    book_headings.clear()
    categories.clear()
    reading_guides.clear()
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
        if folder.name == "02-windows":
            # Numbered GitHub reading guides are indexes, not duplicate site
            # lessons. Resolve their links to the canonical main lesson.
            for section in category["nav"]:
                (chapter, lessons), = section.items()
                first = next(iter(lessons[0].values()))
                number = chapter.split(" ", 1)[0]
                topic = first.split("/", 1)[0]
                guide = f"{folder.name}/{number}-{topic}/README.md"
                if (ROOT / guide).is_file():
                    reading_guides[guide] = f"{folder.name}/{first}"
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
        physical = reading_guides.get(physical, physical)
        if physical not in pages:
            raise PluginError(f"{source}: missing local guide {match[1]}")
        return "](" + paths.relpath(pages[physical], paths.dirname(route) or ".")

    return re.sub(r"\]\(([^()#\s:]+\.md)(?=[#)])", resolve, markdown)


def on_serve(server, *, config, builder):
    for folder in categories:
        server.watch(str(folder))
    server.watch(str(LEGACY))
    for urls, _ in BOOKS.values():
        server.watch(str(urls))
    return server


def on_page_content(html, *, page, config, files):
    """Keep the sidebar short. Remember full headings for old section bookmarks."""
    if page.file.src_uri not in BOOKS:
        return html
    sections = book_headings.setdefault(page.file.src_uri, {})

    def register(entries, section=None):
        for entry in entries:
            here = entry.id if entry.level <= 3 else section
            if here:
                anchors = sections.setdefault(here, {})
                if here != entry.id:
                    # MkDocs numbers repeated headings such as "Steps" across the book.
                    key = re.sub(r"_\d+$", "", entry.id)
                    anchors.setdefault(key, entry.id)
            register(entry.children, here)
            if entry.level == 3:
                entry.children = []

    register(page.toc)
    return html


def on_post_build(*, config):
    """Keep old public lesson URLs working without publishing duplicate lessons."""
    for book, (urls, title) in BOOKS.items():
        write_redirects(config, book, urls, title)


def write_redirects(config, book, urls, title):
    aliases = json.loads(urls.read_text(encoding="utf-8"))
    sections = book_headings.get(book, {})
    if not sections and (Path(config.site_dir) / Path(book).with_suffix(".html")).exists():
        return  # Incremental rebuild with no change to this book.
    category = book.split("/", 1)[0]
    for old, redirect in aliases.items():
        # A consolidated source book can absorb several formerly independent
        # pages. Their old fragment names need an explicit page-wide map.
        target = redirect["target"] if isinstance(redirect, dict) else redirect
        custom_anchors = redirect.get("anchors", {}) if isinstance(redirect, dict) else {}
        valid_ids = set(sections) | {anchor for children in sections.values() for anchor in children.values()}
        if set(custom_anchors.values()) - valid_ids:
            raise PluginError(f"Invalid section fragment(s) for {title} redirect {old}")
        short_url = (book, old) in {
            ("02-windows/networking/index.md", "windows/network"),
            ("02-windows/powershell/index.md", "windows/powershell"),
        }
        scoped_url = re.fullmatch(rf"{category}/[\w-]+(?:/[\w-]+)*", old)
        if not (scoped_url or short_url) or target not in sections:
            raise PluginError(f"Invalid {title} redirect {old} to {target}")
        if f"{old}.md" in sources or f"{old}/index.md" in sources:
            raise PluginError(f"Real content at redirect {old}")
        relative = paths.relpath(paths.dirname(book), old) + "/#"
        url = relative + target
        # Map the previous local fragment to the heading within this section only.
        headings = json.dumps({**sections[target], **custom_anchors}).replace("<", r"\u003c")
        output = Path(config.site_dir) / old / "index.html"
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(f"""<!doctype html>
<html lang="en"><meta charset="utf-8">
<title>{title}</title><meta name="robots" content="noindex">
<link rel="canonical" href="{url}">
<script>
const headings = {headings};
const section = location.hash.slice(1);
location.replace("{relative}" + (Object.hasOwn(headings, section) ? headings[section] : "{target}"));
</script>
<noscript><meta http-equiv="refresh" content="0;url={url}"></noscript>
<a href="{url}">Read this section in {title}</a>
</html>
""", encoding="utf-8")
