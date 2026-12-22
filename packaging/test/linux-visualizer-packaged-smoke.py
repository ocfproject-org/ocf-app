#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Real packaged engine and production accessible source picker, synthetic data."""
import ctypes as C
import csv
import hashlib
import json
import math
import re
from pathlib import Path
import struct
import subprocess
import sys
import time
import wave

mode = sys.argv[1]
assert mode in {"native", "ui", "startup", "startup-diagnostic"}, mode
root, app, engine = map(Path, sys.argv[2:])
title = "Synthetic stereo acceptance"
rate = 48000
seconds = 90
media = root / "data/ocf-preview/media"
if mode in {"native", "startup", "startup-diagnostic"}:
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
elif mode == "ui":
    # Native witness ran in a separate process and must have exited cleanly.
    # Do not load a native audio library into the AT-SPI observer process.
    (audio,) = media.glob("*.wav")
    digest = hashlib.sha256(audio.read_bytes()).hexdigest()
    assert audio.stem == digest
    metadata = audio.with_suffix(".wav.json")
    assert json.loads(metadata.read_text()) == dict(
        sha256=digest, format="wav", title=title, role="completeRecording",
        seconds=seconds)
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


if mode == "native":
    native_analysis()
    assert hashlib.sha256(audio.read_bytes()).hexdigest() == digest
    assert metadata.read_bytes() == original_metadata
    sys.exit(0)

import pyatspi
from gi.repository import GLib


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
    fallback = None
    for node, names in elements():
        try:
            if caption not in names or not node.getState().contains(pyatspi.STATE_SHOWING):
                continue
            # As in the established installed-admission observer, prefer an
            # exact leading label over text merged into an accessibility group.
            if names[0] == caption:
                return node
            if fallback is None:
                fallback = node
        except (LookupError, AttributeError, RuntimeError, GLib.Error):
            continue
    return fallback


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


def screenshot_text():
    """Read the real visible X11 pixels, independent of AT-SPI geometry."""
    shot = root / "current-screen.png"
    subprocess.run(["scrot", "-z", "-o", str(shot)], check=True, timeout=8)
    # A missing OCR label is not proof of an empty framebuffer. Record
    # actual pixel distribution, which is independent of OCR and AT-SPI.
    from PIL import Image
    with Image.open(shot) as screen:
        pixels = screen.convert("RGB")
        print(f"Screen pixels: size={pixels.size}; "
              f"extrema={pixels.getextrema()}; "
              f"distinct colors={len(pixels.getcolors(pixels.width * pixels.height))}",
              flush=True)
    result = subprocess.check_output(
        ["tesseract", str(shot), "stdout", "--psm", "11", "tsv"],
        text=True, stderr=subprocess.DEVNULL, timeout=10)
    lines = {}
    for row in csv.DictReader(result.splitlines(), delimiter="\t"):
        if row["level"] != "5" or not row["text"].strip():
            continue
        key = (row["page_num"], row["block_num"], row["par_num"], row["line_num"])
        lines.setdefault(key, []).append(row)
    return list(lines.values())


def visible_text_geometry(caption):
    # Only fall back when the semantic target is already present and
    # sensitive but no action is available and its geometry is unusable.
    # Never guess coordinates or repeat an action whose outcome is unknown.
    # Match the entire visible line; ambiguity is a failure, not a click.
    def normalize(value):
        return re.findall(r"\w+", value.casefold())

    lines = screenshot_text()
    wanted = normalize(caption)
    candidates = [line for line in lines
                  if normalize(" ".join(row["text"] for row in line)) == wanted]
    if len(candidates) != 1:
        print("Visible screenshot OCR:", [" ".join(row["text"] for row in line)
                                           for line in lines], flush=True)
        raise AssertionError(f"Expected one visible line for {caption!r}; found {len(candidates)}")
    line = candidates[0]
    left = min(int(row["left"]) for row in line)
    top = min(int(row["top"]) for row in line)
    right = max(int(row["left"]) + int(row["width"]) for row in line)
    bottom = max(int(row["top"]) + int(row["height"]) for row in line)
    assert right > left and bottom > top
    print(f"Visible screenshot confirms {caption!r}: {left},{top},{right},{bottom}",
          flush=True)
    return left + (right - left) // 2, top + (bottom - top) // 2


