#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Append-only intent/commit records for this repository's own Play releases."""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

from admission import REPO, WORKFLOW, LEDGER, ROOT, SHA, context, policy, gh, candidate, git, requires_staged_notes
from publisher import Hold, HEX, TRACK, PACKAGE, require, decode, canonical, sha, code

# A single ref component under the exact tested rule glob depth. Never use
# annotated commit tags: the v1 hosted REST/nested-path probe allowed an update.
PREFIX = "refs/tags/" + LEDGER
NAME = re.compile(re.escape(PREFIX) + r"(intent|done)-([1-9][0-9]{0,8})\Z")
KEYS = {"schema", "phase", "package", "track", "build", "source", "release_run_id", "workflow_run_id",
        "candidate_sha256", "preflight_sha256", "writer_source", "delivery_scope"}
DONE = {"signed_sha256", "provider_receipt_sha256", "commit_accepted"}

# Audited migration: #558 added only the verified automatic no-release branch
# and candidate-presence job conditions. The signing/provider steps are byte-
# identical. Historical attestations remain bound to their own writer commit.
# A further workflow change still requires an independent continuity audit.
PRE_SKIP_WORKFLOW = "a6073565b6ec0b31506929b5f46ba6bff1baac63"
POST_SKIP_WORKFLOW = "2c1e9af756f14d1f71df5ade460010489f88a8d5"
# The published-partial-release trigger changed only its dispatch description
# and automatic trigger condition, not the provider, signing or ledger steps.
# Audited 2027-01-02: 31 canonical attested records, 15 accepted intents,
# and the exact pre-sign burned intent 341. Never classify new burns by this
# migration: the existing independently verified burn workflow set is unchanged.
POST_PARTIAL_WORKFLOW = "c3e6c736a75073b2a4dcfc6a8738c7c0cd13ea3d"
AUDITED_WORKFLOW_MIGRATIONS = frozenset((
    (PRE_SKIP_WORKFLOW, POST_SKIP_WORKFLOW),
    (PRE_SKIP_WORKFLOW, POST_PARTIAL_WORKFLOW),
    (POST_SKIP_WORKFLOW, POST_PARTIAL_WORKFLOW),
))
AUDITED_BURN_WORKFLOWS = frozenset((PRE_SKIP_WORKFLOW, POST_SKIP_WORKFLOW))
BURN_JOB_CONCLUSIONS = {"admit": "success", "inspect": "skipped",
                        "preflight": "success", "reserve": "success",
                        "delivery": "failure", "finalize": "skipped"}
# Exact step contract for both audited workflow blobs. Any other failure,
# missing step, incomplete attempt, unknown workflow, or ambiguous signing or
# provider boundary remains held. GitHub's terminal attempt metadata, never
# a local log string or owner assertion, establishes that no signing/send ran.
BURN_DELIVERY_STEPS = (
    (1, "Set up job", "success"),
    (2, "Run actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683", "success"),
    (3, "Pin exact public GitHub metadata and attestation verifier", "success"),
    (4, "Independently reverify exact signing input and immutable intent", "failure"),
    (5, "Prepare pinned public Android verification tooling", "skipped"),
    (6, "Sign only with existing admitted historical Play upload certificate", "skipped"),
    (7, "Verify signed bundle unchanged, identity, resources and four native split sets", "skipped"),
    (8, "Recheck immutable protected intent before requesting Play token", "skipped"),
    (9, "Run google-github-actions/auth@9f7340860df7cdfaba9f643d21e26ff0024a5e77", "skipped"),
    (10, "Commit exact closed-track edit once and observe provider response", "skipped"),
    (11, "Delete only owned signing inputs and signed AAB; no public artifact", "success"),
    (22, "Post Run actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683", "success"),
    (23, "Complete job", "success"),
)


def env_json(key):
    raw = os.environ.get(key, "")
    require(0 < len(raw) <= 32768, "Missing bounded workflow receipt")
    return decode(raw)


