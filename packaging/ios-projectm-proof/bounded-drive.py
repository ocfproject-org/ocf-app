#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bound actual Flutter drive startup separately from the integration test."""
import argparse
import collections
import os
from pathlib import Path
import queue
import re
import signal
import subprocess
import threading
import time


def signal_group(process, sig):
    try:
        os.killpg(process.pid, sig)
    except ProcessLookupError:
        pass



# The pinned Dart driver writes "Unhandled exception:" and the exception
# body/stack on separate verbose lines. Preserve a bounded classification
# without copying arbitrary exception text, stack paths, VM URLs or payloads
# from the shared runner. A missing classification remains explicitly unknown.
_DRIVER_TYPES = (
    'TimeoutException', 'DriverError', 'SocketException', 'WebSocketException',
    'WebSocketChannelException', 'RPCError', 'RpcError', 'StateError',
    'FormatException', 'FileSystemException', 'NoSuchMethodError',
    'TypeError', 'ArgumentError', 'AssertionError',
)
_DRIVER_FRAMES = (
    'VMServiceFlutterDriver.sendCommand', 'FlutterDriver.requestData',
    'FlutterDriver.connect', 'VMServiceFlutterDriver.connect',
    'Response.fromJson', 'integrationDriver', 'VMServiceFlutterDriver.close',
    'FlutterDriver.close', 'main',
)
_VERBOSE_PREFIX = re.compile(r'^\s*\[\s*(?:[+-]?\d+\s*ms)?\s*\]\s*')


def exception_classification(line):
    text = _VERBOSE_PREFIX.sub('', line.strip(), count=1)
    text = text.removeprefix('Unhandled exception:').strip()
    original = text.startswith('Original error:')
    if original:
        text = text.removeprefix('Original error:').strip()
    prefix = 'original=' if original else 'error='
    if text.startswith('DriverError: Failed to fulfill RequestData due to remote error'):
        return prefix + 'DriverError.requestData.remote'
    if text.startswith('DriverError: Error in Flutter application:'):
        return prefix + 'DriverError.application'
    if text.startswith('Bad state:'):
        return prefix + 'StateError'
    for name in _DRIVER_TYPES:
        if re.match(r'^' + re.escape(name) + r'(?=[:(\s]|$)', text):
            return prefix + name
    if original and re.search(r'(?i)\b(?:connection|service) (?:is )?closed\b', text):
        return prefix + 'connection-closed'
    frame = re.match(r'^#\d+\s+([A-Za-z0-9_.]+)(?:\s|$)', text)
    if frame and frame[1] in _DRIVER_FRAMES:
        return 'frame=' + frame[1]
    return None

def run(command, startup_seconds, total_seconds, log):
    started = time.monotonic()
    discovered = False
    lines = queue.Queue()
    tail = collections.deque(maxlen=100)
    # The verbose simulator system log can bury the actual Flutter failure
    # well before process exit. Retain a separate bounded diagnostic tail;
    # never publish the raw runner log or ephemeral service URL.
    diagnostics = collections.deque(maxlen=80)
    exception_context = []
    exception_lines_left = 0
    exception_seen = False
    diagnostic_markers = (
        'VMServiceFlutterDriver:', 'Failure Details:', 'Failure in method:',
        'EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK', 'TestFailure',
        'Timed out:', 'Gallery terminal witness:', 'OCF gallery witness ',
        'Original pack terminal witness:',
        'Visual texture/PCM terminal witness:', 'OCF visual witness ',
        'Fullscreen terminal witness:', 'OCF fullscreen witness ',
        'Quick Play terminal witness:', 'OCF quick witness ',
        'Ordinary Play startup witness:', 'Expected:', 'Actual:', 'Which:',
        'ios_projectm_product_test.dart:', 'Unhandled exception:',
        'OCF proof stage:', 'PASS: actual', 'PASS: cold', 'PASS: altered',
        'All tests passed.', 'Error connecting to the service protocol',
    )
    with log.open('x', encoding='utf-8') as stream:
        process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                   text=True, encoding='utf-8', errors='replace', bufsize=1,
                                   start_new_session=True)

        def collect():
            try:
                for line in process.stdout:
                    stream.write(line)
                    stream.flush()
                    lines.put(line)
            finally:
                lines.put(None)

        reader = threading.Thread(target=collect, daemon=True)
        reader.start()
        reason = None
        try:
            while True:
                elapsed = time.monotonic() - started
                if elapsed >= total_seconds:
                    reason = 'total phase timeout'
                    break
                if not discovered and elapsed >= startup_seconds:
                    reason = 'VM service discovery timeout before actual driver'
                    break
                try:
                    line = lines.get(timeout=0.25)
                except queue.Empty:
                    continue
                if line is None:
                    break
                tail.append(line.rstrip())
                if any(marker in line for marker in diagnostic_markers):
                    diagnostics.append(line.rstrip())
                if 'Unhandled exception:' in line:
                    exception_seen = True
                    exception_lines_left = 32
                if exception_lines_left:
                    exception_lines_left -= 1
                    classified = exception_classification(line)
                    if classified and classified not in exception_context and len(exception_context) < 16:
                        exception_context.append(classified)
                # Exact trace in pinned Flutter protocol_discovery.dart.
                # The first install reports protocol discovery. Cold attach
                # deliberately reuses an already running loopback service, so
                # require the pinned driver's actual successful connection.
                if not discovered and ('VM Service URL on device:' in line or
                                       'VMServiceFlutterDriver: Connected to Flutter application.' in line):
                    discovered = True
                    print('Actual simulator VM service discovery observed.', flush=True)
            if reason:
                print('Flutter drive: ' + reason, flush=True)
                signal_group(process, signal.SIGTERM)
                try:
                    process.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    signal_group(process, signal.SIGKILL)
            result = process.wait()
            reader.join(timeout=10)
            if reason or result or not discovered:
                # Bounded diagnostic output. VM service URLs include ephemeral
                # auth paths; keep those in private runner scratch only.
                for line in tail:
                    print(re.sub(r'https?://[^\s]+', '[URL omitted]', line)[:1000])
                if diagnostics:
                    print('Retained bounded Flutter driver/test diagnostics:')
                    for line in diagnostics:
                        print(re.sub(r'https?://[^\s]+', '[URL omitted]', line)[:1000])
                if exception_seen:
                    print('OCF driver exception context (bounded classifications only):')
                    for token in exception_context or ['error=unclassified']:
                        print('OCF driver exception ' + token)
                return 1
            return 0
        finally:
            if process.poll() is None:
                signal_group(process, signal.SIGKILL)
                process.wait()
            reader.join(timeout=10)
            if not reader.is_alive():
                process.stdout.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--log', type=Path, required=True)
    parser.add_argument('--startup-seconds', type=float, default=240)
    parser.add_argument('--total-seconds', type=float, default=1140)
    parser.add_argument('command', nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command
    if command and command[0] == '--':
        command = command[1:]
    if (not command or not 0 < args.startup_seconds < args.total_seconds):
        parser.error('Require a command and positive ordered startup/total deadlines')
    raise SystemExit(run(command, args.startup_seconds, args.total_seconds, args.log))


if __name__ == '__main__':
    main()
