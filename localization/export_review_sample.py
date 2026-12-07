#!/usr/bin/env python3
"""Print a private native-review sample; never generate or approve app assets."""
import argparse
import copy
import hashlib
import json

from check_cue_worksheet import check as check_cue
from guide_supplement_worksheet import GUIDE, ROOT, check_worksheet

TAGS = ("es", "pt-BR")
TARGET = "OCF-BOD-010"
MODE = "OCF-CMD-BOD-010-FOOD-LESS"
CUE = "Plus Food Less"
PRIMARY = "OCF-CMD-BOD-010-PRIMARY"
RELATED = ("OCF-BOD-005", "OCF-COG-004", "OCF-FND-002", "OCF-SLP-005")


def make_packet(raw, catalog_bytes, supplement_bytes, cue_bytes, locale):
    if locale not in TAGS:
        raise ValueError("Use a priority review locale")
    guide, catalog, supplement, cue = map(json.loads, (
        raw, catalog_bytes, supplement_bytes, cue_bytes))
    if supplement.get("locale") != locale or cue.get("locale") != locale:
        raise ValueError("Review inputs must use the same locale")
    check_worksheet(raw, supplement, TAGS)
    check_cue(copy.deepcopy(cue), raw)
    chains = [(i, c) for i, c in enumerate(guide["chains"]) if c["title"] == "Weight management"]
    [(i, chain)] = chains
    assert chain["steps"][0]["id"] == TARGET and chain["steps"][0]["cue"] == CUE
    commands = {c["command_id"]: c for c in guide["guides"][TARGET]["commands"]}
    assert commands[MODE]["cue"] == CUE and commands[MODE]["primary"] is False
    assert commands[PRIMARY]["cue"] == "Plus Food More" and commands[PRIMARY]["primary"] is True
    [release] = [r for r in catalog["releases"] if r["tag"] == "audio-0.3.0"]
    [entry] = [r for r in release["functions"] if r["function_id"] == TARGET]
    [recording] = [r for r in entry["sessions"] if r["locale"] == "en-US" and r["edition"] == "0.3.0"]
    packets = []
    for field in supplement["fields"]:
        k = field["address"]
        if k in (f"/chains/{i}/title", f"/chains/{i}/steps/0/reason") or (
            "/related/" in k and any(k.startswith(f"/guides/{x}/") for x in RELATED)
        ):
            assert field["translation"]
            packets.append({**field, "review_comment": None})
    [command] = [row for row in cue["commands"] if row["command_id"] == MODE]
    assert command["function_id"] == TARGET and command["spoken_cue_do_not_translate"] == CUE
    assert all(row["translation"] for row in command["text"].values())
    return {
        "status": "draft-review-sample-only",
        "locale": locale,
        "scope": "Display prose only. Not approval, not new narration, and not a translation pack.",
        "revision": guide["source"],
        "sha256": {key: hashlib.sha256(value).hexdigest() for key, value in (
            ("canonical_guide", raw), ("catalog", catalog_bytes),
            ("supplement_draft", supplement_bytes), ("cue_draft", cue_bytes))},
        "selection": {
            "chain": chain["title"], "function_id": TARGET, "command_id": MODE,
            "english_stored_phrase": CUE, "english_display_phrase": CUE.upper(),
            "standalone_primary_mode": PRIMARY, "standalone_primary_phrase": "Plus Food More",
        },
        "audio_reference": {
            "locale": recording["locale"], "edition": recording["edition"],
            "voice_id": recording["voice_id"], "release": release["tag"],
            "formats": [{k: a[k] for k in ("format", "asset_id", "sha256", "download_url")}
                        for a in recording["assets"]],
        },
        "sample_fields": packets,
        "selected_command_prose": {
            k: {**v, "review_comment": None} for k, v in command["text"].items()},
        "reviewer_notes": {
            "check": [
                "Compare source and draft meaning, qualifiers and sequence.",
                "Keep Food Less selected here; never substitute the standalone Food More mode.",
                "Keep exact English phrases and recording identity; review display prose, not a new recording.",
                "Check related notes neither prescribe combining practices nor add efficacy claims.",
            ],
            "reviewer": None, "date": None,
        },
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("locale", choices=TAGS)
    a = ap.parse_args()
    base = ROOT / "assets/catalog"
    drafts = base / "function-locales-draft"
    packet = make_packet(GUIDE.read_bytes(), (base / "catalog.json").read_bytes(),
                         (drafts / f"guide-supplement-{a.locale}.json").read_bytes(),
                         (drafts / f"cue-prose-{a.locale}.json").read_bytes(), a.locale)
    print(json.dumps(packet, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
