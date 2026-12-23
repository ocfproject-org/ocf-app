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
whole_timeline_receipt = bind("ocf_take_whole_timeline_receipt", [ptr])
state = bind("ocf_state", [ptr])
timeline_elapsed = bind("ocf_timeline_elapsed", [ptr], real)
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
class Window(c.Structure):
    _fields_ = [("start", c.c_uint64), ("end", c.c_uint64)]

effects = bind("ocf_play_timeline_effects_v5", [ptr, c.POINTER(Block), c.c_uint32,
    real, real, ptr, c.c_uint32, c.POINTER(Window), c.c_uint32, c.c_uint64, c.c_uint32])
Progress = c.CFUNCTYPE(integer, c.c_uint64, c.c_uint64, ptr)
render = bind("ocf_render_timeline_flac", [c.POINTER(Block), c.c_uint32,
    ptr, c.c_uint32, c.c_uint64, c.c_uint64, ptr, text, text, text,
    c.c_uint32, Progress, ptr])
render_effects = bind("ocf_render_timeline_flac_v5", [c.POINTER(Block), c.c_uint32,
    ptr, c.c_uint32, c.c_uint64, c.c_uint64, c.POINTER(Window), c.c_uint32,
    text, text, text, c.c_uint32, Progress, ptr, c.c_uint64, c.c_uint32])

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


