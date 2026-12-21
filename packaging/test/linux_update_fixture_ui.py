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
    yield node
    for child in node:
        if child is not None:
            yield from walk(child)

def poll(func, seconds=45):
    deadline = time.monotonic() + seconds
    while time.monotonic() < deadline:
        if result := func():
            return result
        time.sleep(.25)
    raise AssertionError('Timed out: ' + str(func))

def find(label):
    def query():
        for item in walk(pyatspi.Registry.getDesktop(0)):
            if item.name == label:
                return item
    try:
        return poll(query)
    except AssertionError as e:
        print('Visible tree:', [(i.name, i.getRoleName()) for i in walk(pyatspi.Registry.getDesktop(0))])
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

if not find('Settings'):
    raise AssertionError('Settings not visible')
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
