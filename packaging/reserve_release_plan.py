#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Reserve an OCF App release plan in an owned draft before any builds."""
import argparse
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
    return f"{content}\n\n{ownership_marker(source)}\n{marker}\n"


def reserve(source, tag, choose_previous, render, find, create):
    """Read back the authoritative receipt after create; never overwrite it."""
    matches = find(tag)
    if not matches:
        previous, marker = frozen_plan(tag, source, None, choose_previous, render)
        create(tag, reserved_body(source, previous, marker, render))
        matches = find(tag)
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
    return previous, marker


def gh(*args):
    return subprocess.check_output(["gh", *args], text=True)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--source", required=True)
    cli.add_argument("--version", required=True)
    cli.add_argument("--previous", required=True)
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
        gh("release", "create", tag, "--repo", REPO, "--verify-tag", "--draft",
           "--prerelease", "--latest=false", "--title", f"OCF Preview {args.version}",
           "--notes", text)

    try:
        tag = tag_for_main_push(os.environ, args.source, args.version,
                                {"type": "commit", "sha": args.source})
        tag_for_main_push(os.environ, args.source, args.version,
                          json.loads(gh("api", f"repos/{REPO}/git/ref/tags/{tag}"))["object"])
        previous, _ = reserve(args.source, tag, lambda: args.previous, render, find, create)
    except (ValueError, OSError, KeyError, subprocess.CalledProcessError) as error:
        cli.error(str(error))
    print(previous)


if __name__ == "__main__":
    main()
