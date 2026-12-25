#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exercise the real shared library and independently check the FLAC file."""

import ctypes as c
import math
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import wave
import zlib


class Voice(c.Structure):
    _fields_ = [("path", c.c_char_p), ("start", c.c_uint64), ("gain", c.c_float)]


class Block(c.Structure):
    _fields_ = [
        ("bed", c.c_char_p), ("frames", c.c_uint64), ("voices", c.c_void_p),
        ("voice_count", c.c_uint32), ("repeat", c.c_uint32), ("gain", c.c_float),
        ("offset", c.c_uint64), ("window_start", c.c_uint64), ("original_frames", c.c_uint64),
    ]


class C1Window(c.Structure):
    _fields_ = [("start", c.c_uint64), ("end", c.c_uint64)]


Progress = c.CFUNCTYPE(c.c_int, c.c_uint64, c.c_uint64, c.c_void_p)


def png_chunk(tag, data):
    return (struct.pack(">I", len(data)) + tag + data +
            struct.pack(">I", zlib.crc32(tag + data)))


def run(*args):
    return subprocess.check_output(args)


def check_opening(root, render, cover):
    """Separate both source frequencies in each channel during the opening."""
    rate = 48000
    length = 4 * rate
    def tone(path, freqs, ramp, samples=length):
        with wave.open(str(path), "wb") as out:
            out.setparams((2, 2, rate, 0, "NONE", "not compressed"))
            out.writeframes(b"".join(struct.pack("<hh", *[
                round(4000 * min(1, i / ramp) * math.sin(math.tau * f * i / rate))
                if ramp else round(4000 * math.sin(math.tau * f * i / rate))
                for f in freqs
            ]) for i in range(samples)))

    bed_freqs, voice_freqs = (300, 350), (700, 750)
    voice_path = root / "voice-opening.wav"
    tone(voice_path, voice_freqs, 0)
    voice = Voice(bytes(voice_path), 0, .4)
    paths = []
    for name, ramp, offset in (
        ("steady", 0, 0), ("authored-fade", 2 * rate, 0),
        ("start-past-authored-fade", 2 * rate, 2 * rate),
    ):
        bed = root / f"{name}.wav"
        tone(bed, bed_freqs, ramp, length + offset)
        block = Block(bytes(bed), length, c.cast(c.byref(voice), c.c_void_p),
                      1, 0, .35, offset, 0, 0)
        output = root / f"{name}.flac"
        assert render(c.byref(block), 1, None, 0, length, 0, None, bytes(output),
                      b"Opening QA", cover, len(cover), Progress(lambda *_: 1), None) == 0
        pcm = run("flac", "-d", "--silent", "-c", "--force-raw-format",
                  "--endian=little", "--sign=signed", str(output))
        assert len(pcm) == length * 6
        def amplitude(channel, frequency, start):
            first = int(start * rate)
            frames = rate // 10
            total = 0.
            for i in range(first, first + frames):
                pos = i * 6 + channel * 3
                sample = int.from_bytes(pcm[pos:pos + 3], "little", signed=True) / 8388608
                total += sample * math.sin(math.tau * frequency * i / rate)
            return abs(2 * total / frames)
        values = []
        for ch, (bed_f, voice_f) in enumerate(zip(bed_freqs, voice_freqs)):
            early, settled = amplitude(ch, bed_f, .02), amplitude(ch, bed_f, .5 if not ramp or offset else 2.1)
            opened, later = amplitude(ch, voice_f, .02), amplitude(ch, voice_f, .5)
            if ramp and not offset:
                assert early / settled < .08
            else:
                assert abs(early / settled - 1) < .001
            assert abs(opened / later - 1) < .003
            values.append(round(early / settled, 4))
        paths.append((name, values))
    print("Production timeline opening: first 100 ms from frame 960 vs settled bed, L/R:", paths)


