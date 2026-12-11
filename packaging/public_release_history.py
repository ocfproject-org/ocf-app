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


def public_history_chain(previous_source, published, tag_commits, limit=200):
    """Follow exact recorded source links, stopping at the first manual release.

    Failed or unpublished alphas are not synthesized. The caller supplies
    public release records and lightweight tag refs fetched by the planner.
    """
    indexed = {}
    for row in published:
        if row.get("draft") or not row.get("published_at"):
            continue
        tag = row.get("tag_name")
        source = tag_commits.get(tag)
        if source is None:
            continue
        if source in indexed:
            raise ValueError("Multiple public release entries claim the same source")
        indexed[source] = row
    current = previous_source
    seen = set()
    entries = []
    while current in indexed:
        row = indexed[current]
        if PREFIX not in (row.get("body") or ""):
            break
        if current in seen or len(entries) >= limit:
            raise ValueError("Public release history loop or size limit")
        entry = verified_entry(row, current)
        if entries and int(entry.version.split(".")[-1]) >= int(entries[-1].version.split(".")[-1]):
            raise ValueError("Public notes do not move backward in alpha version")
        entries.append(entry)
        seen.add(current)
        current = entry.previous
    return entries
