#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Plan an OCF App alpha without reserving a number or writing to GitHub."""
import argparse
from collections.abc import Iterable
import json
import re

TRAIN = re.compile(r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)")
SHA = re.compile(r"[a-f0-9]{40}")
ALPHA = re.compile(r"v(" + TRAIN.pattern + r")-alpha\.([1-9][0-9]*)")


def plan(train: str, floor: int, source: str,
         existing: Iterable[tuple[str, str]]) -> dict:
    """Use peeled tag targets and an operator-reconciled shipped alpha floor."""
    if not TRAIN.fullmatch(train) or not SHA.fullmatch(source) or floor < 0:
        raise ValueError("expected a semantic train, nonnegative floor and commit SHA")
    max_alpha = floor
    known = {}
    for name, commit in existing:
        match = ALPHA.fullmatch(name)
        if match is None or match[1] != train:
            continue
        if not SHA.fullmatch(commit) or name in known:
            raise ValueError("invalid or duplicate alpha tag; use peeled commit targets")
        alpha = int(match[2])
        known[name] = (alpha, commit)
        max_alpha = max(max_alpha, alpha)
    allocated = [alpha for alpha, commit in known.values() if commit == source]
    if len(allocated) > 1:
        raise ValueError("source matches multiple alpha tags; resolve before publishing")
    alpha = allocated[0] if allocated else max_alpha + 1
    version = f"{train}-alpha.{alpha}"
    return {
        "tag": f"v{version}",
        "version": version,
        "source_commit": source,
        "prerelease": True,
        "action": "verify_existing" if allocated else "build_candidate",
    }


def main() -> None:
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--train", required=True)
    cli.add_argument("--floor", required=True, type=int)
    cli.add_argument("--source", required=True)
    cli.add_argument("--tags-json", required=True,
                     help="JSON list of [tag, peeled commit SHA] pairs")
    args = cli.parse_args()
    try:
        with open(args.tags_json, encoding="utf-8") as data:
            existing = json.load(data)
        if not isinstance(existing, list) or any(
            not isinstance(row, list) or len(row) != 2 or
            not all(isinstance(value, str) for value in row)
            for row in existing
        ):
            raise ValueError("invalid tag inventory")
        result = plan(args.train, args.floor, args.source, existing)
    except (ValueError, OSError) as error:
        cli.error(str(error))
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