def record(value):
    require(isinstance(value, dict) and value.get("phase") in ("intent", "done"), "Malformed Play ledger")
    require(set(value) == KEYS | (DONE if value["phase"] == "done" else set())
            and value["schema"] == 2 and value["package"] == PACKAGE and value["track"] == TRACK
            and type(value["build"]) is int and code(value["build"]) > 0
            and SHA.fullmatch(value["source"]) and SHA.fullmatch(value["writer_source"])
            and value["delivery_scope"] in ("ordinary", "bootstrap-289")
            and (value["delivery_scope"] != "ordinary" or value["source"] == value["writer_source"])
            and (value["delivery_scope"] != "bootstrap-289" or (value["build"] == 289
                 and value["source"] == "3bd4fa4437f7e01f83ca78e7309850e02a096229"
                 and value["release_run_id"] == 51975847735)), "Malformed Play ledger identity")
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
                                 "--signer-digest", value["writer_source"], "--source-digest", value["writer_source"],
                                 "--source-ref", "refs/heads/main", "--deny-self-hosted-runners",
                                 "--predicate-type", "https://slsa.dev/provenance/v1", "--format", "json"],
                                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, check=False)
        require(result.returncode == 0 and isinstance(decode(result.stdout), list) and bool(decode(result.stdout)),
                "Ledger receipt attestation not trusted")


def current_identity(value):
    run = gh(f"actions/runs/{value['workflow_run_id']}")
    require(run.get("id") == value["workflow_run_id"] and run.get("path", "").split("@")[0] == WORKFLOW
            and run.get("head_branch") == "main" and run.get("head_sha") == value["writer_source"]
            and run.get("run_attempt") == 1 and run.get("event") in ("workflow_run", "workflow_dispatch"),
            "Unexpected ledger workflow run identity")
    # Workflow source changes require an explicit history migration/audit, not a quiet bypass.
    historical = git("rev-parse", value["writer_source"] + ":" + WORKFLOW)
    active = git("rev-parse", "HEAD:" + WORKFLOW)
    require(historical == active or (historical, active) in AUDITED_WORKFLOW_MIGRATIONS,
            "Earlier Play control workflow changed; audit ledger continuity")
    return run


def proven_burned_not_sent(value):
    """Classify only a terminal attested reservation that never reached signing.

    The immutable intent stays forever; no done receipt is invented, no ref is
    removed, and no version is reused. Caller has verified all intent bytes and
    provenance through refs(). A later provider preflight still must match the
    last *accepted* allocation, not the highest burned reservation.
    """
    require(value["phase"] == "intent" and value["delivery_scope"] == "ordinary",
            "Earlier Play upload intent remains unresolved; inspect it, never auto-retry")
    run = current_identity(value)
    require(run.get("status") == "completed" and run.get("conclusion") == "failure"
            and git("rev-parse", value["writer_source"] + ":" + WORKFLOW) in AUDITED_BURN_WORKFLOWS,
            "Earlier Play upload intent remains unresolved; terminal pre-sign proof unavailable")
    result = gh(f"actions/runs/{value['workflow_run_id']}/attempts/1/jobs?per_page=100")
    jobs = result.get("jobs", [])
    require(isinstance(jobs, list) and result.get("total_count") == len(jobs) == len(BURN_JOB_CONCLUSIONS),
            "Earlier Play upload intent remains unresolved; incomplete attempt job evidence")
    by_name = {}
    ids = set()
    for job in jobs:
        name = job.get("name")
        jid = job.get("id")
        require(name in BURN_JOB_CONCLUSIONS and name not in by_name
                and type(jid) is int and jid > 0 and jid not in ids
                and job.get("run_id") == value["workflow_run_id"] and job.get("run_attempt") == 1
                and job.get("head_sha") == value["writer_source"]
                and job.get("status") == "completed" and job.get("conclusion") == BURN_JOB_CONCLUSIONS[name]
                and isinstance(job.get("completed_at"), str) and bool(job["completed_at"]),
                "Earlier Play upload intent remains unresolved; unexpected attempt job evidence")
        by_name[name] = job
        ids.add(jid)
    require(set(by_name) == set(BURN_JOB_CONCLUSIONS)
            and by_name["finalize"].get("steps") == [] and by_name["inspect"].get("steps") == [],
            "Earlier Play upload intent remains unresolved; unknown finalize or inspect evidence")
    steps = by_name["delivery"].get("steps", [])
    require(isinstance(steps, list) and all(isinstance(step, dict) and step.get("status") == "completed" for step in steps)
            and tuple((step.get("number"), step.get("name"), step.get("conclusion")) for step in steps) == BURN_DELIVERY_STEPS,
            "Earlier Play upload intent remains unresolved; signing or provider send not conclusively skipped")
    # A new attempt must never race this classification. The protected workflow
    # itself only admits attempt 1, and current_identity checks that twice.
    require(current_identity(value) == run, "Earlier Play upload intent run changed during recovery proof")
    print(f"PLAY_BURNED_NOT_SENT build={value['build']} run={value['workflow_run_id']}; immutable intent retained", file=sys.stderr)


