#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Reserve an OCF App release plan in an owned draft before any builds."""
import argparse
from functools import lru_cache
import hashlib
from importlib import import_module
import json
import os
import re
from pathlib import Path
import subprocess

from bundled_history_snapshot import PREFIX as SNAPSHOT_PREFIX, freeze_bundled_changelog, replay_bundled_changelog
from desktop_promotion import REPO, ownership_marker, tag_for_main_push
from public_release_history import insert_public_history, older_public_history
from release_plan_receipt import LINE, PREFIX, TAG, frozen_plan

notes = import_module("render-github-prerelease-notes")


def reserved_body(source, previous, marker, render, snapshot=None):
    content = render(previous)[0].decode("utf-8").rstrip()
    content += """

## Desktop downloads
Only packages listed under Assets are available for this version. Check the corresponding SHA-256 file before installing.
- **Linux:** unsigned Debian package for Ubuntu/Pop!_OS 24.04 x86-64. Install or upgrade with `sudo apt install ./<downloaded-file>.deb`; do not uninstall first.
- **Windows:** if Setup.exe and its checksum are listed, use the unsigned per-user Setup (Windows may warn about an unknown publisher). Otherwise extract the unsigned Windows 11 x64 portable ZIP to a new folder and launch `ocf_preview.exe`. Keep your existing app data.
- Back up from OCF Settings before switching channels. These are preview builds, not store updates."""
    body = f"{content}\n\n{ownership_marker(source)}\n{marker}\n"
    return body + f"{snapshot}\n" if snapshot else body


def reserve(source, tag, choose_previous, render, find, create, *,
            add_history=None, receive_bundled=None, receive_body=None):
    """Read back the authoritative receipt after create; never overwrite it."""
    matches = find(tag)
    if not matches:
        previous = choose_previous()
        public, bundled = render(previous)
        if add_history is not None:
            bundled = add_history(bundled)
        creation_render = lambda _: (public, bundled)
        previous, marker = frozen_plan(tag, source, None, lambda: previous, creation_render)
        snapshot = freeze_bundled_changelog(bundled, marker) if add_history is not None else None
        # The aggregate release list can lag the creation response. Consume
        # the actual release returned by GitHub, not a fresh list snapshot.
        matches = [create(tag, reserved_body(source, previous, marker, creation_render, snapshot))]
    if len(matches) != 1:
        raise ValueError("Expected exactly one release for the reserved tag")
    release = matches[0]
    body = release.get("body") or ""
    if (release.get("tag_name") != tag or release.get("prerelease") is not True
            or ownership_marker(source) not in body.splitlines()):
        raise ValueError("Refusing to adopt a foreign or non-preview release")
    snapshot_lines = [line for line in body.splitlines() if line.startswith(SNAPSHOT_PREFIX)]
    snapshot = None
    if snapshot_lines:
        markers = [line for line in body.splitlines() if line.startswith(PREFIX)]
        plan = LINE.fullmatch(markers[0]) if len(markers) == 1 else None
        if not plan or plan.group(1, 2) != (tag, source):
            raise ValueError("Existing release lacks one matching frozen plan")
        bundled = replay_bundled_changelog(body, markers[0])
        public, _ = render(plan[3])
        replay = lambda _: (public, bundled)
        snapshot = snapshot_lines[0]
    else:
        replay = render
    previous, marker = frozen_plan(tag, source, body, choose_previous, replay)
    if body != reserved_body(source, previous, marker, replay, snapshot):
        raise ValueError("Existing release body differs from the frozen release notes")
    if type(release.get("id")) is not int or release["id"] <= 0:
        raise ValueError("Invalid reserved release ID")
    if receive_bundled is not None:
        receive_bundled(replay(previous)[1])
    if receive_body is not None:
        receive_body(body.encode("utf-8"))
    return previous, marker, release["id"]


def gh(*args):
    return subprocess.check_output(["gh", *args], text=True)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--source", required=True)
    cli.add_argument("--version", required=True)
    cli.add_argument("--previous", required=True)
    cli.add_argument("--github-outputs", action="store_true")
    cli.add_argument("--bundled-output", type=Path,
                     help="reserve verified public history and write exact bundled Markdown")
    args = cli.parse_args()

    def render(previous):
        return tuple(notes.render(Path.cwd(), previous, args.source, args.version,
                                  bundled=bundled).encode("utf-8")
                     for bundled in (False, True))

    @lru_cache(maxsize=1)
    def releases():
        records = gh("api", "--paginate", f"repos/{REPO}/releases?per_page=100",
                     "--jq", ".[]")
        return tuple(map(json.loads, records.splitlines()))

    def find(tag):
        return [row for row in releases() if row.get("tag_name") == tag]

    def add_history(bundled):
        parents = subprocess.check_output(
            ["git", "rev-list", "--first-parent", args.source], text=True,
        ).splitlines()
        refs = subprocess.check_output(
            ["git", "for-each-ref", "--format=%(refname:strip=2) %(objecttype) %(objectname)",
             "refs/tags/v0.1.0-alpha.*"], text=True,
        )
        commits = {
            tag: sha for line in refs.splitlines()
            for tag, kind, sha in [line.split()]
            if kind == "commit" and re.fullmatch(TAG, tag)
        }
        history = older_public_history(args.version, releases(), commits, parents)
        return insert_public_history(bundled.decode("utf-8"), args.version, history).encode("utf-8")

    def create(tag, text):
        return json.loads(gh("api", "--method", "POST", f"repos/{REPO}/releases",
                             "-f", f"tag_name={tag}", "-f", f"target_commitish={args.source}",
                             "-F", "draft=true", "-F", "prerelease=true",
                             "-f", "make_latest=false", "-f", f"name=OCF Preview {args.version}",
                             "-f", f"body={text}"))

    try:
        tag = tag_for_main_push(os.environ, args.source, args.version,
                                {"type": "commit", "sha": args.source})
        tag_for_main_push(os.environ, args.source, args.version,
                          json.loads(gh("api", f"repos/{REPO}/git/ref/tags/{tag}"))["object"])
        authoritative = []
        frozen_bundled = []
        previous, marker, release_id = reserve(
            args.source, tag, lambda: args.previous, render, find, create,
            add_history=add_history if args.bundled_output else None,
            receive_bundled=frozen_bundled.append,
            receive_body=authoritative.append,
        )
        if args.bundled_output:
            args.bundled_output.write_bytes(frozen_bundled[0])
    except (ValueError, OSError, KeyError, subprocess.CalledProcessError) as error:
        cli.error(str(error))
    if args.github_outputs:
        body = authoritative[0]
        print(f"previous={previous}")
        print(f"release-id={release_id}")
        print(f"body-sha256={hashlib.sha256(body).hexdigest()}")
        if args.bundled_output:
            print(f"bundled-sha256={LINE.fullmatch(marker)[5]}")
            print(f"bundled-plan={marker}")
            print(f"bundled-snapshot={freeze_bundled_changelog(frozen_bundled[0], marker)}")
    else:
        print(previous)


if __name__ == "__main__":
    main()
