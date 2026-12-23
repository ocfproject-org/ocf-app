#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read exact frozen OCF Preview notes without reserving or updating a release."""
import argparse
import hashlib
from importlib import import_module
import json
from pathlib import Path
import re
import subprocess

from bundled_history_snapshot import replay_bundled_changelog
from desktop_promotion import ownership_marker
from release_plan_receipt import HEX, LINE, PREFIX, SHA, TAG


def replay(tag, source, tag_record, releases, first_parent, render_public, *,
           release_id=None, body_sha256=None):
    if not (re.fullmatch(TAG, tag) and re.fullmatch(SHA, source)):
        raise ValueError("Invalid Preview tag or source")
    if not isinstance(tag_record, dict) or tag_record.get("ref") != f"refs/tags/{tag}":
        raise ValueError("Expected the exact Preview tag ref")
    obj = tag_record.get("object")
    if not isinstance(obj, dict) or (obj.get("type"), obj.get("sha")) != ("commit", source):
        raise ValueError("Existing Preview tag does not point to the requested source")
    pinned = release_id is not None or body_sha256 is not None
    if pinned and not (
        type(release_id) is int and 0 < release_id < 10**18
        and isinstance(body_sha256, str) and re.fullmatch(HEX, body_sha256)
    ):
        raise ValueError("A pinned draft needs both an exact release ID and freeze-job body SHA-256")
    if len(releases) != 1:
        raise ValueError("Expected exactly one readable Preview release")
    release = releases[0]
    if not (
        isinstance(release, dict)
        and release.get("tag_name") == tag
        and release.get("target_commitish") == source
        and release.get("prerelease") is True
        and type(release.get("id")) is int
        and release["id"] > 0
    ):
        raise ValueError("No final Preview release receipt for this source")
    if pinned and release["id"] != release_id:
        raise ValueError("Release ID does not match the freeze-job receipt")
    published = release.get("published_at")
    if release.get("draft") is True:
        if not pinned or published is not None:
            raise ValueError("Draft replay requires a pinned final freeze-job receipt")
    elif not (release.get("draft") is False and isinstance(published, str) and published):
        raise ValueError("No final published Preview release receipt")
    body = release.get("body")
    if not isinstance(body, str):
        raise ValueError("Preview release has no frozen plan")
    if pinned and hashlib.sha256(body.encode("utf-8")).hexdigest() != body_sha256:
        raise ValueError("Release body does not match the freeze-job SHA-256")
    lines = body.splitlines()
    owners = [line for line in lines if line.startswith("<!-- ocf-desktop-release-source:")]
    if owners != [ownership_marker(source)]:
        raise ValueError("Expected one Preview release ownership marker")
    plans = [line for line in lines if line.startswith(PREFIX)]
    plan = LINE.fullmatch(plans[0]) if len(plans) == 1 else None
    if not plan or plan.group(1, 2) != (tag, source):
        raise ValueError("Preview lacks one matching frozen plan")
    previous = plan[3]
    # The current release list may have changed since the source was frozen.
    # Check the pinned prior source, never substitute today's published baseline.
    if not first_parent or first_parent[0] != source or previous not in first_parent[1:]:
        raise ValueError("Frozen previous source is not an older first-parent commit")
    bundled = replay_bundled_changelog(body, plans[0])
    public = render_public(previous)
    if hashlib.sha256(public).hexdigest() != plan[4]:
        raise ValueError("Exact public notes do not match the frozen plan")
    return previous, bundled, public


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    for name in ("source", "tag"):
        cli.add_argument("--" + name, required=True)
    for name in ("tag-json", "release-jsonl", "output"):
        cli.add_argument("--" + name, type=Path, required=True)
    cli.add_argument("--release-id", type=int)
    cli.add_argument("--body-sha256")
    args = cli.parse_args()
    try:
        if not (re.fullmatch(SHA, args.source) and re.fullmatch(TAG, args.tag)):
            raise ValueError("Invalid Preview tag or source")
        repo = Path.cwd()
        notes = import_module("render-github-prerelease-notes")
        history = subprocess.check_output(
            ["git", "--no-replace-objects", "rev-list", "--first-parent", args.source],
            text=True,
        ).splitlines()
        releases = [json.loads(line) for line in args.release_jsonl.read_text().splitlines()]
        previous, bundled, public = replay(
            args.tag, args.source, json.loads(args.tag_json.read_text()), releases, history,
            lambda previous: notes.render(repo, previous, args.source, args.tag[1:]).encode("utf-8"),
            release_id=args.release_id, body_sha256=args.body_sha256,
        )
        args.output.mkdir()
        for filename, contents in (("bundled-changelog.md", bundled), ("release-notes.md", public)):
            (args.output / filename).write_bytes(contents)
        print(f"Verified frozen Preview {args.tag}; previous={previous}; "
              f"bundled-sha256={hashlib.sha256(bundled).hexdigest()}")
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        cli.error(str(error))


if __name__ == "__main__":
    main()
