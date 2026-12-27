#!/usr/bin/env python3
"""Render a source-only, reviewed candidate pin update. Never dispatch or sign.

The evidence file is a local copy of already independently reviewed public
records. This tool performs no network calls. The resulting patch still needs
review, protected-main CI, and the existing run-time admission gates.
"""
import argparse
import ast
import difflib
import json
import re
import subprocess
import sys
from pathlib import Path

FILES = (
    ".github/workflows/apple-ios-adhoc-owner.yml",
    "packaging/apple/adhoc-owner-admission.py",
    "packaging/apple/adhoc-owner-release.py",
    "packaging/apple/adhoc-owner-transfer.py",
    "packaging/apple/adhoc-owner-README.md",
    "packaging/apple/tests/test_adhoc_owner.py",
)
CHECK_NAMES = (
    "Flutter analysis and Linux widget regression",
    "Measured Visualizer regressions",
    "Check feature documentation and screenshot links",
)
RELEASE_PATH = ".github/workflows/app-release-candidates.yml"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def exact_int(value):
    return type(value) is int and 0 < value < 10**18


def sha(value):
    return isinstance(value, str) and re.fullmatch(r"[0-9a-f]{40}", value)


def template_pins(files):
    assignments = {}
    for node in ast.parse(files[FILES[1]]).body:
        if isinstance(node, ast.Assign) and len(node.targets) == 1 and isinstance(node.targets[0], ast.Name):
            name = node.targets[0].id
            if name in {"SOURCE", "RUN", "CHECKS"}:
                require(name not in assignments, "Ambiguous template pin")
                assignments[name] = ast.literal_eval(node.value)
    build = re.findall(r"^  OCF_APPLE_BUILD_NUMBER: '([1-9][0-9]{0,3})'$",
                       files[FILES[0]], re.M)
    require(len(build) == 1, "Ambiguous template build")
    require(set(assignments) == {"SOURCE", "RUN", "CHECKS"}
            and sha(assignments["SOURCE"]) and exact_int(assignments["RUN"])
            and set(assignments["CHECKS"]) == set(CHECK_NAMES)
            and all(exact_int(v) for v in assignments["CHECKS"].values()), "Unknown template pins")
    return int(build[0]), assignments["SOURCE"], assignments["RUN"], assignments["CHECKS"]


def verified_candidate(evidence, old_build, old_source):
    require(set(evidence) == {"build", "source", "installed_build_floor", "tag", "release",
                             "required_status_checks", "checks", "run"}, "Unknown or missing evidence fields")
    build, source, floor = (evidence[k] for k in ("build", "source", "installed_build_floor"))
    require(type(build) is int and type(floor) is int and max(old_build, floor) < build <= 9999
            and floor >= old_build and sha(source) and source != old_source, "Not a strictly newer ordinary candidate")
    tag = "v0.1.0-alpha." + str(build)
    require(evidence["tag"].get("ref") == "refs/tags/" + tag
            and evidence["tag"].get("object", {}).get("type") == "commit"
            and evidence["tag"].get("object", {}).get("sha") == source, "Wrong exact tag")
    release = evidence["release"]
    require(exact_int(release.get("id")) and release.get("tag_name") == tag
            and release.get("target_commitish") == source and release.get("draft") is False
            and release.get("prerelease") is True and isinstance(release.get("published_at"), str)
            and bool(release["published_at"]) and isinstance(release.get("body"), str)
            and bool(release["body"].strip()), "Not an exact published ordinary release")
    rules = evidence["required_status_checks"]
    require(isinstance(rules, list) and len(rules) == len(CHECK_NAMES)
            and {r.get("context"): r.get("integration_id") for r in rules}
            == {n: 15368 for n in CHECK_NAMES}, "Required main checks changed")
    checks = {}
    for row in evidence["checks"]:
        name, cid = row.get("name"), row.get("id")
        require(name in CHECK_NAMES and name not in checks and exact_int(cid)
                and row.get("head_sha") == source and row.get("status") == "completed"
                and row.get("conclusion") == "success" and row.get("app", {}).get("id") == 15368,
                "Missing or incorrect exact candidate check")
        checks[name] = cid
    require(set(checks) == set(CHECK_NAMES) and len(set(checks.values())) == len(CHECK_NAMES),
            "Incomplete or duplicate candidate checks")
    run = evidence["run"]
    require(exact_int(run.get("id")) and all(run.get(k) == v for k, v in {
        "path": RELEASE_PATH, "head_sha": source, "head_branch": "main", "event": "push",
        "run_attempt": 1, "status": "completed", "conclusion": "success"}.items()),
        "Wrong original release run")
    return build, source, run["id"], checks


