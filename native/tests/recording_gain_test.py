# SPDX-License-Identifier: Apache-2.0
"""Compare stereo peaks at the production engine output on an isolated Pulse sink."""
import array
import ctypes as c
import math
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import time
import wave

engine_path = Path(sys.argv[1]).resolve()
if not os.environ.get("PULSE_SERVER", "").startswith("unix:/tmp/ocf-"):
    raise SystemExit("Run only with a disposable OCF PulseAudio server.")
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

def measure(start, volume, wait_for_receipt):
    first = new()
    assert first
    with tempfile.TemporaryFile() as capture:
        process = subprocess.Popen(
            ["parec", "--server="+os.environ["PULSE_SERVER"], "--device=ocf_test.monitor",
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
            time.sleep(1.5)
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
    assert len(samples) >= 24000, len(samples)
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
    subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-i", str(wav), str(flac)],
                   check=True)
    source = os.fsencode(flac)
    decoded = (round(32767 * .95) / 32768, round(32767 * .29) / 32768)
    runs = [
        ("original", lambda e: practice(e, source, 73), 1, 1, 73),
        ("imported loop", lambda e: recording(e, source, 1, 0, 0), .4, .4, 0),
        ("imported mute", lambda e: recording(e, source, 0, 0, 0), 0, 0, 0),
        ("tool preview", lambda e: preview(e, source, 0, 0, 0), 1, .225 * .85, 0),
    ]
    for label, play, knob, expected, expected_token in runs:
        peaks, token = measure(play, knob, expected_token != 0)
        assert all(abs(actual - source_peak * expected) < .002
                   for actual, source_peak in zip(peaks, decoded)), (label, peaks, decoded, expected)
        assert token == expected_token, (label, token)
        print(f"{label}: stereo peaks {peaks[0]:.5f}, {peaks[1]:.5f}; gain {expected:g}; receipt {token}")