def git_transport(*args, data=None, check=True):
    result = subprocess.run(["git", "--no-replace-objects", "-C", str(ROOT), *args],
                            input=data, stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)
    if check:
        require(result.returncode == 0, "Git ledger transport failed; no upload")
    return result


def blob_sha(raw):
    return hashlib.sha1(f"blob {len(raw)}\0".encode() + raw).hexdigest()


def parse_remote(raw):
    result = {}
    for line in raw.decode("ascii").splitlines():
        parts = line.split("\t")
        require(len(parts) == 2 and SHA.fullmatch(parts[0])
                and NAME.fullmatch(parts[1]) and parts[1] not in result,
                "Malformed or unknown immutable Play remote ref")
        result[parts[1]] = parts[0]
    return result


def parse_blob(name, object_id, raw):
    match = NAME.fullmatch(name)
    require(match is not None and SHA.fullmatch(object_id) and isinstance(raw, bytes)
            and 0 < len(raw) <= 4096 and blob_sha(raw) == object_id,
            "Wrong or malformed canonical Play blob object")
    value = record(decode(raw))
    require(raw == canonical(value)
            and value["phase"] == match[1] and value["build"] == int(match[2]),
            "Play immutable ref name or blob bytes changed")
    attested(value)
    return value


def refs():
    # Cross-check remote Git ref names/object IDs with the REST inventory so an
    # unexpected nested or non-blob ref cannot be quietly ignored by glob depth.
    pages = gh(f"git/matching-refs/tags/{LEDGER}?per_page=100", pages=True)
    entries = [item for page in pages for item in page]
    require(len(entries) < 2000, "Play ledger capacity requires independent audit")
    inventory = {}
    for ref in entries:
        name = ref.get("ref", "")
        item = ref.get("object", {})
        require(NAME.fullmatch(name) and name not in inventory
                and item.get("type") == "blob" and SHA.fullmatch(item.get("sha", "")),
                "Unknown or non-blob record in protected Play ledger namespace")
        inventory[name] = item["sha"]
    remote = parse_remote(git_transport("ls-remote", "--refs", "origin", PREFIX + "*").stdout)
    require(remote == inventory, "Git and API ledger ref inventory differ")
    results = {}
    for name, object_id in sorted(remote.items()):
        git_transport("fetch", "--no-tags", "origin", name)
        require(git_transport("cat-file", "-t", object_id).stdout.strip() == b"blob",
                "Play record object is not a direct blob")
        raw = git_transport("cat-file", "blob", object_id).stdout
        value = parse_blob(name, object_id, raw)
        require((value["build"], value["phase"]) not in results, "Duplicate Play ledger record")
        results[(value["build"], value["phase"])] = value
    return results


