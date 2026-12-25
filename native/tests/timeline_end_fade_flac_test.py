#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify v7's actual decoded FLAC stereo frames, independent of Dart."""
import ctypes as c
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import wave
import zlib

from timeline_flac_test import Block, C1Window, Progress, Voice, png_chunk


def main():
    render = c.CDLL(str(Path(sys.argv[1]).resolve())).ocf_render_timeline_flac_v7
    render.argtypes = [
        c.POINTER(Block), c.c_uint32, c.c_void_p, c.c_uint32,
        c.c_uint64, c.c_uint64, c.POINTER(C1Window), c.c_uint32,
        c.c_char_p, c.c_char_p, c.c_char_p, c.c_uint32, Progress, c.c_void_p,
        c.c_uint64, c.c_uint32, c.c_char_p, c.c_uint64,
    ]
    render.restype = c.c_int
    frames, fade = 3 * 48000 + 19, 48000 + 7
    cover = (b"\x89PNG\r\n\x1a\n" +
             png_chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 6, 0, 0, 0)) +
             png_chunk(b"IDAT", zlib.compress(b"\x00\x12\x34\x56\xff")) +
             png_chunk(b"IEND", b""))
    with tempfile.TemporaryDirectory(prefix="ocf-final-flac-") as folder:
        root = Path(folder)
        source = root / "voice.wav"
        with wave.open(str(source), "wb") as wav:
            wav.setparams((2, 2, 48000, 0, "NONE", "synthetic"))
            wav.writeframes(struct.pack("<hh", 8000, -4000) * frames)
        voices = (Voice * 1)(Voice(bytes(source), 0, .8))
        block = Block(None, frames, c.cast(voices, c.c_void_p),
                      1, 0, 0, 0, 0, 0)

        def decoded(name, end_fade, stop=0, cap_fade=0, flag=2, ambience=None):
            destination = root / f"{name}.flac"
            progress = []
            def report(done, total, _):
                progress.append((done, total))
                return 1
            # Background lane is separate from the synthetic voice.
            assert render(c.byref(block), 1, None, 0, stop, cap_fade, None, 0,
                bytes(destination), b"Synthetic", cover, len(cover), Progress(report),
                None, 0, flag, bytes(ambience) if ambience else None, end_fade) == 0
            assert progress[-1] == (stop or frames, stop or frames)
            return subprocess.check_output(["flac", "-d", "--silent", "-c",
                "--force-raw-format", "--endian=little", "--sign=signed", str(destination)])

        baseline, faded = decoded("baseline", 0), decoded("faded", fade)
        assert len(baseline) == len(faded) == frames * 6
        assert baseline[:(frames-fade)*6] == faded[:(frames-fade)*6]
        for frame in range(frames-fade, frames):
            x = (frames - 1 - frame) / (fade - 1)
            gain = x*x*(3 - 2*x)
            for channel in range(2):
                offset = frame*6 + channel*3
                before = int.from_bytes(baseline[offset:offset+3], "little", signed=True)
                after = int.from_bytes(faded[offset:offset+3], "little", signed=True)
                # The native mixer uses float32; final PCM rounds to 24-bit.
                assert abs(after - before*gain) <= 3
        assert faded[-6:] == b"\0"*6
        assert decoded("cap-old", 0, frames//2, 700) == decoded("cap-new", fade, frames//2, 700)
        # Joint feature acceptance: v7 natural fade with the v12 generated
        # sweep and each v13 field recording. Independently decode 24-bit
        # output; the prefix and complete linked stereo fade must still match.
        assets = Path(__file__).resolve().parents[2] / "assets" / "ambience"
        for name, flag, path in [
            ("sweeping-pink", 4, None),
            ("rain-field", 0, assets / "rain-field-v1.flac"),
            ("ocean-field", 0, assets / "ocean-field-v1.flac"),
            ("sea-field", 0, assets / "sea-field-v1.flac"),
        ]:
            before = decoded(name + "-baseline", 0, flag=flag, ambience=path)
            after = decoded(name + "-faded", fade, flag=flag, ambience=path)
            assert len(before) == len(after) == frames * 6
            assert before[:(frames-fade)*6] == after[:(frames-fade)*6]
            for frame in range(frames-fade, frames):
                x = (frames - 1 - frame) / (fade - 1)
                gain = x*x*(3 - 2*x)
                for channel in range(2):
                    offset = frame*6 + channel*3
                    first = int.from_bytes(before[offset:offset+3], "little", signed=True)
                    last = int.from_bytes(after[offset:offset+3], "little", signed=True)
                    assert abs(last - first*gain) <= 3, (name, frame, channel)
            assert after[-6:] == b"\0"*6
            print("Decoded v7 combined end fade and", name, "verified")
        waking = (C1Window * 1)(C1Window(frames-200, frames))
        rejected = root / "overlap.flac"
        assert render(c.byref(block), 1, None, 0, 0, 0, waking, 1,
            bytes(rejected), b"Synthetic", cover, len(cover), Progress(lambda *_:1),
            None, 0, 2, None, fade) != 0
        assert not rejected.exists()
    print("Decoded v7 FLAC: exact duration, unchanged prefix, stereo envelope within 3 LSB, zero endpoint, unchanged timer cap, rejected waking overlap.")


if __name__ == "__main__":
    main()
