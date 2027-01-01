#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bound one real native Flutter integration driver; never emit its raw VM URL."""
import argparse
import os
from pathlib import Path
import re
import signal
import subprocess

def run(log, command, deadline=1000):
    if not command or not 0 < deadline <= 1100:
        raise ValueError('Invalid held driver bounds')
    with log.open('x',encoding='utf-8') as f:
        process=subprocess.Popen(command,stdout=f,stderr=subprocess.STDOUT,start_new_session=True)
        try:
            status=process.wait(timeout=deadline)
        except subprocess.TimeoutExpired:
            print('GUIDED_APPLE_DRIVER_TIMEOUT',flush=True)
            try: os.killpg(process.pid,signal.SIGTERM)
            except ProcessLookupError: pass
            try: process.wait(timeout=10)
            except subprocess.TimeoutExpired:
                try: os.killpg(process.pid,signal.SIGKILL)
                except ProcessLookupError: pass
                process.wait()
            status=124
    if status:
        # Failure messages can span lines; retain only a bounded synthetic
        # failure context, never the raw driver log or loopback service URL.
        matches=[]; context=0
        with log.open(encoding='utf-8',errors='replace') as f:
            for line in f:
                trigger=any(s in line for s in ('GUIDED_APPLE_', 'TestFailure','Expected:', 'Actual:', 'EXCEPTION CAUGHT', 'Timed out', 'Error connecting', 'Error:'))
                if trigger or context:
                    clean=re.sub(r'(?:https?|wss?)://[^\s]+','[URL omitted]',line.rstrip())
                    clean=re.sub(r'/Users/[^\s:]+(?=:[0-9]+:[0-9]+)','[runner path omitted]',clean)
                    clean=re.sub(r'/Users/[^\s]+','[runner path omitted]',clean)
                    matches.append(clean[:1000]);matches=matches[-50:]
                context=12 if trigger else max(0,context-1)
        print('\n'.join(matches));return status if status>0 else 128-status
    print('GUIDED_APPLE_DRIVER_PASS',flush=True);return 0

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--log',required=True,type=Path);p.add_argument('command',nargs=argparse.REMAINDER);a=p.parse_args()
    raise SystemExit(run(a.log,a.command[1:] if a.command and a.command[0]=='--' else a.command))
