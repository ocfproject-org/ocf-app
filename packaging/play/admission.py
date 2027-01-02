#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Credential-free admission of a frozen ordinary Play signing input."""
from __future__ import annotations

import datetime as dt
import hashlib
import importlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
import zipfile

from publisher import PACKAGE, TRACK, Hold, require, decode, sha, sha_file, canonical, code, HEX

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "packaging"))
import android_release_abi as android_abi
history = importlib.import_module("public_release_history")
localized = importlib.import_module("check-localized-release-notes")
staged_notes = importlib.import_module("stage-localized-release-notes")
guided_android = importlib.import_module("guided_android_release_policy")
receipt = importlib.import_module("release_plan_receipt")
partial_origin = importlib.import_module("partial_release_origin")
REPO = "ocfproject-org/ocf-app"
REPO_ID = 1481042039
WORKFLOW = ".github/workflows/google-play-closed-alpha.yml"
BUILD_WORKFLOW = ".github/workflows/app-release-candidates.yml"
BUILD_WORKFLOW_ID = 449191347
ENVIRONMENT = "google-play-closed-alpha"
LEDGER = "ocf-play-ledger/v1/"
MAIN = "refs/heads/main"
TAG = re.compile(r"v0\.1\.0-alpha\.([1-9][0-9]{0,8})\Z")
SHA = re.compile(r"[a-f0-9]{40}\Z")
REQUIRED = {"Flutter analysis and Linux widget regression", "Measured Visualizer regressions",
            "Check feature documentation and screenshot links"}
LOCALES = {"en-US": "en-US", "es": "es-419", "pt-BR": "pt-BR", "fr": "fr-FR", "zh-Hans": "zh-CN"}
FOOTER = {
    "en-US": "See the app's release notes for the complete list.",
    "es": "Consulta las notas de versión de la aplicación para ver la lista completa.",
    "pt-BR": "Veja as notas da versão no aplicativo para a lista completa.",
    "fr": "Voir les notes de version de l'application pour la liste complète.",
    "zh-Hans": "完整更新列表请查看应用内的版本说明。",
}
# The only deterministic translation projection allowed for missing version
# entries: the exact, already reviewed maintenance-only chapter. Never use
# this as a generic fallback for new or changed feature/fix prose.
MAINTENANCE_VERSION = "0.1.0-alpha.280"
MAINTENANCE_BLOCKS = ["Test release.", "Installation and updates",
                      "• Maintenance release. No user-facing app changes."]
MAINTENANCE_SOURCE_SHA = "07aefba6598ecaf50441890a86334c9b3e9f31bb3f4bc0a3e680d9aee334a889"
MAINTENANCE_TRANSLATION_SHAS = {
    "es": "ed3e59f0ef40e1b6efe82bf2ebd38962e93010c7978e6d0c3c738b6ec7588ab9",
    "pt-BR": "bb9a996e6e34e27495f29d176ff515b436a1824ef7fae259afd5def5d355e9a7",
    "fr": "89eb0adaa7fef35c369764dad374ee4b5fc1de186ef44c67dd0a7f954bef0d9b",
    "zh-Hans": "2cc0913539dd7bee30b4c27ac0386fb47241ea3180fa251944229f8f2484eb8b",
}
PLAY_CHANNEL_MAINTENANCE = {
    "en-US": "• Maintenance release. No user-facing changes to the Google Play app.",
    "es": "• Versión de mantenimiento. No hay cambios visibles para los usuarios de la aplicación de Google Play.",
    "pt-BR": "• Versão de manutenção. Não há mudanças visíveis para os usuários do aplicativo no Google Play.",
    "fr": "• Version de maintenance. Aucun changement visible pour les utilisateurs de l’application Google Play.",
    "zh-Hans": "• 维护版本。Google Play 应用没有面向用户的更改。",
}
PLAY_CHANNEL_EXCLUSION_REASONS = {"apple-only", "github-preview-only"}
# First protected-main product with required source-bound build-time materialization.
# Never downgrade later ordinary releases to the old source-copy or Play-only projection.
STAGED_NOTES_FIRST_BUILD = 305
STAGED_NOTES_FIRST_SOURCE = "13bcee90f621c73879d25f3e86388e05e267c689"
STAGED_NOTE_TOOLS = (
    "packaging/stage-localized-release-notes.py",
    "packaging/sync-repository-changelog.py",
    "packaging/check-localized-release-notes.py",
    "packaging/bundled_changelog.py",
)
MAX_ZIP = 300 * 1024 ** 2
V2_PROOF_SHA = "91afe7f9573e3b132f0853f94dca076755932daffa2ef39f544c35ba6f640fb2"


def git(*args):
    return subprocess.check_output(["git", "--no-replace-objects", "-C", str(ROOT), *args],
                                   stderr=subprocess.DEVNULL, text=True).strip()


def gh(path, *, pages=False):
    # Only fixed repository paths; never echo an error body.
    cmd = ["gh", "api", "-H", "Cache-Control: no-cache, no-store", "-H", "Pragma: no-cache"]
    if pages:
        cmd += ["--paginate", "--slurp"]
    result = subprocess.run(cmd + [f"repos/{REPO}/{path}"], stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, check=False)
    require(result.returncode == 0, "Actual GitHub metadata unavailable")
    return decode(result.stdout)


def context(env=os.environ, *, inspect=False):
    expected = {
        "GITHUB_ACTIONS": "true", "GITHUB_REPOSITORY": REPO, "GITHUB_REPOSITORY_ID": str(REPO_ID),
        "GITHUB_REF": MAIN, "GITHUB_REF_PROTECTED": "true",
        "GITHUB_WORKFLOW_REF": f"{REPO}/{WORKFLOW}@{MAIN}",
        "GITHUB_RUN_ATTEMPT": "1",
    }
    require(all(env.get(k) == v for k, v in expected.items()), "Wrong protected workflow context")
    require(env.get("GITHUB_EVENT_NAME") in ("workflow_run", "workflow_dispatch"),
            "Unsupported workflow trigger")
    require(bool(re.fullmatch(r"[1-9][0-9]*", env.get("GITHUB_RUN_ID", ""))),
            "Invalid workflow run")
    require(SHA.fullmatch(env.get("GITHUB_SHA", "")) and git("rev-parse", "HEAD") == env["GITHUB_SHA"],
            "Workflow checkout changed")
    require(git("remote", "get-url", "origin") in ("https://github.com/ocfproject-org/ocf-app", "https://github.com/ocfproject-org/ocf-app.git"),
            "Noncanonical Git transport remote")
    if inspect:
        protections(decode((ROOT / "packaging/play/policy.json").read_bytes()))
        require(env.get("GITHUB_EVENT_NAME") == "workflow_dispatch"
                and env.get("OCF_PLAY_INSPECTION_ENABLED") == "true", "Inspection disabled")
    else:
        require(env.get("OCF_PLAY_AUTOMATION_ENABLED") == "true"
                and env.get("OCF_PLAY_UPLOAD_ENABLED") == "true", "Play upload disabled")
    require(gh("git/ref/heads/main")["object"]["sha"] == env["GITHUB_SHA"],
            "Current protected main moved; stop instead of delivering older source")


