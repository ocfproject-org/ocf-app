#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Synthetic exact-package route. Runs only in the disposable hosted Xvfb."""
import array
import json
import math
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import time
import wave

import pyatspi
from gi.repository import GLib

root = Path(sys.argv[1])
mode = sys.argv[3] if len(sys.argv) > 3 else 'all'
assert mode in ('all', 'timeline', 'ambience', 'quick')
store = root / 'data/ocf-preview/session-timeline.json'
args = ['xdotool']
rate = 48000
title = 'Synthetic timeline acceptance'
labels = ['Silent preparation', 'Silent reflection']
blocks = [dict(title=label, loopBed=False, bedGain=.65, voices=[],
               fixedFrames=4 * rate, tailFrames=0) for label in labels]
recipe = dict(schemaVersion=9, title=title, blocks=blocks, limitFrames=0,
              background='white', transitionCue='chime')
export_dir = root / 'exports'


def elements():
    queue = [pyatspi.Registry.getDesktop(0)]
    for _ in range(1000):
        if not queue:
            break
        node = queue.pop()
        try:
            yield node, (node.name or '').splitlines()
            queue.extend(reversed([node.getChildAtIndex(i)
                                   for i in range(node.childCount)]))
        except (LookupError, AttributeError, RuntimeError, GLib.Error):
            continue

def until(predicate, seconds=30):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if result := predicate():
            return result
        time.sleep(.2)
    raise AssertionError([names for _, names in elements() if names])

def find(caption):
    return until(lambda: next((node for node, names in elements()
                              if caption in names), None))

def visible_matches(caption, role=None, parent=None):
    for node, names in elements():
        try:
            if (caption in names and (role is None or node.getRole() == role)
                    and (parent is None or inside(node, parent))
                    and node.getState().contains(pyatspi.STATE_SHOWING)):
                yield node
        except (LookupError, AttributeError, RuntimeError, GLib.Error):
            continue

def fresh_extent(caption, role=None, parent_lookup=None):
    # A just-restarted Flutter window can briefly expose a stale AT-SPI
    # proxy. Re-read the *current visible* node before each bounds query;
    # never replay a click that might already have invoked the action.
    failures = []
    for attempt in range(3):
        try:
            parent = parent_lookup() if parent_lookup else None
            if parent_lookup and parent is None:
                raise LookupError('Accessible dialog no longer visible')
            for node in visible_matches(caption, role, parent):
                ext = node.queryComponent().getExtents(pyatspi.DESKTOP_COORDS)
                if ext.width > 0 and ext.height > 0:
                    return ext
            failures.append('no visible nonempty extents')
        except (LookupError, AttributeError, RuntimeError, GLib.Error) as exc:
            failures.append(str(exc))
            print(f'AT-SPI extent reacquisition {caption!r} attempt {attempt + 1}: {exc}', flush=True)
        time.sleep(.3)
    # An independent fresh traversal on persistent transport/visibility
    # failure preserves diagnostics instead of using guessed coordinates.
    raise AssertionError((caption, failures, [names for _, names in elements() if names]))