def measure(start, volume, wait_for_receipt, timeline_seconds=None, windows=(),
            expires=True, captured=None, warm_latency_ms=None):
    first = new()
    assert first
    with tempfile.TemporaryFile() as capture:
        process = subprocess.Popen(
            ["parec", "--server="+os.environ["PULSE_SERVER"], "--device="+sink+".monitor",
             "--raw", "--rate=48000",
             "--channels=2", "--format=float32le", "--latency-msec=20"],
            stdout=capture, stderr=subprocess.DEVNULL,
        )
        warm = None
        try:
            if captured is not None:
                # A silent, separate 48k Pulse stream keeps the monitor
                # active before OCF starts. No reference energy is added.
                warm_arguments = ["pacat", "--playback", "--server="+os.environ["PULSE_SERVER"],
                                  "--device="+sink, "--raw", "--rate=48000", "--channels=2",
                                  "--format=s16le"]
                if warm_latency_ms is not None:
                    warm_arguments.append("--latency-msec="+str(warm_latency_ms))
                warm = subprocess.Popen(warm_arguments + ["/dev/zero"], stderr=subprocess.DEVNULL)
                deadline = time.monotonic() + 4
                while os.fstat(capture.fileno()).st_size < 48000 * 8 // 4:
                    assert warm.poll() is None and process.poll() is None
                    assert time.monotonic() < deadline, "No monitor pre-roll"
                    time.sleep(.02)
            else:
                time.sleep(.4)
            master(first, volume)
            assert start(first) == 0
            time.sleep(.2)
            linked = subprocess.check_output(["pactl", "list", "short", "sink-inputs"])
            assert len(linked.splitlines()) >= (2 if warm else 1), "OCF engine did not reach the isolated sink"
            if captured is not None:
                for command in (("sinks",), ("sink-inputs",)):
                    report = subprocess.check_output(["pactl", "list", *command], text=True)
                    print("Pulse timing", command[0], "warm request", warm_latency_ms, [line.strip() for line in report.splitlines()
                          if any(key in line for key in ("Latency:", "Sample Specification:", "Sink Input #", "application.name ="))], flush=True)
            if timeline_seconds is None:
                time.sleep(2.2)
            else:
                # Watch the real consumed-frame counter *before* the
                # engine's terminal-device reaper clears it on expiry.
                # PCM capture below independently proves the timed ending.
                deadline = time.monotonic() + 8
                last_playing = 0.
                while True:
                    elapsed = timeline_elapsed(first)
                    current = state(first)
                    if current == 1 and elapsed >= 0:
                        last_playing = max(last_playing, elapsed)
                    if expires and current == 3:
                        assert last_playing >= timeline_seconds - .25, (current, elapsed, last_playing)
                        assert elapsed == -1 or elapsed >= timeline_seconds - 1 / 48000, (current, elapsed)
                        break
                    assert current == 1, (current, elapsed, timeline_seconds)
                    if not expires and elapsed >= timeline_seconds - 1 / 48000:
                        break
                    assert time.monotonic() < deadline, (current, elapsed, timeline_seconds)
                    time.sleep(.01)
                assert whole_timeline_receipt(first) == 0, "A timed cutoff/prefix is not a natural EOF"
                print(f"Timeline live counter {last_playing:.5f}s; final state {current}, elapsed {elapsed:.5f}s", flush=True)
                time.sleep(.5)
            assert state(first) != 4, (state(first), timeline_elapsed(first))
            assert process.poll() is None
            token = receipt(first)
            if wait_for_receipt:
                deadline = time.monotonic() + 4
                while not token and time.monotonic() < deadline:
                    time.sleep(.05)
                    token = receipt(first)
        finally:
            stop(first)
            stopped_receipt = whole_timeline_receipt(first) if timeline_seconds is not None else 0
            free(first)
            process.terminate()
            process.wait(timeout=3)
            if warm is not None:
                warm.terminate()
                warm.wait(timeout=3)
            assert stopped_receipt == 0, 'Explicit stop must not earn whole-timeline credit'
        capture.seek(0)
        data = capture.read()
    samples = array.array("f")
    samples.frombytes(data[:len(data) // 8 * 8])
    assert len(samples) >= 4800, len(samples)
    if windows:
        # Locate the first actual tone, not parecord's leading silence.
        # A sub-10ms startup taper cannot shift these interior windows
        # across a block or voice boundary.
        onset = next(i for i in range(len(samples)//2)
                     if max(abs(samples[2*i]), abs(samples[2*i+1])) > .001)
        for first_frame, last_frame, expected, source_peaks in windows:
            assert onset + last_frame <= len(samples)//2
            actual = tuple(max(abs(samples[2*i+ch])
                               for i in range(onset+first_frame, onset+last_frame))
                           for ch in (0, 1))
            assert all(abs(a - b * expected) < .002
                       for a, b in zip(actual, source_peaks)), ("live timeline window", first_frame, actual, expected)
            print(f"Live window {first_frame}:{last_frame}: stereo peaks {actual}; gain {expected:.5f}", flush=True)
    if captured is not None:
        captured.extend(samples)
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
    # Overlapping and hard-end crossfades must not reserve two full
    # unity beds: their envelopes are complementary.
    unity_join = (Block * 2)(Block(source, 48000, None, 0, 1, 1),
                             Block(source, 2*48000, None, 0, 1, 1))
    unity_early = (Block * 2)(Block(source, 36000, None, 0, 0, 1),
                              Block(source, 2*48000, None, 0, 1, 1))
    # Independently decode both windows before measuring the live path.
    # The early bed is .8/1.3 and the later coherent bed + voice is 1;
    # comparing only the session maximum could conceal an incorrect join.
    joined_render = export_and_check(joined, folder, "joined-timeline", decoded,
                                     (.8 / 1.3, 1), (76800, 81600))
    print(f"Joined timeline: offline window gains verified, peaks {joined_render}", flush=True)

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
        ("timeline joined beds and later voice", lambda e: timeline(e, joined, 2, 2, 0), 1, 1, 0),
        ("two unity beds overlap", lambda e: timeline(e, unity_join, 2, 2, 0), 1, 1, 0),
        ("two unity beds early join", lambda e: timeline(e, unity_early, 2, 2, 0), 1, 1, 0),
        ("timeline two layers at .4 master", lambda e: timeline(e, layered_timeline, 1, 2, 0), .4, .4, 0),
    ]
    measured = {}
    for label, play, knob, expected, expected_token in runs:
        is_timeline = label.startswith("timeline") or "unity beds" in label
        windows = ((4800, 9600, .8/1.3, decoded), (76800, 81600, 1, decoded)) if label == "timeline joined beds and later voice" else ()
        peaks, token = measure(play, knob, expected_token != 0,
                               timeline_seconds=2 if is_timeline else None, windows=windows)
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

    assert all(abs(a - b) < .002 for a, b in zip(measured["timeline joined beds and later voice"], joined_render))
    print("Joined timeline: same constant gain across bed transition and later voice; live/export peaks match")

    for label, blocks in [("two unity beds overlap", unity_join),
                          ("two unity beds early join", unity_early)]:
        rendered = export_and_check(blocks, folder, label.replace(" ", "-"),
                                    decoded, (1, 1), (57600, 62400))
        assert all(abs(a - b) < .002 for a, b in zip(measured[label], rendered)), (label, rendered)
        print(f"{label}: unity sustained on both sides of join; live/FLAC matched")

    # Real app v5 path: a C1 window, optional white noise, transition chime,
    # complementary beds and timer fade can coincide. The shared bound
    # must keep both ears <= unity without signal-dependent normalization.
    window = Window(9600, 86400)
    flags = 1 | (1 << 4)
    effect_capture = array.array('f')
    live, token = measure(lambda e: effects(e, unity_join, 2, 2, .25,
                                 None, 0, c.byref(window), 1, 0, flags), 1, False, timeline_seconds=2, captured=effect_capture)
    assert token == 0
    effect_path = Path(folder) / "effect-timeline.flac"
    assert render_effects(unity_join, 2, None, 0, 96000, 12000, c.byref(window), 1,
                         os.fsencode(effect_path), b"Effect gain fixture", cover,
                         len(cover), Progress(lambda *_: 1), None, 0, flags) == 0
    pcm = subprocess.check_output(["flac", "-d", "--silent", "-c",
                                   "--force-raw-format", "--endian=little",
                                   "--sign=signed", str(effect_path)])
    assert len(pcm) == 96000 * 6
    rendered = tuple(max(abs(int.from_bytes(pcm[i:i+3], "little", signed=True) / 8388608)
                         for i in range(ch*3, len(pcm), 6)) for ch in (0, 1))
    assert all(0 < a <= 1 and 0 < b <= 1 and abs(a-b) < .002
               for a, b in zip(live, rendered)), (live, rendered)
    final_peaks = tuple(max(abs(int.from_bytes(pcm[i:i+3], "little", signed=True) / 8388608)
                             for i in range(95040*6+ch*3, 96000*6, 6)) for ch in (0, 1))
    assert all(p < .09 for p in final_peaks), final_peaks
    # Locate the exact first session frame by matching deterministic
    # exported PCM to monitor PCM, not by guessing Pulse startup latency.
    decoded_effect = array.array('f', (int.from_bytes(pcm[i:i+3], 'little', signed=True) / 8388608
                                      for i in range(0, len(pcm), 3)))
    onset = next(i for i in range(len(effect_capture)//2)
                 if max(abs(effect_capture[2*i]), abs(effect_capture[2*i+1])) > .001)
    # The live engine deliberately ramps master from 0 to 1 over 20 ms
    # (engine.cpp rate/50); an offline export has immediate unity master.
    # Model this known envelope explicitly rather than treating it as an
    # unexplained difference or ignoring the beginning of the session.
    expected_live = array.array('f', (sample * min(1., (i//2+1)/960)
                                      for i, sample in enumerate(decoded_effect)))
    candidates = range(max(0, onset-960), onset+961)
    # Distinct windows include C1, pseudo-random background, transition
    # cue, and the fade. A single periodic prefix is ambiguous.
    probe = (*range(1920, 3000, 17), *range(21600, 23100, 17),
             *range(48000, 49500, 17), *range(86400, 87900, 17))
    aligned = min(candidates, key=lambda offset: sum(
        (effect_capture[2*(offset+i)+ch] - expected_live[2*i+ch])**2
        for i in probe for ch in (0, 1)))
    end = aligned + 96000
    assert end + 4800 <= len(effect_capture)//2, ('incomplete two-second capture/drain', aligned, len(effect_capture))
    # Compare every stereo sample across the full two seconds, including
    # the final fade. The same tolerance as the existing peak checks
    # admits only quantization/resampling noise, not missing PCM.
    errors = [abs(effect_capture[2*aligned+i] - sample)
              for i, sample in enumerate(expected_live)]
    error = max(errors)
    worst = max(range(len(errors)), key=errors.__getitem__)
    first_bad = next((i for i, value in enumerate(errors) if value >= .002), None)
    def detail(i):
        if i is None:
            return None
        return dict(frame=i//2, channel=i%2, seconds=(i//2)/48000,
                    live=effect_capture[2*aligned+i], expected=expected_live[i],
                    exported=decoded_effect[i], error=errors[i])
    print(f'PCM alignment: onset={onset}, aligned={aligned}, first_bad={detail(first_bad)}, worst={detail(worst)}', flush=True)
    # Diagnose local sample offsets without using them to pass the test.
    # An offset that changes between sections suggests timing/resampling;
    # an aligned but nonzero residual suggests an envelope or source issue.
    for name, start, finish in (
        ('master startup', 0, 960), ('pre-C1 steady', 960, 9600),
        ('C1 before join', 9600, 36000), ('join region', 36000, 60000),
        ('post-join', 60000, 84000), ('fade', 84000, 96000),
    ):
        section = range(2*start, 2*finish)
        local_max = max(errors[i] for i in section)
        local_rms = math.sqrt(sum(errors[i]**2 for i in section)/len(section))
        probe_section = range(start, finish, 17)
        def shift_rms(shift):
            return math.sqrt(sum(
                (effect_capture[2*(aligned+shift+i)+ch] - expected_live[2*i+ch])**2
                for i in probe_section for ch in (0, 1)
            ) / (2*len(probe_section)))
        shifts = range(-min(12, aligned), 13)
        best = min(shifts, key=shift_rms)
        print(f'PCM segment {name} [{start}:{finish}]: max={local_max:.6f}, '
              f'rms={local_rms:.6f}, probe shifted={best:+d}, '
              f'shifted RMS={shift_rms(best):.6f}', flush=True)
    # Compare the exact first frames against the known master ramp and
    # the unscaled export to distinguish startup-model errors from drift.
    print('PCM startup checkpoints:', [detail(2*i) for i in
           (0, 1, 20, 240, 480, 720, 959, 960, 1200)], flush=True)
    tail_peak = max(abs(sample) for sample in effect_capture[2*end:2*(end+4800)])
    # Independent 2-second reference uses precisely the modeled live PCM,
    # quantized to the fixture sink format. If it loses the same boundary
    # samples, the monitor or Pulse timing is implicated. A clean reference
    # instead localizes the loss to the engine/device stream lifecycle.
    if error >= .002 or tail_peak >= .002:
        reference_path = Path(folder) / "timed-reference.wav"
        with wave.open(str(reference_path), "wb") as out:
            out.setparams((2, 2, 48000, 0, "NONE", "not compressed"))
            out.writeframes(b"".join(struct.pack("<h", max(-32768, min(32767,
                round(sample*32768)))) for sample in expected_live))
        with tempfile.TemporaryFile() as captured:
            monitor = subprocess.Popen(
                ["parec", "--server="+os.environ["PULSE_SERVER"], "--device="+sink+".monitor",
                 "--raw", "--rate=48000", "--channels=2", "--format=float32le",
                 "--latency-msec=20"], stdout=captured, stderr=subprocess.DEVNULL)
            warm = subprocess.Popen(
                ["pacat", "--playback", "--server="+os.environ["PULSE_SERVER"],
                 "--device="+sink, "--raw", "--rate=48000", "--channels=2",
                 "--format=s16le", "/dev/zero"], stderr=subprocess.DEVNULL)
            try:
                deadline = time.monotonic()+4
                while os.fstat(captured.fileno()).st_size < 48000*8//4:
                    assert monitor.poll() is None and warm.poll() is None
                    assert time.monotonic() < deadline
                    time.sleep(.02)
                subprocess.run(["paplay", "--server="+os.environ["PULSE_SERVER"],
                                "--device="+sink, "--volume=65536", str(reference_path)],
                               check=True, timeout=8)
                time.sleep(.5)
            finally:
                for child in (warm, monitor):
                    child.terminate()
                    child.wait(timeout=3)
            captured.seek(0)
            data = captured.read()
        reference_capture = array.array("f")
        reference_capture.frombytes(data[:len(data)//8*8])
        ref_onset = next(i for i in range(len(reference_capture)//2)
                         if max(abs(reference_capture[2*i]), abs(reference_capture[2*i+1])) > .001)
        ref_aligned = min(range(max(0,ref_onset-960),ref_onset+961),
            key=lambda offset: sum((reference_capture[2*(offset+i)+ch]-expected_live[2*i+ch])**2
                                   for i in probe for ch in (0,1)))
        assert ref_aligned+96000+4800 <= len(reference_capture)//2
        ref_errors = [abs(reference_capture[2*ref_aligned+i]-sample)
                      for i,sample in enumerate(expected_live)]
        print(f"Timed paplay reference aligned={ref_aligned}, "
              f"first 960 max={max(ref_errors[:1920]):.6f}, "
              f"interior max={max(ref_errors[1920:168000]):.6f}, "
              f"fade max={max(ref_errors[168000:]):.6f}, "
              f"tail max={max(map(abs, reference_capture[2*(ref_aligned+96000):2*(ref_aligned+100800)])):.6f}",
              flush=True)
        def nonzero_bounds(samples, offset):
            indices = [i for i in range(96000)
                       if any(samples[2*(i+offset)+ch] != 0 for ch in (0,1))]
            return indices[0], indices[-1]
        print("Timed nonzero frame bounds: engine", nonzero_bounds(effect_capture, aligned),
              "paplay", nonzero_bounds(reference_capture, ref_aligned), flush=True)
        # The timed output terminates when the callback consumes all frames.
        # Repeat the genuine v5 path with a different sink latency request;
        # this can reveal period-dependent buffer loss. It is only a
        # diagnostic: the original full comparison remains the hard gate.
        def report_control(label, capture):
            control_onset = next(i for i in range(len(capture)//2)
                                 if max(abs(capture[2*i]), abs(capture[2*i+1])) > .001)
            offset = min(range(max(0, control_onset-960), control_onset+961),
                key=lambda o: sum((capture[2*(o+i)+ch]-expected_live[2*i+ch])**2
                                  for i in probe for ch in (0,1)))
            assert offset+96000+4800 <= len(capture)//2, (label, "short capture", offset, len(capture))
            residual = [abs(capture[2*offset+i]-sample)
                        for i, sample in enumerate(expected_live)]
            print(label, "alignment", offset, "nonzero bounds", nonzero_bounds(capture, offset),
                  "startup max", max(residual[:1920]), "interior max", max(residual[1920:168000]),
                  "fade max", max(residual[168000:]), "tail max",
                  max(map(abs, capture[2*(offset+96000):2*(offset+100800)])), flush=True)
        fast_capture = array.array("f")
        _, token = measure(lambda e: effects(e, unity_join, 2, 2, .25, None, 0,
                               c.byref(window), 1, 0, flags), 1, False, timeline_seconds=2,
                               captured=fast_capture, warm_latency_ms=5)
        assert token == 0
        report_control("Timed v5 low-latency warm control", fast_capture)

        # Independently route the same rendered PCM (before the live master
        # ramp) through the actual OCF file player, with a silent suffix.
        # This keeps the SAME two-second audible material and lets the
        # physical backend consume the ending before later logical expiry.
        # It deliberately does not pretend to be the v5 timeline timer.
        padded = Path(folder) / "timed-reference-with-silent-suffix.wav"
        with wave.open(str(padded), "wb") as out:
            out.setparams((2, 2, 48000, 0, "NONE", "not compressed"))
            out.writeframes(b"".join(struct.pack("<h", max(-32768, min(32767,
                round(sample*32768)))) for sample in decoded_effect) + bytes(9600*4))
        # Leave 100ms silence before the independent 2.1s timed cutoff.
        # Repeat avoids natural-file EOF credit; state/receipt must stay non-crediting.
        padded_capture = array.array("f")
        _, token = measure(lambda e: preview(e, os.fsencode(padded), 1, 2.1, 0),
                           1, False, captured=padded_capture)
        assert token == 0
        report_control("OCF file player with silent-suffix control", padded_capture)
    assert error < .002 and tail_peak < .002, ('timed PCM/FLAC mismatch', aligned, error, tail_peak)
    print(f'Complete 96000-frame live/FLAC match including live startup ramp and ending fade: max error {error:.6f}, post-expiry peak {tail_peak:.6f}', flush=True)
    print(f"v5 C1/noise/chime/timer fade: live peaks {live}, FLAC peaks {rendered}, ending {final_peaks}")

    # An authored sweep is a separate bounded stereo source. Exercise its
    # real v5 callback while the full 34-second envelope is rendered offline.
    class Sweep(c.Structure):
        _fields_ = [("path", text), ("start", c.c_uint64)]
    sweep_path = Path(folder) / "sweep.wav"
    with wave.open(str(wav), "rb") as inp:
        source_pcm = inp.readframes(inp.getnframes())
    with wave.open(str(sweep_path), "wb") as out:
        out.setparams((2, 2, 48000, 0, "NONE", "not compressed"))
        wanted = 34 * 48000 * 4
        out.writeframes((source_pcm * (wanted // len(source_pcm) + 1))[:wanted])
    sweep = Sweep(os.fsencode(sweep_path), 0)
    # The production API admits at most one sweep per transition, so
    # use two actual blocks with the sweep tied to the 30s boundary.
    sweep_block = (Block * 2)(Block(source, 30*48000, None, 0, 1, 1),
                              Block(source, 6*48000, None, 0, 1, 1))
    swept_live, token = measure(lambda e: effects(e, sweep_block, 2, 34, 0,
                                    c.byref(sweep), 1, None, 0, 0, 0), 1, False, timeline_seconds=2, expires=False)
    assert token == 0
    swept_path = Path(folder) / "sweep-timeline.flac"
    assert render_effects(sweep_block, 2, c.byref(sweep), 1, 34*48000, 0, None, 0,
                         os.fsencode(swept_path), b"Sweep gain fixture", cover,
                         len(cover), Progress(lambda *_: 1), None, 0, 0) == 0
    pcm = subprocess.check_output(["flac", "-d", "--silent", "-c",
                                   "--force-raw-format", "--endian=little",
                                   "--sign=signed", str(swept_path)])
    assert len(pcm) == 34 * 48000 * 6
    swept_render = tuple(max(abs(int.from_bytes(pcm[i:i+3], "little", signed=True) / 8388608)
                             for i in range(ch*3, 2*48000*6, 6)) for ch in (0, 1))
    assert all(0 < a <= 1 and 0 < b <= 1 and abs(a-b) < .002
               for a, b in zip(swept_live, swept_render)), (swept_live, swept_render)
    print(f"v5 authored sweep: live peaks {swept_live}, FLAC prefix peaks {swept_render}")
