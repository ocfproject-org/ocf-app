#!/usr/bin/env python3
"""Export or check a review-only worksheet for supplemental function-guide copy."""
import argparse
import hashlib
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GUIDE = ROOT / "assets/catalog/function-guides.json"
PLAN = ROOT / "localization/locale-plan.json"
FUNCTION_ID = re.compile(r"OCF-[A-Z]{3}-[0-9]{3}")
UNSAFE = re.compile(r"[\x00-\x1f\x7f-\x9f\u2028\u2029\u202a-\u202e\u2066-\u2069]")


def make_worksheet(raw, locale):
    guide = json.loads(raw)
    rows = []

    def add(address, source, cue=None, target=None):
        if not isinstance(source, str) or not source.strip() or UNSAFE.search(source):
            raise ValueError(f"Invalid source copy: {address}")
        row = {"address": address, "source": source, "translation": None}
        if target is not None:
            if not FUNCTION_ID.fullmatch(target) or target not in guide["guides"]:
                raise ValueError(f"Unknown link target: {address}")
            row["function_id_do_not_change"] = target
        if cue is not None:
            if not any(item["cue"] == cue for item in guide["guides"][target]["commands"]):
                raise ValueError(f"Unknown cue override: {address}")
            row["spoken_cue_do_not_translate"] = cue
        rows.append(row)

    for function_id, detail in sorted(guide["guides"].items()):
        if not FUNCTION_ID.fullmatch(function_id):
            raise ValueError("Invalid guide ID")
        # 'prior' is a link target ID, not a display string.
        prior = detail.get("prior")
        if prior is not None and (not FUNCTION_ID.fullmatch(prior) or prior not in guide["guides"]):
            raise ValueError(f"Unknown prerequisite target: {function_id}")
        if detail.get("tip"):
            add(f"/guides/{function_id}/tip", detail["tip"])
        for index, duration in enumerate(detail["duration"]):
            add(f"/guides/{function_id}/duration/{index}", duration)
        for index, link in enumerate(detail["related"]):
            add(f"/guides/{function_id}/related/{index}/reason", link["reason"],
                link.get("cue"), link["id"])

    # Chain positions are revision-local addresses, not permanent/public IDs.
    # The exact-source digest protects them from reuse after any reorder.
    for index, chain in enumerate(guide["chains"]):
        add(f"/chains/{index}/title", chain["title"])
        for group in ("steps", "variations"):
            for pos, link in enumerate(chain[group]):
                add(f"/chains/{index}/{group}/{pos}/reason", link["reason"],
                    link.get("cue"), link["id"])

    return {
        "schema_version": 1,
        "locale": locale,
        "status": "translation-draft",
        "source_locale": "en-US",
        "source_commit": guide["source"],
        "guide_sha256": hashlib.sha256(raw).hexdigest(),
        "fields": rows,
    }


def check_worksheet(raw, candidate, locales):
    if not isinstance(candidate, dict) or candidate.get("locale") not in locales:
        raise ValueError("Select one of the priority draft locales")
    expected = make_worksheet(raw, candidate["locale"])
    if (candidate.keys() != expected.keys()
            or any(candidate[k] != expected[k] for k in expected.keys() - {"fields"})):
        raise ValueError("Worksheet must match its exact draft source revision")
    fields = candidate["fields"]
    if not isinstance(fields, list) or len(fields) != len(expected["fields"]):
        raise ValueError("Missing or extra worksheet fields")
    guide = json.loads(raw)
    cues = {command["cue"] for detail in guide["guides"].values()
            for command in detail["commands"] if command["cue"]}
    patterns = [re.compile(r"(?<!\w)" + re.escape(cue) + r"(?!\w)", re.IGNORECASE)
                for cue in sorted(cues)]
    filled = 0
    for submitted, original in zip(fields, expected["fields"]):
        if (not isinstance(submitted, dict) or submitted.keys() != original.keys()
                or {**submitted, "translation": None} != original):
            raise ValueError(f"Changed source, identity or order: {original['address']}")
        translated = submitted["translation"]
        if translated is None:
            continue
        if (not isinstance(translated, str) or not 0 < len(translated) <= 2000
                or translated.strip() != translated or UNSAFE.search(translated)):
            raise ValueError(f"Invalid translation: {original['address']}")
        for pattern in patterns:
            if pattern.findall(original["source"]) != pattern.findall(translated):
                raise ValueError(f"Embedded spoken cue changed: {original['address']}")
        filled += 1
    return filled, len(fields)


def main():
    locales = [row["tag"] for row in json.loads(PLAN.read_bytes())["locales"]
               if row["content"] == "priority"]
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="action", required=True)
    sub.add_parser("export").add_argument("locale", choices=locales)
    sub.add_parser("check").add_argument("path", type=Path)
    args = parser.parse_args()
    raw = GUIDE.read_bytes()
    if args.action == "export":
        print(json.dumps(make_worksheet(raw, args.locale), ensure_ascii=False, indent=2))
        return
    try:
        if args.path.stat().st_size > 512 * 1024:
            raise ValueError("Worksheet too large")
        draft = json.loads(args.path.read_bytes())
        filled, total = check_worksheet(raw, draft, locales)
    except (ValueError, OSError) as err:
        parser.exit(1, f"{err}\n")
    print(f"{draft['locale']}: {filled}/{total} supplemental guide fields drafted; review still required")


if __name__ == "__main__":
    main()
