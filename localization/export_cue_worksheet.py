#!/usr/bin/env python3
"""Export a draft-only, source-pinned cue instruction worksheet to stdout."""
import argparse
import hashlib
import json
import re
from pathlib import Path

GUIDE = Path(__file__).resolve().parent.parent / "assets/catalog/function-guides.json"


def make_worksheet(raw, locale):
    bundle = json.loads(raw)
    entries = []
    seen_ids = set()
    for function_id, guide in sorted(bundle["guides"].items()):
        for cmd in guide["commands"]:
            mode = cmd["command_id"]
            if (
                not re.fullmatch(r"OCF-CMD-[A-Z]{3}-[0-9]{3}-[A-Z0-9-]+", mode)
                or not mode.startswith(f"OCF-CMD-{function_id[4:]}-")
                or mode in seen_ids
            ):
                raise ValueError(f"Invalid or duplicate command identity: {mode}")
            seen_ids.add(mode)
            paragraphs = {
                key: cmd[key]
                for key in ("usage", "explanation")
                if cmd[key]
            }
            paragraphs.update(
                {f"step_{i}": step for i, step in enumerate(cmd["steps"], start=1)}
            )
            entries.append(
                {
                    "function_id": function_id,
                    "command_id": mode,
                    "spoken_cue_do_not_translate": cmd["cue"],
                    "status_do_not_change": cmd["status"],
                    "text": {
                        key: {"source": message, "translation": None}
                        for key, message in paragraphs.items()
                    },
                }
            )
    return {
        "schema_version": 1,
        "locale": locale,
        "status": "translation-draft",
        "source_locale": "en-US",
        "source_commit": bundle["source"],
        "guide_sha256": hashlib.sha256(raw).hexdigest(),
        "commands": entries,
    }


if __name__ == "__main__":
    plan = json.loads((GUIDE.parent.parent.parent / "localization/locale-plan.json").read_text())
    slots = [row["tag"] for row in plan["locales"] if row["content"] == "priority"]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("locale", choices=slots)
    args = parser.parse_args()
    print(json.dumps(make_worksheet(GUIDE.read_bytes(), args.locale),
                     ensure_ascii=False, indent=2))
