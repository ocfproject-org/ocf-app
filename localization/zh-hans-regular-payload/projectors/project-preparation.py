#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Project canonical standalone Preparation scripts for a text-only locale test.

Use PYTHONPATH=<pinned Core>/scripts. No renderer, locale promotion or English
fallback is involved. `--check` verifies committed assets by default.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path

from ocf_tools.cue_templates import reject_unexpanded, scan
from ocf_tools.learning_session import TEMPLATE, plan
from ocf_tools.locale import LocaleCatalog, iter_events
from ocf_tools.session import compose, load_template
from ocf_tools.shared_state_cues import load

HERE = Path(__file__).resolve().parent
ASSETS = HERE.parent / "assets/catalog/preparation-locales-draft"
METADATA = {"zh-Hans": ("准备学习", "入门会话")}
TRANSCRIPT_DIGESTS = {} # No approved Chinese public transcript exists; exact source/effect receipt is produced below.
OPEN = "state.access.open"
CLOSE = "state.access.close"


def project(locale, revision, english_event_ids):
    template = load_template(TEMPLATE)
    document = compose(template, {}, title=template["name"], locale=locale, enabled_stages=[])
    if document.get("narration_revision") != "OCF-SHARED-SESSION-003":
        raise ValueError("Unexpected standalone Preparation narration revision")
    catalog = LocaleCatalog().with_revision(document["narration_revision"], locale)
    registry = load()
    cue_uses = Counter()
    spoken = {}
    for event in iter_events(document):
        key = event.get("narration_key")
        if not key:
            if event.get("text"):
                raise ValueError("Refusing inline Preparation narration")
            continue
        if event.get("variables") or event["id"] in spoken:
            raise ValueError("Unexpected variables or repeated event identity")
        entry, origin = catalog.raw_resource(key, locale, domain="narration", fallback=False)
        if origin.origin_locale != locale or not entry.text.strip() or entry.variables:
            raise ValueError("Incomplete exact-locale Preparation narration")
        text = entry.text
        if entry.cue_template:
            pieces = scan(text)
            symbols = [part["symbol"] for part in pieces if "symbol" in part]
            if (
                entry.cue_template.get("shared_state") != registry["id"]
                or len(symbols) != 1
                or symbols[0] not in (OPEN, CLOSE)
                or set(symbols) != set(entry.cue_template["allowed"])
            ):
                raise ValueError("Unexpected Preparation shared-state cue template")
            symbol = symbols[0]
            definition = registry["cues"][symbol]
            if key not in definition["authorized_resources"]:
                raise ValueError("Unauthorized Preparation shared-state cue binding")
            cue, cue_origin = catalog.raw_resource(
                definition["spoken_key"], locale, domain="narration", fallback=False
            )
            if cue_origin.origin_locale != locale or cue.cue_template or cue.variables or not cue.text.strip():
                raise ValueError("Unresolved exact-locale Preparation cue")
            reject_unexpanded(cue.text)
            cue_uses[symbol] += 1
            text = "".join(part["text"] if "text" in part else cue.text for part in pieces)
        reject_unexpanded(text)
        spoken[event["id"]] = text
    if list(spoken) != english_event_ids or len(spoken) != 52 or cue_uses != {OPEN: 3, CLOSE: 3}:
        raise ValueError("Localized Preparation diverged from the standalone event order")
    transcript = "\n\n".join(spoken.values()) + "\n"
    if locale in TRANSCRIPT_DIGESTS and hashlib.sha256(transcript.encode("utf-8")).hexdigest() != TRANSCRIPT_DIGESTS[locale]:
        raise ValueError(f"{locale} transcript differs from verified canonical site projection")
    print("exact provisional transcript", hashlib.sha256(transcript.encode("utf-8")).hexdigest(), "events", len(spoken), "cue uses", dict(cue_uses))
    title, category = METADATA[locale]
    payload = {
        "schema_version": 1,
        "locale": locale,
        "status": "provisional",
        "source_commit": revision,
        "recording_id": "preparation-learning",
        "title": title,
        "category": category,
        "transcript": transcript,
    }
    return (json.dumps(payload, ensure_ascii=False, sort_keys=True, indent=2) + "\n").encode("utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output-dir", type=Path, default=ASSETS)
    parser.add_argument("--write", action="store_true", help="write new generated assets")
    args = parser.parse_args()
    revision = json.loads((HERE / "private-locale-registry.json").read_bytes())["core_revision"]
    english_ids = [e["id"] for e in iter_events(plan(locale="en-US")["document"]) if e.get("text")]
    for locale in METADATA:
        expected = project(locale, revision, english_ids)
        path = args.output_dir / f"{locale}.json"
        if args.write:
            args.output_dir.mkdir(parents=True, exist_ok=True)
            with path.open("xb") as handle:
                handle.write(expected)
        elif path.read_bytes() != expected:
            raise ValueError(f"Stale canonical Preparation projection: {locale}")
        print(locale, hashlib.sha256(expected).hexdigest())


if __name__ == "__main__":
    main()
