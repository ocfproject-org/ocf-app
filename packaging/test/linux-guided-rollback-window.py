#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""See the exact launched, visible rollback application window; never user UI."""
import re
import subprocess
import tempfile
import time


def query(args, run=subprocess.run):
    return run(['xdotool', *args], capture_output=True, text=True, timeout=3)


def owned_window(pid, run=subprocess.run):
    result = query(['search', '--onlyvisible', '--all', '--pid', str(pid),
                    '--name', '^OCF Preview$'], run)
    rows = result.stdout.splitlines()
    if result.returncode == 1 and not rows:
        return False
    if result.returncode != 0 or len(rows) != 1 or not re.fullmatch(r'[1-9][0-9]{0,15}', rows[0]):
        raise RuntimeError('unexpected-owned-window-search')
    window = rows[0]
    owner = query(['getwindowpid', window], run)
    title = query(['getwindowname', window], run)
    if owner.returncode != 0 or owner.stdout.strip() != str(pid):
        raise RuntimeError('window-owner-mismatch')
    if title.returncode != 0 or title.stdout.strip() != 'OCF Preview':
        raise RuntimeError('window-title-mismatch')
    return True


def wait_for_window(proc, *, observe=owned_window, clock=time.monotonic, sleep=time.sleep):
    deadline = clock() + 60
    while clock() < deadline:
        if proc.poll() is not None:
            raise RuntimeError('app-exited-before-mapped-window')
        if observe(proc.pid):
            if proc.poll() is not None:
                raise RuntimeError('app-exited-after-mapped-window')
            return
        sleep(.25)
    raise RuntimeError('owned-window-timeout')


def main():
    # The caller establishes a private X server, D-Bus session, runtime and
    # synthetic profile. Do not retain or upload raw app logs on any outcome.
    with tempfile.TemporaryFile() as log:
        try:
            proc = subprocess.Popen(['/usr/bin/ocf-preview', '--safe-graphics'],
                                    stdout=log, stderr=log)
        except OSError:
            print('Rollback launch failed: installed launcher could not start', flush=True)
            return 1
        try:
            wait_for_window(proc)
            print('Rollback launch: exact owned visible OCF Preview window observed', flush=True)
        except RuntimeError as exc:
            # Only fixed failure labels above, never captured window/app strings.
            print(f'Rollback launch failed: {exc}; process_status={proc.poll()}', flush=True)
            return 1
        except subprocess.TimeoutExpired:
            print('Rollback launch failed: bounded native window query timed out', flush=True)
            return 1
        except OSError:
            print('Rollback launch failed: native window query unavailable', flush=True)
            return 1
        finally:
            if proc.poll() is None:
                proc.terminate()
                try:
                    proc.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    proc.kill()
                    proc.wait(timeout=5)
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