def check_sweeping_pink_export(so, root, render, cover):
    """Decode the real FLAC and compare independent pan math to plain pink."""
    r = 48000
    total = 21 * r + 19
    first = 9 * r + 173
    blocks = (Block * 2)(
        Block(None, first, None, 0, 0, 0., 0, 0, 0),
        Block(None, total - first, None, 0, 0, 0., 0, 0, 0),
    )
    render_v5 = so.ocf_render_timeline_flac_v5
    render_v5.argtypes = render.argtypes[:7] + [c.c_uint32] + render.argtypes[7:] + [c.c_uint64, c.c_uint32]
    render_v5.restype = render.restype
    result = {}
    for flag in (2, 4):
        path = root / f"pink-background-{flag}.flac"
        seen = []
        @Progress
        def follow(pos, count, _):
            seen.append((pos, count))
            return 1
        assert render_v5(blocks, 2, None, 0, 0, 0, None, 0, bytes(path),
                         b"Pink test", cover, len(cover), follow, None, 0, flag) == 0
        assert seen[-1] == (total, total)
        assert int(run("metaflac", "--show-channels", path)) == 2
        assert int(run("metaflac", "--show-bps", path)) == 24
        assert int(run("metaflac", "--show-sample-rate", path)) == r
        result[flag] = run("flac", "-d", "--silent", "-c", "--force-raw-format",
                           "--endian=little", "--sign=signed", str(path))
        assert len(result[flag]) == total * 6
    plain, sweep = result[2], result[4]
    assert plain != sweep
    # Include both sides of the deliberately non-aligned block boundary.
    for frame in sorted(set(range(0, total, 149)) | set(range(first-5, first+6)) |
                        {total-1}):
        pan = .84 * math.sin(math.tau * (frame % (20*r)) / (20*r))
        for channel, gain in enumerate((math.sqrt((1-pan)/2), math.sqrt((1+pan)/2))):
            offset = 6 * frame + 3 * channel
            std = int.from_bytes(plain[offset:offset+3], "little", signed=True)
            actual = int.from_bytes(sweep[offset:offset+3], "little", signed=True)
            assert abs(actual - std * gain) <= 2, (frame, channel, actual, std * gain)
    print("Decoded native FLAC v5: sweeping pink matches pink PCM times the exact slow pan, both channels and across the non-aligned join.")


def check_field_recording_export(so, root, render, cover):
    """Compare actual bundled FLAC to export samples at join and loop boundaries."""
    import json
    import hashlib
    assets = Path(__file__).resolve().parents[2] / "assets" / "ambience"
    rows = json.loads((assets / "field-recordings.json").read_text())
    v6 = so.ocf_render_timeline_flac_v6
    v6.argtypes = render.argtypes[:7] + [c.c_uint32] + render.argtypes[7:] + [c.c_uint64,c.c_uint32,c.c_char_p]
    v6.restype = render.restype
    r = 48000
    join = 9*r+173
    for row in rows:
        source = assets / row["asset"]
        assert hashlib.sha256(source.read_bytes()).hexdigest() == row["sha256"]
        channels = row["channels"]
        length = row["frames"]
        total = length + 10000
        blocks = (Block*2)(Block(None,join,None,0,0,0.,0,0,0),
            Block(None,total-join,None,0,0,0.,0,0,0))
        destination = root / source.name
        assert v6(blocks,2,None,0,total,0,None,0,bytes(destination),b"Field recording",
            cover,len(cover),Progress(lambda *_:1),None,0,0,bytes(source)) == 0
        def decode(path):
            return run("flac","-d","--silent","-c","--force-raw-format",
                "--endian=little","--sign=signed",str(path))
        pcm=decode(destination)
        original=decode(source)
        assert len(pcm)==total*6 and len(original)==length*channels*2
        for frame in set(range(0,total,1799)) | {join-1,join,join+1,length-1,length,length+1,total-1}:
            gain=.25*min(1,frame/(r*.15),(total-frame)/(r*.15))
            for channel in range(2):
                offset=(frame%length)*channels*2 + min(channel,channels-1)*2
                sample=int.from_bytes(original[offset:offset+2],"little",signed=True)
                actual=int.from_bytes(pcm[6*frame+3*channel:6*frame+3*(channel+1)],"little",signed=True)
                assert abs(actual-sample*256*gain)<=2, (row["asset"],frame,channel,actual,sample*256*gain)
        print("Native FLAC v6 field recording PCM verified:",row["asset"])


