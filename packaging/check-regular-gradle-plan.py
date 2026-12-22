#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Require the expected dry-run compilation graph and reject signing/install."""
from pathlib import Path
import re
import sys

TASK = re.compile(r"^\s*(:[\w.:-]+)\s+(\S+)")
FORBIDDEN = re.compile(r"^(?:sign|validateSigning|install|publish|upload)", re.I)
REQUIRED = {
    ":app:compileFlutterBuildRelease",
    ":app:compileReleaseKotlin",
    ":app:compileReleaseJavaWithJavac",
}


def verify(channel, text):
    targets = {"github-preview": ":app:assembleRelease",
               "play": ":app:packageReleaseBundle"}
    if channel not in targets:
        raise ValueError("Unknown rehearsal channel")
    tasks = set()
    for line in text.splitlines():
        match = TASK.match(line)
        if not match:
            continue
        task, status = match.groups()
        if status != "SKIPPED":
            raise ValueError(f"Unexpected dry-run task status: {task} {status}")
        tasks.add(task)
    forbidden = sorted(task for task in tasks
                       if FORBIDDEN.match(task.rsplit(":", 1)[-1])
                       or task == ":app:bundleRelease")
    if forbidden:
        raise ValueError("Unexpected signing, installation, publishing or final bundle task: "
                         + ", ".join(forbidden))
    missing = sorted((REQUIRED | {targets[channel]}) - tasks)
    if missing:
        raise ValueError("Missing expected compilation/package tasks: " + ", ".join(missing))
    return targets[channel]


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Usage: check-regular-gradle-plan.py CHANNEL DRY_RUN")
    try:
        target = verify(sys.argv[1], Path(sys.argv[2]).read_text())
    except ValueError as error:
        raise SystemExit(str(error))
    print(f"Verified compile/package dry-run graph for {target}; no signing, installation or publication tasks.")
