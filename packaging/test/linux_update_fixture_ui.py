#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Drive the installed app through its accessible Linux controls under Xvfb."""
from pathlib import Path
import subprocess
import sys
import time

import pyatspi

work = Path(sys.argv[1])

def walk(node):
    pending = [node]
    for _ in range(600):
        if not pending:
            return
        node = pending.pop()
        try:
            yield node, node.name or ""
            pending.extend(
                child for child in (node.getChildAtIndex(i)
                                    for i in reversed(range(node.childCount)))
                if child is not None
            )
        except (AttributeError, LookupError, RuntimeError):
            continue

def poll(func, seconds=75):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if result := func():
            return result
        time.sleep(.25)
    raise AssertionError('Timed out: ' + str(func))

def find(label):
    def query():
        for item, name in walk(pyatspi.Registry.getDesktop(0)):
            if name.partition("\n")[0] == label:
                return item
    try:
        return poll(query)
    except AssertionError as e:
        print('Visible tree:', [name for _, name in walk(pyatspi.Registry.getDesktop(0)) if name])
        raise AssertionError(label) from e

def click(label):
    item = find(label)
    try:
        action = item.queryAction()
        for n in range(action.nActions):
            if action.getName(n).lower() in ('activate', 'click', 'press', 'tap'):
                if action.doAction(n):
                    return
    except NotImplementedError:
        pass
    r = item.queryComponent().getExtents(pyatspi.DESKTOP_COORDS)
    assert r.width > 0 and r.height > 0 and r.x >= 0 and r.y >= 0, (label, r)
    subprocess.run(['xdotool', 'mousemove', str(r.x + r.width // 2),
                    str(r.y + r.height // 2), 'click', '1'], check=True)

def requests():
    log = work / 'requests'
    return log.read_text() if log.exists() else ''

if sys.argv[2] in ('admission-marked', 'admission-unmarked'):
    version = sys.argv[3]
    marked = sys.argv[2] == 'admission-marked'
    find('Listen')
    click('Settings')

    def about_ready():
        names = [name for _, name in walk(pyatspi.Registry.getDesktop(0))]
        return any(
            'About OCF' in name.splitlines() and f'Version: {version}' in name.splitlines()
            for name in names
        ) and 'Copy build details' in names

    def admission_controls():
        return [item for item, name in walk(pyatspi.Registry.getDesktop(0))
                if name.partition("\n")[0] == 'Check for GitHub preview updates']

    poll(about_ready, seconds=30)
    if marked:
        choices = poll(admission_controls, seconds=15)
        assert len(choices) == 1
        state = choices[0].getState()
        assert state.contains(pyatspi.STATE_SHOWING)
        assert state.contains(pyatspi.STATE_SENSITIVE)
    else:
        deadline = time.monotonic() + 8
        while time.monotonic() < deadline:
            assert about_ready(), 'Installed Settings stopped responding'
            assert not admission_controls(), 'Unmarked build exposes the direct updater'
            time.sleep(.25)
    assert not requests(), 'Settings unexpectedly contacted the updater fixture'
    print(f'Installed {version}: Settings admission matched marked={marked}; no update action selected.')
    sys.exit(0)

raise SystemExit("Unknown admission mode")
