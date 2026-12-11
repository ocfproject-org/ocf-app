# SPDX-License-Identifier: Apache-2.0
"""Freeze source, baseline and rendered notes across partial release retries."""
import hashlib
import re

PREFIX = "<!-- ocf-release-plan:v1"
SHA = r"[0-9a-f]{40}"
HEX = r"[0-9a-f]{64}"
TAG = r"v0\.1\.0-alpha\.[1-9][0-9]{0,8}"
LINE = re.compile(rf"{re.escape(PREFIX)} ({TAG}) ({SHA}) ({SHA}) ({HEX}) ({HEX}) -->")


def _render_receipt(tag, source, previous, render):
    public, bundled = render(previous)
    digests = tuple(hashlib.sha256(notes).hexdigest() for notes in (public, bundled))
    line = f"{PREFIX} {tag} {source} {previous} {' '.join(digests)} -->"
    if not LINE.fullmatch(line) or previous == source:
        raise ValueError("Invalid release plan identity")
    return line


def frozen_plan(tag, source, release_body, choose_previous, render):
    """Return baseline and marker; only a new release may choose a moving baseline.

    `render(previous)` must return the exact UTF-8 bytes used in public release
    notes and in-app changelog. Persist the marker before building any candidate.
    Existing releases without one are not safe automatic retry targets.
    """
    if release_body is None:
        previous = choose_previous()
        return previous, _render_receipt(tag, source, previous, render)
    lines = [line for line in release_body.splitlines() if line.startswith(PREFIX)]
    marker = LINE.fullmatch(lines[0]) if len(lines) == 1 else None
    if not marker or marker.group(1, 2) != (tag, source):
        raise ValueError("Existing release lacks one matching frozen plan")
    previous = marker[3]
    if _render_receipt(tag, source, previous, render) != lines[0]:
        raise ValueError("Release notes no longer match the frozen plan")
    return previous, lines[0]
