#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Reserve an OCF App release plan in an owned draft before any builds."""
import argparse
import hashlib
from importlib import import_module
import json
import os
from pathlib import Path
import subprocess

from desktop_promotion import REPO, ownership_marker, tag_for_main_push
from release_plan_receipt import frozen_plan

notes = import_module("render-github-prerelease-notes")


def reserved_body(source, previous, marker, render):
    content = render(previous)[0].decode("utf-8").rstrip()
    content += """

## Desktop downloads
Only packages listed under Assets are available for this version. Check the corresponding SHA-256 file before installing.
- **Linux:** unsigned Debian package for Ubuntu/Pop!_OS 24.04 x86-64. Install or upgrade with `sudo apt install ./<downloaded-file>.deb`; do not uninstall first.
- **Windows:** unsigned Windows 11 x64 portable ZIP. Extract the entire archive to a new folder and launch `ocf_preview.exe`. Keep your existing app data.
- Back up from OCF Settings before switching channels. These are preview builds, not store updates."""
    return f"{content}\n\n{ownership_marker(source)}\n{marker}\n"


def reserve(source, tag, choose_previous, render, find, create):
    """Read back the authoritative receipt after create; never overwrite it."""
    matches = find(tag)
    if not matches:
        previous, marker = frozen_plan(tag, source, None, choose_previous, render)
        # The aggregate release list can lag the creation response. Consume
        # the actual release returned by GitHub, not a fresh list snapshot.
        matches = [create(tag, reserved_body(source, previous, marker, render))]
    if len(matches) != 1:
        raise ValueError("Expected exactly one release for the reserved tag")
    release = matches[0]
    body = release.get("body") or ""
    if (release.get("tag_name") != tag or release.get("prerelease") is not True
            or ownership_marker(source) not in body.splitlines()):
        raise ValueError("Refusing to adopt a foreign or non-preview release")
    previous, marker = frozen_plan(tag, source, body, choose_previous, render)
    if body != reserved_body(source, previous, marker, render):
        raise ValueError("Existing release body differs from the frozen release notes")
    if type(release.get("id")) is not int or release["id"] <= 0:
        raise ValueError("Invalid reserved release ID")
    return previous, marker, release["id"]


def gh(*args):
    return subprocess.check_output(["gh", *args], text=True)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--source", required=True)
    cli.add_argument("--version", required=True)
    cli.add_argument("--previous", required=True)
    cli.add_argument("--github-outputs", action="store_true")
    args = cli.parse_args()

    def render(previous):
        return tuple(notes.render(Path.cwd(), previous, args.source, args.version,
                                  bundled=bundled).encode("utf-8")
                     for bundled in (False, True))

    def find(tag):
        records = gh("api", "--paginate", f"repos/{REPO}/releases?per_page=100",
                     "--jq", ".[]")
        return [r for r in map(json.loads, records.splitlines()) if r["tag_name"] == tag]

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
        previous, marker, release_id = reserve(args.source, tag, lambda: args.previous, render, find, create)
    except (ValueError, OSError, KeyError, subprocess.CalledProcessError) as error:
        cli.error(str(error))
    if args.github_outputs:
        body = reserved_body(args.source, previous, marker, render).encode("utf-8")
        print(f"previous={previous}")
        print(f"release-id={release_id}")
        print(f"body-sha256={hashlib.sha256(body).hexdigest()}")
    else:
        print(previous)


if __name__ == "__main__":
    main()
