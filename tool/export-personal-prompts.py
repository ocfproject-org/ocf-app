#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Export only OCF-authored resolved Personal Function prompts; never audio.

Run with the source checkout's Python and PYTHONPATH=<ocf>/scripts. The
pinned source snapshot and plan metadata are accepted as inputs so the
user's working source checkout can remain untouched. Every baseline spoken digest
must match the pinned public plans exactly; a stale locale is a hard error.
"""

import argparse
import hashlib
import json
import re
from pathlib import Path

from ocf_tools.locale import LocaleCatalog
from ocf_tools.session_plans import source_plan
from ocf_tools.timing import schedule_timeline

REVISION = "971dcbba822ff1070de304b70ce35e037aa3efb4"
LOCALE = "en-US"



def export(checkout, pinned, revision=REVISION, function_ids=None):
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ValueError("An exact 40-character upstream revision is required.")
    catalog = LocaleCatalog(checkout / "locales", directories=[checkout / "locales" / LOCALE])
    if catalog.problems:
        raise ValueError(catalog.problems)
    catalog = catalog.with_revision("OCF-SHARED-SESSION-003", LOCALE)

    shared = json.loads((pinned / "_shared.json").read_text(encoding="utf-8"))
    if shared["profiles"]["template"]["id"] != "OCF-TPL-SESSION-HPLUS-LOCKED-008":
        raise ValueError("A different template was selected.")
    shared_digest = hashlib.sha256(
        (json.dumps(shared, ensure_ascii=False, indent=2, sort_keys=True) + "\n").encode()
    ).hexdigest()
    functions = []
    timing_fixtures = []
    all_resources = {}

    def add(rows):
        for row in rows:
            key = row["key"]
            entry, origin = catalog.resource(key, LOCALE, domain="narration", fallback=False)
            fingerprint = hashlib.sha256(entry.text.encode("utf-8")).hexdigest()
            if (origin.fallback or origin.origin_locale != LOCALE or
                    row["locale"] != LOCALE or row["fallback"] or
                    row["text_sha256"] != fingerprint or row["version"] != entry.version):
                raise ValueError(f"Pinned narration mismatch for {key}")
            if entry.variables:
                raise ValueError(f"Unresolved prompt variables for {key}")
            value = {"revision": fingerprint, "text": entry.text}
            if all_resources.setdefault(key, value) != value:
                raise ValueError(f"Conflicting words for {key}")

    add(shared["resources"])
    paths = sorted(pinned.glob("OCF-*.json"))
    expected = {p.name for p in (checkout / "audio/session-plans" / LOCALE).glob("OCF-*.json")}
    if not expected or {p.name for p in paths} != expected:
        raise ValueError("The pinned snapshot does not contain the complete function plan catalog.")
    if function_ids is not None:
        pending = set(function_ids)
        if not pending or not pending <= {p.stem for p in paths}:
            raise ValueError("Requested functions are missing from the verified source snapshot.")
        paths = [p for p in paths if p.stem in pending]
    for path in paths:
        function = path.stem
        plan = json.loads(path.read_text(encoding="utf-8"))
        if (plan["function_id"] != function or plan["locale"] != LOCALE or
                plan["defaults"]["sha256"] != shared_digest or
                set(plan["slots"]) != {"opener", "closer", "function_body"}):
            raise ValueError(f"Unexpected source plan for {function}")
        resolved, resolved_shared, expanded = source_plan(function, LOCALE)
        if resolved != plan or resolved_shared != shared:
            raise ValueError(f"The pinned source does not reproduce the published plan for {function}")
        add(plan["resources"])
        # Function overrides can enable stages outside the baseline shared lock.
        # Their event bindings are covered by the verified semantic plan digest.
        add({
            **row,
            "fallback": False,
            "text_sha256": hashlib.sha256(catalog.resource(
                row["key"], LOCALE, domain="narration", fallback=False
            )[0].text.encode("utf-8")).hexdigest(),
        } for row in expanded["narration_resources"]
            if row["key"] not in all_resources)
        sections = []
        for section in expanded["template_plan"]["sections"]:
            events = []
            for event in section["timeline"]:
                key = event.get("narration_key")
                timing = event.get("timing", {})
                if event.get("text") or (key and key not in all_resources):
                    raise ValueError(f"Unexpected narration in {event['id']}")
                if event.get("variables"):
                    raise ValueError(f"Unsupported event semantics in {event['id']}")
                if event.get("at") not in (None, "00:00:00.000"):
                    raise ValueError(f"Unexpected fixed event timestamp in {event['id']}")
                events.append({
                    "id": event["id"],
                    "after": event.get("after"),
                    "anchor": timing.get("anchor", "start"),
                    "offset": event.get("offset", 0),
                    "pauseAfter": timing.get("pause_after", 0),
                    "transition": event.get("dsp", {}).get("transition_s", 0),
                    "semantic": event.get("semantic"),
                    "auditoryCue": event.get("auditory_cue"),
                    "prompt": key,
                })
            sections.append({
                "id": section["id"],
                "gainDb": section.get("gain_db", 0),
                "events": events,
            })
        plan_doc = expanded["template_plan"]
        keys = sorted({event["prompt"] for section in sections
                       for event in section["events"] if event["prompt"]})
        # Use unequal durations, including an awake/quiet repeated body.
        lengths = {key: (32000 + index * 3000) for index, key in enumerate(keys)}
        measured = {event["id"]: lengths[event["prompt"]] / 48000
                    for section in sections for event in section["events"] if event["prompt"]}
        scheduled = schedule_timeline(plan_doc, measured)
        timing_fixtures.append({
            "id": function,
            "measured": lengths,
            "schedule": {row["id"]: [round(row["at"] * 48000), round(row["end"] * 48000)]
                         for row in scheduled},
        })
        functions.append({"id": function, "title": expanded["title"], "slots": plan["slots"], "sections": sections})

    if not functions:
        raise ValueError("No verified Personal Function plans were found.")
    return {
        "schemaVersion": 1,
        "upstreamCommit": revision,
        "locale": LOCALE,
        "template": shared["profiles"]["template"],
        "pacing": shared["profiles"]["pacing"],
        "functions": functions,
        "prompts": all_resources,
    }, timing_fixtures


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checkout", type=Path)
    parser.add_argument("pinned", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--fixture", type=Path)
    parser.add_argument("--revision", default=REVISION)
    parser.add_argument("--function", action="append", dest="function_ids")
    args = parser.parse_args()
    data, fixtures = export(args.checkout.resolve(), args.pinned.resolve(),
                            args.revision, args.function_ids)
    args.output.write_text(
        json.dumps(data, ensure_ascii=False, sort_keys=True, indent=2) + "\n", encoding="utf-8"
    )
    if args.fixture:
        args.fixture.write_text(json.dumps(fixtures, indent=2, sort_keys=True) + "\n",
                                encoding="utf-8")
    print(f"Verified {len(data['prompts'])} resolved prompts for {len(data['functions'])} functions.")


if __name__ == "__main__":
    main()
