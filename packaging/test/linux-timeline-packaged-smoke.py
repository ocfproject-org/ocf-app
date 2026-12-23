#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Synthetic exact-package route. Runs only in the disposable hosted Xvfb."""
import json
import math
from pathlib import Path
import subprocess
import sys
import time

import pyatspi

root = Path(sys.argv[1])
store = root / 'data/ocf-preview/session-timeline.json'
args = ['xdotool']
rate = 48000
title = 'Synthetic timeline acceptance'
labels = ['Silent preparation', 'Silent reflection']
blocks = [dict(title=label, loopBed=False, bedGain=.65, voices=[],
               fixedFrames=4 * rate, tailFrames=0) for label in labels]
recipe = dict(schemaVersion=9, title=title, blocks=blocks, limitFrames=0,
              background='white', transitionCue='chime')
store.parent.mkdir(parents=True)
store.write_text(json.dumps(dict(schemaVersion=1, timeline=recipe, presets=[])))
# Configure the real ExportLocation using only this synthetic profile.
# A precreated absolute target avoids depending on HOME/GSettings defaults.
export_dir = root / 'exports'
export_dir.mkdir()
(store.parent / 'export-location.json').write_text(json.dumps(
    dict(schemaVersion=1, folder=str(export_dir))))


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
        except (LookupError, AttributeError, RuntimeError):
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

def click(caption):
    node = find(caption)
    try:
        actions = node.queryAction()
        for i in range(actions.nActions):
            if actions.getName(i).lower() in {'click', 'activate', 'press', 'tap'}:
                if actions.doAction(i):
                    return
    except NotImplementedError:
        pass
    ext = node.queryComponent().getExtents(pyatspi.DESKTOP_COORDS)
    assert ext.width > 0 and ext.height > 0, (caption, ext)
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

def start():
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
        find('White noise')
        find('Gentle chime')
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

def preserved():
    saved = json.loads(store.read_text())
    assert saved['presets'] == []
    for key, value in recipe.items():
        if key != 'blocks':
            assert saved['timeline'][key] == value, key
    for actual, expected in zip(saved['timeline']['blocks'], blocks, strict=True):
        for key, value in expected.items():
            assert actual[key] == value, key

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
