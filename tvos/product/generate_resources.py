#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Generate non-musical one-shot cue and exact selected OCF guide excerpts."""
from pathlib import Path
import argparse
import io
import json
import math
import struct
import wave

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
LOCALES = {"en-US": "", "es": "-es", "pt-BR": "-pt-BR", "fr": "-fr", "zh-Hans": "-zh-Hans"}
SECTIONS = (("start", "choose-one-practice"), ("glossary", "why-should-i-use-stereo-headphones-or-earbuds"), ("glossary", "do-i-need-to-see-a-mental-picture"))


def guide_bytes():
    """Keep guide strings exactly equal to current ordinary help, without links."""
    result = {}
    for locale, suffix in LOCALES.items():
        source = json.loads((ROOT / f"assets/help/listening-help{suffix}.json").read_text())
        result[locale] = []
        for article, section in SECTIONS:
            if locale == "en-US":
                page = next(p for p in source["pages"] if p["id"] == article)
                row = next(s for s in page["sections"] if s["id"] == section)
                paragraphs = [b["text"] for b in row["blocks"]]
            else:
                row = source["articles"][article]["sections"][section]
                paragraphs = [b[0] for b in row["blocks"]]
            result[locale].append({"id": section, "title": row["title"], "text": "\n\n".join(paragraphs)})
    return (json.dumps(result, ensure_ascii=False, indent=2) + "\n").encode()


def cue_bytes():
    """A short, quiet 620 Hz non-musical marker with raised-cosine ramps."""
    rate = 48000
    count = rate // 4
    output = io.BytesIO()
    with wave.open(output, "wb") as writer:
        writer.setparams((2, 2, rate, 0, "NONE", "not compressed"))
        frames = bytearray()
        for i in range(count):
            envelope = math.sin(math.pi * i / (count - 1)) ** 2
            amplitude = round(32767 * 0.10 * envelope * math.sin(2 * math.pi * 620 * i / rate))
            frames += struct.pack("<hh", amplitude, amplitude)
        writer.writeframes(frames)
    return output.getvalue()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    for name, contents in (("Guide.json", guide_bytes()), ("SettleCue.wav", cue_bytes())):
        path = HERE / "Resources" / name
        if args.check:
            if path.read_bytes() != contents:
                raise SystemExit(f"Stale generated tvOS resource: {name}")
        else:
            path.write_bytes(contents)


if __name__ == "__main__":
    main()
