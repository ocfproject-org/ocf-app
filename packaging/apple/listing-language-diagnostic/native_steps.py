#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bound owned native diagnostic commands; retain only sanitized stage receipts."""
import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

TRIALS = ('01-english', '02-english', '03-english')
# Keep the 40-minute hosted job; reserve time for its setup/upload and
# bounded cleanup. No timeout changes to the original product language read.
RUN_BUDGET_SECONDS = 32 * 60
STAGE_SECONDS = {
    'native-admission': 30,
    'extract-exact-source': 120,
    'prepare-production': 120,
    'pub-get': 180,
    'analyze': 180,
    'select-simulator': 45,
    'simulator-create': 45,
    'simulator-boot': 60,
    'simulator-bootstatus': 180,
    'build-debug-simulator': 600,
    'verify-native-locale': 60,
    'native-identity': 30,
}
TRIAL_SECONDS = {
    'install': 60,
    'container': 30,
    'drive': 300,
    'terminate': 30,
    'uninstall': 60,
}
STAGE_SECONDS.update({f'{trial}-{stage}': seconds
                      for trial in TRIALS for stage, seconds in TRIAL_SECONDS.items()})
CLEANUP_SECONDS = {'simulator-shutdown': 30, 'simulator-delete': 45}
STAGE_SECONDS.update(CLEANUP_SECONDS)
# Only used after an ambiguous create failure; not part of normal proof.
RECOVERY_SECONDS = {'simulator-resolve-owned': 30}
STAGE_SECONDS.update(RECOVERY_SECONDS)
CAPTURE_STDOUT = {'select-simulator', 'simulator-create', 'simulator-resolve-owned',
                  *(f'{trial}-container' for trial in TRIALS)}
SAFE_FIELDS = {'schema': 1, 'diagnostic_only': True,
               'store_upload_allowed': False, 'capture_count': 0}
MAX_CAPTURE_BYTES = 4096
TERMINATION_GRACE_SECONDS = 2


def require(ok, message):
    if not ok:
        raise ValueError(message)


def safe_directory(path):
    require(path.is_dir() and not path.is_symlink(), 'Expected isolated diagnostic directory')


def write_receipt(path, data, *, first=False):
    # The artifact directory contains no raw command output. A started record
    # survives interruption before a final status, and cannot count as success.
    if first:
        with path.open('x') as f:
            json.dump(data, f, sort_keys=True)
            f.write('\n')
            f.flush()
            os.fsync(f.fileno())
    else:
        tmp = path.with_suffix('.tmp')
        with tmp.open('x') as f:
            json.dump(data, f, sort_keys=True)
            f.write('\n')
            f.flush()
            os.fsync(f.fileno())
        os.replace(tmp, path)


class Interrupted(Exception):
    def __init__(self, signum):
        self.signum = signum


def handle_signal(signum, _frame):
    raise Interrupted(signum)


def stop_group(process):
    # Only the command's new process group, not arbitrary runner processes.
    # Kill remaining children too, even if the immediate command exits first.
    for sig in (signal.SIGTERM, signal.SIGKILL):
        try:
            os.killpg(process.pid, sig)
        except ProcessLookupError:
            break
        if sig == signal.SIGTERM:
            time.sleep(TERMINATION_GRACE_SECONDS)
    try:
        process.wait(timeout=TERMINATION_GRACE_SECONDS)
    except subprocess.TimeoutExpired:
        pass  # Never let failure cleanup block artifact retention.


