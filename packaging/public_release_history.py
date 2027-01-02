# SPDX-License-Identifier: Apache-2.0
"""Read public notes only when they match an owned, exact-tag release receipt."""
from dataclasses import dataclass
import hashlib
from importlib import import_module
import re

from bundled_history_snapshot import MAX_BUNDLED_BYTES
from bundled_changelog import LATEST_PUBLISHED_VERSIONS
from desktop_promotion import ownership_marker
from release_plan_receipt import LINE, PREFIX

MAX_VERIFIED_PUBLIC_CHAPTERS = 1000
MAX_RELEASE_BODY_BYTES = 1024 * 1024
MAX_VERIFIED_HISTORY_BODY_BYTES = 128 * 1024 * 1024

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
            or not 0 < len(body) <= MAX_RELEASE_BODY_BYTES
            or not 0 < len(body.encode("utf-8")) <= MAX_RELEASE_BODY_BYTES):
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
    # Older releases used a single plain-text line rather than a bullet.
    maintenance = text == "Test release.\n\nNo user-facing changes were listed for this range."
    for line in text.splitlines():
        if maintenance:
            break
        if not (line in ("", "Test release.")
                or line in GROUP_HEADINGS
                or (line.startswith("- ") and len(line) <= 282 and not re.search(r"https?://|[<>]", line))):
            raise ValueError("Unexpected content in frozen release notes")
    if not maintenance and not re.search(r"(?m)^- \S", text):
        raise ValueError("Historical version is missing a usable note")
    bundled = re.sub(r"(?m)^## ", "", text)
    return PublicHistoryEntry(version, source, previous,
                              f"## {version} — public prerelease\n\n{bundled}\n")


def _verified_public_entries(version, published, tag_commits, first_parents):
    """Validate actual owned receipts without retaining their historical bodies."""
    alpha = re.fullmatch(r"0[.]1[.]0-alpha[.]([1-9][0-9]{0,8})", version)
    if alpha is None:
        raise ValueError("Invalid candidate alpha")
    maximum = int(alpha[1])
    parents = set(first_parents)
    for row in published:
        if row.get("draft") is not False or not row.get("published_at"):
            continue
        tag = row.get("tag_name")
        match = re.fullmatch(r"v0[.]1[.]0-alpha[.]([1-9][0-9]{0,8})", tag or "")
        source = tag_commits.get(tag)
        if not match or int(match[1]) >= maximum or source not in parents:
            continue
        body = row.get("body") or ""
        if not isinstance(body, str):
            raise ValueError("Invalid public release body")
        if PREFIX not in body and ownership_marker(source) not in body:
            # Legacy manual public releases are covered by tracked history.
            continue
        yield verified_entry(row, source), len(body.encode("utf-8"))


def older_public_history(version, published, tag_commits, first_parents, limit=MAX_VERIFIED_PUBLIC_CHAPTERS):
    """Return every verified earlier public alpha on the build's first-parent line.

    Baseline pointers define the notes *within* each entry, not which earlier
    versions were published. A previously slow version might publish later.
    The full historical audit and existing legacy snapshot limits are unchanged.
    """
    if type(limit) is not int or not 1 <= limit <= MAX_VERIFIED_PUBLIC_CHAPTERS:
        raise ValueError("Invalid verified public history chapter limit")
    body_bytes = chapter_bytes = 0
    entries = {}
    sources = set()
    for entry, body_size in _verified_public_entries(version, published, tag_commits, first_parents):
        if entry.version in entries or entry.source in sources or len(entries) >= limit:
            raise ValueError("Duplicate or oversized verified public history")
        body_bytes += body_size
        chapter_bytes += len(entry.markdown.encode("utf-8"))
        if body_bytes > MAX_VERIFIED_HISTORY_BODY_BYTES or chapter_bytes > MAX_BUNDLED_BYTES:
            raise ValueError("Verified public history exceeds byte budget")
        entries[entry.version] = entry
        sources.add(entry.source)
    return sorted(entries.values(), key=lambda row: int(row.version.rsplit(".", 1)[1]), reverse=True)