def policy(path=ROOT / "packaging/play/policy.json", *, actual=True):
    cfg = decode(path.read_bytes())
    keys = {"schema", "admitted", "package", "track", "maximum_baseline", "upload_cert_sha256",
            "exclusive_release_operator", "owner_scope_receipt_sha256", "provider_baseline_receipt_sha256",
            "environment_id", "branch_policy_id", "immutable_rule_id", "immutable_storage_receipt_sha256",
            "storage_format", "alpha_baseline_code", "bootstrap", "publishing_overview"}
    require(isinstance(cfg, dict) and set(cfg) == keys and cfg["schema"] == 1
            and cfg["admitted"] is True and cfg["package"] == PACKAGE and cfg["track"] == TRACK
            and cfg["exclusive_release_operator"] is True
            and cfg["storage_format"] == "canonical-git-blob-v2", "Play owner policy is unadmitted")
    require(cfg["publishing_overview"] == "unobservable-owner-authorized-proceed",
            "Missing explicit owner authorization for unobservable Publishing overview")
    require(type(cfg["maximum_baseline"]) is int and cfg["maximum_baseline"] > 0
            and type(cfg["alpha_baseline_code"]) is int
            and 0 < cfg["alpha_baseline_code"] <= cfg["maximum_baseline"],
            "Missing verified provider baseline")
    for key in ("upload_cert_sha256", "owner_scope_receipt_sha256",
                "provider_baseline_receipt_sha256", "immutable_storage_receipt_sha256"):
        require(isinstance(cfg[key], str) and HEX.fullmatch(cfg[key]), "Missing policy receipt")
    for key in ("environment_id", "branch_policy_id", "immutable_rule_id"):
        require(type(cfg[key]) is int and cfg[key] > 0, "Missing exact live protection ID")
    require(cfg["immutable_storage_receipt_sha256"] == V2_PROOF_SHA, "Exact hosted v2 direct blob proof not admitted")
    require(cfg["bootstrap"] == bootstrap_definition()
            and cfg["maximum_baseline"] < cfg["bootstrap"]["build"],
            "Exact owner-requested initial .289 bootstrap required; no bypass or already allocated code")
    if actual:
        protections(cfg)
    return cfg


def bootstrap_definition():
    c = decode((ROOT / "packaging/play/bootstrap-candidate-289.json").read_bytes())
    require(isinstance(c, dict)
            and set(c) == {"schema", "scope", "source", "tag", "build", "version", "run_id",
                           "release_id", "artifact_id", "artifact_sha256", "public_notes_sha256",
                           "bundled_notes_sha256", "ci"}
            and c["schema"] == 1 and c["scope"] == "initial-owner-requested-closed-alpha-289-only"
            and c["source"] == "3bd4fa4437f7e01f83ca78e7309850e02a096229"
            and c["build"] == 289 and c["tag"] == "v0.1.0-alpha.289"
            and c["version"] == "0.1.0-alpha.289" and c["run_id"] == 51975847735
            and c["release_id"] == 498621256 and c["artifact_id"] == 17923545729
            and all(isinstance(c[k], str) and HEX.fullmatch(c[k]) for k in
                    ("artifact_sha256", "public_notes_sha256", "bundled_notes_sha256"))
            and c["ci"].get("head") == "b1219f50cf9559540b9c70a9efbb8bf138a1707a"
            and set(c["ci"].get("checks", {})) == REQUIRED
            and all(type(n) is int and n > 0 for n in c["ci"]["checks"].values()),
            "No arbitrary stale product bootstrap")
    return c


def candidate_scope(source, run_id, control, cfg, env):
    require(isinstance(source, str) and SHA.fullmatch(source) and SHA.fullmatch(control),
            "Malformed release or protected writer source")
    if source == control:
        return "ordinary"
    permitted = cfg.get("bootstrap")
    require(env.get("GITHUB_EVENT_NAME") == "workflow_dispatch"
            and permitted is not None and permitted == bootstrap_definition()
            and source == permitted["source"] and int(run_id) == permitted["run_id"],
            "Stale product not the one owner-requested initial .289 bootstrap")
    return "bootstrap-289"


def verify_bootstrap_candidate(c, cfg):
    if c["delivery_scope"] == "bootstrap-289":
        expected = cfg.get("bootstrap")
        require(expected is not None and expected == bootstrap_definition()
                and all(c.get(k) == v for k, v in expected.items() if k not in ("schema", "scope")),
                "Exact initial .289 release/artifact/CI receipt changed")


def visible_rule(rule):
    require(isinstance(rule, dict) and rule.get("target") == "tag"
            and rule.get("enforcement") == "active"
            and rule.get("conditions") == {"ref_name": {"include": [f"refs/tags/{LEDGER}**"], "exclude": []}},
            "Play ledger namespace protection changed")
    changes = rule.get("rules")
    require(isinstance(changes, list) and len(changes) == 2
            and {r.get("type") for r in changes} == {"update", "deletion"}
            and all(set(r) == {"type"} or
                    (r["type"] == "update" and r.get("parameters") == {"update_allows_fetch_and_merge": False}
                     and set(r) == {"type", "parameters"}) for r in changes),
            "Play ledger mutation permission changed")
    stamp = rule.get("updated_at", "")
    require(isinstance(stamp, str) and re.fullmatch(
        r"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:\.[0-9]+)?(?:Z|[+-][0-9]{2}:[0-9]{2})", stamp),
        "No actual ruleset update timestamp")
    instant = dt.datetime.fromisoformat(stamp.replace("Z", "+00:00")).astimezone(dt.timezone.utc).isoformat()
    return {"id": rule["id"], "target": "tag", "enforcement": "active",
            "conditions": rule["conditions"], "rules": sorted(r["type"] for r in changes),
            "updated_at": instant}


def verify_immutable_rule(actual, baseline):
    # Read-only GitHub Actions tokens can omit bypass actors. Use the exact
    # independently administrator-verified full rule and uncached server update
    # timestamp; the hosted capability rehearsal must prove actor changes
    # invalidate the visible timestamp before admission.
    require(baseline.get("bypass_actors") == [], "Pinned Play rule permits bypass")
    require(visible_rule(actual) == visible_rule(baseline), "Play immutable ruleset changed")
    if "bypass_actors" in actual:
        require(actual["bypass_actors"] == [], "Play immutable rule now permits bypass")


