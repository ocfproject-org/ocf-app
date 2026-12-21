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

def poll(func, seconds=45):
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

find('Listen')
click('Settings')
find('Check for GitHub preview updates')
assert not requests(), requests()
click('Check for GitHub preview updates')
click('Read exact release notes')
find('v0.1.0-alpha.900002 release notes (as published on GitHub)')
click('Close')
click('Install this GitHub preview')
find('Download v0.1.0-alpha.900002?')
click('Cancel')
assert '_linux_amd64.deb' not in requests(), requests()
click('Install this GitHub preview')
click('Download and open installer')
find('Sent to the system handler. Finish in your package installer; OCF has not verified installation.')
capture = work / 'handler.log'
poll(capture.exists)
print(capture.read_text(), flush=True)