def replace_exact(text, before, after, count):
    require(text.count(before) == count, "Reviewed template pattern changed: " + before)
    return text.replace(before, after)


def render(files, evidence):
    old, old_source, old_run, old_checks = template_pins(files)
    new, source, run, checks = verified_candidate(evidence, old, old_source)
    require(run != old_run and not set(checks.values()) & set(old_checks.values()),
            "Candidate reused old release evidence")
    o, n = str(old), str(new)
    output = dict(files)
    def change(index, before, after, count):
        path = FILES[index]
        output[path] = replace_exact(output[path], before, after, count)

    change(0, f"Alpha.{o}", f"Alpha.{n}", 2)
    change(0, f"alpha{o}", f"alpha{n}", 4)
    change(0, f"OCF_APPLE_BUILD_NUMBER: '{o}'", f"OCF_APPLE_BUILD_NUMBER: '{n}'", 1)
    change(0, old_source, source, 2)
    change(1, f"Alpha.{o}", f"Alpha.{n}", 1)
    change(1, old_source, source, 1)
    change(1, f"RUN = {old_run}", f"RUN = {run}", 1)
    for name in CHECK_NAMES:
        change(1, f'"{name}": {old_checks[name]},', f'"{name}": {checks[name]},', 1)
    change(1, f'"OCF_APPLE_BUILD_NUMBER": "{o}"', f'"OCF_APPLE_BUILD_NUMBER": "{n}"', 1)
    change(1, f"ALPHA{o}_ADMITTED", f"ALPHA{n}_ADMITTED", 1)
    change(2, f'"0.1.0", "{o}"', f'"0.1.0", "{n}"', 1)
    change(3, old_source, source, 1)
    change(3, f'"build": "{o}"', f'"build": "{n}"', 1)
    change(4, f"Alpha.{o}", f"Alpha.{n}", 2)
    change(4, old_source, source, 1)
    change(4, str(old_run), str(run), 1)
    change(4, f"OCF-private-{o}.ipa", f"OCF-private-{n}.ipa", 1)
    change(4, f"build exceeds {o}", f"build exceeds {n}", 1)
    change(5, f'"0.1.0", "{o}"', f'"0.1.0", "{n}"', 1)
    change(5, f'"CFBundleVersion": "{o}"', f'"CFBundleVersion": "{n}"', 1)
    change(5, f'"CFBundleVersion": "{old-1}"', f'"CFBundleVersion": "{new-1}"', 1)
    change(5, f'"OCF_APPLE_BUILD_NUMBER": "{o}"', f'"OCF_APPLE_BUILD_NUMBER": "{n}"', 1)
    require(template_pins(output) == (new, source, run, checks), "Generated pins disagree")
    return output


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), "--no-replace-objects", *args], text=True).strip()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", type=Path, required=True)
    parser.add_argument("--reviewed-template", required=True, help="Exact independently reviewed current main workflow commit")
    parser.add_argument("--evidence", type=Path, required=True)
    args = parser.parse_args()
    root = args.repo.resolve()
    require(sha(args.reviewed_template) and git(root, "rev-parse", "HEAD") == args.reviewed_template,
            "Wrong template checkout")
    require(not git(root, "status", "--porcelain"), "Review a clean checkout first")
    files = {path: (root / path).read_text() for path in FILES}
    for path in FILES:
        require(git(root, "rev-parse", args.reviewed_template + ":" + path)
                == git(root, "hash-object", path), "Reviewed template blob differs")
    evidence = json.loads(args.evidence.read_text())
    old, old_source, _, _ = template_pins(files)
    _, source, _, _ = verified_candidate(evidence, old, old_source)
    require(source in git(root, "rev-list", "--first-parent", args.reviewed_template).splitlines(),
            "Candidate is not in reviewed protected-main first-parent history")
    # Keep the existing unchanged-verifier gate, and fail before producing a
    # patch if the intended source would require an independently reviewed change.
    for path in ("packaging/apple/release.py", "packaging/apple/verify-native-localized-permissions.py",
                 "packaging/apple/verify-runtime-native-exports.py"):
        require(git(root, "rev-parse", source + ":" + path)
                == git(root, "rev-parse", args.reviewed_template + ":" + path), "Legacy verifier changed")
    output = render(files, evidence)
    for path in FILES:
        sys.stdout.writelines(difflib.unified_diff(files[path].splitlines(True),
                                                   output[path].splitlines(True),
                                                   fromfile="a/" + path, tofile="b/" + path))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, KeyError, TypeError, AttributeError, subprocess.CalledProcessError) as error:
        sys.exit("Candidate pin update rejected: " + str(error))