def protections(cfg):
    nonce = time.time_ns()
    meta = gh(f"environments/{ENVIRONMENT}?ocf_probe={nonce}")
    branches = gh(f"environments/{ENVIRONMENT}/deployment-branch-policies?ocf_probe={nonce}")
    require(meta.get("id") == cfg["environment_id"] and meta.get("name") == ENVIRONMENT
            and meta.get("can_admins_bypass") is False
            and meta.get("deployment_branch_policy") ==
                {"protected_branches": False, "custom_branch_policies": True}
            and [r.get("type") for r in meta.get("protection_rules", [])] == ["branch_policy"],
            "Dedicated main-only Play environment protection changed")
    require(branches.get("total_count") == 1 and len(branches.get("branch_policies", [])) == 1
            and branches["branch_policies"][0].get("id") == cfg["branch_policy_id"]
            and branches["branch_policies"][0].get("name") == "main"
            and branches["branch_policies"][0].get("type") == "branch", "Play environment branch changed")
    baseline = decode((ROOT / "packaging/play/immutable-rule-baseline.json").read_bytes())
    require(baseline.get("id") == cfg["immutable_rule_id"], "Pinned Play rule ID changed")
    rule = gh(f"rulesets/{cfg['immutable_rule_id']}?ocf_probe={time.time_ns()}")
    verify_immutable_rule(rule, baseline)


def ci_source(source):
    rules = gh("rules/branches/main")
    required = set()
    for rule in rules:
        if rule.get("type") == "required_status_checks":
            for row in rule.get("parameters", {}).get("required_status_checks", []):
                require(row.get("integration_id") == 15368, "Unexpected protected CI integration")
                required.add(row.get("context"))
    require(REQUIRED <= required, "Existing required main CI gate changed")
    candidates = [source]
    # A protected merge commit may share the exact reviewed PR HEAD tree.
    pulls = gh(f"commits/{source}/pulls?per_page=100")
    for row in pulls:
        if row.get("merged_at") and row.get("merge_commit_sha") == source and row.get("base", {}).get("ref") == "main":
            head = row.get("head", {}).get("sha")
            require(isinstance(head, str) and SHA.fullmatch(head), "Invalid reviewed PR head")
            if gh(f"git/commits/{head}").get("tree", {}).get("sha") == git("rev-parse", source + "^{tree}"):
                candidates.append(head)
    for candidate in dict.fromkeys(candidates):
        pages = gh(f"commits/{candidate}/check-runs?per_page=100&filter=latest", pages=True)
        checks = [row for page in pages for row in page.get("check_runs", [])]
        accepted = {}
        for name in required:
            found = [row for row in checks if row.get("name") == name]
            if len(found) == 1 and found[0].get("head_sha") == candidate and found[0].get("status") == "completed" and found[0].get("conclusion") == "success" and found[0].get("app", {}).get("id") == 15368:
                accepted[name] = found[0]["id"]
        if set(accepted) == required:
            return {"head": candidate, "checks": accepted}
    raise Hold("Exact protected CI checks not successful on release source or identical merged tree")


# Exact observed no-publish job shape. If the release workflow evolves, review
# this list rather than silently treating missing or partially skipped builds
# as a documentation-only merge.
NO_RELEASE_SKIPPED_JOBS = {
    "Freeze a no-publish changelog fixture",
    "tag",
    "Wait for exact protected-main Play readiness",
    "Android unsigned ${{ matrix.format }} signing input",
    "Freeze the release notes before building",
    "Linux amd64 Debian package",
    "Verify hosted desktop packages for promotion",
    "Windows x64 portable ZIP",
    partial_origin.SDK,
    "Windows per-user Setup from verified same-run ZIP",
    "Publish only verified desktop installers from main",
    "Confirm complete immutable published history",
    "Append only verified Windows Setup to the existing public release",
}
NO_RELEASE_PLAN_STEPS = [
    "Set up job",
    "Run actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683",
    "Run set -euo pipefail",
    "Post Run actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683",
    "Complete job",
]


def exact_original_release_run(row, run_id, source):
    return (isinstance(row, dict) and row.get("id") == int(run_id)
            and row.get("workflow_id") == BUILD_WORKFLOW_ID
            and row.get("path") == BUILD_WORKFLOW
            and row.get("head_sha") == source
            and row.get("repository", {}).get("id") == REPO_ID
            and row.get("head_repository", {}).get("id") == REPO_ID
            and row.get("event") == "push" and row.get("head_branch") == "main"
            and row.get("conclusion") == "success" and row.get("status") == "completed"
            and row.get("run_attempt") == 1)


def paged_rows(pages, key):
    require(isinstance(pages, list) and pages and
            all(isinstance(page, dict) and isinstance(page.get(key), list)
                and type(page.get("total_count")) is int for page in pages),
            "Incomplete no-release metadata")
    rows = [row for page in pages for row in page[key]]
    require(all(page["total_count"] == len(rows) for page in pages),
            "Incomplete no-release metadata count")
    return rows


def verified_no_release(run_id, source, event, *, read=gh, repo=ROOT):
    """Prove a changelog-only main push produced no release; no credentials.

    Called only from automatic admission after the existing protected context
    and policy checks. An ordinary source returns False (normal admission
    remains strict). A reconciliation with contradictory/missing evidence
    raises Hold, never silently skips. The independently checked first-parent
    guard is identical to the release plan's additive localized-history guard.
    """
    require(re.fullmatch(r"[1-9][0-9]*", str(run_id)) and SHA.fullmatch(source),
            "Invalid no-release source or run")
    raw_git = lambda *args: subprocess.check_output(
        ["git", "--no-replace-objects", "-C", str(repo), *args], stderr=subprocess.DEVNULL)
    before = raw_git("rev-parse", source + "^1").decode().strip()
    guard = importlib.import_module("sync-repository-changelog")
    if not guard.is_no_release(raw_git, before, source):
        return False
    require(isinstance(event, dict) and event.get("action") == "completed"
            and event.get("repository", {}).get("id") == REPO_ID
            and exact_original_release_run(event.get("workflow_run"), run_id, source),
            "No-release event is not the exact original completed main push")
    row = read(f"actions/runs/{run_id}")
    require(exact_original_release_run(row, run_id, source),
            "No-release run is not the exact original successful main push")
    jobs = paged_rows(read(f"actions/runs/{run_id}/attempts/1/jobs?per_page=100", pages=True),
                      "jobs")
    require(all(isinstance(job, dict) and type(job.get("id")) is int and job["id"] > 0
                and job.get("run_id") == int(run_id) and job.get("run_attempt") == 1
                and job.get("head_sha") == source and job.get("status") == "completed"
                and isinstance(job.get("name"), str) for job in jobs),
            "No-release job provenance or completion changed")
    by_name = {job["name"]: job for job in jobs}
    require(len(by_name) == len(jobs) == len({job["id"] for job in jobs})
            and set(by_name) == NO_RELEASE_SKIPPED_JOBS | {"plan"},
            "No-release job shape missing, duplicated or changed")
    plan = by_name["plan"]
    steps = plan.get("steps")
    require(plan.get("conclusion") == "success" and plan.get("runner_name")
            and isinstance(steps, list) and all(isinstance(step, dict) for step in steps)
            and [step.get("name") for step in steps] == NO_RELEASE_PLAN_STEPS
            and all(step.get("status") == "completed" and step.get("conclusion") == "success"
                    for step in steps),
            "No-release plan did not run successfully")
    require(all(by_name[name].get("conclusion") == "skipped"
                and by_name[name].get("runner_name") is None
                and by_name[name].get("steps") == [] for name in NO_RELEASE_SKIPPED_JOBS),
            "No-release producer or publication job was not wholly skipped")
    require(not paged_rows(read(f"actions/runs/{run_id}/artifacts?per_page=100", pages=True),
                           "artifacts"), "No-release run produced artifacts")
    require(not any(TAG.fullmatch(tag) for tag in
                    raw_git("tag", "--points-at", source).decode().splitlines()),
            "Ordinary local tag exists at no-release source")
    pages = read("tags?per_page=100", pages=True)
    require(isinstance(pages, list) and pages and all(isinstance(page, list) for page in pages),
            "Incomplete remote tag inventory")
    tags = [tag for page in pages for tag in page]
    require(all(isinstance(tag, dict) and isinstance(tag.get("name"), str) for tag in tags)
            and len({tag["name"] for tag in tags}) == len(tags),
            "Missing, duplicate or malformed remote tag inventory")
    ordinary = [tag for tag in tags if TAG.fullmatch(tag["name"])]
    # The immutable Play ledger itself includes blob refs, for which the
    # repository tags API correctly supplies no commit SHA. Only ordinary
    # release tags are commit identities.
    require(ordinary and all(isinstance(tag.get("commit"), dict)
                and isinstance(tag["commit"].get("sha"), str)
                and SHA.fullmatch(tag["commit"]["sha"]) for tag in ordinary),
            "Missing or malformed remote ordinary tag inventory")
    require(not any(tag["commit"]["sha"] == source for tag in ordinary),
            "Ordinary remote tag exists at no-release source")
    return True


