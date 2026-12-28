#!/usr/bin/env python3
"""Owner-requested exact protected Alpha.350 candidate; never a store writer."""
import json
import os
import re
import subprocess
import sys

SOURCE = "c008519a9584f3058fd708069f704cee77870458"
REPO = "ocfproject-org/ocf-app"
RUN = 52198897162
CHECKS = {
    "Flutter analysis and Linux widget regression": 161415862500,
    "Measured Visualizer regressions": 161415862873,
    "Check feature documentation and screenshot links": 161415862310,
}

def require(ok, message):
    if not ok:
        raise ValueError(message)

def validate(env):
    expected = {
        "GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": REPO,
        "GITHUB_EVENT_NAME": "workflow_dispatch", "GITHUB_REF": "refs/heads/main",
        "GITHUB_REF_PROTECTED": "true", "OCF_ADHOC_ENABLED": "true",
        "OCF_ADHOC_SCOPE": "owner-registered-device", "OCF_REVIEWED_SHA": SOURCE,
        "OCF_APPLE_BUILD_NUMBER": "350", "OCF_APPLE_VERSION": "0.1.0",
        "OCF_APPLE_BUNDLE_ID": "org.ocfproject.ocf", "OCF_APPLE_TEAM_ID": "B4N594FPL6",
        "GITHUB_RUN_ATTEMPT": "1",
    }
    require(all(env.get(k) == v for k, v in expected.items()), "Private scope mismatch")
    control = env.get("OCF_APPROVED_WORKFLOW_SHA", "")
    require(re.fullmatch(r"[0-9a-f]{40}", control) and control == env.get("GITHUB_SHA"), "Wrong workflow")
    require(re.fullmatch(r"[1-9][0-9]*", env.get("GITHUB_RUN_ID", "")), "Wrong run")
    return control

def verify_git(control):
    def git(*args):
        return subprocess.check_output(["git", "--no-replace-objects", *args], text=True).strip()
    require(git("rev-parse", "HEAD") == control and git("merge-base", SOURCE, control) == SOURCE, "Wrong control/source checkout")
    for path in ("packaging/apple/release.py", "packaging/apple/verify-native-localized-permissions.py",
                 "packaging/apple/verify-runtime-native-exports.py"):
        require(git("rev-parse", SOURCE + ":" + path) == git("rev-parse", control + ":" + path), "Legacy verifier changed")

def read(path):
    return json.loads(subprocess.check_output(["gh", "api", "repos/" + REPO + "/" + path], stderr=subprocess.DEVNULL))

def verify_actual(get=read):
    contexts = {}
    for row in get("rules/branches/main"):
        if row.get("type") == "required_status_checks":
            for c in row["parameters"]["required_status_checks"]:
                name = c["context"]
                require(name not in contexts or contexts[name] == c["integration_id"], "Ambiguous check")
                contexts[name] = c["integration_id"]
    require(contexts == {n: 15368 for n in CHECKS}, "Protected-main rules changed")
    for name, cid in CHECKS.items():
        row = get(f"check-runs/{cid}")
        require(row.get("id") == cid and row.get("name") == name and row.get("head_sha") == SOURCE
                and row.get("status") == "completed" and row.get("conclusion") == "success"
                and row.get("app", {}).get("id") == 15368, "Candidate check failed")
    run = get(f"actions/runs/{RUN}")
    expected = {"id": RUN, "path": ".github/workflows/app-release-candidates.yml",
                "head_sha": SOURCE, "head_branch": "main", "event": "push",
                "run_attempt": 1, "status": "completed", "conclusion": "success"}
    require(all(run.get(k) == v for k, v in expected.items()), "Original release run differs")

if __name__ == "__main__":
    try:
        require(sys.argv[1:] in ([], ["--actual"]), "Invalid operation")
        verify_git(validate(os.environ))
        if sys.argv[1:] == ["--actual"]:
            verify_actual()
        print("OWNER_PRIVATE_ADHOC_ALPHA350_ADMITTED")
    except (ValueError, OSError, TypeError, KeyError, subprocess.CalledProcessError):
        sys.exit("Owner-private iOS admission failed; no credentials permitted")
