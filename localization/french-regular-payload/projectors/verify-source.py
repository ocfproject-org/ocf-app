#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify the exact public French source tree and reproject the affirmation pack."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verify(app, core, canonical_js, english_asset, output):
    base = app / "localization/french-regular-payload"
    receipt = json.loads((base / "source-receipt.json").read_bytes())
    pins = json.loads((app / "packaging/regular-locale-pins.json").read_bytes())
    revision = subprocess.check_output(["git", "-C", str(core), "rev-parse", "HEAD"],
                                       text=True).strip()
    require(receipt["schema"] == 1 and revision == receipt["core_revision"]
            == pins["provenance"]["core_fr"], "French Core revision mismatch")
    files = sorted((core / "locales/fr").glob("*.yaml"))
    hashes = {p.relative_to(core).as_posix(): sha(p.read_bytes()) for p in files}
    require(len(hashes) == 81 and hashes == receipt["core_locale_files"],
            "French Core resource identity or hash mismatch")
    registry = json.loads((base / "projectors/private-locale-registry.json").read_bytes())
    require(registry["core_revision"] == revision and registry["app_revision"]
            == pins["provenance"]["app_canonical"], "French projector pin mismatch")
    witness = receipt["affirmations_source"]
    js = canonical_js.read_bytes()
    english_bytes = english_asset.read_bytes()
    english = json.loads(english_bytes)
    require(witness["audio_revision"] == pins["provenance"]["affirmations_audio"]
            and sha(js) == witness["canonical_js_sha256"] == english["sourceSha256"]
            and sha(english_bytes) == pins["english"]["assets/practice/affirmations.json"],
            "French affirmation canonical source mismatch")
    source = (base / "affirmations-source-fr.json").read_bytes()
    draft = json.loads(source)
    require(sha(source) == witness["translation_sha256"]
            and draft["schema"] == 1 and draft["locale"] == "fr"
            and draft["status"] == "draft-not-enabled"
            and draft["sourceGitBlob"] == hashlib.sha1(
                b"blob " + str(len(js)).encode("ascii") + b"\0" + js
            ).hexdigest(), "French affirmation translation source mismatch")
    ids = [row["id"] for row in english["lines"]]
    require(english["schema"] == 1 and len(ids) == len(set(ids)) == 783
            and set(draft["entries"]) == set(ids), "French affirmation coverage mismatch")
    entries = {key: draft["entries"][key] for key in ids}
    require(all(isinstance(value, str) and value.strip() for value in entries.values()),
            "Missing French affirmation")
    packed = (json.dumps({"schema": 1, "locale": "fr", "sourceSha256": sha(js),
                          "translationSha256": sha(source), "entries": entries},
                         ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")
    require(sha(packed) == pins["localized"]["assets/practice/affirmations-fr.json"]
            and packed == (base / "affirmations-fr.json").read_bytes(),
            "French affirmation projection mismatch")
    with output.open("xb") as handle:
        handle.write(packed)
    print("Verified 81 exact French Core files and 783 independently projected affirmations.")


if __name__ == "__main__":
    verify(*(Path(value) for value in sys.argv[1:]))
