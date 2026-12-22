#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Real packaged engine and production accessible source picker, synthetic data."""
import ctypes as C
import hashlib
import json
import math
from pathlib import Path
import struct
import subprocess
import sys
import time
import wave

import pyatspi
from gi.repository import GLib

root, app, engine = map(Path, sys.argv[1:])
title = "Synthetic stereo acceptance"
rate = 48000
seconds = 90
media = root / "data/ocf-preview/media"
media.mkdir(parents=True)
temporary = root / "stereo.wav"
with wave.open(str(temporary), "wb") as wav:
    wav.setparams((2, 2, rate, 0, "NONE", "not compressed"))
    for second in range(seconds):
        wav.writeframes(b"".join(struct.pack(
            "<hh", round(16000 * math.sin(math.tau * 201 * i / rate)),
            round(8000 * math.sin(math.tau * 205 * i / rate)))
            for i in range(second * rate, (second + 1) * rate)))
digest = hashlib.sha256(temporary.read_bytes()).hexdigest()
audio = media / (digest + ".wav")
temporary.rename(audio)
metadata = audio.with_suffix(".wav.json")
metadata.write_text(json.dumps(dict(sha256=digest, format="wav", title=title,
                                    role="completeRecording", seconds=seconds)))
original_metadata = metadata.read_bytes()


class Spectrum(C.Structure):
    _fields_ = [
        ("first_frame", C.c_uint64),
        ("sample_rate", C.c_uint32),
        ("pair_count", C.c_uint32),
        ("modulation_count", C.c_uint32),
        ("ambiguous", C.c_uint32),
        ("left_hz", C.c_double * 24),
        ("right_hz", C.c_double * 24),
        ("modulation_channel", C.c_uint32 * 2),
        ("modulation_carrier_hz", C.c_double * 2),
        ("modulation_rate_hz", C.c_double * 2),
        ("modulation_depth", C.c_double * 2),
    ]


def until(predicate, timeout=30):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        result = predicate()
        if result:
            return result
        time.sleep(.2)
    raise AssertionError(f"Timed out: {predicate}")


def native_analysis():
    lib = C.CDLL(str(engine))

    def bind(name, result, *arguments):
        fn = getattr(lib, name)
        fn.argtypes = list(arguments)
        fn.restype = result
        return fn

    ptr = C.c_void_p
    new = bind("ocf_engine_new", ptr)
    free = bind("ocf_engine_free", None, ptr)
    play = bind("ocf_play_recording", C.c_int, ptr, C.c_char_p, C.c_int,
                C.c_double, C.c_double)
    master = bind("ocf_master", None, ptr, C.c_float)
    state = bind("ocf_state", C.c_int, ptr)
    elapsed = bind("ocf_track_elapsed", C.c_double, ptr)
    enable = bind("ocf_labs_analysis_enable", C.c_int, ptr, C.c_int)
    spectrum = bind("ocf_labs_analysis_spectrum", C.c_int, ptr, C.POINTER(Spectrum))
    stop = bind("ocf_stop", C.c_int, ptr)
    handle = new()
    assert handle
    result = Spectrum()
    try:
        master(handle, 1.0)
        assert play(handle, bytes(audio), 0, 0, 0) == 0
        until(lambda: elapsed(handle) > .15)
        assert spectrum(handle, C.byref(result)) == 0
        assert enable(handle, 1) == 0
        assert spectrum(handle, C.byref(result)) == 0
        until(lambda: spectrum(handle, C.byref(result)) == 1, timeout=15)
        assert result.sample_rate == rate and result.pair_count == 1
        assert not result.ambiguous and result.modulation_count == 0
        assert abs(result.left_hz[0] - 201) < .075, result.left_hz[0]
        assert abs(result.right_hz[0] - 205) < .075, result.right_hz[0]
        assert enable(handle, 0) == 0 and spectrum(handle, C.byref(result)) == 0
        assert state(handle) == 1 and elapsed(handle) > 4
        previous = elapsed(handle)
        until(lambda: elapsed(handle) > previous + .2)
        assert stop(handle) == 0
        print("Packaged native engine measured synthetic 201/205 Hz stereo; "
              "analysis opt-in/off did not stop the isolated playback clock.", flush=True)
    finally:
        free(handle)


def elements():
    queue = [pyatspi.Registry.getDesktop(0)]
    for _ in range(1000):
        if not queue:
            break
        node = queue.pop()
        try:
            yield node, (node.name or "").splitlines()
            queue.extend(reversed([node.getChildAtIndex(i)
                                   for i in range(node.childCount)]))
        except (LookupError, AttributeError, RuntimeError, GLib.Error):
            continue


