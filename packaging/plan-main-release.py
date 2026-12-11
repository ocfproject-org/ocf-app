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


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--source", required=True)
    cli.add_argument("--main", required=True)
    args = cli.parse_args()
    try:
        result = plan(args.source, args.main)
    except (ValueError, subprocess.CalledProcessError) as error:
        cli.error(str(error))
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
