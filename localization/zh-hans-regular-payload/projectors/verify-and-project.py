#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Reproduce the ordinary provisional zh-Hans assets from exact merged public sources."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from collections import OrderedDict

HERE = Path(__file__).resolve().parent
BASE = HERE.parent

def sha(raw):
    return hashlib.sha256(raw).hexdigest()

def require(condition, message):
    if not condition:
        raise ValueError(message)

def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args])

def read_json(path):
    return json.loads(path.read_bytes())

def verify(source, core, audio, legacy, output):
    receipt = read_json(BASE / "source-receipt.json")
    pins = read_json(source / "packaging/regular-locale-pins.json")
    core_revision = receipt["core_revision"]
    audio_revision = receipt["audio_revision"]
    require(core_revision == pins["provenance"]["core_zh_hans"]
            and audio_revision == pins["provenance"]["audio_zh_hans"]
            and receipt["status"] == "provisional-text-source-closure"
            and receipt["official_localized_audio_available"] is False,
            "Chinese source receipt mismatch")
    require(git(core, "rev-parse", "HEAD").decode().strip() == core_revision
            and git(core, "rev-parse", "HEAD^{tree}").decode().strip() == receipt["core_tree"]
            and not git(core, "status", "--porcelain"),
            "Chinese Core checkout mismatch")
    require(git(audio, "rev-parse", audio_revision + "^{tree}").decode().strip() == receipt["audio_tree"],
            "Chinese Audio source tree mismatch")
    files = git(core, "ls-tree", "-r", "--name-only", core_revision, "--",
                *receipt["core_source_paths"]).decode().splitlines()
    require(set(files) == set(receipt["core_source_hashes"]), "Chinese source/producer inventory drift")
    for path in files:
        require(sha(git(core, "show", core_revision + ":" + path)) == receipt["core_source_hashes"][path],
                "Chinese Core source changed: " + path)
        require(sha((core / path).read_bytes().replace(b"\r\n", b"\n")) == receipt["core_source_hashes"][path],
                "Chinese Core checkout text differs: " + path)
    audio_files = {}
    for path, expected in receipt["audio_source_hashes"].items():
        raw = git(audio, "show", audio_revision + ":" + path)
        require(sha(raw) == expected, "Chinese Audio source changed: " + path)
        audio_files[path] = raw
    for path, expected in pins["english"].items():
        require(sha((source / path).read_bytes()) == expected, "Canonical English changed: " + path)
    require(sha((BASE / "core-merged-provenance.json").read_bytes()) == receipt["core_merged_provenance_sha256"]
            and sha((HERE / "zh-effective-cue-map-merged.json").read_bytes()) == receipt["core_merged_effective_map_sha256"]
            and sha((HERE / "zh-complete-session-receipt.json").read_bytes()) == receipt["core_complete_session_receipt_sha256"],
            "Chinese Core evidence differs")
    reg = read_json(HERE / "private-locale-registry.json")
    require(reg["core_revision"] == core_revision and reg["app_revision"] == pins["provenance"]["app_canonical"],
            "Chinese producer source registry differs")
    require(not output.exists(), "Expected fresh Chinese output")
    # Project in a private working directory; do not alter the actual app
    # source or any legacy projection input. A real worktree is used for
    # Core so the guide producer independently checks its Git identity.
    with tempfile.TemporaryDirectory(prefix="ocf-zh-hans-projection-") as scratch:
        work = Path(scratch)
        core_root = work / "core"
        # A symbolic link is unnecessary; use an actual isolated Git worktree
        # when possible. On Windows use --detach at the already fetched commit.
        git(core, "worktree", "add", "--detach", str(core_root), core_revision)
        try:
            app = work / "app"
            (app / "assets").mkdir(parents=True)
            for path in pins["english"]:
                dest = app / path
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(source / path, dest)
            # Prior French outputs are used only as exact ordered shape/source
            # addresses; their SHA bytes are independently checked by staging.
            for path, digest in pins["localized"].items():
                if path.endswith("-fr.json") or path.endswith("/fr.json"):
                    raw = (legacy / path).read_bytes()
                    require(sha(raw) == digest, "French reference changed: " + path)
                    dest = app / path
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    dest.write_bytes(raw)
            (app / "tool").mkdir()
            shutil.copyfile(source / "tool/project-personal-draft.py", app / "tool/project-personal-draft.py")
            for path in HERE.iterdir():
                if path.is_file() and path.name != Path(__file__).name:
                    shutil.copyfile(path, work / path.name)
            (work / "deliver").mkdir()
            (work / "receipts").mkdir()
            env = os.environ.copy()
            env["PYTHONPATH"] = str(core_root / "scripts")
            env["PYTHONDONTWRITEBYTECODE"] = "1"
            for command in [
                [str(work / "project-personal.py"), str(work)],
                [str(work / "project-preparation.py"), "--write", "--output-dir", str(work / "preparation")],
                [str(work / "project-guide-assets.py"), str(work)],
            ]:
                subprocess.run([sys.executable, *command], cwd=core_root, env=env, check=True)
            shutil.copyfile(work / "deliver/zh-Hans.json", app / "assets/personal/provisional/zh-Hans.json")
            shutil.copyfile(work / "preparation/zh-Hans.json", app / "assets/catalog/preparation-locales-draft/zh-Hans.json")
            canonical = audio_files["site/assets/js/affirmations-data.js"]
            draft_raw = audio_files["docs/localization/affirmations-drafts/zh-Hans.json"]
            draft = json.loads(draft_raw)
            english = read_json(app / "assets/practice/affirmations.json")
            ids = [row["id"] for row in english["lines"]]
            source_blob = hashlib.sha1(b"blob " + str(len(canonical)).encode("ascii") + b"\0" + canonical).hexdigest()
            require(english["schema"] == 1 and english["sourceSha256"] == sha(canonical)
                    and draft["schema"] == 1 and draft["locale"] == "zh-Hans"
                    and draft["status"] == "draft-not-enabled" and draft["sourceGitBlob"] == source_blob
                    and len(ids) == len(set(ids)) == 783 and set(ids) == set(draft["entries"]),
                    "Chinese affirmation canonical source/ID mismatch")
            entries = {key: draft["entries"][key] for key in ids}
            require(all(isinstance(value, str) and value.strip() for value in entries.values()),
                    "Missing Chinese affirmation")
            affirmations = (json.dumps({"schema": 1, "locale": "zh-Hans", "sourceSha256": sha(canonical),
                                        "translationSha256": sha(draft_raw), "entries": entries},
                                       ensure_ascii=False, separators=(",", ":")) + "\n").encode()
            (app / "assets/practice/affirmations-zh-Hans.json").write_bytes(affirmations)
            history_path = "assets/practice/historical-morning-cues.json"
            old = read_json(legacy / history_path)
            history_raw = audio_files["docs/localization/drafts/zh-Hans/historical-morning-cues-candidate.json"]
            new = json.loads(history_raw)
            require(list(old["rows"]) == list(new["rows"]) and len(new["rows"]) == 65,
                    "Historical ID/order changed")
            require({k:v for k,v in new["conventions"].items() if k != "zh-Hans"} == old["conventions"]
                    and all({k:v for k,v in row.items() if k != "zh-Hans"} == old["rows"][key]
                            for key,row in new["rows"].items())
                    and all(new[k] == v for k,v in old.items() if k not in ("rows", "conventions")),
                    "Existing historical wording/identity changed")
            require(all(row["zh-Hans"]["cue"].startswith("启动") for row in new["rows"].values()),
                    "Invalid Chinese historical reading cue")
            (app / history_path).write_bytes(history_raw)
            # The committed text fixture, independent reprojection and final
            # ordinary pin must all agree byte-for-byte.
            ready = {}
            for path, digest in receipt["assets"].items():
                raw = (app / path).read_bytes()
                require(sha(raw) == digest == pins["localized"][path]
                        and raw == (BASE / path).read_bytes(), "Chinese projection differs: " + path)
                ready[path] = raw
            require(len(ready)==9, "Chinese asset inventory incomplete")
            output.mkdir()
            for path, raw in ready.items():
                dest = output / path
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(raw)
        finally:
            git(core, "worktree", "remove", "--force", str(core_root))
    print("Verified nine reproduced zh-Hans text assets, 59 functions, 2556 ordered events, 783 affirmations, 65 historical IDs.")

if __name__ == "__main__":
    verify(*(Path(value).resolve() for value in sys.argv[1:]))
