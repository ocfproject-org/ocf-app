# SPDX-License-Identifier: Apache-2.0
"""Window the new app-only snapshot, leaving public and old frozen notes intact."""
from importlib import import_module
import hashlib
import re

from bundled_history_snapshot import MAX_BUNDLED_BYTES

from bundled_changelog import POLICY_PATH, POLICY_BYTES, LATEST_PUBLISHED_VERSIONS, WINDOW_MARKER, PUBLIC

ALPHA = re.compile(r"0[.]1[.]0-alpha[.]([1-9][0-9]{0,8})")
HEADING = re.compile(r"0[.]1[.]0-alpha[.]([1-9][0-9]{0,8})(?:\s|$)")
SECTIONS = re.compile(r"(?m)^## ([^\n]+)(?:\n|$)")


def window_for_source(git, source):
    """Select the policy from the immutable product tree, not the runner HEAD."""
    row = git("ls-tree", source, "--", POLICY_PATH)
    if not row:
        return False
    match = re.fullmatch(r"100644 blob ([a-f0-9]{40})\t" + re.escape(POLICY_PATH), row)
    if not match:
        raise ValueError("Unexpected in-app history policy mode")
    # The Git tree object binds the exact bytes, while the release-order
    # text helper strips command whitespace. Compare the canonical blob ID.
    raw = POLICY_BYTES.encode()
    if match[1] != hashlib.sha1(f"blob {len(raw)}\0".encode() + raw).hexdigest():
        raise ValueError("Unsupported source-bound in-app history policy")
    return True


def build_window(rendered, version, entries):
    """Keep the newest 100 public versions, including the exact candidate.

    Tracked public legacy chapters may fill the available slots; the source's
    private/prepared versions and any gap with no published chapter do not
    enter the window. Preserve every retained chapter's content and validate
    the actual verified entries where they overlap tracked chapters.
    """
    current = ALPHA.fullmatch(version)
    if not current:
        raise ValueError("Invalid candidate in-app history version")
    maximum = int(current[1])
    starts = list(SECTIONS.finditer(rendered))
    if not starts:
        raise ValueError("Missing in-app history sections")
    intro = rendered[:starts[0].start()].rstrip("\n")
    if WINDOW_MARKER in rendered.splitlines():
        raise ValueError("Already windowed render is not the source changelog")
    chapters, private, unreleased = {}, set(), None
    for i, match in enumerate(starts):
        title = match[1]
        block = rendered[match.start():starts[i+1].start() if i+1 < len(starts) else len(rendered)].rstrip("\n")
        if title == "Unreleased":
            if unreleased is not None:
                raise ValueError("Duplicate Unreleased section")
            unreleased = block
            continue
        valid = HEADING.match(title)
        if not valid:
            raise ValueError("Unexpected in-app history heading")
        n = int(valid[1])
        if n > maximum or n in chapters or n in private:
            raise ValueError("Duplicate or future in-app history version")
        if PUBLIC.match(title):
            chapters[n] = block
        else:
            private.add(n)
    if maximum not in chapters or unreleased is None:
        raise ValueError("Missing current public or Unreleased in-app history")
    if starts[0][1] != f"{version} — public prerelease":
        raise ValueError("Expected current exact public in-app chapter first")
    parser = import_module("check-localized-release-notes")
    seen, sources = set(), set()
    for entry in entries:
        prior = ALPHA.fullmatch(entry.version)
        if not prior or not 0 < int(prior[1]) < maximum:
            raise ValueError("Invalid retained published history version")
        n = int(prior[1])
        if n in seen or entry.source in sources or len(seen) >= LATEST_PUBLISHED_VERSIONS - 1:
            raise ValueError("Duplicate or oversized retained published history")
        seen.add(n)
        sources.add(entry.source)
        block = entry.markdown.rstrip("\n")
        if not block.startswith(f"## {entry.version} — public prerelease\n") or len(list(SECTIONS.finditer(block))) != 1:
            raise ValueError("Invalid retained published history chapter")
        check = parser.parse_release_notes(block)
        if set(check) != {entry.version}:
            raise ValueError("Invalid retained published history body")
        if n in private:
            raise ValueError("Verified public release conflicts with tracked private chapter")
        if n in chapters and parser.parse_release_notes(chapters[n]) != check:
            raise ValueError("Tracked chapter differs from verified public release")
        chapters.setdefault(n, block)
    chosen = sorted(chapters, reverse=True)[:LATEST_PUBLISHED_VERSIONS]
    result = "\n\n".join([intro, WINDOW_MARKER, *[chapters[n] for n in chosen], unreleased]) + "\n"
    if len(result.encode("utf-8")) > MAX_BUNDLED_BYTES:
        raise ValueError("Windowed in-app changelog exceeds byte budget")
    parsed = parser.parse_release_notes(result)
    if list(parsed) != [f"0.1.0-alpha.{n}" for n in chosen]:
        raise ValueError("Empty or inconsistent in-app release chapter")
    return result
