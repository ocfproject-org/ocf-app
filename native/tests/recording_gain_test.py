# SPDX-License-Identifier: Apache-2.0
"""Compare stereo peaks at the production engine output on an isolated Pulse sink."""
import array
import ctypes as c
import math
import zlib
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import time
import wave

engine_path = Path(sys.argv[1]).resolve()
server = os.environ.get("PULSE_SERVER", "")
socket = Path(server.removeprefix("unix:"))
hosted_fixture = (
    os.environ.get("GITHUB_ACTIONS") == "true"
    and os.environ.get("RUNNER_ENVIRONMENT") == "github-hosted"
    and socket.parent.name.startswith("ocf-timeline-package.")
    and socket.parent.resolve().is_relative_to(Path(os.environ.get("RUNNER_TEMP", "/nonexistent")).resolve())
    and socket.is_socket()
)
if not server.startswith("unix:/tmp/ocf-") and not (server.startswith("unix:") and hosted_fixture):
    raise SystemExit("Run only with a disposable OCF PulseAudio server.")
sink = "ocf_fixture" if hosted_fixture else "ocf_test"
assert any(line.split()[1] == sink for line in
           subprocess.check_output(["pactl", "list", "short", "sinks"], text=True).splitlines())
engine = c.CDLL(str(engine_path))

def bind(name, arguments, result=c.c_int):
    fn = getattr(engine, name)
    fn.argtypes = arguments
    fn.restype = result
    return fn

ptr, text, integer, real = c.c_void_p, c.c_char_p, c.c_int, c.c_double
new = bind("ocf_engine_new", [], ptr)
free = bind("ocf_engine_free", [ptr], None)
stop = bind("ocf_stop", [ptr])
master = bind("ocf_master", [ptr, c.c_float], None)
recording = bind("ocf_play_recording", [ptr, text, integer, real, real])
preview = bind("ocf_play_file", [ptr, text, integer, real, real])
practice = bind("ocf_play_practice_file", [ptr, text, c.c_uint64])
receipt = bind("ocf_take_practice_receipt", [ptr], c.c_uint64)
excerpt = bind("ocf_play_file_excerpt", [ptr, text, real, real])

class Mix(c.Structure):
    _fields_ = [("files", text * 3), ("gains", c.c_float * 4),
                ("noise", integer), ("loop_mask", c.c_uint), ("stop", real),
                ("fade", real), ("speech_offset", real), ("speech_length", real),
                ("speech_gap", real), ("crossfade", real)]

class Voice(c.Structure):
    _fields_ = [("path", text), ("start", c.c_uint64), ("gain", c.c_float)]

class Block(c.Structure):
    _fields_ = [("bed", text), ("frames", c.c_uint64), ("voices", c.POINTER(Voice)),
                ("voice_count", c.c_uint32), ("repeat", c.c_uint32),
                ("gain", c.c_float), ("offset", c.c_uint64),
                ("window_start", c.c_uint64), ("original_frames", c.c_uint64)]

play_mix = bind("ocf_play_mix", [ptr, c.POINTER(Mix)])
timeline = bind("ocf_play_timeline_v2", [ptr, c.POINTER(Block), c.c_uint32, real, real])
Progress = c.CFUNCTYPE(integer, c.c_uint64, c.c_uint64, ptr)
render = bind("ocf_render_timeline_flac", [c.POINTER(Block), c.c_uint32,
    ptr, c.c_uint32, c.c_uint64, c.c_uint64, ptr, text, text, text,
    c.c_uint32, Progress, ptr])

def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

cover = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", 1, 1, 8, 6, 0, 0, 0))
         + chunk(b"IDAT", zlib.compress(b"\x00\x12\x34\x56\xff")) + chunk(b"IEND", b""))

def decoded_window(peaks, pcm, first, last, expected):
    for ch in (0, 1):
        samples = [int.from_bytes(pcm[i*6+ch*3:i*6+ch*3+3], "little", signed=True) / 8388608
                   for i in range(first, last)]
        actual = max(map(abs, samples))
        assert abs(actual - peaks[ch] * expected) < .002, (ch, first, actual, peaks, expected)

def export_and_check(blocks, folder, name, decoded, expected, second_window=(28800, 33600)):
    path = Path(folder) / (name + ".flac")
    assert render(blocks, len(blocks), None, 0, 2 * 48000, 0, None,
                  os.fsencode(path), b"Gain fixture", cover, len(cover),
                  Progress(lambda *_: 1), None) == 0
    pcm = subprocess.check_output(["flac", "-d", "--silent", "-c",
                                   "--force-raw-format", "--endian=little",
                                   "--sign=signed", str(path)])
    assert len(pcm) == 2 * 48000 * 6
    decoded_window(decoded, pcm, 4800, 9600, expected[0])
    decoded_window(decoded, pcm, *second_window, expected[1])
    return tuple(max(abs(int.from_bytes(pcm[i:i+3], "little", signed=True) / 8388608)
                     for i in range(ch*3, len(pcm), 6)) for ch in (0, 1))