geometry_unavailable = False


def click(caption):
    global geometry_unavailable
    print(f"Requesting accessible control: {caption}", flush=True)
    node = until(lambda: sensitive_node(caption))
    try:
        actions = node.queryAction()
        names = [actions.getName(i).lower() for i in range(actions.nActions)]
        index = next((i for i, name in enumerate(names)
                      if name in {"click", "activate", "press", "tap"}), None)
        print(f"Accessible role={node.getRoleName()!r}; actions={names!r}", flush=True)
    except (NotImplementedError, GLib.Error) as error:
        print(f"No readable accessibility action for {caption!r}: {error}", flush=True)
        index = None
    if index is not None and actions.doAction(index):
        print(f"Accessibility action accepted: {caption}", flush=True)
        return

    # A missing geometry reply is not evidence of a render freeze. Use
    # the actual visible text on the X11 root as an independent witness
    # before exactly one native click; subsequent route assertions remain.
    try:
        if geometry_unavailable:
            # One real timeout is sufficient evidence to stop issuing that
            # unavailable observer method. Continue using the visible UI.
            x, y = visible_text_geometry(caption)
        else:
            current = sensitive_node(caption)
            assert current is not None, caption
            box = current.queryComponent().getExtents(pyatspi.DESKTOP_COORDS)
            if box.width > 0 and box.height > 0 and box.x >= 0 and box.y >= 0:
                x, y = box.x + box.width // 2, box.y + box.height // 2
            else:
                x, y = visible_text_geometry(caption)
    except (NotImplementedError, GLib.Error) as error:
        print(f"Accessibility geometry unavailable for {caption!r}: {error}", flush=True)
        geometry_unavailable = True
        x, y = visible_text_geometry(caption)
    print(f"Native click: {caption} at {x},{y}", flush=True)
    subprocess.run(["xdotool", "mousemove", str(x), str(y), "click", "1"], check=True)


def stop_process(process):
    process.terminate()
    try:
        process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait(timeout=5)


def focus_window():
    # Xvfb has no window manager. Raise and focus the one real mapped
    # application window (no pointer action) before inspecting it. A visible
    # X window is not sufficient proof of Flutter content.
    def mapped():
        found = subprocess.run(["xdotool", "search", "--onlyvisible",
                                "--name", "^OCF Preview$"],
                               text=True, capture_output=True, timeout=5)
        windows = found.stdout.splitlines()
        assert len(windows) <= 1, windows
        return windows[0] if windows else None

    window = until(mapped)
    subprocess.run(["xdotool", "windowraise", window], check=True, timeout=5)
    subprocess.run(["xdotool", "windowfocus", "--sync", window], check=True, timeout=5)
    subprocess.run(["xwininfo", "-id", window], check=True, timeout=5)


with (root / "app.log").open("wb") as log:
    launch_flag = "--enable-software-rendering" if mode == "startup-diagnostic" else "--safe-graphics"
    process = subprocess.Popen([str(app), launch_flag],
                               stdout=log, stderr=subprocess.STDOUT)
    try:
        focus_window()
        find("Listen")
        print("Initial visible OCR:", [" ".join(row["text"] for row in line)
                                       for line in screenshot_text()], flush=True)
        click("Quick Play")
        find("Audio file")
        if mode != "ui":
            # The unmeasured renderer is a same-source control, not a
            # replacement for the measured package's full acceptance route.
            print(f"{mode}: packaged renderer reached actual Quick Play.", flush=True)
            sys.exit(0)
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
    except Exception:
        print(f"Packaged app PID {process.pid}; exit status {process.poll()}", flush=True)
        try:
            print("Failure screenshot OCR:", [" ".join(row["text"] for row in line)
                                               for line in screenshot_text()], flush=True)
        except (OSError, subprocess.SubprocessError):
            print("Could not inspect failure screenshot.", flush=True)
        for diag in sorted(root.glob("state/ocf-preview/diagnostics/*")):
            if diag.is_file():
                print(f"Packaged stall/diagnostic log {diag.name}:",
                      diag.read_text(errors="replace")[-12000:], flush=True)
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
