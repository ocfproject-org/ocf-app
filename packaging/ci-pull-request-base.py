#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Resolve the actual base of a checked-out GitHub pull_request merge."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys


def resolve(env, cwd):
    def git(*args):
        return subprocess.check_output(
            ["git", "--no-replace-objects", *args], cwd=cwd, text=True
        ).strip()

    def require(condition, message):
        if not condition:
            raise ValueError(message)

    require(env["GITHUB_EVENT_NAME"] == "pull_request", "Expected pull_request")
    event = json.loads(Path(env["GITHUB_EVENT_PATH"]).read_text())
    pr = event["pull_request"]
    base_ref = pr["base"]["ref"]
    require(base_ref == env["GITHUB_BASE_REF"], "Pull request base ref mismatch")
    require(pr["base"]["repo"]["full_name"].lower() == env["GITHUB_REPOSITORY"].lower(),
            "Pull request base repository mismatch")
    require(type(event["number"]) is int and event["number"] > 0
            and pr["number"] == event["number"]
            and env["GITHUB_REF"] == f"refs/pull/{event['number']}/merge",
            "Expected the exact pull request merge ref")
    git("check-ref-format", f"refs/heads/{base_ref}")
    source, event_base, event_head = (
        env["GITHUB_SHA"], pr["base"]["sha"], pr["head"]["sha"]
    )
    require(all(re.fullmatch(r"[0-9a-f]{40}", sha) for sha in
                (source, event_base, event_head)), "Expected full commit SHAs")
    require(git("rev-parse", "HEAD") == source, "Checked-out commit differs from GITHUB_SHA")
    parents = [line.split()[1] for line in
               git("cat-file", "commit", source).split("\n\n", 1)[0].splitlines()
               if line.startswith("parent ")]
    require(len(parents) == 2 and parents[0] != parents[1] and parents[1] == event_head,
            "Expected a two-parent merge with exact pull request head as second parent")
    for sha in parents:
        require(git("cat-file", "-t", sha) == "commit", "Merge parents must be commits")
    actual_base = parents[0]
    # The base branch may advance after GitHub constructs this synthetic merge.
    # Its checked-out remote tracking ref must still contain the actual first parent.
    ref = f"refs/remotes/origin/{base_ref}"
    git("show-ref", "--verify", ref)
    git("merge-base", "--is-ancestor", actual_base, ref)
    if actual_base != event_base:
        print(f"Using verified merge first parent {actual_base} instead of stale event "
              f"base {event_base}", file=sys.stderr)
    return actual_base


if __name__ == "__main__":
    try:
        print(resolve(os.environ, Path(__file__).resolve().parents[1]))
    except (ValueError, OSError, KeyError, TypeError, subprocess.CalledProcessError) as error:
        raise SystemExit(f"Unable to verify pull request base: {error}")
