#!/usr/bin/env python3
"""Verify cue worksheet identity and preserved cue literals, without promoting it."""
import argparse
import json
import re
import unicodedata
from pathlib import Path

from export_cue_worksheet import GUIDE, make_worksheet


def check(worksheet, source):
    if worksheet.get("status") != "translation-draft":
        raise ValueError("Expected a draft worksheet; this tool never approves a locale.")
    expected = make_worksheet(source, worksheet["locale"])
    protected_cues = {
        cmd["spoken_cue_do_not_translate"] for cmd in expected["commands"]
    }
    files = worksheet["commands"]
    filled = available = 0
    for command in files:
        for key, line in command["text"].items():
            source_text, translated = line["source"], line["translation"]
            available += 1
            if translated is None:
                continue
            filled += 1
            if (
                not isinstance(translated, str)
                or not translated.strip()
                or len(translated) > 4000
                or unicodedata.normalize("NFC", translated) != translated
                or any(unicodedata.category(ch) in ("Cc", "Cf") for ch in translated
                       if ch not in ("\n", "\t"))
            ):
                raise ValueError(f"Invalid translated text: {command['command_id']}/{key}")
            for cue in protected_cues:
                literal = r"(?<!\w)" + re.escape(cue) + r"(?!\w)"
                if len(re.findall(literal, source_text)) != len(re.findall(literal, translated)):
                    raise ValueError(f"Cue changed: {command['command_id']}/{key}: {cue}")
            line["translation"] = None
    if worksheet != expected:
        raise ValueError("Worksheet changed pinned source, mode identity or step order.")
    return filled, available


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("worksheet", type=Path)
    args = parser.parse_args()
    d = json.loads(args.worksheet.read_bytes())
    filled, total = check(d, GUIDE.read_bytes())
    print(f"{d['locale']}: {filled}/{total} draft fields; source and cues intact; not reviewed.")
