#!/usr/bin/env python3
"""Bound an individual hosted Simulator driver without changing its result."""
import os
import signal
import subprocess
import sys


def run(phase, command, *, deadline_seconds=360):
    if phase not in {"pin", "cold"} or not command:
        raise SystemExit("usage: run-parity-drive.py pin|cold COMMAND ...")
    print(f"OCF_APPLE_DRIVER stage=start phase={phase}", flush=True)
    with subprocess.Popen(command, start_new_session=True) as process:
        try:
            status = process.wait(timeout=deadline_seconds)
        except subprocess.TimeoutExpired:
            print(f"OCF_APPLE_DRIVER stage=timeout phase={phase}", flush=True)
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            process.wait()
            return 124
    print(f"OCF_APPLE_DRIVER stage=exit phase={phase} code={status}", flush=True)
    return status if status >= 0 else 128 - status


if __name__ == "__main__":
    if len(sys.argv) < 3:
        raise SystemExit("usage: run-parity-drive.py pin|cold COMMAND ...")
    sys.exit(run(sys.argv[1], sys.argv[2:]))
