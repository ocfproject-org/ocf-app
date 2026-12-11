#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Assign a retry-safe app alpha by first-parent position on the release train."""
import argparse
import json
import os
import re
import subprocess

ANCHOR = "292e4ae407f81cdd69ccfae0de53e9096a3dfbcd"
FLOOR = 121
TAG = "v0.1.0-alpha."
SHA = re.compile(r"[0-9a-f]{40}")


def git(*args):
    return subprocess.check_output(
        ("git", *args), text=True, env={**os.environ, "GIT_NO_REPLACE_OBJECTS": "1"}
    ).strip()


def plan(source, main):
    if not all(SHA.fullmatch(value) for value in (source, main)):
        raise ValueError("source and main must be full commit IDs")
    if git("rev-parse", f"refs/tags/{TAG}{FLOOR}^{{commit}}") != ANCHOR:
        raise ValueError("published anchor does not match")
    history = git("rev-list", "--first-parent", main).splitlines()
    try:
        steps = history.index(ANCHOR) - history.index(source)
    except ValueError as error:
        raise ValueError("source and anchor must both be on the first-parent chain") from error
    if steps <= 0:
        raise ValueError("source must be after the published anchor")
    alpha = FLOOR + steps
    if alpha > 999999999:
        raise ValueError("alpha number exceeds packaging constraints")
    tag = f"{TAG}{alpha}"
    for ref in git("tag", "--list", f"{TAG}*").splitlines():
        match = re.fullmatch(re.escape(TAG) + r"([1-9][0-9]*)", ref)
        if not match:
            continue
        oid = git("rev-parse", f"refs/tags/{ref}^{{commit}}")
        if (ref == tag and oid != source) or (oid == source and ref != tag):
            raise ValueError("release tag collision; refusing to move or duplicate a tag")
    return {"tag": tag, "version": tag[1:], "build": alpha, "source": source}


def published_baseline(source, releases):
    """Select a strictly older first-parent release with an installer receipt."""
    if not isinstance(releases, list):
        raise ValueError("expected a list of GitHub releases")
    if not SHA.fullmatch(source):
        raise ValueError("source must be a full commit ID")
    history = git("rev-list", "--first-parent", source).splitlines()
    try:
        prior = history[1:history.index(ANCHOR) + 1]
    except ValueError as error:
        raise ValueError("published anchor is not on the source chain") from error
    eligible = {f"{TAG}{FLOOR + len(prior) - index - 1}": oid
                for index, oid in enumerate(prior)}
    for release in sorted(
        (row for row in releases if isinstance(row, dict)),
        key=lambda row: len(prior) - prior.index(eligible[row["tag_name"]])
        if isinstance(row.get("tag_name"), str) and row["tag_name"] in eligible else 0,
        reverse=True,
    ):
        tag = release.get("tag_name")
        if (not isinstance(tag, str) or tag not in eligible or
                release.get("draft") is not False or not release.get("published_at")):
            continue
        assets = release.get("assets")
        if not isinstance(assets, list):
            continue
        digested = {a.get("name") for a in assets if isinstance(a, dict)
                    and isinstance(a.get("name"), str) and a.get("state") == "uploaded"
                    and isinstance(a.get("digest"), str)
                    and re.fullmatch(r"sha256:[0-9a-f]{64}", a["digest"])}
        linux = (f"ocf-preview_{tag[1:]}_linux_amd64.deb" in digested
                 and bool({"SHA256SUMS.txt", "SHA256SUMS-linux.txt"} & digested))
        windows = {f"ocf-preview_{tag[1:]}_windows-x64.zip",
                   "SHA256SUMS-windows.txt"} <= digested
        android = (f"ocf-preview_{tag[1:]}_android_arm64.apk" in digested
                   and bool({"SHA256SUMS", "SHA256SUMS-android.txt"} & digested))
        iphone = {f"ocf-preview_{tag[1:]}_ios_arm64_requires-signing.ipa",
                  "SHA256SUMS-ios.txt"} <= digested
        if not (linux or windows or android or iphone):
            continue
        if git("rev-parse", f"refs/tags/{tag}^{{commit}}") != eligible[tag]:
            raise ValueError("published baseline tag does not match its first-parent position")
        return eligible[tag]
    raise ValueError("no prior published release with an installer and checksum receipt")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--source", required=True)
    cli.add_argument("--main", required=True)
    cli.add_argument("--published-releases", type=argparse.FileType("r"))
    args = cli.parse_args()
    try:
        result = plan(args.source, args.main)
        if args.published_releases:
            result["previous"] = published_baseline(
                args.source, json.load(args.published_releases)
            )
    except (ValueError, subprocess.CalledProcessError) as error:
        cli.error(str(error))
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
