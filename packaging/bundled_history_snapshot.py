# SPDX-License-Identifier: Apache-2.0
"""Persist exact bundled notes alongside their existing frozen plan receipt."""
import base64
import binascii
import hashlib
import re
import zlib

from release_plan_receipt import LINE

PREFIX = "<!-- ocf-bundled-changelog:v1"
MAX_BUNDLED_BYTES = 1024 * 1024
MAX_MARKER_BYTES = 48000
SNAPSHOT = re.compile(rf"{re.escape(PREFIX)} ([A-Za-z0-9+/=]+) -->")


def _verified_bundled(data, plan_marker):
    plan = LINE.fullmatch(plan_marker)
    if not plan or not 0 < len(data) <= MAX_BUNDLED_BYTES:
        raise ValueError("Invalid bundled changelog size or plan")
    if hashlib.sha256(data).hexdigest() != plan[5]:
        raise ValueError("Bundled changelog does not match frozen plan")
    data.decode("utf-8")
    return data


def freeze_bundled_changelog(data, plan_marker):
    """Encode notes as inert, bounded data compatible with a release body."""
    payload = base64.b64encode(zlib.compress(_verified_bundled(data, plan_marker), 9)).decode("ascii")
    marker = f"{PREFIX} {payload} -->"
    if len(marker) > MAX_MARKER_BYTES:
        raise ValueError("Bundled changelog snapshot exceeds release body budget")
    return marker


def replay_bundled_changelog(release_body, plan_marker):
    """Return exact notes bytes; never fetch mutable release history on retry."""
    markers = [line for line in release_body.splitlines() if line.startswith(PREFIX)]
    if len(markers) != 1 or len(markers[0]) > MAX_MARKER_BYTES:
        raise ValueError("Expected one bounded bundled changelog snapshot")
    match = SNAPSHOT.fullmatch(markers[0])
    if not match:
        raise ValueError("Malformed bundled changelog snapshot")
    try:
        payload = base64.b64decode(match[1], validate=True)
        stream = zlib.decompressobj()
        data = stream.decompress(payload, MAX_BUNDLED_BYTES + 1)
    except (binascii.Error, zlib.error) as exc:
        raise ValueError("Invalid bundled changelog compression") from exc
    if stream.unconsumed_tail or stream.unused_data or not stream.eof:
        raise ValueError("Truncated, trailing, or oversized bundled changelog snapshot")
    return _verified_bundled(data, plan_marker)
