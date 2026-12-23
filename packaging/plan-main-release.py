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
# Keep historic first-parent numbering through the current public Preview.
# Permanently reserve the contiguous nonpublic Preview range above Alpha.238:
# private deliveries and internal QA used this package identity through code 2244.
LAST_LEGACY_ALPHA = 238
LAST_LEGACY_COMMIT = "829e9ca00a898f56bb7781dfd5947aedf99ecf3e"
LAST_RESERVED_PREVIEW_ALPHA = 244
PUBLIC_ANDROID_SHA = "ca948a10d386ae1b6a276e5bd144f078217e18d534d87593395c2a8d413fcad0"
TAG = "v0.1.0-alpha."
RESERVED_PREVIEW_TAGS = frozenset(
    f"{TAG}{alpha}" for alpha in range(LAST_LEGACY_ALPHA + 1, LAST_RESERVED_PREVIEW_ALPHA + 1)
)
SHA = re.compile(r"[0-9a-f]{40}")


def git(*args):
    return subprocess.check_output(
        ("git", *args), text=True, env={**os.environ, "GIT_NO_REPLACE_OBJECTS": "1"}
    ).strip()


def assigned_alpha(legacy):
    return legacy + (
        LAST_RESERVED_PREVIEW_ALPHA - LAST_LEGACY_ALPHA if legacy > LAST_LEGACY_ALPHA else 0
    )


def verify_high_water(history, anchor_index):
    position = anchor_index - (LAST_LEGACY_ALPHA - FLOOR)
    if position < 0 or history[position] != LAST_LEGACY_COMMIT:
        raise ValueError("public Preview high-water mark is not on its expected first-parent position")
    ref = f"refs/tags/{TAG}{LAST_LEGACY_ALPHA}^{{commit}}"
    try:
        pinned = git("rev-parse", ref)
    except subprocess.CalledProcessError as error:
        raise ValueError("public Preview high-water tag is missing") from error
    if pinned != LAST_LEGACY_COMMIT:
        raise ValueError("public Preview high-water tag does not match its commit")


def verify_release_authority(plan_result, releases):
    """Fail before tag creation if the release records contradict the allocator."""
    if plan_result["build"] <= LAST_LEGACY_ALPHA:
        return
    if not isinstance(releases, list) or any(not isinstance(row, dict) for row in releases):
        raise ValueError("expected GitHub release records")
    if any(tag in RESERVED_PREVIEW_TAGS for row in releases
           if isinstance(tag := row.get("tag_name"), str)):
        raise ValueError("release conflicts with a reserved private Android Preview version")
    anchor_tag = f"{TAG}{LAST_LEGACY_ALPHA}"
    anchors = [row for row in releases if row.get("tag_name") == anchor_tag]
    name = f"ocf-preview_{anchor_tag[1:]}_android_arm64.apk"
    if len(anchors) != 1 or anchors[0].get("draft") is not False or not anchors[0].get("published_at"):
        raise ValueError("missing exact published Android Preview high-water receipt")
    assets = anchors[0].get("assets")
    if not isinstance(assets, list):
        raise ValueError("missing high-water Android Preview assets")
    android = [asset for asset in assets if isinstance(asset, dict) and asset.get("name") == name]
    if len(android) != 1 or android[0].get("state") != "uploaded" or (
        android[0].get("digest") != f"sha256:{PUBLIC_ANDROID_SHA}"
    ):
        raise ValueError("public Android Preview high-water APK digest conflicts with the pinned receipt")
    current = [row for row in releases if row.get("tag_name") == plan_result["tag"]]
    if not current:
        return
    if len(current) != 1:
        raise ValueError("duplicate planned release records")
    try:
        target = git("rev-parse", f"refs/tags/{plan_result['tag']}^{{commit}}")
    except subprocess.CalledProcessError as error:
        raise ValueError("planned release exists without its exact source tag") from error
    if target != plan_result["source"]:
        raise ValueError("planned release tag does not match its source")
    named_target = current[0].get("target_commitish")
    if isinstance(named_target, str) and SHA.fullmatch(named_target) and named_target != target:
        raise ValueError("planned release declares a conflicting source")
    artifacts = current[0].get("assets")
    if not isinstance(artifacts, list):
        raise ValueError("planned release has invalid artifact records")
    expected_prefix = f"ocf-preview_{plan_result['version']}_"
    names = [asset.get("name") for asset in artifacts if isinstance(asset, dict)]
    if len(names) != len(artifacts) or any(not isinstance(name, str) for name in names):
        raise ValueError("planned release has invalid artifact names")
    if len(names) != len(set(names)) or any(
        name.startswith("ocf-preview_") and not name.startswith(expected_prefix) for name in names
    ):
        raise ValueError("planned release contains conflicting versioned artifacts")


def plan(source, main):
    if not all(SHA.fullmatch(value) for value in (source, main)):
        raise ValueError("source and main must be full commit IDs")
    if git("rev-parse", f"refs/tags/{TAG}{FLOOR}^{{commit}}") != ANCHOR:
        raise ValueError("published anchor does not match")
    history = git("rev-list", "--first-parent", main).splitlines()
    try:
        anchor_index = history.index(ANCHOR)
        steps = anchor_index - history.index(source)
    except ValueError as error:
        raise ValueError("source and anchor must both be on the first-parent chain") from error
    if steps <= 0:
        raise ValueError("source must be after the published anchor")
    legacy = FLOOR + steps
    if legacy >= LAST_LEGACY_ALPHA:
        verify_high_water(history, anchor_index)
    alpha = assigned_alpha(legacy)
    if alpha > 999999999:
        raise ValueError("alpha number exceeds packaging constraints")
    tag = f"{TAG}{alpha}"
    for ref in git("tag", "--list", f"{TAG}*").splitlines():
        match = re.fullmatch(re.escape(TAG) + r"([1-9][0-9]*)", ref)
        if not match:
            continue
        if legacy > LAST_LEGACY_ALPHA and ref in RESERVED_PREVIEW_TAGS:
            raise ValueError("tag collision with a reserved private Android Preview version")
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
    eligible = {f"{TAG}{assigned_alpha(FLOOR + len(prior) - index - 1)}": oid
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
        # Historical personal-signing IPA receipt pairs, not signing or
        # device-install evidence. Newer releases use a per-file sidecar.
        legacy_ipa = f"ocf-preview_{tag[1:]}_iphoneos_arm64_personal-signing.ipa"
        current_ipa = f"ocf-{tag}-iphone-arm64-personal-signing.ipa"
        iphone_pairs = (
            (legacy_ipa, "SHA256SUMS-ios.txt"),
            (legacy_ipa, "SHA256SUMS-iphone.txt"),
            (current_ipa, f"{current_ipa}.sha256"),
        )
        iphone = any(
            set(pair) <= digested and all(
                sum(isinstance(asset, dict) and asset.get("name") == name
                    for asset in assets) == 1
                for name in pair
            )
            for pair in iphone_pairs
        )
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
            releases = json.load(args.published_releases)
            verify_release_authority(result, releases)
            result["previous"] = published_baseline(args.source, releases)
    except (ValueError, subprocess.CalledProcessError) as error:
        cli.error(str(error))
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