def measure(start, volume, wait_for_receipt):
    first = new()
    assert first
    with tempfile.TemporaryFile() as capture:
        process = subprocess.Popen(
            ["parec", "--server="+os.environ["PULSE_SERVER"], "--device="+sink+".monitor",
             "--raw", "--rate=48000",
             "--channels=2", "--format=float32le", "--latency-msec=20"],
            stdout=capture, stderr=subprocess.DEVNULL,
        )
        try:
            time.sleep(.4)
            master(first, volume)
            assert start(first) == 0
            time.sleep(.2)
            linked = subprocess.check_output(["pactl", "list", "short", "sink-inputs"])
            assert linked.strip(), "OCF engine did not reach the isolated sink"
            time.sleep(2.2)
            assert process.poll() is None
            token = receipt(first)
            if wait_for_receipt:
                deadline = time.monotonic() + 4
                while not token and time.monotonic() < deadline:
                    time.sleep(.05)
                    token = receipt(first)
        finally:
            stop(first)
            free(first)
            process.terminate()
            process.wait(timeout=3)
        capture.seek(0)
        data = capture.read()
    samples = array.array("f")
    samples.frombytes(data[:len(data) // 8 * 8])
    assert len(samples) >= 4800, len(samples)
    return tuple(max(abs(v) for v in samples[ch::2]) for ch in (0, 1)), token

with tempfile.TemporaryDirectory(prefix="ocf-gain-fixture-") as folder:
    wav = Path(folder) / "stereo.wav"
    flac = Path(folder) / "stereo.flac"
    with wave.open(str(wav), "wb") as out:
        out.setparams((2, 2, 48000, 0, "NONE", "not compressed"))
        out.writeframes(b"".join(struct.pack(
            "<hh", round(32767 * .95 * math.sin(math.tau * 500 * i / 48000)),
            round(32767 * .29 * math.sin(math.tau * 800 * i / 48000)),
        ) for i in range(36000)))
    subprocess.run(["flac", "--silent", "-o", str(flac), str(wav)], check=True)
    source = os.fsencode(flac)
    decoded = (round(32767 * .95) / 32768, round(32767 * .29) / 32768)
    def mixing(gain_a, gain_b=0):
        return Mix((text * 3)(source, source if gain_b else None, None),
                   (c.c_float * 4)(gain_a, gain_b, 0, 0), -1,
                   3 if gain_b else 1, 0, 0, 0, 0, 0, 0)
    single = mixing(1)
    dual = mixing(.8, .7)
    quiet = mixing(.25, .2)
    pure_timeline = (Block * 1)(Block(source, 4*48000, None, 0, 1, 1))
    quiet_timeline = (Block * 1)(Block(source, 4*48000, None, 0, 1, .4))
    voice = Voice(source, 24000, .7)
    layered_timeline = (Block * 1)(Block(source, 4*48000, c.pointer(voice), 1, 1, .8))
    join_voice = Voice(source, 24000, .6)
    joined = (Block * 2)(Block(source, 48000, None, 0, 1, .8),
                         Block(source, 2*48000, c.pointer(join_voice), 1, 1, .7))
    runs = [
        ("original", lambda e: practice(e, source, 73), 1, 1, 73),
        ("imported loop", lambda e: recording(e, source, 1, 0, 0), .4, .4, 0),
        ("imported mute", lambda e: recording(e, source, 1, 0, 0), 0, 0, 0),
        ("tool preview", lambda e: preview(e, source, 1, 0, 0), 1, 1, 0),
        ("excerpt", lambda e: excerpt(e, source, .10, .65), 1, 1, 0),
        ("Quick Play no background", lambda e: play_mix(e, c.byref(single)), 1, 1, 0),
        ("Quick Play two layers", lambda e: play_mix(e, c.byref(dual)), 1, 1, 0),
        ("quiet two layers", lambda e: play_mix(e, c.byref(quiet)), 1, .45, 0),
        ("timeline one source", lambda e: timeline(e, pure_timeline, 1, 2, 0), 1, 1, 0),
        ("timeline chosen quiet layer", lambda e: timeline(e, quiet_timeline, 1, 2, 0), 1, .4, 0),
        ("timeline two layers", lambda e: timeline(e, layered_timeline, 1, 2, 0), 1, 1, 0),
        ("timeline joined beds and later voice", lambda e: timeline(e, joined, 2, 2, 0), 1, 1.3 / 1.5, 0),
        ("timeline two layers at .4 master", lambda e: timeline(e, layered_timeline, 1, 2, 0), .4, .4, 0),
    ]
    measured = {}
    for label, play, knob, expected, expected_token in runs:
        peaks, token = measure(play, knob, expected_token != 0)
        assert all(abs(actual - source_peak * expected) < .002
                   for actual, source_peak in zip(peaks, decoded)), (label, peaks, decoded, expected)
        assert token == expected_token, (label, token)
        measured[label] = peaks
        print(f"{label}: stereo peaks {peaks[0]:.5f}, {peaks[1]:.5f}; gain {expected:g}; receipt {token}")

    for label, blocks, expected in [
        ("timeline one source", pure_timeline, (1, 1)),
        ("timeline chosen quiet layer", quiet_timeline, (.4, .4)),
        ("timeline two layers", layered_timeline, (.8 / 1.5, 1)),
    ]:
        rendered = export_and_check(blocks, folder, label.replace(" ", "-"), decoded, expected)
        assert all(abs(a - b) < .002 for a, b in zip(measured[label], rendered)), (label, rendered)
        print(f"{label}: live/FLAC matched; constant source gain before overlap {expected[0]:.5f}")

    joined_render = export_and_check(joined, folder, "joined-timeline", decoded,
                                     (.8 / 1.5, 1.3 / 1.5), (76800, 81600))
    assert all(abs(a - b) < .002 for a, b in zip(measured["timeline joined beds and later voice"], joined_render))
    print("Joined timeline: same constant gain across bed transition and later voice; live/export peaks match")