def click(caption):
    node = until(lambda: next(visible_matches(caption), None))
    # Preserve the existing accessible action path where supported. Only
    # retry bounds acquisition before physical click; an action that
    # raises after dispatch is not safe to replay.
    try:
        actions = node.queryAction()
        index = next((i for i in range(actions.nActions)
                      if actions.getName(i).lower() in {'click', 'activate', 'press', 'tap'}), None)
    except (NotImplementedError, GLib.Error):
        index = None
    if index is not None and actions.doAction(index):
        return
    ext = fresh_extent(caption)
    subprocess.run(args + ['mousemove', str(ext.x + ext.width // 2),
                           str(ext.y + ext.height // 2), 'click', '1'], check=True)

def active_save_dialog():
    return next((node for node, names in elements()
                 if 'Save File' in names and
                 node.getRole() in (pyatspi.ROLE_FILE_CHOOSER, pyatspi.ROLE_DIALOG) and
                 node.getState().contains(pyatspi.STATE_SHOWING)), None)

def inside(node, ancestor):
    while node is not None:
        if node == ancestor:
            return True
        node = node.parent
    return False

def save_flac_via_gtk(filename):
    dialog = until(active_save_dialog)

    def current_filename():
        for node, _ in elements():
            if not inside(node, dialog):
                continue
            state = node.getState()
            if not (state.contains(pyatspi.STATE_SHOWING) and
                    state.contains(pyatspi.STATE_EDITABLE)):
                continue
            try:
                text = node.queryText().getText(0, -1)
            except NotImplementedError:
                continue
            if text.lower().endswith('.flac'):
                return node
        return None

    # GTK Save already opens in the configured folder. Ctrl+L enters a
    # location/search mode, not the named save field; keep the folder intact.
    entry = until(current_filename)
    assert entry.queryEditableText().setTextContents(filename), 'GTK rejected a valid filename'
    assert entry.queryText().getText(0, -1) == filename, 'GTK filename did not change'
    button = until(lambda: next((node for node, names in elements()
        if 'Save' in names and inside(node, dialog) and
        node.getRole() == pyatspi.ROLE_PUSH_BUTTON and
        node.getState().contains(pyatspi.STATE_SHOWING) and
        node.getState().contains(pyatspi.STATE_SENSITIVE)), None))
    ext = button.queryComponent().getExtents(pyatspi.DESKTOP_COORDS)
    assert ext.width > 0 and ext.height > 0, ext
    subprocess.run(args + ['mousemove', str(ext.x + ext.width // 2),
                           str(ext.y + ext.height // 2), 'click', '1'], check=True)
    until(lambda: active_save_dialog() is None)
    print(f'GTK confirmed save of named file {filename}.', flush=True)

def start(background_label="White noise", cue_label="Gentle chime"):
    proc = subprocess.Popen([sys.argv[2], '--safe-graphics'],
                            stdout=log, stderr=subprocess.STDOUT)
    try:
        find('Listen')
        click('Create')
        click('Build a session timeline')
        find('Session timeline')
        find('In 0:00 · Out 0:04 · 0:04 long')
        find('In 0:04 · Out 0:08 · 0:04 long')
        click('Optional timeline sounds')
        find(background_label)
        if cue_label is not None:
            find(cue_label)
    except BaseException:
        stop(proc)
        raise
    return proc

def stop(proc):
    proc.terminate()
    try:
        proc.wait(timeout=5)
    except subprocess.TimeoutExpired:
        proc.kill()
        proc.wait(timeout=5)

def focus_app_window(proc):
    # xvfb-run starts a bare X server, not an EWMH window manager.
    # Accessibility may expose the Flutter tree before X actually maps
    # its window, and the focused window can still be PointerRoot (1).
    # Identify this exact launched PID and the runner's title, rather
    # than selecting a screen position or relying on windowactivate.
    def mapped_window():
        assert proc.poll() is None, ('Preview exited before focus', proc.returncode)
        result = subprocess.run(
            args + ['search', '--onlyvisible', '--all', '--pid', str(proc.pid),
                    '--name', '^OCF Preview$'],
            capture_output=True, text=True, timeout=3)
        windows = result.stdout.splitlines() if result.returncode == 0 else []
        if not windows:
            return None
        assert len(windows) == 1, ('Unexpected visible Preview windows', windows)
        window = windows[0]
        owner = subprocess.check_output(args + ['getwindowpid', window], text=True, timeout=3)
        caption = subprocess.check_output(args + ['getwindowname', window], text=True, timeout=3)
        assert int(owner.strip()) == proc.pid and caption.strip() == 'OCF Preview', (
            window, owner, caption, proc.pid)
        return window

    window = until(mapped_window)
    subprocess.run(args + ['windowraise', window], check=True, timeout=3)
    subprocess.run(args + ['windowfocus', '--sync', window], check=True, timeout=5)

    def focused_window():
        result = subprocess.run(args + ['getwindowfocus'], capture_output=True,
                                text=True, timeout=3)
        return result.returncode == 0 and result.stdout.strip() == window

    until(focused_window, seconds=5)
    print(f'Focused mapped Preview window {window}, PID {proc.pid}.', flush=True)
    return window

def preserved():
    saved = json.loads(store.read_text())
    assert saved['presets'] == []
    for key, value in recipe.items():
        if key != 'blocks':
            assert saved['timeline'][key] == value, key
    for actual, expected in zip(saved['timeline']['blocks'], blocks, strict=True):
        for key, value in expected.items():
            assert actual[key] == value, key

if mode in ('all', 'timeline'):
    store.parent.mkdir(parents=True)
    store.write_text(json.dumps(dict(schemaVersion=1, timeline=recipe, presets=[])))
    # Configure the real ExportLocation using only this synthetic profile.
    # A precreated absolute target avoids depending on HOME/GSettings defaults.
    export_dir.mkdir()
    (store.parent / 'export-location.json').write_text(json.dumps(
        dict(schemaVersion=1, folder=str(export_dir))))
    with (root / 'app.log').open('wb') as log:
        app = start()
        try:
            click('Play timeline')
            find('Pause')
            streams = subprocess.check_output(['pactl', 'list', 'short', 'sink-inputs'], text=True)
            assert streams.strip(), 'Expected packaged app stream on the isolated Pulse sink'
            click('Pause')
            find('Resume')
            click('Resume')
            find('Pause')
            print('Packaged Timeline controls, v5 playback and pause/resume visible.', flush=True)
        finally:
            stop(app)
        preserved()
        app = start()
        try:
            click('Export timeline or choose cover')
            click('Export combined audio (FLAC)')
            output = export_dir / 'synthetic-timeline.flac'
            assert output.parent.is_dir() and not output.exists(), output
            save_flac_via_gtk(output.name)
            find('FLAC audio saved.')
            assert output.is_file()
        finally:
            stop(app)
        preserved()

    pcm = subprocess.check_output(['flac', '--decode', '--silent', '--stdout',
                                   '--force-raw-format', '--endian=little',
                                   '--sign=signed', str(output)])
    assert len(pcm) == 8 * rate * 6, len(pcm)
    def sample(i):
        return int.from_bytes(pcm[i*6:i*6+3], 'little', signed=True) / 8388608
    def amplitude(start, count, frequency):
        values = [sample(i) for i in range(start, start + count)]
        assert max(abs(x) for x in values) < .15
        phase = [math.tau * i * frequency / rate for i in range(count)]
        return 2 * math.hypot(sum(x*math.cos(q) for x,q in zip(values, phase)),
                              sum(x*math.sin(q) for x,q in zip(values, phase))) / count
    assert any(abs(sample(i)) > .005 for i in range(rate, rate+1000)), 'No background in silent prep'
    assert any(abs(sample(i)) > .005 for i in range(6*rate, 6*rate+1000)), 'No continuous background after join'
    before = amplitude(4*rate-4096, 4096, 523.25)
    during = amplitude(4*rate+960, 4096, 523.25)
    assert during > .015 and during > 3 * before, (before, during)
    print(f'FLAC 8s stereo: noise in both silent blocks; chime matched 523.25 Hz at join ({before:.4f}→{during:.4f}); recipe preserved.')

if mode in ('all', 'ambience'):
    # Read only the exact extracted package's existing bundled ambience.
    # Retain the previous synthetic fixture for the independent Quick Play test.
    prior = store.read_bytes() if store.exists() else None
    store.parent.mkdir(parents=True, exist_ok=True)
    export_dir.mkdir(exist_ok=True)
    original_recipe = recipe
    try:
        for kind, label, filename, channels, version in [
            ('rain', 'Rain', 'rain.flac', 2, 10),
            ('ocean', 'Ocean surf', 'ocean-surf.flac', 2, 10),
            ('rainFieldV1', 'Rain (field recording, stereo)', 'rain-field-v1.flac', 2, 13),
            ('oceanFieldV1', 'Ocean (field recording, stereo)', 'ocean-field-v1.flac', 2, 13),
            ('seaFieldV1', 'Sea (field recording, mono)', 'sea-field-v1.flac', 1, 13),
        ]:
            recipe = dict(schemaVersion=version, title=title, blocks=blocks, limitFrames=0,
                          background=kind)
            if version == 13:
                recipe['endFadeFrames'] = 2 * rate
            store.write_text(json.dumps(dict(schemaVersion=1, timeline=recipe, presets=[])))
            with (root / 'app.log').open('ab') as log:
                app = start(label, None)
                try:
                    click('Play timeline')
                    find('Pause')
                    find('Custom timeline · ' + label)
                    assert subprocess.check_output(['pactl', 'list', 'short', 'sink-inputs'], text=True).strip()
                    click('Pause')
                    find('Resume')
                    click('Resume')
                    find('Pause')
                finally:
                    stop(app)
                preserved()
                app = start(label, None)
                try:
                    click('Export timeline or choose cover')
                    click('Export combined audio (FLAC)')
                    output = export_dir / f'synthetic-{kind}-timeline.flac'
                    assert not output.exists()
                    save_flac_via_gtk(output.name)
                    find('FLAC audio saved.')
                    assert output.is_file()
                finally:
                    stop(app)
                preserved()
            asset = root / 'extracted/usr/lib/ocf-preview/data/flutter_assets/assets/ambience' / filename
            def decode(path):
                return subprocess.check_output(['flac', '--decode', '--silent', '--stdout',
                    '--force-raw-format', '--endian=little', '--sign=signed', str(path)])
            raw = decode(asset)
            rendered = decode(output)
            assert len(raw) >= 8 * rate * channels * 2 and len(rendered) == 8 * rate * 6
            n = 8 * rate
            peak_error = 0.
            stereo = False
            for i in range(n):
                fade = min(1., i/(rate*.15), (n-i)/(rate*.15))
                if version == 13:
                    x = min(1., (n - 1 - i)/(2*rate - 1))
                    fade *= x*x*(3 - 2*x)
                for ch in (0, 1):
                    pos = (i*2 + ch)
                    source_pos = i*channels + min(ch, channels-1)
                    expected = int.from_bytes(raw[source_pos*2:source_pos*2+2], 'little', signed=True) / 32768 * .25 * fade
                    actual = int.from_bytes(rendered[pos*3:pos*3+3], 'little', signed=True) / 8388608
                    peak_error = max(peak_error, abs(expected - actual))
                stereo |= rendered[i*6:i*6+3] != rendered[i*6+3:i*6+6]
            assert stereo == (channels == 2) and peak_error <= 2 / 8388608, (kind, peak_error)
            print(f'Actual packaged {label}: v{version} selection, playback, pause/resume, cold export and channel sample parity (max error {peak_error:.9f}).', flush=True)
    finally:
        recipe = original_recipe
        if prior is None:
            store.unlink(missing_ok=True)
        else:
            store.write_bytes(prior)

if mode in ('all', 'quick'):
    # A/B test the real installed Quick Play route against PulseAudio's own
    # reference player. Both consume the exact same 48k WAV at the same fixed
    # output-sink volume. The deliberately asymmetric waveform distinguishes
    # channels and catches accidental peak clipping or rectification.
    assert os.environ.get('GITHUB_ACTIONS') == 'true'
    assert os.environ.get('RUNNER_ENVIRONMENT') == 'github-hosted'
    assert os.environ.get('PULSE_SERVER') == 'unix:' + str(root / 'pulse.sock')
    assert (root / 'pulse.sock').is_socket()
    assert root.name.startswith('ocf-timeline-package.')
    assert root.resolve().is_relative_to(Path(os.environ['RUNNER_TEMP']).resolve())
    timeline_before = json.loads(store.read_text()) if store.exists() else None
    sink = 'ocf_fixture'
    source = root / 'home' / 'Quick Play A-B.wav'
    assert source.parent == Path(os.environ['HOME'])
    with wave.open(str(source), 'wb') as out:
        out.setparams((2, 2, rate, 0, 'NONE', 'not compressed'))
        period = b''.join(struct.pack(
            '<hh',
            round(32767 * (.70 * math.sin(math.tau * 500 * i / rate) +
                           .13 * math.cos(math.tau * 1000 * i / rate))),
            round(32767 * (.27 * math.sin(math.tau * 800 * i / rate) +
                           .07 * math.cos(math.tau * 1600 * i / rate))),
        ) for i in range(rate // 100))
        out.writeframes(period * 1200)

    def pulse(*words):
        return subprocess.check_output(['pactl', *words], text=True)

    def stream_present():
        return bool(pulse('list', 'short', 'sink-inputs').strip())

    def audio_metrics():
        assert pulse('get-sink-volume', sink).count('100%') == 2
        assert pulse('get-sink-mute', sink).strip().endswith('no')
        # The source must already be playing steadily. Capture one full period
        # many times at the tail, avoiding monitor startup and UI ramps.
        with tempfile.TemporaryFile() as output:
            monitor = subprocess.Popen(
                ['parec', '--server=' + os.environ['PULSE_SERVER'],
                 '--device=' + sink + '.monitor', '--raw', '--rate=48000',
                 '--channels=2', '--format=float32le', '--latency-msec=20'],
                stdout=output, stderr=subprocess.DEVNULL)
            try:
                # Wait for delivered PCM rather than an assumed wall-clock start.
                # The private Pulse endpoint can have server/client buffering,
                # especially immediately after the preceding app exits.
                wanted = rate * 2 * 4 * 2  # two seconds of stereo float32
                deadline = time.monotonic() + 8
                while os.fstat(output.fileno()).st_size < wanted:
                    assert monitor.poll() is None, 'Pulse monitor exited before measurement'
                    assert stream_present(), 'No reference/OCF stream during measurement'
                    assert time.monotonic() < deadline, (
                        'Timed out waiting for monitor PCM', os.fstat(output.fileno()).st_size, wanted)
                    time.sleep(.05)
                assert stream_present(), 'No reference/OCF stream after measurement'
            finally:
                stop(monitor)
            output.seek(0)
            pcm = output.read()
        samples = array.array('f')
        samples.frombytes(pcm[:len(pcm)//8*8])
        count = rate // 2
        assert len(samples) >= 4 * rate, ('Insufficient monitor PCM', len(samples))
        tail = samples[-2*count:]
        return tuple((min(tail[ch::2]), max(tail[ch::2]),
                      math.sqrt(sum(value*value for value in tail[ch::2]) / count))
                     for ch in (0, 1))

    def compare_to_reference(measured, reference, gain):
        for ch, (observed, original) in enumerate(zip(measured, reference, strict=True)):
            assert all(abs(a - gain*b) < .005
                       for a, b in zip(observed, original, strict=True)), (ch, observed, original, gain)
        print(f'Quick Play app Volume {gain:.0%}: signed peaks/RMS {measured}; reference {reference}', flush=True)

    def volume_slider():
        def current():
            controls = [node for node, names in elements()
                        if 'Volume' in names and node.getRole() == pyatspi.ROLE_SLIDER
                        and node.getState().contains(pyatspi.STATE_SHOWING)]
            if not controls:
                return None
            assert len(controls) == 1, 'Expected one visible Volume slider'
            return controls[0]
        return until(current)

    def step_volume(direction, count):
        # Flutter's pinned Linux embedder does not export slider values through
        # AtkValue; its generic FlAccessibleNode::set_value is a no-op. Also,
        # the visible percentage is excluded from semantics to avoid duplicate
        # announcements. The actual slider *does* export Increase/Decrease
        # actions, which LevelSlider's widget regression proves step by .05.
        # Dispatch each action exactly once; a failed/uncertain dispatch must
        # not be replayed. Check the real gain against the same WAV reference
        # before any actions, at intermediate steps, at unity and on restore.
        assert direction in ('increase', 'decrease')
        for step in range(count):
            node = volume_slider()
            actions = node.queryAction()
            names = [actions.getName(i).lower() for i in range(actions.nActions)]
            matches = [i for i, name in enumerate(names) if name == direction]
            assert len(matches) == 1, ('Missing unique accessible Volume action', direction, names)
            assert actions.doAction(matches[0]), ('Volume action rejected', direction, step + 1)
            # Give the Flutter event/semantics update time before querying the
            # fresh slider for the next action. Gain checkpoints below reject
            # any missing, duplicated or unexpectedly sized cumulative step.
            time.sleep(.2)
        print(f'Dispatched {count} real accessible Volume {direction} action(s).', flush=True)

    def open_audio_dialog():
        return next((node for node, names in elements()
            if 'Open File' in names and
            node.getRole() in (pyatspi.ROLE_FILE_CHOOSER, pyatspi.ROLE_DIALOG) and
            node.getState().contains(pyatspi.STATE_SHOWING)), None)

    # Establish the OS-side control without changing any real user's audio:
    # this script is admitted only on the existing isolated fixture server.
    assert not stream_present(), 'Previous synthetic app stream did not close'
    pulse('set-sink-volume', sink, '100%')
    pulse('set-sink-mute', sink, '0')
    reference_player = subprocess.Popen(
        ['paplay', '--server=' + os.environ['PULSE_SERVER'], '--device=' + sink,
         '--volume=65536', str(source)],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        until(stream_present)
        time.sleep(.3)
        reference = audio_metrics()
        assert reference_player.poll() is None, 'Reference ended before measurement'
        for ch, expected in enumerate(((-.83, .57, math.hypot(.70,.13)/math.sqrt(2)),
                                      (-.34, .20, math.hypot(.27,.07)/math.sqrt(2)))):
            # Actual resampled reference must have the intended asymmetric
            # polarity and RMS before comparing application gain.
            assert all(abs(a - b) < .01 for a, b in zip(reference[ch], expected)), (ch, reference)
        print(f'Pulse reference signed peaks/RMS verified: {reference}', flush=True)
    finally:
        stop(reference_player)
    until(lambda: not stream_present())

    with (root / 'app.log').open('ab') as log:
        app = subprocess.Popen([sys.argv[2], '--safe-graphics'],
                               stdout=log, stderr=subprocess.STDOUT)
        try:
            find('Listen')
            window = focus_app_window(app)
            until(lambda: next(visible_matches('Quick Play'), None))
            # Traverse the real Flutter controls, with the mapped
            # application window verified before routing any keystrokes.
            # If Flutter does not expose keyboard focus to AT-SPI, no
            # action has been dispatched; the existing visible-node action
            # / physical bounds path is then a safe alternative.
            subprocess.run(args + ['key', 'Tab'], check=True)
            for _ in range(40):
                assert app.poll() is None, ('Preview exited while navigating', app.returncode)
                focused_x = subprocess.check_output(args + ['getwindowfocus'],
                                                    text=True, timeout=3).strip()
                assert focused_x == window, ('Preview lost keyboard focus', focused_x, window)
                focused = []
                for node, names in elements():
                    try:
                        if node.getState().contains(pyatspi.STATE_FOCUSED):
                            focused.extend(names)
                    except (LookupError, RuntimeError, GLib.Error):
                        continue
                print('Quick Play keyboard focus:', focused, flush=True)
                if 'Quick Play' in focused:
                    subprocess.run(args + ['key', 'Return'], check=True)
                    break
                subprocess.run(args + ['key', 'Tab'], check=True)
                time.sleep(.15)
            else:
                print('Quick Play focus not exposed; using current visible accessibility node.', flush=True)
                click('Quick Play')
            find('Play or loop audio without creating a session.')
            # Shared source chooser exposes two identically named actions.
            # Verify the real accessibility order explicitly before using the
            # first (primary) action; never accidentally select the background.
            def primary_source_action_visible():
                rows = []
                for node, names in elements():
                    try:
                        if names and node.getState().contains(pyatspi.STATE_SHOWING):
                            rows.append(names)
                    except (LookupError, AttributeError, RuntimeError, GLib.Error):
                        continue
                primary = next((i for i, row in enumerate(rows)
                                if 'Audio source' in row), None)
                background = next((i for i, row in enumerate(rows)
                                   if 'Background sound' in row), None)
                choices = [i for i, row in enumerate(rows)
                           if 'Choose file' in row]
                return (primary is not None and background is not None and
                        len(choices) == 2 and
                        primary < choices[0] < background < choices[1])
            until(primary_source_action_visible)
            click('Choose file')
            until(open_audio_dialog)
            # Select the source using the actual GTK folder sidebar and file
            # list, not a key chord whose target can be the search entry.
            def dialog_click(caption, role=None):
                until(lambda: next(visible_matches(caption, role, open_audio_dialog()), None))
                extent = fresh_extent(caption, role, open_audio_dialog)
                subprocess.run(args + ['mousemove', str(extent.x + extent.width // 2),
                                       str(extent.y + extent.height // 2), 'click', '1'], check=True)
            dialog_click('Home')
            dialog_click(source.name)
            dialog_click('Open', pyatspi.ROLE_PUSH_BUTTON)
            until(lambda: open_audio_dialog() is None)
            focus_app_window(app)
            find(source.name)
            find('No background')
            print(f'GTK selected and showed {source.name} as primary audio from isolated Home folder.', flush=True)
            find('Until stopped')
            click('Until stopped')
            find('No background')
            click('Start playback')
            find('Pause')
            # New-profile default remains untouched. Only this disposable
            # app instance receives the deliberate UI slider changes.
            volume_slider()
            time.sleep(.3)
            compare_to_reference(audio_metrics(), reference, .4)
            step_volume('increase', 1)
            time.sleep(.3)
            compare_to_reference(audio_metrics(), reference, .45)
            step_volume('increase', 11)
            time.sleep(.3)
            compare_to_reference(audio_metrics(), reference, 1)
            step_volume('decrease', 1)
            time.sleep(.3)
            compare_to_reference(audio_metrics(), reference, .95)
            step_volume('decrease', 11)
            time.sleep(.3)
            compare_to_reference(audio_metrics(), reference, .4)
            click('Stop')
        finally:
            stop(app)
    until(lambda: not stream_present())
    if timeline_before is not None:
        assert json.loads(store.read_text()) == timeline_before
    print('Installed Quick Play picker, exact reference playback, stereo signed peaks/RMS, and 100%/40% UI master verified.', flush=True)
