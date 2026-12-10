#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Export only explicitly approved, published OCF help pages at a pinned commit."""
import argparse
import json
from pathlib import Path
import re
import subprocess
from urllib.parse import urljoin, urlsplit

PAGES = (("start", "start-here"), ("how-it-works", "how-it-works"), ("glossary", "glossary"))
LINK = re.compile(r"\[([^\[\]\n]+)\]\(([^\s()]+)\)")
HEADING = re.compile(r"^(#{1,6}) (.+)$")
BASE = "https://ocfproject.org/"


def plain(text):
    return re.sub(r"\*\*([^*]+)\*\*|\*([^*]+)\*|\x60([^\x60]+)\x60",
                  lambda x: next(v for v in x.groups() if v is not None), text)


def link(page, raw, label):
    href = urljoin(page, raw)
    parts = urlsplit(href)
    if (parts.scheme != "https" or not parts.hostname or parts.username or parts.password
            or any(ord(c) < 33 or c == "\\" for c in href)):
        raise ValueError(f"Unsupported documentation link: {raw}")
    return {"label": plain(label), "href": href}


def article(route, markdown):
    page = urljoin(BASE, "listening/#smart-play" if route == "smart-play" else route + "/")
    lines = markdown.splitlines()
    if not lines or not lines[0].startswith("# "):
        raise ValueError(f"Missing title: {route}")
    sections = [{"id": "", "title": "", "blocks": []}]
    paragraph = []
    seen = set()

    def flush():
        if not paragraph:
            return
        text = " ".join(paragraph)
        links = [link(page, match[2], match[1]) for match in LINK.finditer(text)]
        stripped = LINK.sub(lambda m: m[1], text)
        if any(c in stripped for c in ("[", "]", "<", ">", "\x60\x60\x60")):
            raise ValueError(f"Unrecognized markup on {route}: {stripped}")
        sections[-1]["blocks"].append({"text": plain(stripped), "links": links})
        paragraph.clear()

    for line in lines[1:]:
        title = HEADING.match(line)
        if title:
            flush()
            label = plain(title[2])
            slug = re.sub(r"[^a-z0-9]+", "-", label.lower()).strip("-")
            if not slug or slug in seen:
                raise ValueError(f"Duplicate or invalid heading on {route}: {label}")
            seen.add(slug)
            sections.append({"id": slug, "title": label, "blocks": []})
        elif not line.strip():
            flush()
        elif re.match(r"^\d+\. ", line):
            flush()
            paragraph.append(line.strip())
        else:
            paragraph.append(line.strip())
    flush()
    return {"id": route, "title": plain(lines[0][2:]), "href": page,
            "sections": [row for row in sections if row["title"] or row["blocks"]]}


def export(repo, commit):
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise ValueError("Use a full approved website commit")
    def read(name):
        return subprocess.check_output([
            "git", "-C", str(repo), "show", f"{commit}:docs/website/{name}.md"
        ], text=True, encoding="utf-8")

    smart_play = read("smart-play")
    if not smart_play.startswith("## Smart Play\n"):
        raise ValueError("Unexpected Smart Play source heading")
    return {"schema": 1, "source": commit, "pages": [
        *[article(route, read(name)) for route, name in PAGES],
        article("smart-play", "# Smart Play on the website\n\n" + smart_play),
    ]}


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--repo", type=Path, required=True)
    cli.add_argument("--commit", required=True)
    cli.add_argument("--output", type=Path, required=True)
    args = cli.parse_args()
    args.output.write_text(json.dumps(export(args.repo, args.commit), ensure_ascii=False, indent=2) + "\n",
                           encoding="utf-8")
