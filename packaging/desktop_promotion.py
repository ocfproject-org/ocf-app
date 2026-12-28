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


def prerequisite_order(expected, prerequisites):
    """Return stable dependency-first order or reject a malformed release plan."""
    if prerequisites is None:
        prerequisites = {}
    if not isinstance(prerequisites, dict):
        raise ValueError("Invalid asset prerequisites")
    for name, deps in prerequisites.items():
        if (name not in expected or not isinstance(deps, (tuple, list))
                or not deps or any(not isinstance(dep, str) or dep not in expected
                                   for dep in deps)
                or len(set(deps)) != len(deps)):
            raise ValueError("Invalid asset prerequisite")
    visited, visiting, ordered = set(), set(), []

    def visit(name):
        if name in visiting:
            raise ValueError("Cyclic asset prerequisites")
        if name in visited:
            return
        visiting.add(name)
        for dep in sorted(prerequisites.get(name, ())):
            visit(dep)
        visiting.remove(name)
        visited.add(name)
        ordered.append(name)

    for name in sorted(expected):
        visit(name)
    return ordered


def promote(tag, source, expected, find, upload, publish, check_plan, *,
            prerequisites=None):
    """Upload only missing verified files and activate only after digest readback.

    An exact owned draft and its frozen plan must exist before any write. A
    public retry checks the same assets but never edits the release again.
    """
    order = prerequisite_order(expected, prerequisites)
    prerequisites = prerequisites or {}

    def inspect():
        release = find(tag)
        missing = set(missing_assets(release, tag, source, expected))
        for name, deps in prerequisites.items():
            if name not in missing and missing.intersection(deps):
                raise ValueError(f"Existing asset {name} lacks verified prerequisites")
        needed = [name for name in order if name in missing]
        check_plan(release)
        if type(release.get("id")) is not int or release["id"] <= 0:
            raise ValueError("Invalid release ID")
        if type(release.get("draft")) is not bool:
            raise ValueError("Invalid draft state")
        return release, needed

    release, needed = inspect()
    release_id = release["id"]
    if not release["draft"] and needed and release.get("immutable") is not False:
        raise ValueError("Refusing to modify an immutable or unknown published release")

    def same_release():
        observed, remaining = inspect()
        if observed["id"] != release_id:
            raise ValueError("Reserved release ID changed")
        return observed, remaining

    for name in needed:
        current, remaining = same_release()
        if name not in remaining:
            continue
        if not current["draft"] and current.get("immutable") is not False:
            raise ValueError("Release became immutable during promotion")
        if set(prerequisites.get(name, ())).intersection(remaining):
            raise ValueError(f"Missing verified prerequisites for {name}")
        upload(release_id, name)
        if name in same_release()[1]:
            raise ValueError(f"Upload was not confirmed for {name}")

    current, remaining = same_release()
    if remaining:
        raise ValueError("Refusing to publish before all verified files are present")
    if current["draft"]:
        publish(release_id)
    result, remaining = same_release()
    if result["draft"] or remaining or not result.get("published_at"):
        raise ValueError("Public release or its verified assets could not be confirmed")
    return result
