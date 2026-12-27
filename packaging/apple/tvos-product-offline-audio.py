#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Native offline timeline evidence, no speakers, no external audio or other data.

This verifies the exact two bundled audio sources and native timeline mixer
configuration used by TVPlayback. Live device transport is a *different* gate.
"""
import argparse
import ctypes as c
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
RATE = 48000
DURATION = 60
CUES = (20, 40, 55)


class Voice(c.Structure):
    _fields_ = [("path", c.c_char_p), ("start_frame", c.c_uint64), ("gain", c.c_float)]


class Block(c.Structure):
    _fields_ = [("bed", c.c_char_p), ("frames", c.c_uint64), ("voices", c.POINTER(Voice)),
                ("voice_count", c.c_uint32), ("bed_repeat", c.c_uint32), ("bed_gain", c.c_float),
                ("bed_offset", c.c_uint64), ("bed_window_start", c.c_uint64), ("bed_original_frames", c.c_uint64)]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("native_lib", type=Path)
    args = parser.parse_args()
    lib = c.CDLL(str(args.native_lib.resolve()))
    render = lib.ocf_render_timeline_flac
    render.argtypes = [c.POINTER(Block), c.c_uint32, c.c_void_p, c.c_uint32, c.c_uint64,
                       c.c_uint64, c.c_void_p, c.c_char_p, c.c_char_p, c.c_void_p,
                       c.c_uint32, c.c_void_p, c.c_void_p]
    render.restype = c.c_int
    duration = lib.ocf_file_duration
    duration.argtypes = [c.c_char_p]
    duration.restype = c.c_double
    rain = str(ROOT / "assets/ambience/rain.flac").encode()
    cue = str(ROOT / "tvos/product/Resources/SettleCue.wav").encode()
    cover = (ROOT / "assets/branding/ocf-app-icon-full-1024.png").read_bytes()
    png = c.create_string_buffer(cover)
    assert abs(duration(rain)-12.0) < 0.001 and abs(duration(cue)-0.25) < 0.001
    with tempfile.TemporaryDirectory(prefix="ocf-tv-native-offline-") as temp:
        raw = {}
        for name, rain_gain, cue_gain in [("rain", .65, 0), ("cue", 0, .35), ("both", .65, .35), ("silent", 0, 0)]:
            voices = (Voice * len(CUES))(*(Voice(cue, t * RATE, cue_gain) for t in CUES))
            block = Block(rain, DURATION * RATE, voices, len(voices), 1, rain_gain, 0, 0, 0)
            output = Path(temp) / f"{name}.flac"
            assert render(c.byref(block), 1, None, 0, DURATION * RATE, RATE, None,
                          str(output).encode(), b"OCF TV offline mixer verification", png, len(cover), None, None) == 0, name
            assert abs(duration(str(output).encode()) - DURATION) < .001
            pcm = subprocess.check_output(["flac", "--silent", "--decode", "--stdout", "--force-raw-format",
                                           "--endian=little", "--sign=signed", str(output)])
            raw[name] = pcm
        frame_bytes = len(raw["rain"]) // (DURATION * RATE)
        assert frame_bytes in (4, 6, 8)  # two PCM channels
        assert all(len(pcm) == DURATION * RATE * frame_bytes for pcm in raw.values())
        assert not any(raw["silent"]), "Both independent layers muted must be digital silence"
        def window(pcm, start, end):
            return pcm[int(start * RATE)*frame_bytes:int(end*RATE)*frame_bytes]
        for t in CUES:
            assert any(window(raw["cue"], t, t + .25)), f"Scheduled cue absent at {t}"
            assert window(raw["both"], t, t + .25) != window(raw["rain"], t, t + .25)
        for t in (1, 10, 25, 45, 58):
            assert not any(window(raw["cue"], t, t + .2)), f"Unscheduled cue at {t}"
            assert any(window(raw["rain"], t, t + .2)), f"Background absent at {t}"
            assert window(raw["both"], t, t + .2) == window(raw["rain"], t, t + .2)
    print("PASS exact 60-second native timeline, independent rain/cue mute and three scheduled original nonmusical markers")


if __name__ == "__main__":
    main()
