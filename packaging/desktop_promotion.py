# SPDX-License-Identifier: Apache-2.0
"""Fail-closed decisions for automatic desktop release publication."""
import re

REPO = "ocfproject-org/ocf-app"


def tag_for_main_push(env, source, version, tag_object):
    if not (
        re.fullmatch(r"[a-f0-9]{40}", source)
        and re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]{0,8}", version)
        and env.get("GITHUB_ACTIONS") == "true"
        and env.get("GITHUB_REPOSITORY") == REPO
        and env.get("GITHUB_REF") == "refs/heads/main"
        and env.get("GITHUB_EVENT_NAME") == "push"
        and env.get("GITHUB_SHA") == source
    ):
        raise ValueError("Publication requires the exact App main push")
    if tag_object.get("type") != "commit" or tag_object.get("sha") != source:
        raise ValueError("Reserved tag does not point at the source commit")
    return "v" + version


def ownership_marker(source):
    return f"<!-- ocf-desktop-release-source:{source} -->"


def missing_assets(release, tag, source, expected):
    """Skip identical uploads; never replace an asset or edit someone else's release."""
    if not (
        release.get("tag_name") == tag
        and release.get("prerelease") is True
        and ownership_marker(source) in (release.get("body") or "").splitlines()
    ):
        raise ValueError("Release is not managed by this publisher for this commit")
    if not expected:
        raise ValueError("No verified release assets")
    missing = []
    for name, checksum in sorted(expected.items()):
        if not re.fullmatch(r"sha256:[a-f0-9]{64}", checksum):
            raise ValueError(f"Invalid expected digest for {name}")
        found = [a for a in release["assets"] if a["name"] == name]
        if not found:
            missing.append(name)
        elif len(found) != 1 or found[0].get("state") != "uploaded" or found[0].get("digest") != checksum:
            raise ValueError(f"Refusing to replace existing release asset {name}")
    return missing
