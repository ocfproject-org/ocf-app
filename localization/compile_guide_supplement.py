#!/usr/bin/env python3
"""Validate and compile an independently reviewed supplemental guide worksheet."""
import argparse
from datetime import date
import hashlib
import json
import re
from pathlib import Path

from guide_supplement_worksheet import GUIDE, UNSAFE, check_worksheet

APPROVABLE = {"es", "pt-BR"}
DRAFT_LIMIT = 512 * 1024


def compile_pack(english, draft_bytes, review):
    if not isinstance(review, dict) or set(review) != {
        "locale", "status", "reviewed_by", "reviewed_on", "worksheet_sha256",
    }:
        raise ValueError("Expected exact, separate review attestation fields")
    if len(draft_bytes) > DRAFT_LIMIT:
        raise ValueError("Supplemental worksheet exceeds size limit")
    draft = json.loads(draft_bytes)
    if (review["status"] != "reviewed"
            or review["locale"] not in APPROVABLE
            or review["locale"] != draft.get("locale")
            or review["worksheet_sha256"] != hashlib.sha256(draft_bytes).hexdigest()):
        raise ValueError("Review must match the exact completed draft bytes and locale")
    name = review["reviewed_by"]
    day = review["reviewed_on"]
    if (not isinstance(name, str) or not 0 < len(name) <= 128
            or not name.strip() or name.strip() != name or UNSAFE.search(name)
            or not isinstance(day, str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", day)
            or date.fromisoformat(day).isoformat() != day):
        raise ValueError("Review must record attributed, dated approval")
    filled, total = check_worksheet(english, draft, APPROVABLE)
    if not total or filled != total:
        raise ValueError("A reviewed supplemental pack must cover the full English worksheet")
    return {
        "schema_version": 1,
        "status": "reviewed",
        "locale": draft["locale"],
        "source_locale": draft["source_locale"],
        "source_commit": draft["source_commit"],
        "guide_sha256": draft["guide_sha256"],
        "worksheet_sha256": review["worksheet_sha256"],
        "reviewed_by": name,
        "reviewed_on": day,
        # Positional addresses are valid only for guide_sha256. The pack
        # cannot supply targets, cue IDs, recording names, or mode data.
        "fields": {field["address"]: field["translation"] for field in draft["fields"]},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--worksheet", type=Path, required=True)
    parser.add_argument("--review", type=Path, required=True)
    args = parser.parse_args()
    try:
        if args.worksheet.stat().st_size > DRAFT_LIMIT or args.review.stat().st_size > 4096:
            raise ValueError("Review input exceeds size limit")
        result = compile_pack(GUIDE.read_bytes(), args.worksheet.read_bytes(),
                              json.loads(args.review.read_bytes()))
    except (ValueError, OSError, TypeError, AttributeError) as error:
        parser.exit(1, f"{error}\n")
    # Nothing is installed or promoted by this command.
    print(json.dumps(result, ensure_ascii=False, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
