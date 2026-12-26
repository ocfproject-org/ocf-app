#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Append-only intent/commit records for this repository's own Play releases."""
from __future__ import annotations

import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from admission import REPO, WORKFLOW, LEDGER, ROOT, SHA, context, policy, gh, candidate, git
from publisher import Hold, HEX, TRACK, PACKAGE, require, decode, canonical, sha, code

NAME = re.compile(r"refs/tags/" + re.escape(LEDGER) + r"(intent|done)/([1-9][0-9]{0,8})\Z")
KEYS = {"schema", "phase", "package", "track", "build", "source", "release_run_id", "workflow_run_id",
        "candidate_sha256", "preflight_sha256"}
DONE = {"signed_sha256", "provider_receipt_sha256", "commit_accepted"}


def env_json(key):
    raw = os.environ.get(key, "")
    require(0 < len(raw) <= 32768, "Missing bounded workflow receipt")
    return decode(raw)


def record(value):
    require(isinstance(value, dict) and value.get("phase") in ("intent", "done"), "Malformed Play ledger")
    require(set(value) == KEYS | (DONE if value["phase"] == "done" else set())
            and value["schema"] == 1 and value["package"] == PACKAGE and value["track"] == TRACK
            and type(value["build"]) is int and code(value["build"]) > 0
            and SHA.fullmatch(value["source"]), "Malformed Play ledger identity")
    for k in ("release_run_id", "workflow_run_id"):
        require(type(value[k]) is int and value[k] > 0, "Malformed Play workflow identity")
    for k in ("candidate_sha256", "preflight_sha256"):
        require(isinstance(value[k], str) and HEX.fullmatch(value[k]), "Malformed Play evidence digest")
    if value["phase"] == "done":
        require(value["commit_accepted"] is True and all(isinstance(value[k], str) and HEX.fullmatch(value[k])
                for k in ("signed_sha256", "provider_receipt_sha256")), "Malformed provider completion")
    return value


def attested(value):
    """Verify actual provenance of public ledger bytes, never trust a raw tag to authorize a send."""
    with tempfile.TemporaryDirectory() as scratch:
        path = Path(scratch) / "record.json"
        path.write_bytes(canonical(value))
        result = subprocess.run(["gh", "attestation", "verify", str(path), "--repo", REPO,
                                 "--signer-workflow", f"{REPO}/{WORKFLOW}",
                                 "--signer-digest", value["source"], "--source-digest", value["source"],
                                 "--source-ref", "refs/heads/main", "--deny-self-hosted-runners",
                                 "--predicate-type", "https://slsa.dev/provenance/v1", "--format", "json"],
                                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=False)
        require(result.returncode == 0 and isinstance(decode(result.stdout), list) and bool(decode(result.stdout)),
                "Ledger receipt attestation not trusted")


def current_identity(value):
    run = gh(f"actions/runs/{value['workflow_run_id']}")
    require(run.get("id") == value["workflow_run_id"] and run.get("path", "").split("@")[0] == WORKFLOW
            and run.get("head_branch") == "main" and run.get("head_sha") == value["source"]
            and run.get("run_attempt") == 1 and run.get("event") in ("workflow_run", "workflow_dispatch"),
            "Unexpected ledger workflow run identity")
    # Workflow source changes require an explicit history migration/audit, not a quiet bypass.
    require(git("rev-parse", value["source"] + ":" + WORKFLOW) == git("rev-parse", "HEAD:" + WORKFLOW),
            "Earlier Play control workflow changed; audit ledger continuity")
    return run


def refs():
    pages = gh(f"git/matching-refs/tags/{LEDGER}?per_page=100", pages=True)
    entries = [item for page in pages for item in page]
    require(len(entries) < 2000, "Play ledger capacity requires independent audit")
    results = {}
    for ref in entries:
        match = NAME.fullmatch(ref.get("ref", ""))
        require(match is not None and ref.get("object", {}).get("type") == "tag",
                "Unknown record in protected Play ledger namespace")
        obj = gh("git/tags/" + ref["object"]["sha"])
        raw = obj.get("message", "")
        require(isinstance(raw, str) and 0 < len(raw) <= 4096, "Malformed ledger tag message")
        value = record(decode(raw))
        require(raw.strip().encode() == canonical(value)
                and value["phase"] == match[1] and value["build"] == int(match[2])
                and obj.get("tag") == f"{LEDGER}{match[1]}/{match[2]}"
                and obj.get("object", {}).get("type") == "commit"
                and obj["object"].get("sha") == value["source"],
                "Ledger tag identity/contents changed")
        key = (value["build"], value["phase"])
        require(key not in results, "Duplicate Play ledger record")
        attested(value)
        results[key] = value
    return results


def validate_history(entries, next_code):
    require(all(build < next_code for build, phase in entries), "Play build already reserved or not monotone")
    for (build, phase), value in entries.items():
        if phase == "done":
            intent = entries.get((build, "intent"))
            require(intent is not None and {k: v for k, v in value.items() if k not in DONE and k != "phase"}
                    == {k: v for k, v in intent.items() if k != "phase"}, "Completion does not bind its intent")
        else:
            require((build, "done") in entries,
                    "Earlier Play upload intent remains unresolved; inspect it, never auto-retry")
            run = current_identity(value)
            require(run.get("status") == "completed" and run.get("conclusion") == "success",
                    "Earlier attested Play run is not confirmed successful")
    return max((build for build, phase in entries), default=0)