def candidate(run_id, cfg):
    require(re.fullmatch(r"[1-9][0-9]*", str(run_id)), "Invalid release candidate run ID")
    row = gh(f"actions/runs/{run_id}")
    source = row.get("head_sha")
    control = git("rev-parse", "HEAD")
    scope = candidate_scope(source, run_id, control, cfg, os.environ)
    if scope == "bootstrap-289":
        subprocess.run(["git","--no-replace-objects","-C",str(ROOT),"merge-base","--is-ancestor",source,control],
                       check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    partial = row.get("conclusion") == "failure"
    if partial:
        require(scope == "ordinary", "Historical bootstrap cannot use partial release admission")
        event = (decode(Path(os.environ["GITHUB_EVENT_PATH"]).read_bytes())
                 if os.environ.get("GITHUB_EVENT_NAME") == "workflow_run" else None)
        try:
            partial_tag, partial_release, partial_jobs = partial_origin.verify_partial(
                int(run_id), source, control, row, read=gh, git=git, lane="play", event=event)
        except ValueError as exc:
            raise Hold("Exact partial Play origin not admitted: " + str(exc)) from exc
    else:
        require(row.get("id") == int(run_id) and row.get("path", "").split("@")[0] == BUILD_WORKFLOW
                and row.get("repository", {}).get("id") == REPO_ID
                and row.get("head_repository", {}).get("id") == REPO_ID
                and row.get("event") == "push" and row.get("head_branch") == "main"
                and row.get("conclusion") == "success" and row.get("status") == "completed"
                and row.get("run_attempt") == 1,
                "Not a successful original protected-main release candidate run")
    tags = [tag for tag in git("tag", "--points-at", source).splitlines() if TAG.fullmatch(tag)]
    require(len(tags) == 1, "No unique ordinary alpha tag at candidate source")
    tag = tags[0]
    build = int(TAG.fullmatch(tag)[1])
    remote = gh("git/ref/tags/" + tag)
    require(remote.get("object", {}).get("type") == "commit" and remote["object"].get("sha") == source,
            "Published ordinary lightweight tag identity changed")
    release = gh("releases/tags/" + tag)
    history.verified_entry(release, source)
    if partial:
        require(tag == partial_tag and all(release.get(k) == partial_release.get(k) for k in
                ("id","tag_name","draft","prerelease","published_at","body")),
                "Partial published receipt changed during admission")
    marker = [m for line in release["body"].splitlines() if (m := receipt.LINE.fullmatch(line))]
    require(len(marker) == 1, "No unique frozen ordinary release receipt")
    _, _, _, notes_sha, bundled_sha = marker[0].groups()
    jobs = [job for page in gh(f"actions/runs/{run_id}/attempts/1/jobs?per_page=100", pages=True)
            for job in page.get("jobs", [])]
    aab_jobs = [j for j in jobs if j.get("name") == "Android unsigned aab signing input"]
    require(len(aab_jobs) == 1 and aab_jobs[0].get("status") == "completed"
            and aab_jobs[0].get("conclusion") == "success" and aab_jobs[0].get("runner_name"),
            "Exact ordinary unsigned AAB job did not pass")
    if partial:
        require(aab_jobs[0] == partial_jobs[aab_jobs[0]["name"]], "Exact partial AAB job changed during admission")
    name = f"ocf-android-unsigned-aab-{source}-{run_id}-1"
    pages = gh(f"actions/runs/{run_id}/artifacts?per_page=100", pages=True)
    artifacts = ([a for a in paged_rows(pages,"artifacts") if a.get("name") == name]
                 if partial else [a for page in pages for a in page.get("artifacts", [])
                                  if a.get("name") == name])
    require(len(artifacts) == 1, "No unique ordinary Play signing input")
    art = artifacts[0]
    require(art.get("expired") is False and re.fullmatch(r"sha256:[a-f0-9]{64}", art.get("digest", ""))
            and type(art.get("size_in_bytes")) is int and 0 < art["size_in_bytes"] <= MAX_ZIP,
            "Unsigned signing artifact absent or invalid")
    meta = gh(f"actions/artifacts/{art['id']}")
    require(meta.get("name") == name and meta.get("digest") == art["digest"]
            and meta.get("expired") is False and meta.get("workflow_run", {}).get("id") == int(run_id)
            and meta["workflow_run"].get("head_sha") == source, "Artifact provenance changed")
    if partial:
        require(type(art.get("id")) is int and art["id"] > 0 and meta.get("id") == art["id"]
                and meta.get("size_in_bytes") == art["size_in_bytes"], "Partial artifact identity changed")
        for witness in (art, meta):
            wf = witness.get("workflow_run", {})
            require((wf.get("id"),wf.get("repository_id"),wf.get("head_repository_id"),
                     wf.get("head_branch"),wf.get("head_sha")) ==
                    (int(run_id),REPO_ID,REPO_ID,"main",source), "Partial signing artifact provenance changed")
    result = {"source": source, "control_source": control, "delivery_scope": scope,
              "run_id": int(run_id), "build": build, "version": tag[1:], "tag": tag,
              "release_id": release["id"], "public_notes_sha256": notes_sha,
              "bundled_notes_sha256": bundled_sha, "artifact_id": art["id"],
              "artifact_sha256": art["digest"][7:], "ci": ci_source(source)}
    verify_bootstrap_candidate(result, cfg)
    if requires_staged_notes(result):
        require(subprocess.run(["git", "--no-replace-objects", "-C", str(ROOT), "merge-base",
                                "--is-ancestor", STAGED_NOTES_FIRST_SOURCE, source],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                               check=False).returncode == 0,
                "Ordinary source is not descended from the staged localized-note activation")
    return result


def product_snapshot(c, stage):
    """Extract exactly the public product commit, not the possibly newer control checkout."""
    product = stage / "product-source"
    product.mkdir(mode=0o700)
    producer = subprocess.Popen(["git", "--no-replace-objects", "-C", str(ROOT), "archive", c["source"]],
                                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    try:
        status = subprocess.run(["tar", "-xf", "-", "-C", str(product)], stdin=producer.stdout,
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    finally:
        producer.stdout.close()
    require(producer.wait() == 0 and status.returncode == 0, "Exact public product source extraction failed")
    return product


def requires_staged_notes(c):
    require(c["delivery_scope"] in ("ordinary", "bootstrap-289")
            and type(c["build"]) is int and c["version"] == f"0.1.0-alpha.{c['build']}",
            "Invalid candidate localized-note scope")
    if c["delivery_scope"] == "bootstrap-289":
        require(c["build"] == 289, "Only the exact historical bootstrap has legacy scope")
    return c["delivery_scope"] == "ordinary" and c["build"] >= STAGED_NOTES_FIRST_BUILD


def packaged_locale_packs(c, product, archive, changelog):
    """Verify the only admissible localized bytes before creating Play notes.

    Staged candidates must reproduce all four complete packs from the exact
    immutable product source and frozen chapter. The verifier's implementation
    is itself checked against that product: ordinary admission already requires
    identical protected source/control. The old source-copy gate applies only
    to pre-activation products and the separately pinned .289 bootstrap.
    """
    prefix = "base/assets/flutter_assets/"
    pins = decode((product / "packaging/regular-locale-pins.json").read_bytes())
    require(pins.get("locale_order") == list(LOCALES)[1:],
            "Admitted locales changed; update Play language mapping")
    paths = {lang: f"assets/help/release-notes-{lang}.json" for lang in list(LOCALES)[1:]}
    staged = requires_staged_notes(c)
    if staged:
        for path in STAGED_NOTE_TOOLS:
            require(staged_notes.regular_read(product, path, 1024 * 1024) ==
                    staged_notes.regular_read(ROOT, path, 1024 * 1024),
                    "Staged note verifier differs from the exact product source")
        expected = staged_notes.expected_packs(product, changelog, c["version"],
                                               c["bundled_notes_sha256"])
        require(set(expected) == set(paths.values()), "Staged localized notes do not cover the admitted locales")
        staged_notes.verify_members(
            prefix,
            ((item.filename, item, not item.is_dir() and
              ((item.external_attr >> 16) & 0o170000) in (0, 0o100000), item.file_size)
             for item in archive.infolist()),
            lambda item, limit: archive.read(item), expected)
    else:
        expected = {path: (product / path).read_bytes() for path in paths.values()}
    packs = {}
    for lang, path in paths.items():
        raw = archive.read(prefix + path)
        require(raw == expected[path], "Packaged localized notes differ from exact product source")
        packs[lang] = decode(raw)
    return packs


def verified_cumulative_public_range(c, predecessor):
    """Bind the public range to the actual attested predecessor and current source."""
    lower, upper = predecessor["build"], c["build"]
    require(type(lower) is int and lower < upper, "Invalid Play predecessor range")
    first_parents=git("rev-list", "--first-parent", c["source"]).splitlines()
    positions={source: index for index, source in enumerate(first_parents)}
    require(predecessor["source"] in positions, "Play predecessor is not on candidate first-parent history")
    pages=gh("releases?per_page=100", pages=True)
    found={}
    for page in pages:
        for row in page:
            match=TAG.fullmatch(row.get("tag_name", ""))
            if not match or not lower <= int(match[1]) <= upper or row.get("draft") is not False:
                continue
            number=int(match[1])
            require(number not in found and len(found)<200, "Duplicate or oversized cumulative public range")
            tag=row["tag_name"]
            remote=gh("git/ref/tags/"+tag)["object"]
            source=git("rev-parse", "refs/tags/"+tag+"^{commit}")
            require(remote.get("type")=="commit" and remote.get("sha")==source and source in positions,
                    "Cumulative release is not on exact first-parent public tag history")
            entry=history.verified_entry(row, source)
            require(entry.previous in positions and positions[entry.previous]>positions[source],
                    "Cumulative release baseline is not an earlier first-parent source")
            found[number]=entry
    require(lower in found and upper in found and found[lower].source==predecessor["source"]
            and found[upper].source==c["source"],
            "Missing exact published predecessor or current cumulative release")
    return [found[n] for n in sorted(found) if n>lower]


def historical_play_channel_scope(changelog, entry):
    """Read optional channel policy only from the immutable historical product."""
    relative=f"release-notes/play-channel-scope/{entry.version}.json"
    def rawgit(*args):
        return subprocess.check_output(["git","--no-replace-objects","-C",str(ROOT),*args],
                                       stderr=subprocess.DEVNULL)
    row=rawgit("ls-tree","-z",entry.source,"--",relative)
    if not row:
        return None
    match=re.fullmatch(rb"100(?:644|755) blob ([a-f0-9]{40})\t"+re.escape(relative.encode())+rb"\0",row)
    require(match is not None,"Unsafe historical Play channel manifest")
    raw=rawgit("cat-file","blob",match[1].decode())
    require(0<len(raw)<=16384,"Invalid historical Play channel manifest size")
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        product=Path(tmp)
        path=product/relative
        path.parent.mkdir(parents=True)
        path.write_bytes(raw)
        return play_channel_scope(changelog,entry.version,product)


def held_guided_delivery_boundary(guided_mode,c,stage,unsigned,selected,*,held_observation=False):
    require(type(held_observation) is bool, 'Explicit held observation selection must be boolean')
    require(guided_mode in (guided_android.ORDINARY,*guided_android.GUIDED_MODES),'Unknown guided release mode')
    if held_observation is True and guided_mode not in guided_android.GUIDED_MODES:
        raise Hold('Held guided Play observation is not an ordinary delivery route')
    if guided_mode in guided_android.GUIDED_MODES:
        if held_observation is True:
            # Explicit read-only candidate observation only, including the existing
            # Alpha pending-store path. Always Hold before the provider writer.
            import guided_android_postcandidate as held
            held.observe_play(c,stage,unsigned,selected)
    if guided_mode == guided_android.PENDING:
        if held_observation is True:
            raise Hold('Existing Alpha pending-store candidate verified; exact post-candidate delivery admission held')
        # Exact verified normal-release scope only. Continue every established
        # ordinary note, locale, original artifact, signer and protected
        # closed-Alpha writer check below; store-signed proof follows delivery.
        return
    if guided_mode == guided_android.GUIDED:
        # The new protected source route may retain an exact production signing
        # input, but cannot send it to the existing automatic provider writer.
        # A final artifact-bound signing/runtime/rollback authorization is
        # deliberately a separate reviewed future admission, not a source flag.
        raise Hold('Guided Play production candidate content verified; exact post-candidate delivery admission held')


def download(c, stage, *, predecessor=None, published_entries=None, held_observation=False):
    require(type(held_observation) is bool, 'Explicit held observation selection must be boolean')
    require(stage.is_dir() and not any(stage.iterdir()), "Output staging must be empty")
    selected = android_abi.from_git(ROOT, c['source'],'play-alpha')
    if selected == android_abi.TRIPLE_PROFILE:
        c['android_abi_profile'] = selected
    else:
        require('android_abi_profile' not in c, "Unexpected ABI profile on historical Play candidate")
    name = f"ocf_{c['version']}_android_{selected}_unsigned.aab"
    expected = {name, "SHA256SUMS.txt", "eyes-open-native-SHA256SUMS.txt",
                "eyes-open-source-notices.txt", "locale-package-receipt.json",
                "bundled-changelog.md", "release-notes.md"}
    archive = stage / "artifact.zip"
    with archive.open("xb") as output:
        result = subprocess.run(["gh", "api", f"repos/{REPO}/actions/artifacts/{c['artifact_id']}/zip"],
                                stdout=output, stderr=subprocess.DEVNULL, check=False)
    require(result.returncode == 0 and archive.stat().st_size <= MAX_ZIP
            and sha_file(archive) == c["artifact_sha256"], "Exact Actions signing archive digest failed")
    with zipfile.ZipFile(archive) as z:
        require(len(z.infolist()) == len(expected) and set(z.namelist()) == expected,
                "Unexpected or duplicate signing archive members")
        for item in z.infolist():
            require(not item.is_dir() and 0 < item.file_size <= (256 * 1024 ** 2 if item.filename == name else 2 * 1024 ** 2)
                    and ((item.external_attr >> 16) & 0o170000) in (0, 0o100000),
                    "Unsafe signing archive member")
            with z.open(item) as src, (stage / item.filename).open("xb") as dst:
                shutil.copyfileobj(src, dst)
    product = product_snapshot(c, stage)
    require(android_abi.candidate_profile(c, product,'play-alpha') == selected, "Archived Play ABI policy differs")
    if selected == android_abi.TRIPLE_PROFILE:
        require((product / "packaging/android_release_abi.py").read_bytes() == (ROOT / "packaging/android_release_abi.py").read_bytes(),
                "Exact source/control ABI verifier differs")
    unsigned = stage / name
    unsigned_sha = sha_file(unsigned)
    require((stage / "SHA256SUMS.txt").read_text() == f"{unsigned_sha}  {name}\n",
            "Unsigned bundle differs from same-run checksum")
    changelog = (stage / "bundled-changelog.md").read_bytes()
    require(sha(changelog) == c["bundled_notes_sha256"] and
            sha_file(stage / "release-notes.md") == c["public_notes_sha256"], "Frozen notes bytes changed")
    with zipfile.ZipFile(unsigned) as z:
        require(len(z.namelist()) == len(set(z.namelist())) and z.testzip() is None,
                "Duplicate or corrupt AAB members")
        prefix = "base/assets/flutter_assets/"
        require(z.read(prefix + "CHANGELOG.md") == changelog and
                z.read(prefix + "assets/locale-package/receipt.json") == (stage / "locale-package-receipt.json").read_bytes(),
                "Bundled changelog or locale receipt changed")
        require(not any(re.fullmatch(r"META-INF/[^/]+\.(SF|RSA|DSA|EC)", n, re.I) for n in z.namelist()),
                "Unsigned input unexpectedly contains signature")
        libraries = {n for n in z.namelist() if re.fullmatch(r"base/lib/[^/]+/[^/]+\.so", n)}
        require({n.split("/")[2] for n in libraries} == set(android_abi.abis(selected)),
                "Ordinary Play native ABI set changed")
        for abi in android_abi.abis(selected):
            for library in ("app", "flutter", "ocf_engine", "ocf_labs_projectm", "projectM-4", "c++_shared"):
                require(f"base/lib/{abi}/lib{library}.so" in libraries, "Missing required native library")
        packs = packaged_locale_packs(c, product, z, changelog)
    guided_mode = guided_android.verify_package(ROOT,c['source'],product,unsigned,'play',c['version'],c['build'],changelog)
    held_guided_delivery_boundary(guided_mode,c,stage,unsigned,selected,held_observation=held_observation)
    if requires_staged_notes(c):
        # Never use the pre-activation Play-only maintenance projection.
        # Reconstruct from the exact prior attested Play predecessor, not merely
        # the immediately preceding desktop release or the current chapter.
        require(predecessor is not None and published_entries is not None,
                "Attested Play predecessor and verified public chapters required")
        from cumulative_notes import render
        from cumulative_compact import read_reviewed
        from cumulative_compound import read_reviewed as reviewed_compound
        from cumulative_exact_additional_scope import load as reviewed_additional_scope
        from authored_compact_source import AuthoredSourceProof
        from cumulative_historical_scope import load as reviewed_historical_scope
        from authored_channel_play_scope import load as reviewed_authored_scope
        authored_proof = AuthoredSourceProof(ROOT, published_entries, localized=localized,
                                             parse_legacy=staged_notes.sync.parse_feature_templates)
        reviewed_source = localized.parse_release_notes(changelog.decode("utf-8"))
        def scope_loader(entry):
            prior=reviewed_historical_scope(product,ROOT,entry,c["version"],reviewed_source,packs,
                historical_play_channel_scope(changelog,entry),localized=localized,
                regular_read=staged_notes.regular_read,fragment_proof=authored_proof)
            prior=reviewed_additional_scope(product,ROOT,entry,c["version"],reviewed_source,packs,
                prior,localized=localized,regular_read=staged_notes.regular_read,fragment_proof=authored_proof)
            return reviewed_authored_scope(entry,reviewed_source,packs,prior,
                localized=localized,fragment_proof=authored_proof)
        def compact_loader(refs,values):
            return read_reviewed(product,ROOT,refs,values,regular_read=staged_notes.regular_read,
                authored_proof=authored_proof)
        notes, cumulative, kind=render(
            changelog,packs,c,predecessor,published_entries,scope_loader=scope_loader,
            localized=localized,regions=LOCALES,maintenance=MAINTENANCE_BLOCKS,
            channel_maintenance=PLAY_CHANNEL_MAINTENANCE,compact_loader=compact_loader,
            compound_loader=lambda groups:reviewed_compound(product,ROOT,groups,
                regular_read=staged_notes.regular_read,compact_loader=compact_loader,
                authored_proof=authored_proof))
        selected=[row["index"] for row in cumulative["selected"] if row["version"]==c["version"]]
        omitted=[row["index"] for row in cumulative["skipped"] if row["version"]==c["version"]]
        c.update(unsigned_sha256=unsigned_sha, localized_release_notes_sha256=sha(canonical(notes)),
                 note_indices=selected, omitted_note_indices=omitted,
                 play_notes_kind=kind, play_cumulative_projection=cumulative)
    else:
        projected, projection = maintenance_projection(changelog, packs, c["version"])
        # Exact legacy version-bound projection and bootstrap remain unchanged.
        channel_scope = play_channel_scope(changelog, c["version"], product)
        notes, selected, omitted = play_notes(changelog, projected, c["version"], channel_scope=channel_scope)
        c.update(unsigned_sha256=unsigned_sha, localized_release_notes_sha256=sha(canonical(notes)),
                 note_indices=selected, omitted_note_indices=omitted,
                 play_notes_kind="source-bound-compact" if not selected else ("aligned-excerpt" if omitted else "complete"))
        if channel_scope is not None:
            require(projection is None, "A channel-scoped chapter requires exact embedded translations")
            excluded = {row["index"] for row in channel_scope["excluded"]}
            c.update(play_notes_kind=("source-bound-play-channel-maintenance" if not selected
                     else "source-bound-play-channel-excerpt" if set(omitted) - excluded
                     else "source-bound-play-channel-complete"),
                     play_channel_projection=channel_scope)
        if projection is not None:
            require(selected == [2] and not omitted, "Maintenance projection must use its exact full bullet")
            c.update(play_notes_kind="source-bound-maintenance-template", play_maintenance_projection=projection)
    archive.unlink()
    (stage / "play-notes.json").write_bytes(canonical(notes))
    (stage / "candidate.json").write_bytes(canonical(c))
    subprocess.run([sys.executable, str(product / "packaging/regular-locale-payload.py"),
                    "--channel", "play", "--app-revision", c["source"], "--version-name", c["version"],
                    "--version-code", str(c["build"]), "verify", "--archive-format", "aab", str(unsigned)],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def maintenance_projection(changelog, packs, version):
    """Project only version-independent, vetted maintenance text for Play.

    Inputs have already been compared byte-for-byte with the exact product
    archive. We do not rewrite those packs or claim this entry is embedded.
    Any present target entry is handled by ordinary strict validation instead.
    """
    source = localized.parse_release_notes(changelog.decode("utf-8"))
    require(version in source and set(packs) == set(LOCALES) - {"en-US"},
            "Missing exact complete locale release-note set")
    if any(version in pack.get("notes", {}) for pack in packs.values()):
        return packs, None  # If only some locales exist, play_notes rejects.
    require(re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]{0,8}", version) is not None
            and int(version.rsplit(".", 1)[1]) > 280,
            "Missing exact release-note translation for nonfuture maintenance target")
    original = source[version]
    template = source.get(MAINTENANCE_VERSION)
    require(original == {"title": version + " — public prerelease", "blocks": MAINTENANCE_BLOCKS}
            and template == {"title": MAINTENANCE_VERSION + " — public prerelease", "blocks": MAINTENANCE_BLOCKS}
            and localized.fingerprint(template["title"], template["blocks"]) == MAINTENANCE_SOURCE_SHA,
            "Missing exact translations: not the vetted canonical maintenance-only chapter")
    target_fingerprint = localized.fingerprint(original["title"], original["blocks"])
    projected = {}
    target_shas = {}
    for lang, pack in packs.items():
        localized.validate(source, pack, lang, [MAINTENANCE_VERSION])
        prior = pack["notes"][MAINTENANCE_VERSION]
        require(set(prior) == {"title", "blocks", "source_sha256"}
                and sha(canonical(prior)) == MAINTENANCE_TRANSLATION_SHAS[lang],
                "Vetted packed maintenance translation changed")
        row = {"title": version + prior["title"][len(MAINTENANCE_VERSION):],
               "source_sha256": target_fingerprint, "blocks": prior["blocks"].copy()}
        projected[lang] = dict(pack, notes=dict(pack["notes"], **{version: row}))
        localized.validate(source, projected[lang], lang, [version])
        target_shas[lang] = sha(canonical(row))
    return projected, {"schema": 1, "scope": "play-notes-only-not-embedded", "target_version": version,
                       "target_source_sha256": target_fingerprint, "template_version": MAINTENANCE_VERSION,
                       "template_source_sha256": MAINTENANCE_SOURCE_SHA,
                       "template_translation_sha256": MAINTENANCE_TRANSLATION_SHAS.copy(),
                       "projected_translation_sha256": target_shas}


def play_channel_scope(changelog, version, product=ROOT):
    """Optional version-bound classification of approved non-Play bullets.

    It is consumed only from the exact product source. No inference from
    words such as "Apple" or "Preview" and no rewriting embedded translations.
    """
    require(TAG.fullmatch("v" + version) is not None, "Invalid scoped Play version")
    folder = product / "release-notes" / "play-channel-scope"
    require(not folder.is_symlink() and (not folder.exists() or folder.is_dir()), "Unsafe Play channel scope directory")
    path = folder / f"{version}.json"
    if not path.exists():
        require(not path.is_symlink(), "Unsafe Play channel scope")
        return None
    require(path.is_file() and not path.is_symlink() and path.stat().st_size <= 16384,
            "Unsafe Play channel scope")
    raw = path.read_bytes()
    scope = decode(raw)
    source = localized.parse_release_notes(changelog.decode("utf-8"))
    require(version in source, "Missing exact scoped release notes")
    original = source[version]
    fingerprint = localized.fingerprint(original["title"], original["blocks"])
    require(isinstance(scope, dict) and set(scope) == {"schema", "source_sha256", "excluded"}
            and type(scope["schema"]) is int and scope["schema"] == 1 and scope["source_sha256"] == fingerprint
            and isinstance(scope["excluded"], list) and 1 <= len(scope["excluded"]) <= 80,
            "Play channel scope is not source-bound")
    indices = set()
    for row in scope["excluded"]:
        require(isinstance(row, dict) and set(row) == {"index", "reason", "bullet_sha256"}
                and type(row["index"]) is int and 0 <= row["index"] < len(original["blocks"])
                and row["index"] not in indices and isinstance(row["reason"], str)
                and row["reason"] in PLAY_CHANNEL_EXCLUSION_REASONS,
                "Invalid or duplicate Play channel exclusion")
        bullet = original["blocks"][row["index"]]
        require(bullet.startswith("• ") and row["bullet_sha256"] == sha(bullet.encode("utf-8")),
                "Play channel exclusion does not bind an exact bullet")
        indices.add(row["index"])
    return {"schema": 1, "scope": "play-channel-notes-only-not-embedded",
            "source_sha256": fingerprint, "manifest_sha256": sha(raw),
            "excluded": sorted(scope["excluded"], key=lambda row: row["index"])}


def play_notes(changelog, packs, version, *, channel_scope=None, compact_product=None):
    source = localized.parse_release_notes(changelog.decode("utf-8"))
    require(version in source and set(packs) == set(LOCALES) - {"en-US"},
            "Missing exact complete locale release-note set")
    original = source[version]
    blocks = {"en-US": original["blocks"]}
    for lang, pack in packs.items():
        localized.validate(source, pack, lang, [version])
        blocks[lang] = pack["notes"][version]["blocks"]
    # Exact translated bullet correspondence, never machine-generate or truncate mid-bullet.
    indices = [i for i, block in enumerate(blocks["en-US"]) if block.startswith("• ")]
    require(indices, "No publishable changelog bullets")
    for lang in blocks:
        require([i for i, b in enumerate(blocks[lang]) if b.startswith("• ")] == indices,
                "Localized bullet alignment changed")
        require(all(0 < len(blocks[lang][i]) <= 500 and not re.search(r"[<>]|https?://|[\x00-\x08\x0b\x0c\x0e-\x1f]", blocks[lang][i])
                    for i in indices), "Release note bullet is invalid for Play")
    # Even excluded bullets must have validated exact aligned translations;
    # channel scope is not permission to omit locale or integrity checks.
    all_indices = list(indices)
    excluded = {row["index"] for row in channel_scope["excluded"]} if channel_scope else set()
    require(excluded <= set(all_indices), "Play channel exclusion is not an approved bullet")
    if channel_scope is not None:
        require(channel_scope["source_sha256"] == localized.fingerprint(original["title"], original["blocks"]),
                "Play channel scope differs from frozen chapter")
        indices = [i for i in all_indices if i not in excluded]
        if not indices:
            result = PLAY_CHANNEL_MAINTENANCE
            require(set(result) == set(LOCALES) and all(0 < len(t) <= 500 for t in result.values()),
                    "Invalid Play channel maintenance notes")
            return [{"language": LOCALES[l], "text": result[l]} for l in LOCALES], [], all_indices
    def format_notes(chosen, complete):
        return {lang: "\n".join([blocks[lang][i] for i in sorted(chosen)] +
                                ([] if complete else [FOOTER[lang]])) for lang in LOCALES}
    full = format_notes(indices, True)
    if all(len(text) <= 500 for text in full.values()):
        chosen, result = indices, full
    else:
        # A matching compact source translation can be supplied in a version-bound pack,
        # but ordinary notes need no manual copy/paste. Otherwise keep the largest possible
        # aligned set of whole approved bullets, seeking each heading's coverage first.
        # New staged candidates read any reviewed compact pack only from
        # their immutable product tree. Keep the existing historic control
        # compact receipt used by the exact .289 bootstrap.
        short_path = (compact_product or ROOT) / "release-notes" / "play-compact" / f"{version}.json"
        if compact_product is not None:
            require(not short_path.parent.parent.is_symlink() and
                    not short_path.parent.is_symlink() and not short_path.is_symlink()
                    and (not short_path.exists() or
                         (short_path.is_file() and short_path.stat().st_size <= 16384)),
                    "Unsafe exact product compact Play note pack")
        if short_path.is_file():
            require(channel_scope is None, "Compact note pack may not override explicit channel scope")
            short = decode(short_path.read_bytes())
            require(set(short) == {"schema", "source_sha256", "notes"} and short["schema"] == 1
                    and short["source_sha256"] == localized.fingerprint(original["title"], original["blocks"])
                    and set(short["notes"]) == set(LOCALES), "Compact Play note pack is not source-bound")
            result = short["notes"]
            require(all(isinstance(t, str) and 0 < len(t) <= 500 and
                        not re.search(r"[<>]|https?://|[\x00-\x08\x0b\x0c\x0e-\x1f]", t)
                        for t in result.values()), "Invalid compact Play note pack")
            return [{"language": LOCALES[l], "text": result[l]} for l in LOCALES], [], indices
        # Group by preceding section heading. Choose short representatives first, then fill.
        groups = {}
        heading = ""
        for i, block in enumerate(blocks["en-US"]):
            if i in indices:
                groups.setdefault(heading, []).append(i)
            else:
                heading = block
        cost = lambda i: max(len(blocks[lang][i]) for lang in LOCALES)
        priority = [min(group, key=lambda i: (cost(i), i)) for group in groups.values()]
        ordered = sorted(priority, key=lambda i: (cost(i), i)) + sorted(set(indices) - set(priority), key=lambda i: (cost(i), i))
        chosen = []
        for i in ordered:
            proposed = format_notes(chosen + [i], False)
            if all(len(text) <= 500 for text in proposed.values()):
                chosen.append(i)
        require(chosen, "No complete translated note bullet fits Play limits")
        result = format_notes(chosen, False)
    return [{"language": LOCALES[l], "text": result[l]} for l in LOCALES], sorted(chosen), sorted(set(all_indices) - set(chosen))


def prepare(run_id, stage):
    context()
    cfg = policy()
    # This exception is automatic-only, and only after an exact protected
    # main reconciliation proof; manual delivery never takes this path.
    if os.environ["GITHUB_EVENT_NAME"] == "workflow_run":
        event = decode(Path(os.environ["GITHUB_EVENT_PATH"]).read_bytes())
        if verified_no_release(run_id, os.environ["GITHUB_SHA"], event):
            require(stage.is_dir() and not any(stage.iterdir()), "Output staging must be empty")
            (stage / "no-release.json").write_bytes(canonical({
                "schema": 1, "outcome": "verified-no-release-reconciliation",
                "run_id": int(run_id), "source": os.environ["GITHUB_SHA"],
            }))
            return None
    c = candidate(run_id, cfg)
    require(c["build"] > cfg["maximum_baseline"], "Candidate version not above admitted baseline")
    if requires_staged_notes(c):
        import ledger
        predecessor=ledger.cumulative_predecessor(cfg,ledger.refs(),c,int(os.environ["GITHUB_RUN_ID"]))
        download(c,stage,predecessor=predecessor,
                 published_entries=verified_cumulative_public_range(c,predecessor))
    else:
        download(c,stage)
    return c


if __name__ == "__main__":
    try:
        if sys.argv[1] == "inspect-context":
            context(inspect=True)
        elif sys.argv[1] == "prepare":
            c = prepare(sys.argv[2], Path(sys.argv[3]))
            if c is None:
                print("PLAY_NO_RELEASE_RECONCILIATION_VERIFIED; no candidate or provider job")
            else:
                print(json.dumps(c, sort_keys=True))
        else:
            raise Hold("Unknown public admission operation")
    except (Hold, OSError, ValueError, KeyError, TypeError, IndexError, subprocess.CalledProcessError, zipfile.BadZipFile) as error:
        sys.exit(str(error) if isinstance(error, Hold) else "Exact Play admission failed; no upload")