def locate(caption):
    for node, names in elements():
        try:
            if caption in names and node.getState().contains(pyatspi.STATE_SHOWING):
                return node
        except (LookupError, AttributeError, RuntimeError, GLib.Error):
            continue
    return None


def find(caption):
    try:
        return until(lambda: locate(caption))
    except AssertionError as exc:
        print("Visible accessibility tree:", [names for _, names in elements() if names])
        raise AssertionError(caption) from exc


def sensitive_node(caption):
    # Flutter can rebuild its semantics while loading. Never retain a stale
    # accessible proxy across readiness polls.
    node = locate(caption)
    try:
        if node is not None and node.getState().contains(pyatspi.STATE_SENSITIVE):
            return node
    except GLib.Error as error:
        print(f"Accessibility state for {caption!r}: {error}", flush=True)
    return None


def click(caption):
    print(f"Requesting accessible control: {caption}", flush=True)
    node = until(lambda: sensitive_node(caption))
    try:
        actions = node.queryAction()
        index = next((i for i in range(actions.nActions)
                      if actions.getName(i).lower() in
                      {"click", "activate", "press", "tap"}), None)
    except (NotImplementedError, GLib.Error) as error:
        print(f"No readable accessibility action for {caption!r}: {error}", flush=True)
        index = None
    # Do not retry an action whose outcome is unknown. Only retry the
    # read-only geometry lookup before issuing exactly one native click.
    if index is not None and actions.doAction(index):
        print(f"Accessibility action accepted: {caption}", flush=True)
        return

    def current_geometry():
        current = sensitive_node(caption)
        if current is None:
            return None
        try:
            bounds = current.queryComponent().getExtents(pyatspi.DESKTOP_COORDS)
        except GLib.Error as error:
            print(f"Accessibility geometry for {caption!r}: {error}", flush=True)
            return None
        if bounds.width > 0 and bounds.height > 0 and bounds.x >= 0 and bounds.y >= 0:
            return bounds
        return None

    box = until(current_geometry, timeout=30)
    print(f"Native click: {caption} at {box.x},{box.y} "
          f"({box.width}x{box.height})", flush=True)
    subprocess.run(["xdotool", "mousemove", str(box.x + box.width // 2),
                    str(box.y + box.height // 2), "click", "1"], check=True)


def stop_process(process):
    process.terminate()
    try:
        process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait(timeout=5)


native_analysis()
with (root / "app.log").open("wb") as log:
    process = subprocess.Popen([str(app), "--safe-graphics"],
                               stdout=log, stderr=subprocess.STDOUT)
    try:
        find("Listen")
        click("Quick Play")
        click("Audio file")
        click("Choose from Library")
        click(title)
        click("Start playback")
        find("Pause")
        find("Visualizer")
        click("Visualizer")
        find("Original visuals can flash rapidly")
        click("Not now")
        find("Visualizer")
        assert locate("Visual source") is None
        click("Visualizer")
        find("Original visuals can flash rapidly")
        click("Start visuals")
        click("Visual source")
        for caption in (
            "Audio (default)",
            "Independent signal (silent, not Focus-linked)",
            "Focus profile reference (slow, not phase-synced)",
            "Measured stereo (experimental)",
            "Smooth flow (silent)",
        ):
            find(caption)
        click("Smooth flow (silent)")
        find("Smooth flow (silent)")
        click("Visual source")
        click("Audio (default)")
        find("Pause")
        assert subprocess.check_output(["pactl", "list", "short", "sink-inputs"],
                                       text=True).strip()
        click("Close Eyes Open")
        find("Visualizer")
        find("Pause")
        click("Stop")
        print("Packaged Linux renderer exposes all five source choices only after "
              "consent; returning to Audio and closing leaves playback available.",
              flush=True)
    except BaseException:
        print(f"Packaged app PID {process.pid}; exit status {process.poll()}", flush=True)
        # Distinguish a missing or hung X11 window from an inaccessible
        # semantics node without sending a second native action.
        for command in (["xwininfo", "-root", "-tree"],
                        ["ps", "-L", "-p", str(process.pid),
                         "-o", "pid,tid,stat,wchan:32,comm"]):
            try:
                subprocess.run(command, timeout=5, check=False)
            except subprocess.TimeoutExpired:
                print(f"Diagnostic timed out: {command}", flush=True)
        raise
    finally:
        stop_process(process)
assert hashlib.sha256(audio.read_bytes()).hexdigest() == digest
assert metadata.read_bytes() == original_metadata
print("Synthetic Library WAV and metadata unchanged. No physical playback claimed.", flush=True)