def main():
    so = c.CDLL(str(Path(sys.argv[1]).resolve()))
    render = so.ocf_render_timeline_flac
    render.argtypes = [
        c.POINTER(Block), c.c_uint32, c.c_void_p, c.c_uint32, c.c_uint64,
        c.c_uint64, c.c_void_p, c.c_char_p, c.c_char_p, c.c_char_p, c.c_uint32,
        Progress, c.c_void_p,
    ]
    render.restype = c.c_int
    frames = 6 * 48000 + 7
    cover = (b"\x89PNG\r\n\x1a\n" +
             png_chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 6, 0, 0, 0)) +
             png_chunk(b"IDAT", zlib.compress(b"\x00\x12\x34\x56\xff")) +
             png_chunk(b"IEND", b""))
    title = "Stereo café — test"
    with tempfile.TemporaryDirectory(prefix="ocf-flac-") as folder:
        root = Path(folder)
        source = root / "source.wav"
        with wave.open(str(source), "wb") as f:
            f.setparams((2, 2, 48000, 0, "NONE", "not compressed"))
            f.writeframes(b"".join(struct.pack(
                "<hh", int(1800 * math.sin(i / 19)), int(850 * math.cos(i / 10))
            ) for i in range(48000)))
        original = source.read_bytes()
        block = Block(bytes(source), frames + 20, None, 0, 1, .75, 0, 0, 0)
        output = root / "stéréo.flac"
        seen = []

        @Progress
        def follow(pos, total, _):
            seen.append((pos, total))
            return 1

        def save(path, callback=follow, cover_bytes=cover, draft=block):
            return render(c.byref(draft), 1, None, 0, frames, 24000, None,
                          bytes(path), title.encode(), cover_bytes, len(cover_bytes),
                          callback, None)

        assert save(output) == 0
        assert seen[:2] == [(0, 0), (0, frames)] and seen[-1] == (frames, frames)
        assert all(a[0] < b[0] <= frames for a, b in zip(seen[1:], seen[2:]))
        run("flac", "--silent", "-t", str(output))
        assert int(run("metaflac", "--show-sample-rate", output)) == 48000
        assert int(run("metaflac", "--show-channels", output)) == 2
        assert int(run("metaflac", "--show-bps", output)) == 24
        assert int(run("metaflac", "--show-total-samples", output)) == frames
        assert run("metaflac", "--show-tag=TITLE", output).decode().strip() == "TITLE=" + title
        assert run("metaflac", "--export-picture-to=-", output) == cover
        pcm = run("flac", "-d", "--silent", "-c", "--force-raw-format",
                  "--endian=little", "--sign=signed", str(output))
        assert len(pcm) == frames * 6
        assert any(pcm[48000:96000]) and pcm[-6:] == b"\0" * 6
        assert any(pcm[i:i+3] != pcm[i+3:i+6] for i in range(9000, 18000, 6))
        render_v2 = so.ocf_render_timeline_flac_v2
        render_v2.argtypes, render_v2.restype = render.argtypes, render.restype
        tail = C1Window(frames - 2 * 48000, frames)
        waking_output = root / "waking.flac"
        assert render_v2(c.byref(block), 1, None, 0, frames, 24000, c.byref(tail),
                         bytes(waking_output), title.encode(), cover, len(cover),
                         follow, None) == 0
        waking_pcm = run("flac", "-d", "--silent", "-c", "--force-raw-format",
                         "--endian=little", "--sign=signed", str(waking_output))
        assert len(waking_pcm) == len(pcm)
        begin = tail.start * 6
        assert waking_pcm[:begin + 6] == pcm[:begin + 6]
        assert waking_pcm[begin + 6:-6] != pcm[begin + 6:-6]
        assert waking_pcm[-6:] == pcm[-6:] == b"\0" * 6
        beyond = C1Window(tail.start, frames + 1)
        invalid = root / "invalid-window.flac"
        assert render_v2(c.byref(block), 1, None, 0, frames, 24000, c.byref(beyond),
                         bytes(invalid), title.encode(), cover, len(cover),
                         follow, None) != 0 and not invalid.exists()
        render_v3 = so.ocf_render_timeline_flac_v3
        render_v3.argtypes = render.argtypes[:7] + [c.c_uint32] + render.argtypes[7:]
        render_v3.restype = render.restype
        windows = (C1Window * 2)(C1Window(12000, 58000), C1Window(92000, 138000))
        multi = root / "two-block-exits.flac"
        assert render_v3(c.byref(block), 1, None, 0, frames, 24000, windows, 2,
                         bytes(multi), title.encode(), cover, len(cover),
                         follow, None) == 0
        decoded = run("flac", "-d", "--silent", "-c", "--force-raw-format",
                      "--endian=little", "--sign=signed", str(multi))
        assert len(decoded) == len(pcm)
        assert decoded[:12000 * 6] == pcm[:12000 * 6]
        assert decoded[58000 * 6:92000 * 6] == pcm[58000 * 6:92000 * 6]
        assert decoded[138000 * 6:] == pcm[138000 * 6:]
        for first, last in ((12000, 58000), (92000, 138000)):
            assert decoded[first * 6:last * 6] != pcm[first * 6:last * 6]
        windows[1].start = 57999
        assert render_v3(c.byref(block), 1, None, 0, frames, 24000, windows, 2,
                         bytes(invalid), title.encode(), cover, len(cover),
                         follow, None) != 0 and not invalid.exists()
        print("Native FLAC v3: two stereo windows changed only their exact frame spans.")
        staged = output.read_bytes()
        assert save(output) == -8 and output.read_bytes() == staged
        assert save(source) == -8 and source.read_bytes() == original

        for cutoff in (0, 4096, frames):
            @Progress
            def stop(pos, total, _):
                return int(pos < cutoff)
            aborted = root / f"aborted-{cutoff}.flac"
            assert save(aborted, stop) == -51 and not aborted.exists()
        malformed = root / "malformed.flac"
        assert save(malformed, cover_bytes=b"not a cover") != 0 and not malformed.exists()
        bad = Block(bytes(root / "absent.wav"), frames, None, 0, 1, 1, 0, 0, 0)
        assert save(malformed, draft=bad) != 0 and not malformed.exists()
        assert save(root / "missing-parent" / "error.flac") != 0
        check_opening(root, render, cover)
        check_sweeping_pink_export(so, root, render, cover)
        check_field_recording_export(so, root, render, cover)
    print("Native FLAC: stereo 24-bit PCM, exact frames and PNG, UTF-8 title, "
          "final fade, cancellation cleanup and no overwrite verified.")


if __name__ == "__main__":
    main()
