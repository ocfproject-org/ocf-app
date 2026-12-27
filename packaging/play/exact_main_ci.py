#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Credential-free release-completion barrier; the immutable Play writer rechecks admission."""
from __future__ import annotations

import os
import re
import subprocess
import sys
import time

from admission import BUILD_WORKFLOW, MAIN, REPO, REPO_ID, REQUIRED, SHA, gh, git
from publisher import Hold, require

GITHUB_ACTIONS_APP = 15368
WAIT_SECONDS = 35 * 60
POLL_SECONDS = 15


def context(env=os.environ):
    expected = {
        "GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": REPO,
        "GITHUB_REPOSITORY_ID": str(REPO_ID), "GITHUB_REF": MAIN,
        "GITHUB_REF_PROTECTED": "true", "GITHUB_EVENT_NAME": "push",
        "GITHUB_WORKFLOW_REF": f"{REPO}/{BUILD_WORKFLOW}@{MAIN}",
        "GITHUB_RUN_ATTEMPT": "1",
    }
    require(all(env.get(key) == value for key, value in expected.items()),
            "Wrong credential-free exact-main gate context")
    require(bool(re.fullmatch(r"[1-9][0-9]*", env.get("GITHUB_RUN_ID", ""))),
            "Invalid release workflow run")
    source = env.get("OCF_RELEASE_SOURCE", "")
    require(SHA.fullmatch(source) and source == env.get("GITHUB_SHA")
            and source == git("rev-parse", "HEAD"),
            "Release source is not the exact gate checkout")
    require(git("remote", "get-url", "origin") in
            (f"https://github.com/{REPO}", f"https://github.com/{REPO}.git"),
            "Noncanonical Git transport remote")
    return source


def current(source):
    head = gh("git/ref/heads/main")
    require(head.get("object", {}).get("type") == "commit"
            and head["object"].get("sha") == source,
            "Current protected main moved; no Play delivery from this source")


def required_names():
    rules = gh("rules/branches/main")
    require(isinstance(rules, list), "Invalid protected required-check rules")
    names = set()
    for rule in rules:
        if rule.get("type") == "required_status_checks":
            for row in rule["parameters"]["required_status_checks"]:
                require(row.get("integration_id") == GITHUB_ACTIONS_APP
                        and isinstance(row.get("context"), str) and bool(row["context"]),
                        "Unexpected protected CI integration or required check")
                names.add(row["context"])
    require(REQUIRED <= names, "Existing required main CI gate changed")
    return names


def check_rows(pages):
    """Return complete latest-check inventory; a moving snapshot remains pending."""
    require(isinstance(pages, list) and bool(pages), "Invalid check-run inventory")
    totals = set()
    ids = set()
    rows = []
    for page in pages:
        require(isinstance(page, dict), "Invalid check-run inventory page")
        total = page.get("total_count")
        checks = page.get("check_runs")
        require(type(total) is int and total >= 0 and isinstance(checks, list),
                "Invalid check-run inventory page")
        totals.add(total)
        for row in checks:
            require(isinstance(row, dict), "Invalid check-run inventory entry")
            identity = row.get("id")
            require(type(identity) is int and identity > 0,
                    "Invalid check-run identity")
            if identity in ids:
                # A new check appeared while traversing pages. Never allow
                # readiness from an incomplete or duplicated snapshot.
                return None
            ids.add(identity)
            rows.append(row)
    if len(totals) != 1 or len(rows) != next(iter(totals)):
        return None
    return rows


def observe(source):
    current(source)
    required = required_names()
    rows = check_rows(gh(f"commits/{source}/check-runs?per_page=100&filter=latest",
                        pages=True))
    if rows is None:
        return False
    pending = False
    for name in sorted(required):
        found = [row for row in rows if row.get("name") == name]
        require(len(found) <= 1, f"Ambiguous latest required check: {name}")
        if not found:
            pending = True
            continue
        row = found[0]
        require(row.get("head_sha") == source
                and row.get("app", {}).get("id") == GITHUB_ACTIONS_APP,
                f"Required check does not bind exact GitHub Actions source: {name}")
        if row.get("status") == "completed":
            require(row.get("conclusion") == "success",
                    f"Exact required check failed: {name}")
        else:
            require(row.get("status") in ("queued", "in_progress", "requested",
                                         "waiting", "pending")
                    and row.get("conclusion") is None,
                    f"Unexpected required check lifecycle: {name}")
            pending = True
    # The source or rules may move during the metadata reads. Recheck before
    # declaring readiness; the protected Play writer also independently checks.
    current(source)
    return not pending and required_names() == required


def wait(source, *, monotonic=time.monotonic, sleep=time.sleep):
    deadline = monotonic() + WAIT_SECONDS
    while True:
        require(monotonic() < deadline, "Timed out awaiting exact protected-main required checks")
        ready = observe(source)
        remaining = deadline - monotonic()
        require(remaining > 0, "Timed out awaiting exact protected-main required checks")
        if ready:
            print("All actual required checks successful on exact current main")
            return
        print("Exact protected-main required checks pending; no Play delivery yet", flush=True)
        sleep(min(POLL_SECONDS, remaining))


if __name__ == "__main__":
    try:
        wait(context())
    except (Hold, OSError, ValueError, KeyError, TypeError, IndexError,
            subprocess.CalledProcessError) as error:
        sys.exit(str(error) if isinstance(error, Hold) else "Exact-main CI gate failed closed")
