#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Real packaged engine and production accessible source picker, synthetic data."""
import ctypes as C
import csv
import hashlib
import json
import math
import os
import re
import signal
from pathlib import Path
import struct
import subprocess
import sys
import time
import wave

mode = sys.argv[1]
debug_native = mode == "ui" and os.environ.get("OCF_VISUALIZER_DEBUG") == "1"
pack_online = mode == "ui" and os.environ.get("OCF_VISUALIZER_PACK_ONLINE") == "1"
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
    if os.environ.get("OCF_VISUALIZER_NO_MEASURED") != "1":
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


def action_index(node):
    try:
        action = node.queryAction()
        names = [action.getName(i).lower() for i in range(action.nActions)]
        return action, next((i for i, name in enumerate(names)
                             if name in {"click", "activate", "press", "tap"}), None)
    except (NotImplementedError, LookupError, RuntimeError, GLib.Error):
        return None, None


def field_action(caption):
    # A Flutter InputDecorator's visible label can be part of the combo
    # box accessible name or be a static descendant, not a sensitive node.
    # Resolve the exact known field label to its own actionable node,
    # or an immediate field ancestor; never select the first generic button.
    label = re.compile(r"^" + re.escape(caption) + r"(?:$|[.,:;]|\s+(?:button|collapsed|expanded|select)\b)")
    candidates = []
    for node, names in elements():
        if not any(label.match(name.strip()) for name in names):
            continue
        current = node
        for depth in range(3):
            if current is None:
                break
            try:
                role = current.getRoleName().lower()
                if depth and role not in {"combo box", "push button", "toggle button",
                                          "menu item", "radio button"}:
                    current = current.parent
                    continue
                if current.getState().contains(pyatspi.STATE_SHOWING):
                    action, index = action_index(current)
                    if index is not None:
                        if not any(current == item[0] for item in candidates):
                            candidates.append((current, action, index))
                        break
                current = current.parent
            except (LookupError, AttributeError, RuntimeError, GLib.Error):
                break
    assert len(candidates) <= 1, f"Ambiguous accessible field: {caption}"
    return candidates[0] if candidates else None


def report_accessibility_tree():
    # Synthetic test profile only. Include names/roles/state to show whether
    # a visible widget is exposed as a label, a control, or both.
    rows = []
    for node, names in elements():
        if not names or not any(names):
            continue
        try:
            state = node.getState()
            rows.append((names, node.getRoleName(),
                         state.contains(pyatspi.STATE_SHOWING),
                         state.contains(pyatspi.STATE_SENSITIVE),
                         state.contains(pyatspi.STATE_ENABLED)))
        except (LookupError, AttributeError, RuntimeError, GLib.Error):
            continue
    print("Accessibility tree (names, role, showing, sensitive, enabled):",
          rows[:150], flush=True)


window_id = None