def run_step(result, logs, label, command, budget_end, *, cap_seconds=None):
    safe_directory(result)
    safe_directory(logs)
    require(result.resolve() != logs.resolve()
            and result.resolve() not in logs.resolve().parents,
            'Raw command logs must remain outside the artifact')
    require(label in STAGE_SECONDS and command, 'Unknown native diagnostic command')
    limit = STAGE_SECONDS[label] if cap_seconds is None else cap_seconds
    require(type(limit) in (float, int) and limit > 0 and limit <= STAGE_SECONDS[label],
            'Invalid command time bound')
    if label not in CLEANUP_SECONDS and label not in RECOVERY_SECONDS:
        require(math.isfinite(budget_end), 'Invalid diagnostic run budget')
        limit = min(limit, max(0.0, budget_end - time.monotonic()))
    limit_ms = math.floor(limit * 1000)
    receipt = result / f'step-{label}.json'
    begun = time.monotonic()
    data = dict(SAFE_FIELDS, step=label, state='started', timeout_ms=limit_ms,
                elapsed_ms=0, returncode=None)
    write_receipt(receipt, data, first=True)
    print(f'[{label}] start, bound {limit_ms}ms', file=sys.stderr, flush=True)
    state, code, process, captured = 'budget_exhausted', 124, None, b''
    try:
        if limit_ms > 0:
            # Files (not PIPE) avoid an orphaned descendant keeping a pipe open
            # after the parent process exits. Never archive these raw logs.
            with (logs / f'{label}.stdout').open('xb') as out, \
                 (logs / f'{label}.stderr').open('xb') as err:
                process = subprocess.Popen(command, stdout=out, stderr=err,
                                           start_new_session=True)
                code = process.wait(timeout=limit_ms / 1000)
                state = 'success' if code == 0 else 'nonzero_exit'
            if state == 'success' and label in CAPTURE_STDOUT:
                with (logs / f'{label}.stdout').open('rb') as f:
                    captured = f.read(MAX_CAPTURE_BYTES + 1)
                if not captured or len(captured) > MAX_CAPTURE_BYTES:
                    state, code, captured = 'invalid_capture', 1, b''
    except subprocess.TimeoutExpired:
        state, code = 'timed_out', 124
        if process is not None:
            stop_group(process)
    except Interrupted as error:
        state, code = 'interrupted', 128 + error.signum
        if process is not None:
            stop_group(process)
    except OSError:
        state, code = 'launch_failed', 1
        if process is not None:
            stop_group(process)
    finally:
        data.update(state=state, returncode=code,
                    elapsed_ms=max(0, int((time.monotonic() - begun) * 1000)))
        write_receipt(receipt, data)
        print(f'[{label}] {state}, {data["elapsed_ms"]}ms (exit {code})',
              file=sys.stderr, flush=True)
    return code, captured


def bounded_json(path):
    require(path.is_file() and not path.is_symlink() and path.stat().st_size <= 32768,
            'Missing bounded native progress receipt')
    return json.loads(path.read_text())


def proved_steps(result):
    """A diagnostic outcome cannot pass on a partial run or transport marker."""
    rows = []
    for label, seconds in STAGE_SECONDS.items():
        if label in RECOVERY_SECONDS:
            continue
        path = result / f'step-{label}.json'
        data = bounded_json(path)
        require(set(data) == set(SAFE_FIELDS) |
                {'step', 'state', 'timeout_ms', 'elapsed_ms', 'returncode'},
                'Unexpected native progress receipt fields')
        require(all(type(data.get(k)) is type(v) and data[k] == v
                    for k, v in SAFE_FIELDS.items()), 'Unsafe progress receipt scope')
        require(data['step'] == label and data['state'] == 'success'
                and type(data['returncode']) is int and data['returncode'] == 0
                and type(data['timeout_ms']) is int and 0 < data['timeout_ms'] <= seconds * 1000
                and type(data['elapsed_ms']) is int and data['elapsed_ms'] >= 0,
                f'Native diagnostic command incomplete: {label}')
        rows.append({'step': label, 'receipt_sha256': hashlib.sha256(path.read_bytes()).hexdigest()})
    for trial in TRIALS:
        path = result / f'driver-{trial}.json'
        data = bounded_json(path)
        require(data.keys() == (SAFE_FIELDS.keys() | {'trial', 'state'})
                and all(type(data.get(k)) is type(v) and data[k] == v
                        for k, v in SAFE_FIELDS.items())
                and data['trial'] == trial and data['state'] == 'receipt_written',
                f'Native host driver response incomplete: {trial}')
        rows.append({'step': f'{trial}-driver-response',
                     'receipt_sha256': hashlib.sha256(path.read_bytes()).hexdigest()})
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--result', type=Path, required=True)
    parser.add_argument('--logs', type=Path, required=True)
    parser.add_argument('--budget-end', type=float, required=True)
    parser.add_argument('step', choices=tuple(STAGE_SECONDS))
    parser.add_argument('command', nargs=argparse.REMAINDER)
    args = parser.parse_args()
    signal.signal(signal.SIGINT, handle_signal)
    signal.signal(signal.SIGTERM, handle_signal)
    code, output = run_step(args.result, args.logs, args.step, args.command, args.budget_end)
    if code == 0 and output:
        sys.stdout.buffer.write(output)
        sys.stdout.buffer.flush()
    return code if code >= 0 else 128 - code


if __name__ == '__main__':
    raise SystemExit(main())
