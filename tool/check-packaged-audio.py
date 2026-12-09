#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exercise the packaged native C ABI without opening an audio endpoint."""

import argparse
import ctypes
import hashlib
from pathlib import Path
import struct
import sys
import tempfile
import wave


RATE = 48000
FIRST, LAST = 16800, 28800


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def read_float_stereo(path):
    raw = path.read_bytes()
    require(raw[:4] == b"RIFF" and raw[8:12] == b"WAVE", "Expected RIFF/WAVE")
    require(struct.unpack_from("<I", raw, 4)[0] == len(raw) - 8,
            "Invalid RIFF size")
    chunks = {}
    pos = 12
    while pos < len(raw):
        require(pos + 8 <= len(raw), "Truncated WAV chunk")
        name, size = struct.unpack_from("<4sI", raw, pos)
        start = pos + 8
        pos = start + size + size % 2
        require(pos <= len(raw), "Truncated WAV payload")
        if name in (b"fmt ", b"data"):
            require(name not in chunks, "Duplicate WAV format or data chunk")
            chunks[name] = raw[start:start + size]
    fmt, audio = chunks.get(b"fmt ", b""), chunks.get(b"data", b"")
    require(len(fmt) >= 16, "Missing WAV format")
    tag, channels, rate, bytes_per_second, width, bits = struct.unpack_from(
        "<HHIIHH", fmt
    )
    if tag == 0xfffe:
        require(len(fmt) >= 40 and struct.unpack_from("<HHI", fmt, 16) == (22, 32, 3)
                and fmt[24:40] == bytes.fromhex("0300000000001000800000aa00389b71"),
                "Expected extensible IEEE float stereo")
    else:
        require(tag == 3, "Expected IEEE float PCM")
    require((channels, rate, bytes_per_second, width, bits) ==
            (2, RATE, 8 * RATE, 8, 32), "Unexpected WAV geometry")
    require(len(audio) == (LAST - FIRST) * 8, "Wrong clip frame count")
    return struct.iter_unpack("<ff", audio)


def run(library_path):
    library = ctypes.CDLL(str(library_path))
    play_recording = library.ocf_play_recording
    play_recording.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int,
                               ctypes.c_double, ctypes.c_double]
    play_recording.restype = ctypes.c_int
    require(play_recording(None, b"fixture.flac", 0, 0, 0) != 0,
            "Direct playback ABI did not reject a missing engine")
    print("PASS: direct-recording playback ABI resolves and rejects a missing engine.")
    inspect = library.ocf_inspect_file
    inspect.argtypes, inspect.restype = [ctypes.c_char_p], ctypes.c_double
    extract = library.ocf_extract_clip
    extract.argtypes = [ctypes.c_char_p, ctypes.c_char_p,
                        ctypes.c_double, ctypes.c_double]
    extract.restype = ctypes.c_int
    with tempfile.TemporaryDirectory(prefix="ocf-packaged-audio-") as temp:
        folder = Path(temp) / "café-音"
        folder.mkdir()
        source, clip = folder / "entrée.wav", folder / "snímek.wav"
        # Two deterministic unequal channels with positive/negative samples.
        # Unlike phase-aligned tones these also pin the requested source offset.
        frames = [((1009 * i + 23) % 19181 - 9590,
                   (907 * i + 71) % 23159 - 11579) for i in range(RATE)]
        with wave.open(str(source), "wb") as wav:
            wav.setparams((2, 2, RATE, 0, "NONE", "not compressed"))
            wav.writeframes(b"".join(struct.pack("<hh", *pair) for pair in frames))
        source_utf8, clip_utf8 = (str(p).encode("utf-8") for p in (source, clip))
        require(abs(inspect(source_utf8) - 1.0) <= 0.5 / RATE,
                "Native source inspection did not return one second")
        require(extract(source_utf8, clip_utf8, 0.75, 1.25) != 0 and not clip.exists(),
                "Out-of-range clip was accepted or left a staging file")
        result = extract(source_utf8, clip_utf8, FIRST / RATE, LAST / RATE)
        require(result == 0, f"Native clip extraction failed ({result})")
        require(abs(inspect(clip_utf8) - 0.25) <= 0.5 / RATE,
                "Native output inspection did not return 0.25 seconds")
        for index, (actual, expected) in enumerate(
            zip(read_float_stereo(clip), frames[FIRST:LAST])
        ):
            if not all(abs(a - b / 32768) <= 1e-7
                       for a, b in zip(actual, expected)):
                raise RuntimeError(f"Clip channel or source offset differs at frame {index}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("library", type=Path, help="Exact extracted native library")
    args = parser.parse_args()
    path = args.library.resolve(strict=True)
    require(ctypes.sizeof(ctypes.c_void_p) == 8, "Use a 64-bit Python runtime")
    if sys.platform == "win32":
        import os
        with os.add_dll_directory(str(path.parent)):
            run(path)
    else:
        run(path)
    print(f"Library SHA-256: {hashlib.sha256(path.read_bytes()).hexdigest()}")
    print("PASS: packaged native inspection and Unicode-path clip extraction, "
          "12,000 ordered stereo frames at 48 kHz; no playback endpoint tested.")


if __name__ == "__main__":
    main()
