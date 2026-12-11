# SPDX-License-Identifier: Apache-2.0
"""Read public notes only when they match an owned, exact-tag release receipt."""
from dataclasses import dataclass
import hashlib
from importlib import import_module
import re

from desktop_promotion import ownership_marker
from release_plan_receipt import LINE, PREFIX

GROUP_HEADINGS = {f"## {title}" for title in import_module("render-github-prerelease-notes").GROUPS.values()}


@dataclass(frozen=True)
class PublicHistoryEntry:
    version: str
    source: str
    previous: str
    markdown: str


def verified_entry(release, exact_tag_commit):
    """Extract a prior published entry without copying install notes or URLs.

    The caller must resolve the lightweight tag against the public App repo.
    Neither an unpublished draft nor a manually authored release is eligible.
    """
    body = release.get("body")
    if (release.get("draft") is not False or release.get("prerelease") is not True
            or not release.get("published_at") or not isinstance(body, str)
            or not 0 < len(body.encode("utf-8")) <= 1024 * 1024):
        raise ValueError("Not a published App preview")
    lines = body.splitlines()
    marker_lines = [line for line in lines if line.startswith(PREFIX)]
    marker = LINE.fullmatch(marker_lines[0]) if len(marker_lines) == 1 else None
    if not marker:
        raise ValueError("Public release has no unique frozen receipt")
    tag, source, previous, notes_hash, _ = marker.groups()
    if (tag != release.get("tag_name") or source != exact_tag_commit or source == previous
            or lines.count(ownership_marker(source)) != 1):
        raise ValueError("Public release identity and exact tag do not match")
    version = tag[1:]
    prefix = f"# OCF App {version}\n\n"
    footer = f"\nSource: {source}\nPrevious release source: {previous}\n"
    if not body.startswith(prefix) or body.count(footer) != 1:
        raise ValueError("Public notes have a different source or baseline")
    note, remainder = body.split(footer, 1)
    if ownership_marker(source) not in remainder.splitlines() or marker_lines[0] not in remainder.splitlines():
        raise ValueError("Frozen receipt is outside the expected notes footer")
    canonical = note + footer
    if hashlib.sha256(canonical.encode("utf-8")).hexdigest() != notes_hash:
        raise ValueError("Public notes do not match the frozen SHA-256")
    text = canonical[len(prefix):].removesuffix(footer).strip()
    for line in text.splitlines():
        if not (line in ("", "Test release.")
                or line in GROUP_HEADINGS
                or (line.startswith("- ") and len(line) <= 282 and not re.search(r"https?://|[<>]", line))):
            raise ValueError("Unexpected content in frozen release notes")
    if not re.search(r"(?m)^- \S", text):
        raise ValueError("Historical version is missing a usable note")
    bundled = re.sub(r"(?m)^## ", "", text)
    return PublicHistoryEntry(version, source, previous,
                              f"## {version} — public prerelease\n\n{bundled}\n")


def older_public_history(version, published, tag_commits, first_parents, limit=200):
    """Return every verified earlier public alpha on the build's first-parent line.

    Baseline pointers define the notes *within* each entry, not which earlier
    versions were published. A previously slow version might publish later.
    """
    alpha = re.fullmatch(r"0[.]1[.]0-alpha[.]([1-9][0-9]{0,8})", version)
    if alpha is None:
        raise ValueError("Invalid candidate alpha")
    maximum = int(alpha[1])
    parents = set(first_parents)
    entries = {}
    sources = set()
    for row in published:
        if row.get("draft") is not False or not row.get("published_at"):
            continue
        tag = row.get("tag_name")
        match = re.fullmatch(r"v0[.]1[.]0-alpha[.]([1-9][0-9]{0,8})", tag or "")
        source = tag_commits.get(tag)
        if not match or int(match[1]) >= maximum or source not in parents:
            continue
        body = row.get("body") or ""
        if PREFIX not in body and ownership_marker(source) not in body:
            # Legacy manual public releases are covered by tracked history.
            continue
        entry = verified_entry(row, source)
        if entry.version in entries or source in sources or len(entries) >= limit:
            raise ValueError("Duplicate or oversized verified public history")
        entries[entry.version] = entry
        sources.add(source)
    return sorted(entries.values(), key=lambda row: int(row.version.rsplit(".", 1)[1]), reverse=True)