def validate_history(entries, next_code):
    require(all(build < next_code for build, phase in entries), "Play build already reserved or not monotone")
    for (build, phase), value in entries.items():
        if phase == "done":
            intent = entries.get((build, "intent"))
            require(intent is not None and {k: v for k, v in value.items() if k not in DONE and k != "phase"}
                    == {k: v for k, v in intent.items() if k != "phase"}, "Completion does not bind its intent")
        else:
            if (build, "done") not in entries:
                proven_burned_not_sent(value)
                continue
            run = current_identity(value)
            require(run.get("status") == "completed" and run.get("conclusion") == "success",
                    "Earlier attested Play run is not confirmed successful")
    # Reservation high-watermark is the immutable ALL-entries check above.
    # Provider baseline and cumulative notes use ONLY accepted completions.
    return max((build for build, phase in entries if phase == "done"), default=0)


def receipt_inputs():
    context()
    cfg = policy()
    c = env_json("OCF_PLAY_CANDIDATE")
    previous = env_json("OCF_PLAY_PREFLIGHT")
    require(c.get("control_source") == os.environ["GITHUB_SHA"] and c.get("build") > cfg["maximum_baseline"]
            and isinstance(c.get("unsigned_sha256"), str) and HEX.fullmatch(c["unsigned_sha256"])
            and isinstance(c.get("localized_release_notes_sha256"), str) and HEX.fullmatch(c["localized_release_notes_sha256"])
            and previous.get("track") == TRACK
            and type(previous.get("maximum_code")) is int and c["build"] > previous["maximum_code"]
            and type(previous.get("current_code")) is int and 0 < previous["current_code"] <= previous["maximum_code"]
            and isinstance(previous.get("digest"), str) and HEX.fullmatch(previous["digest"]),
            "Invalid candidate or provider preflight receipt")
    public = candidate(str(c["run_id"]), cfg)
    require(all(c.get(k) == v for k, v in public.items()), "Candidate run evidence changed")
    return cfg, c, previous


def verify_provider_baseline(cfg, previous, maximum):
    # This is an exclusive owner-approved uploader. An externally allocated
    # newer/older/missing code does not silently advance the baseline.
    require(previous["maximum_code"] == max(cfg["maximum_baseline"], maximum)
            and previous["current_code"] == (maximum if maximum else cfg["alpha_baseline_code"]),
            "Provider allocation or closed Alpha baseline differs from admitted ledger")


def verify_bootstrap_sequence(cfg, entries, c):
    bootstrap = cfg.get("bootstrap")
    if bootstrap is None:
        require(c["delivery_scope"] == "ordinary", "Historical Play source not admitted")
        return
    if c["delivery_scope"] == "bootstrap-289":
        require(not entries and c["build"] == bootstrap["build"]
                and c["source"] == bootstrap["source"] and c["run_id"] == bootstrap["run_id"],
                "Initial .289 bootstrap already reserved or not exact")
    else:
        previous = entries.get((bootstrap["build"], "done"))
        require(previous is not None and previous["source"] == bootstrap["source"]
                and previous["release_run_id"] == bootstrap["run_id"]
                and previous["delivery_scope"] == "bootstrap-289" and previous["commit_accepted"] is True,
                "Exact initial .289 must complete before a future automatic upload")


def cumulative_predecessor(cfg, entries, c, workflow_run_id):
    """Use only completed attested ledger history; allow the same current intent on readback."""
    require(requires_staged_notes(c) and all(build<=c["build"] for build,_ in entries)
            and (c["build"],"done") not in entries,"Invalid current cumulative Play history")
    own=entries.get((c["build"],"intent"))
    if own is not None:
        require(own["workflow_run_id"]==workflow_run_id and own["writer_source"]==c["control_source"]
                and own["source"]==c["source"] and own["release_run_id"]==c["run_id"]
                and own["delivery_scope"]==c["delivery_scope"],
                "Another current Play intent cannot supply the cumulative predecessor")
    old={key:value for key,value in entries.items() if key[0]<c["build"]}
    maximum=validate_history(old,c["build"])
    verify_bootstrap_sequence(cfg,old,c)
    done=old.get((maximum,"done"))
    require(done is not None and done["commit_accepted"] is True,
            "No exact completed Play predecessor for cumulative notes")
    return {"build":maximum,"source":done["source"]}


