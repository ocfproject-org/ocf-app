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

staged_file = Path(sys.argv[3])
verified_journal = staged_file.parent / 'verified.json'
expected_size = int(sys.argv[4])

def await_staging(begin):
    deadline = begin + 75
    last_change = begin
    last_progress = None
    next_report = begin
    while time.monotonic() < deadline:
        now = time.monotonic()
        try:
            size = staged_file.stat().st_size
        except FileNotFoundError:
            size = 0
        verified = verified_journal.exists()
        progress = size, verified
        if progress != last_progress:
            last_change, last_progress = now, progress
        if verified:
            assert size == expected_size, (size, expected_size)
            print(f'Verified staging after {now - begin:.3f}s: {size}/{expected_size} bytes.', flush=True)
            return
        if now >= next_report:
            print(f'Staging wait {now - begin:.1f}s: {size}/{expected_size} bytes; journal not yet verified.', flush=True)
            next_report = now + 5
        if now - last_change > 20:
            raise AssertionError(f'Staging stalled at {size}/{expected_size}; see TLS and app logs.')
        time.sleep(.20)
    raise AssertionError(f'Staging deadline elapsed at {last_progress}; no handler conclusion.')

mode = sys.argv[2]
find('Listen')
click('Settings')
find('Check for GitHub preview updates')
assert not requests(), requests()
if mode == 'restart':
    click('Open verified package again')
else:
    click('Check for GitHub preview updates')
    click('Read exact release notes')
    find('v0.1.0-alpha.900002 release notes (as published on GitHub)')
    click('Close')
    click('Install this GitHub preview')
    find('Download v0.1.0-alpha.900002?')
    click('Cancel')
    assert '_linux_amd64.deb' not in requests(), requests()
    click('Install this GitHub preview')
    begin = time.monotonic()
    click('Download and open installer')
    await_staging(begin)
if mode in ('witness', 'restart'):
    capture = work / 'handler.log'
    try:
        poll(capture.exists, seconds=35)
    except AssertionError:
        print('Available UI:', [name for _, name in walk(pyatspi.Registry.getDesktop(0)) if name])
        raise
    print(capture.read_text(), flush=True)
    if mode == 'restart':
        assert '/releases/tags/v0.1.0-alpha.900002' in requests(), requests()
        assert 'SHA256SUMS-linux.txt' in requests(), requests()
        assert '_linux_amd64.deb' not in requests(), requests()
        print('The restarted app rechecked publisher metadata but did not download the DEB again.', flush=True)
    else:
        print(f'Consent to GIO witness in {time.monotonic() - begin:.3f}s (native UI and local TLS fixture).', flush=True)
elif mode == 'gdebi':
    expected_staging_path = sys.argv[3].encode()

    def installer_window():
        rows = subprocess.run(
            ['xdotool', 'search', '--onlyvisible', '--name', '.*'],
            text=True, stdout=subprocess.PIPE, check=False,
        ).stdout.splitlines()
        for window in rows:
            def window_property(prop):
                return subprocess.run(
                    ['xdotool', prop, window], stdout=subprocess.PIPE,
                    stderr=subprocess.DEVNULL, check=False,
                ).stdout.strip()
            pid = window_property('getwindowpid').decode()
            if not pid.isdecimal():
                continue
            proc = Path('/proc') / pid
            try:
                argv = (proc / 'cmdline').read_bytes().split(b'\0')
                if proc.stat().st_uid == 0:
                    continue
            except (FileNotFoundError, ProcessLookupError, PermissionError):
                continue
            title = window_property('getwindowname').decode(errors='replace')
            if (expected_staging_path in argv
                    and any(arg.endswith(b'/gdebi-gtk') or arg == b'gdebi-gtk'
                            for arg in argv)
                    and ('ocf-preview' in title.lower() or 'package installer' in title.lower())):
                return pid, title
        return None

    pid, title = poll(installer_window, seconds=35)
    print(f'Native unprivileged Ubuntu GDebi window {title!r} (PID {pid}) opened the exact staged B path.', flush=True)
else:
    raise AssertionError('Unknown handler fixture')