def receipt_inputs():
    context()
    cfg = policy()
    c = env_json("OCF_PLAY_CANDIDATE")
    previous = env_json("OCF_PLAY_PREFLIGHT")
    require(c.get("source") == os.environ["GITHUB_SHA"] and c.get("build") > cfg["maximum_baseline"]
            and isinstance(c.get("unsigned_sha256"), str) and HEX.fullmatch(c["unsigned_sha256"])
            and isinstance(c.get("localized_release_notes_sha256"), str) and HEX.fullmatch(c["localized_release_notes_sha256"])
            and previous.get("track") == TRACK
            and type(previous.get("maximum_code")) is int and c["build"] > previous["maximum_code"]
            and isinstance(previous.get("digest"), str) and HEX.fullmatch(previous["digest"]),
            "Invalid candidate or provider preflight receipt")
    public = candidate(str(c["run_id"]))
    require(all(c.get(k) == v for k, v in public.items()), "Candidate run evidence changed")
    return cfg, c, previous


def make_intent():
    cfg, c, previous = receipt_inputs()
    maximum = validate_history(refs(), c["build"])
    require(previous["maximum_code"] >= maximum, "Provider no longer sees prior committed Play builds")
    return record({"schema": 1, "phase": "intent", "package": PACKAGE, "track": TRACK,
                   "build": c["build"], "source": c["source"], "release_run_id": c["run_id"],
                   "workflow_run_id": int(os.environ["GITHUB_RUN_ID"]),
                   "candidate_sha256": sha(canonical(c)), "preflight_sha256": sha(canonical(previous))})


def post(path, value):
    result = subprocess.run(["gh", "api", "--method", "POST", f"repos/{REPO}/{path}", "--input", "-"],
                            input=canonical(value), stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, check=False)
    require(result.returncode == 0, "Atomic immutable ledger append not accepted; do not retry")
    return decode(result.stdout)


def append(value):
    context()
    policy()
    value = record(value)
    require(value["workflow_run_id"] == int(os.environ["GITHUB_RUN_ID"]) and
            value["source"] == os.environ["GITHUB_SHA"], "Can only append current workflow record")
    attested(value)
    entries = refs()
    if value["phase"] == "intent":
        require(value == make_intent(), "Intent drift before reservation")
    else:
        intent = entries.get((value["build"], "intent"))
        require(intent is not None and all(value[k] == intent[k] for k in KEYS - {"phase"})
                and (value["build"], "done") not in entries,
                "Completion does not bind current reservation")
    name = f"{LEDGER}{value['phase']}/{value['build']}"
    obj = post("git/tags", {"tag": name, "message": canonical(value).decode(),
                            "object": value["source"], "type": "commit", "tagger": {
                                "name": "OCF release CI", "email": "github-actions[bot]@users.noreply.github.com"}})
    require(SHA.fullmatch(obj.get("sha", "")), "Invalid annotated ledger object")
    # Unique exact version + phase path; GitHub atomically refuses existing refs.
    created = post("git/refs", {"ref": f"refs/tags/{name}", "sha": obj["sha"]})
    require(created.get("ref") == f"refs/tags/{name}" and created.get("object", {}).get("sha") == obj["sha"],
            "Ledger ref append response changed")
    require(refs().get((value["build"], value["phase"])) == value, "Ledger append readback failed")


def check_intent():
    cfg, c, previous = receipt_inputs()
    entries = refs()
    require(all(build <= c["build"] for build, phase in entries)
            and (c["build"], "done") not in entries, "A later or completed Play intent already exists")
    maximum = validate_history({k: v for k, v in entries.items() if k[0] < c["build"]}, c["build"])
    require(previous["maximum_code"] >= maximum, "Provider previous allocation no longer matches ledger")
    value = entries.get((c["build"], "intent"))
    require(value is not None and value["source"] == c["source"]
            and value["workflow_run_id"] == int(os.environ["GITHUB_RUN_ID"])
            and value["candidate_sha256"] == sha(canonical(c))
            and value["preflight_sha256"] == sha(canonical(previous)), "No exact attested current upload intent")
    return value


def make_done():
    value = check_intent()
    c = env_json("OCF_PLAY_CANDIDATE")
    result = env_json("OCF_PLAY_PROVIDER_RESULT")
    require(result.get("commit_accepted") is True and result.get("package") == PACKAGE
            and result.get("track") == TRACK and result.get("build") == value["build"]
            and result.get("version") == c["version"]
            and result.get("notes_sha256") == c["localized_release_notes_sha256"]
            and isinstance(result.get("signed_sha256"), str) and HEX.fullmatch(result["signed_sha256"]),
            "No exact nonsecret provider acceptance receipt")
    return record(dict(value, phase="done", signed_sha256=result["signed_sha256"],
                       provider_receipt_sha256=sha(canonical(result)), commit_accepted=True))


if __name__ == "__main__":
    try:
        action = sys.argv[1]
        if action == "make-intent":
            Path(sys.argv[2]).write_bytes(canonical(make_intent()))
        elif action == "make-done":
            Path(sys.argv[2]).write_bytes(canonical(make_done()))
        elif action == "append":
            append(decode(Path(sys.argv[2]).read_bytes()))
        elif action == "check":
            check_intent()
        else:
            raise Hold("Unknown ledger operation")
    except (Hold, ValueError, OSError, TypeError, KeyError, IndexError, subprocess.CalledProcessError) as error:
        sys.exit(str(error) if isinstance(error, Hold) else "Play ledger admission failed; no upload")
