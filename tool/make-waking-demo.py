#!/usr/bin/env python3
"""Build a portable nonprivate demo of the app's approved C1 ending."""
import hashlib
import io
import json
import math
from pathlib import Path
import struct
import sys
import wave
import zipfile

RATE = 48000
TITLE = "Waking C1 demo"


def audio(seconds, channels, sample):
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as out:
        out.setparams((channels, 2, RATE, 0, "NONE", "not compressed"))
        out.writeframes(b"".join(
            struct.pack("<" + "h" * channels, *sample(i))
            for i in range(seconds * RATE)
        ))
    return buffer.getvalue()


def bed_sample(i):
    return tuple(round(3100 * math.sin(math.tau * freq * i / RATE))
                 for freq in (503, 509))


def closer_sample(i):
    # A marker stand-in only, not actual guidance or a person's voice.
    if i >= 5 * RATE:
        return (0,)
    t = i / RATE
    gain = max(0, min(1, 40 * t, 40 * (5 - t)))
    return (round(4100 * math.sin(math.tau * (270 * t + 19 * t * t)) * gain),)


def build(path):
    rows = []
    media = {}
    for name, role, duration, pcm in [
        ("Synthetic bed", "signalBed", 1, audio(1, 2, bed_sample)),
        ("Synthetic closer marker", "narration", 7, audio(7, 1, closer_sample)),
    ]:
        digest = hashlib.sha256(pcm).hexdigest()
        media[digest + ".wav"] = pcm
        rows.append(dict(sha256=digest, format="wav", title=name,
                         role=role, seconds=float(duration)))
    bed, closer = media
    tail = [
        dict(title="Before waking return", bed=bed, loopBed=True, bedGain=.25,
             voices=[], fixedFrames=93 * RATE, tailFrames=0, focusLevel=20),
        dict(title="Waking return and closer", bed=bed, loopBed=True, bedGain=.25,
             voices=[dict(source=closer, startFrame=2 * RATE, gain=.22)],
             fixedFrames=37 * RATE, tailFrames=0),
    ]
    timeline = dict(schemaVersion=4, title=TITLE, blocks=tail, limitFrames=0,
                    ending="wakingC1", wakingMarkers=dict(
                        returned=93 * RATE, closer=95 * RATE, lastWord=100 * RATE))
    recipe = dict(format="org.ocfproject.session", schemaVersion=1, title=TITLE,
                  requiredCapabilities=["ocf.timeline.v1", "ocf.timeline.focus-sweep.v1",
                                        "ocf.timeline.ending.v1"],
                  timeline=timeline, media=rows, includedMedia=list(media))
    with zipfile.ZipFile(path, "w") as out:
        for name, data in [("session.json", json.dumps(recipe).encode()),
                           *((f"media/{key}", value) for key, value in media.items())]:
            out.writestr(zipfile.ZipInfo(name), data)


if __name__ == "__main__":
    build(Path(sys.argv[1]))