def screenshot_text():
    """Read the real visible X11 pixels, independent of AT-SPI geometry."""
    shot = root / "current-screen.png"
    subprocess.run(["scrot", "-z", "-o", str(shot)], check=True, timeout=8)
    # A missing OCR label is not proof of an empty framebuffer. Record
    # actual pixel distribution, which is independent of OCR and AT-SPI.
    from PIL import Image
    left, top, scale = 0, 0, 1
    ocr_shot = root / "current-ocr.png"
    with Image.open(shot) as screen:
        pixels = screen.convert("RGB")
        print(f"Screen pixels: size={pixels.size}; "
              f"extrema={pixels.getextrema()}; "
              f"distinct colors={len(pixels.getcolors(pixels.width * pixels.height))}",
              flush=True)
        if window_id is not None:
            geometry = subprocess.check_output(
                ["xdotool", "getwindowgeometry", "--shell", window_id],
                text=True, timeout=5)
            values = dict(row.split("=", 1) for row in geometry.splitlines()
                          if "=" in row)
            left, top, width, height = (int(values[key]) for key in
                                         ("X", "Y", "WIDTH", "HEIGHT"))
            assert 0 <= left < left + width <= pixels.width
            assert 0 <= top < top + height <= pixels.height
            pixels = pixels.crop((left, top, left + width, top + height))
            scale = 2
            pixels = pixels.resize((width * scale, height * scale),
                                   Image.Resampling.LANCZOS)
        pixels.save(ocr_shot)
    result = subprocess.check_output(
        ["tesseract", str(ocr_shot), "stdout", "--psm", "11", "tsv"],
        text=True, stderr=subprocess.DEVNULL, timeout=15)
    lines = {}
    for row in csv.DictReader(result.splitlines(), delimiter="\t"):
        if row["level"] != "5" or not row["text"].strip():
            continue
        key = (row["page_num"], row["block_num"], row["par_num"], row["line_num"])
        # Convert OCR coordinates from the actual cropped/upscaled window
        # back to X11 root coordinates, preserving the observed box.
        row["left"] = str(left + int(row["left"]) // scale)
        row["top"] = str(top + int(row["top"]) // scale)
        row["width"] = str(max(1, int(row["width"]) // scale))
        row["height"] = str(max(1, int(row["height"]) // scale))
        lines.setdefault(key, []).append(row)
    return list(lines.values())


def visible_text_geometry(caption):
    # Only use this when no semantic action has occurred: an identified
    # control has unusable geometry or the exact field label is not exposed
    # as an actionable accessibility node. Never guess coordinates or
    # repeat an action whose outcome is unknown.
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


def click_field(caption):
    print(f"Requesting accessible field: {caption}", flush=True)
    try:
        node, action, index = until(lambda: field_action(caption), timeout=12)
    except AssertionError as error:
        if str(error).startswith("Ambiguous"):
            raise
        report_accessibility_tree()
        # An exact visible label inside the real mapped window is a valid
        # independent input witness. No action has been attempted yet.
        x, y = visible_text_geometry(caption)
        print(f"Native field click on exact visible label: {caption} at {x},{y}",
              flush=True)
        subprocess.run(["xdotool", "mousemove", str(x), str(y), "click", "1"],
                       check=True)
        return
    print(f"Accessible field: {node.name!r}; role={node.getRoleName()}", flush=True)
    assert action.doAction(index), f"Accessible field rejected tap: {caption}"


def exact_action(caption):
    # Flutter popup entries can expose a tap while AT-SPI reports neither
    # ENABLED nor SENSITIVE. An explicit action on a uniquely named showing
    # node is a real input mechanism; its resulting UI state is verified.
    candidates = []
    for node, names in elements():
        try:
            if caption not in names or not node.getState().contains(pyatspi.STATE_SHOWING):
                continue
            action, index = action_index(node)
            if index is not None and not any(node == item[0] for item in candidates):
                candidates.append((node, action, index))
        except (LookupError, AttributeError, RuntimeError, GLib.Error):
            continue
    assert len(candidates) <= 1, f"Ambiguous accessible action: {caption}"
    return candidates[0] if candidates else None


def select_library_item(caption):
    # The Quick Play source is null until onChanged receives a selection.
    # A title visible in the popup is not proof that it is already selected.
    menu = find("Popup menu")
    item = find(caption)
    parent = item
    for _ in range(12):
        if parent == menu:
            break
        parent = parent.parent
        assert parent is not None, "Library title was not inside the open popup"
    else:
        raise AssertionError("Library title was not inside the open popup")
    assert item.getState().contains(pyatspi.STATE_SHOWING)
    action, index = action_index(item)
    if index is not None:
        print(f"Selecting real popup item via accessibility: {caption}", flush=True)
        assert action.doAction(index), "Library popup item rejected its tap"
    else:
        # The item has been identified inside the open real popup. Use only
        # a unique visible exact text box, not guessed menu coordinates.
        x, y = visible_text_geometry(caption)
        print(f"Selecting visible popup item: {caption} at {x},{y}", flush=True)
        subprocess.run(["xdotool", "mousemove", str(x), str(y), "click", "1"],
                       check=True)
    until(lambda: locate("Popup menu") is None)
    if locate(caption) is None:
        visible_text_geometry(caption)
    print(f"Library popup closed and chosen source is visible: {caption}", flush=True)


def expose_quick_play_start():
    # Keep the application's normal window size. If the start button is below
    # the fold, scroll the known Quick Play ListView body with real wheel
    # events, not a guessed button click. Only the independently observed
    # accessible target will subsequently be activated.
    assert locate("Popup menu") is None
    find("Quick Play")
    geometry = subprocess.check_output(
        ["xdotool", "getwindowgeometry", "--shell", window_id],
        text=True, timeout=5)
    values = dict(row.split("=", 1) for row in geometry.splitlines()
                  if "=" in row)
    x = int(values["X"]) + int(values["WIDTH"]) // 2
    y = int(values["Y"]) + 3 * int(values["HEIGHT"]) // 4
    for _ in range(12):
        if locate("Start playback") is not None:
            return
        subprocess.run(["xdotool", "mousemove", str(x), str(y), "click", "5"],
                       check=True)
        time.sleep(.2)
    find("Start playback")


def expose_visualizer_control(caption):
    # The Now Playing panel is a real scrollable ListView. Keep the native
    # window size; expose a control only by scrolling and checking its
    # actual accessible label; never guess an icon's coordinates.
    assert locate("Popup menu") is None
    geometry = subprocess.check_output(
        ["xdotool", "getwindowgeometry", "--shell", window_id],
        text=True, timeout=5)
    values = dict(row.split("=", 1) for row in geometry.splitlines()
                  if "=" in row)
    x = int(values["X"]) + int(values["WIDTH"]) // 2
    y = int(values["Y"]) + 3 * int(values["HEIGHT"]) // 4
    for _ in range(8):
        if exact_action(caption) or sensitive_node(caption):
            return
        subprocess.run(["xdotool", "mousemove", str(x), str(y), "click", "5"],
                       check=True)
        time.sleep(.2)
    report_accessibility_tree()
    raise AssertionError(f"Visualizer control unavailable: {caption}")


def click(caption):
    global geometry_unavailable
    if caption == "Choose from Library":
        click_field(caption)
        return
    print(f"Requesting accessible control: {caption}", flush=True)
    def control():
        return exact_action(caption) or sensitive_node(caption)
    try:
        selected = until(control)
        if isinstance(selected, tuple):
            node, action, index = selected
            print(f"Accessible role={node.getRoleName()!r}; exact tap", flush=True)
            assert action.doAction(index), f"Accessible action rejected: {caption}"
            return
        node = selected
    except AssertionError:
        report_accessibility_tree()
        raise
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
    if debug_native:
        # The diagnostic debugger owns an isolated process group with the
        # disposable app. Never leave a stopped inferior or debugger behind.
        try:
            os.killpg(process.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            process.wait(timeout=5)
        return
    process.terminate()
    try:
        process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        process.kill()
        process.wait(timeout=5)


def focus_window():
    global window_id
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
    window_id = window
    subprocess.run(["xdotool", "windowraise", window], check=True, timeout=5)
    subprocess.run(["xdotool", "windowfocus", "--sync", window], check=True, timeout=5)
    subprocess.run(["xwininfo", "-id", window], check=True, timeout=5)


with (root / "app.log").open("wb") as log:
    launch_flag = "--enable-software-rendering" if mode == "startup-diagnostic" else "--safe-graphics"
    command = [str(app), launch_flag]
    if debug_native:
        # Run the exact packaged launcher (its own Mesa safe-graphics env)
        # under GDB. Continue every throw, including expected download errors,
        # and dump all native thread stacks on the actual fatal signal.
        # This is failure diagnosis only; it cannot turn the normal job green.
        commands = root / "native-diagnostic.gdb"
        commands.write_text("""set pagination off
set confirm off
set debuginfod enabled off
set disable-randomization off
set follow-fork-mode parent
set detach-on-fork on
set follow-exec-mode same
set breakpoint pending on
catch throw
commands
silent
printf "\\nOCF native C++ throw witness\\n"
bt 14
continue
end
handle SIGABRT stop print pass
run
printf "\\nOCF native termination witness\\n"
thread apply all bt 24
info sharedlibrary
quit
""")
        command = ["gdb", "-q", "-nx", "-batch", "-x", str(commands),
                   "--args", "/bin/sh", *command]
    process = subprocess.Popen(command, stdout=log, stderr=subprocess.STDOUT,
                               start_new_session=debug_native)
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
        select_library_item(title)
        expose_quick_play_start()
        click("Start playback")
        find("Pause")
        find(title)
        assert subprocess.check_output(["pactl", "list", "short", "sink-inputs"],
                                       text=True).strip()
        find("Visualizer")
        click("Visualizer")
        find("Original visuals can flash rapidly")
        click("Not now")
        find("Visualizer")
        assert locate("Visual source") is None
        click("Visualizer")
        find("Original visuals can flash rapidly")
        click("Start visuals")
        if not pack_online:
            # Deliberately unavailable network: the actual download worker
            # must report a recoverable failure and leave audio running.
            find("Retry MilkDrop setup")
            assert process.poll() is None, "Recoverable pack failure stopped the app"
            find("Pause")
            assert subprocess.check_output(["pactl", "list", "short", "sink-inputs"],
                                           text=True).strip()
            expose_visualizer_control("Close Eyes Open")
            click("Close Eyes Open")
            find("Visualizer")
            find("Pause")
            assert subprocess.check_output(["pactl", "list", "short", "sink-inputs"],
                                           text=True).strip()
            click("Stop")
            print("Unavailable preset download showed retry; closing kept real audio running.",
                  flush=True)
        else:
            pack = root / "data/ocf-preview/visualizer-pack"
            active = pack / ".milkdrop-active-v1"
            settings = pack / "visualizer-state"

            def accepted_original():
                # The product writes lastOriginal only after the native
                # renderer selected the original and read a successful frame.
                if not settings.is_file():
                    return None
                lines = settings.read_text().splitlines()
                return lines[0] if lines and lines[0] else None

            preset = until(accepted_original, timeout=105)
            presets = {entry.name for entry in (active / "Milkdrop-Original").iterdir()
                       if entry.is_file() and entry.suffix.lower() == ".milk"}
            textures = [entry for entry in (active / "textures").iterdir()
                        if entry.is_file()]
            assert len(presets) == 552 and len(textures) == 67
            assert preset in presets, preset
            find(preset)
            assert locate("Retry MilkDrop setup") is None
            assert locate("Getting MilkDrop presets ready…") is None
            find("Pause")
            assert subprocess.check_output(["pactl", "list", "short", "sink-inputs"],
                                           text=True).strip()
            print(f"Native accepted and read an Original frame: {preset}; "
                  f"{len(presets)} verified presets and {len(textures)} textures.", flush=True)
            expose_visualizer_control("Visual source")
            click("Visual source")
            for caption in (
                "Audio (default)",
                "Independent signal (silent, not Focus-linked)",
                "Focus profile reference (slow, not phase-synced)",
                "Measured stereo (experimental)",
                "Smooth flow (silent)",
            ):
                find(caption)
            click("Measured stereo (experimental)")

            def measured_candidate():
                pattern = re.compile(r"One candidate: left ([0-9.]+) Hz, "
                                     r"right ([0-9.]+) Hz, difference ([0-9.]+) Hz\.")
                for node, names in elements():
                    try:
                        if not node.getState().contains(pyatspi.STATE_SHOWING):
                            continue
                        for name in names:
                            match = pattern.search(name)
                            if match:
                                return tuple(map(float, match.groups()))
                    except (LookupError, AttributeError, RuntimeError, GLib.Error):
                        continue
                return None

            left_hz, right_hz, difference = until(measured_candidate, timeout=20)
            assert abs(left_hz - 201) < .1 and abs(right_hz - 205) < .1
            assert abs(difference - 4) < .2
            print(f"Actual player measured {left_hz:.2f}/{right_hz:.2f} Hz, "
                  f"difference {difference:.2f} Hz.", flush=True)
            expose_visualizer_control("Visual source")
            click("Visual source")
            click("Smooth flow (silent)")
            find("Smooth flow (silent)")
            expose_visualizer_control("Visual source")
            click("Visual source")
            click("Audio (default)")
            find("Pause")
            assert subprocess.check_output(["pactl", "list", "short", "sink-inputs"],
                                           text=True).strip()
            expose_visualizer_control("Close Eyes Open")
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