def verify_cumulative_provider_predecessor(cfg, entries, c, previous):
    if not requires_staged_notes(c):
        return
    predecessor=cumulative_predecessor(cfg,entries,c,int(os.environ["GITHUB_RUN_ID"]))
    projection=c.get("play_cumulative_projection")
    require(isinstance(projection,dict) and projection.get("schema")==1
            and projection.get("predecessor")==predecessor
            and projection.get("target")==c["version"]
            and projection.get("notes_sha256")==c["localized_release_notes_sha256"]
            and previous["current_code"]==predecessor["build"],
            "Cumulative notes predecessor differs from actual provider/attested ledger")


def make_intent():
    cfg, c, previous = receipt_inputs()
    entries = refs()
    maximum = validate_history(entries, c["build"])
    verify_bootstrap_sequence(cfg, entries, c)
    verify_provider_baseline(cfg, previous, maximum)
    verify_cumulative_provider_predecessor(cfg, entries, c, previous)
    return record({"schema": 2, "phase": "intent", "package": PACKAGE, "track": TRACK,
                   "build": c["build"], "source": c["source"], "writer_source": c["control_source"],
                   "delivery_scope": c["delivery_scope"], "release_run_id": c["run_id"],
                   "workflow_run_id": int(os.environ["GITHUB_RUN_ID"]),
                   "candidate_sha256": sha(canonical(c)), "preflight_sha256": sha(canonical(previous))})


def new_ref_confirmed(result, name):
    # A same-object "up to date" success is NOT a successful atomic creation.
    if result.returncode != 0:
        return False
    lines = [line for line in result.stdout.decode().splitlines()
             if line.startswith("*\t") and ("\t[new tag]" in line or "\t[new reference]" in line)]
    return len(lines) == 1 and len(lines[0].split("\t")) >= 3 and lines[0].split("\t")[1].endswith(":" + name)


def append(value):
    context()
    policy()
    value = record(value)
    require(value["workflow_run_id"] == int(os.environ["GITHUB_RUN_ID"]) and
            value["writer_source"] == os.environ["GITHUB_SHA"], "Can only append current workflow record")
    attested(value)
    entries = refs()
    if value["phase"] == "intent":
        require(value == make_intent(), "Intent drift before reservation")
    else:
        intent = entries.get((value["build"], "intent"))
        require(intent is not None and all(value[k] == intent[k] for k in KEYS - {"phase"})
                and (value["build"], "done") not in entries
                and all(build <= value["build"] for build, _ in entries),
                "Completion does not bind current reservation")
    name = f"{PREFIX}{value['phase']}-{value['build']}"
    raw = canonical(value)
    obj = git_transport("hash-object", "-t", "blob", "-w", "--stdin", data=raw).stdout.decode().strip()
    require(SHA.fullmatch(obj) and obj == blob_sha(raw), "Canonical Git blob object digest mismatch")
    # Direct blob target, single ref component, git push without force.
    # GitHub atomically refuses an existing different ref; up-to-date is refused too.
    result = git_transport("push", "--porcelain", "origin", obj + ":" + name, check=False)
    require(new_ref_confirmed(result, name), "Atomic immutable ledger append not accepted; do not retry")
    require(refs().get((value["build"], value["phase"])) == value, "Ledger append readback failed")


def check_intent():
    cfg, c, previous = receipt_inputs()
    entries = refs()
    require(all(build <= c["build"] for build, phase in entries)
            and (c["build"], "done") not in entries, "A later or completed Play intent already exists")
    old = {k: v for k, v in entries.items() if k[0] < c["build"]}
    maximum = validate_history(old, c["build"])
    verify_bootstrap_sequence(cfg, old, c)
    verify_provider_baseline(cfg, previous, maximum)
    verify_cumulative_provider_predecessor(cfg, entries, c, previous)
    value = entries.get((c["build"], "intent"))
    require(value is not None and value["source"] == c["source"]
            and value["writer_source"] == c["control_source"] and value["delivery_scope"] == c["delivery_scope"]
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