def newest_public_history(version, published, tag_commits, first_parents, limit=LATEST_PUBLISHED_VERSIONS-1):
    """Validate all owned receipts and retain only the newest earlier chapters.

    Retain identities for duplicate detection across the complete consulted
    inventory; evict old chapter text as we go. Old public body bytes are not
    counted as bundled bytes. The full-audit API above keeps its separate
    historical count and aggregate byte budgets.
    """
    import heapq
    if type(limit) is not int or not 1 <= limit < LATEST_PUBLISHED_VERSIONS:
        raise ValueError("Invalid in-app prior history window")
    retained = []
    versions, sources = set(), set()
    for entry, body_size in _verified_public_entries(version, published, tag_commits, first_parents):
        if entry.version in versions or entry.source in sources:
            raise ValueError("Duplicate verified public history")
        versions.add(entry.version)
        sources.add(entry.source)
        number = int(entry.version.rsplit(".", 1)[1])
        item = (number, entry, body_size)
        if len(retained) < limit:
            heapq.heappush(retained, item)
        elif number > retained[0][0]:
            heapq.heapreplace(retained, item)
    if (sum(body_size for _, _, body_size in retained) > MAX_VERIFIED_HISTORY_BODY_BYTES
            or sum(len(entry.markdown.encode("utf-8")) for _, entry, _ in retained) > MAX_BUNDLED_BYTES):
        raise ValueError("Verified retained public history exceeds byte budget")
    return [entry for _, entry, _ in sorted(retained, reverse=True)]


def insert_public_history(bundled, version, entries):
    """Add absent frozen public chapters without changing existing text."""
    alpha = re.compile(r"0[.]1[.]0-alpha[.]([1-9][0-9]{0,8})")
    heading = re.compile(r"(?m)^## (0[.]1[.]0-alpha[.]([1-9][0-9]{0,8}))(?=\s|$)")
    if len(bundled) > MAX_BUNDLED_BYTES or len(bundled.encode("utf-8")) > MAX_BUNDLED_BYTES:
        raise ValueError("Bundled public history exceeds byte budget")
    current = alpha.fullmatch(version)
    present = [match[1] for match in heading.finditer(bundled)]
    if not current or present.count(version) != 1:
        raise ValueError("Missing unique bundled release chapter")
    maximum = int(current[1])
    additions = {}
    chapter_bytes = 0
    for entry in entries:
        if len(additions) >= MAX_VERIFIED_PUBLIC_CHAPTERS:
            raise ValueError("Oversized historical release chapter count")
        if len(entry.markdown) > MAX_BUNDLED_BYTES:
            raise ValueError("Historical release chapter exceeds byte budget")
        prior = alpha.fullmatch(entry.version)
        if not prior or not 0 < int(prior[1]) < maximum:
            raise ValueError("Invalid historical release version")
        number = int(prior[1])
        first = f"## {entry.version} — public prerelease\n"
        if not entry.markdown.startswith(first) or re.search(r"(?m)^## ", entry.markdown[len(first):]):
            raise ValueError("Invalid historical release chapter")
        if number in additions:
            raise ValueError("Duplicate historical release chapter")
        additions[number] = entry.markdown.rstrip("\n") + "\n\n"
        chapter_bytes += len(additions[number].encode("utf-8"))
        if chapter_bytes > MAX_BUNDLED_BYTES:
            raise ValueError("Historical release chapters exceed byte budget")
    existing_numbers = {int(match[2]) for match in heading.finditer(bundled)}
    for number in sorted(additions.keys() - existing_numbers, reverse=True):
        older = next((match for match in heading.finditer(bundled) if int(match[2]) < number), None)
        if older is None:
            bundled += ("\n" if bundled.endswith("\n") else "\n\n") + additions[number]
        else:
            bundled = bundled[:older.start()] + additions[number] + bundled[older.start():]
        if len(bundled.encode("utf-8")) > MAX_BUNDLED_BYTES:
            raise ValueError("Bundled public history exceeds byte budget")
    return bundled
