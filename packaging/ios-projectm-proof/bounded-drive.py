#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bound actual Flutter drive startup separately from the integration test."""
import argparse
import collections
import json
import importlib.util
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
    'TypeError', 'ArgumentError', 'AssertionError', 'TestFailure', 'PlatformException',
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
    if re.fullmatch(r'The following (?:TestFailure|PlatformException|TimeoutException|AssertionError) was thrown(?:.*):', text):
        return prefix + text.split()[2]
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

# Closed catalog witness fields only. Raw simulator lines never enter this
# artifact. Checkpoints are overwritten (constant memory), not accumulated.
_CATALOG_PHASES = ('before','select','pcm','frame','complete')
_CHECKPOINT = re.compile(r'^OCF catalog checkpoint ordinal=(-?\d{1,3}) accepted=(\d{1,3}) phase=(before|select|pcm|frame|complete)$')
_WITNESS = re.compile(r'^OCF catalog witness ([A-Za-z.]+)=([^\s]{1,96})$')
_CATALOG_NUMBER = {'ordinal','accepted','expectedId','beforeSequence','beforePCM','selectedSequence',
    'packPresetCount','packTextureCount','failureElapsedMs','selection.requests','selection.ordinal','frame.textureId','frame.sequence','frame.rendererStage',
    'frame.acceptedPCMFrames','frame.width','frame.height','frame.lit','frame.varying'}
_CATALOG_BOOLEAN = {'selected','selection.foreground','selection.hasSession','selection.selecting','selection.failed','frame.animate','frame.failed'}
_CATALOG_ENUM = {'failureKind':('timeout','platform','assertion','other'), 'phase':_CATALOG_PHASES,'packState':('working','ready','missing','error'), 'selection.state':('not-requested','requested','session-rejected','session-unavailable','selection-in-flight','background-rejected','choice-unresolved','native-selecting','renderer-rejected','frame-rejected','accepted'),
    'frame.selectionPhase':('not-started','context-entry','selection-context-rejected','validate-path','selection-path-rejected','texture-directory','load-original','original-loaded','load-compatible-equations','restore-texture-directory','selected','rejected','selection-original-callback','selection-compatibility-callback','selection-native-exception','selection-path-or-restore-exception','render-context-entry','render-context-rejected','render-samples-rejected','allocate-pixel-buffer','frame-buffer-pool-busy','frame-buffer-allocation-rejected','render-frame','read-pixels','copy-pixels','frame-rejected','frame-preset-callback','frame-buffer-layout','frame-native-exception','frame-published')}
_CATALOG_HASHES = {'presetPackSha':'4479bbd10e4f4a005d636f7b0ed26004042541a62a925ca97e12ff13765b688d', 'texturePackSha':'38e93612f79a313830480d7458d8eb065d2b67992211a5dd0c92ef87b8607f6a'}


def catalog_record(line, evidence):
    from catalog_sample import valid_checkpoint
    text = _VERBOSE_PREFIX.sub('', line.strip(), count=1)
    cp = _CHECKPOINT.fullmatch(text)
    if cp:
        ordinal, accepted, phase = int(cp[1]), int(cp[2]), cp[3]
        if valid_checkpoint(ordinal,accepted,phase,evidence.get('catalogScope','exhaustive')):
            evidence['checkpoint'] = {'ordinal':ordinal,'accepted':accepted,'phase':phase}
            return True
        return False
    row = _WITNESS.fullmatch(text)
    if not row: return
    key, value = row[1], row[2]
    if key not in _CATALOG_NUMBER | _CATALOG_BOOLEAN | set(_CATALOG_ENUM) | set(_CATALOG_HASHES): return
    if value == 'null': parsed = None
    elif key == 'failureElapsedMs' and re.fullmatch(r'\d{1,7}',value) and int(value)<=5520000: parsed=int(value)
    elif key in _CATALOG_NUMBER-{'failureElapsedMs'} and re.fullmatch(r'-?\d{1,18}', value): parsed = int(value)
    elif key in _CATALOG_BOOLEAN and value in ('true','false'): parsed = value == 'true'
    elif key in _CATALOG_ENUM and (value in _CATALOG_ENUM[key] or key == 'frame.selectionPhase' and re.fullmatch(r'frame-(?:gl-error|buffer-lock)-[+-]?\d{1,10}', value)): parsed = value
    elif key in _CATALOG_HASHES and value == _CATALOG_HASHES[key]: parsed = value
    else: return
    evidence['terminal'][key] = parsed
    return True


class ContinuousProgressWatchdog:
    """Long first phase only: unchanged absolute cap + bounded no-progress.

    Existing catalog PCM checkpoint may span eight serial 30s calls. 300s
    allows that existing maximum plus observation margin; advancing source-
    bound checkpoints never extend the outer phase deadline.
    """
    def __init__(self, read_checkpoint):
        self.read_checkpoint=read_checkpoint
        self.last_time=None
        self.next_poll=0
        self.step=0
        self.elapsed_ms=0

    def stale(self, now):
        if self.last_time is None:self.last_time=now
        if now>=self.next_poll:
            self.next_poll=now+1
            try:row=self.read_checkpoint()
            except OSError:row=None
            if row is not None and row['step']>self.step and row['elapsedMs']>=self.elapsed_ms:
                self.step=row['step'];self.elapsed_ms=row['elapsedMs'];self.last_time=now
        return now-self.last_time>=300


def continuous_watchdog(container,source):
    # Reuse the exact existing closed bounded capture validator; exitcode 1
    # means read-only diagnostic access, never remove the app's witness.
    spec=importlib.util.spec_from_file_location('capture_progress',Path(__file__).with_name('capture-proof-progress.py'))
    reader=importlib.util.module_from_spec(spec);spec.loader.exec_module(reader)
    return ContinuousProgressWatchdog(lambda:reader.capture(container,source,'first',1,continuous_intel=True)['checkpoint'])


class ShardProgressWatchdog:
    """Fail a stagnant owned shard sooner; never extend the existing cap."""
    setup=('setup-welcome','setup-app','setup-library','setup-pack','setup-renderer','setup-renderer-id','setup-state','setup-invalid-preset')
    phases=('before','select','select-ack','select-status','select-checks','select-frame','pcm','frame')
    terminal=('complete','presets-visited','native-close','post-close-frame','post-close-catalog','response-ready')
    def __init__(self, read_checkpoint):
        self.read_checkpoint=read_checkpoint
        self.last_time=None
        self.next_poll=0
        self.step=-1

    def stale(self, now):
        if self.last_time is None:self.last_time=now
        if now>=self.next_poll:
            self.next_poll=now+1
            try:row=self.read_checkpoint()
            except (OSError,ValueError,TypeError,KeyError):row=None
            if row is not None:
                phase=row['phase']
                step=(self.setup.index(phase) if phase in self.setup else len(self.setup)+len(self.phases)*row['accepted']+ (self.terminal.index(phase) if phase in self.terminal else self.phases.index(phase)))
                if step>self.step:
                    self.step=step;self.last_time=now
        # A PCM phase may include eight serial 30-second deadlines. Keep their
        # full existing 240 seconds plus margin. Setup/invalid progress does
        # not grant a longer test or a qualification.
        return now-self.last_time>=300


def shard_watchdog(config,source,run_id,shard):
    path=Path(config)
    if path.name!='.ocf-ios-projectm-catalog-shard.json' or not path.is_file() or path.is_symlink():
        raise ValueError('Expected owned exact shard config')
    from catalog_shard_host import failure_checkpoint,read_json
    row=read_json(path,4096)
    if row.get('source')!=source or row.get('runId')!=run_id or row.get('shard')!=shard or row.get('runAttempt')!=1:
        raise ValueError('Wrong shard progress identity')
    return ShardProgressWatchdog(lambda:failure_checkpoint(Path('/dev/null'),source,run_id,shard,'driver',path)['checkpoint'])


def run(command, startup_seconds, total_seconds, log, *, catalog_path=None, source=None, phase=None, progress_watchdog=None, catalog_scope='exhaustive'):
    started = time.monotonic()
    catalog = {'schema':1,'source':source,'driver_phase':phase,'catalogScope':catalog_scope,'checkpoint':None,'terminal':{},'driver_finished':False,'driver_success':False,'native_catalog_qualified':False,'expected_manifest_sha256':dict(_CATALOG_HASHES),
               'vm_service_discovered':False,'driver_health_connected':False,'integration_response_observed':False}
    def save_catalog():
        if catalog_path is not None:
            staged=catalog_path.with_name(catalog_path.name+'.tmp')
            staged.write_text(json.dumps(catalog,sort_keys=True,indent=2)+'\n')
            staged.replace(catalog_path)
    if catalog_path is not None:
        with catalog_path.open('x') as f: json.dump(catalog,f,sort_keys=True,indent=2)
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
        'Catalog terminal witness:',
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
                if discovered and progress_watchdog is not None and progress_watchdog.stale(time.monotonic()):
                    reason = 'owned shard proof progress stalled for 300 seconds' if isinstance(progress_watchdog,ShardProgressWatchdog) else 'continuous proof progress stalled for 300 seconds'
                    break
                try:
                    line = lines.get(timeout=0.25)
                except queue.Empty:
                    continue
                if line is None:
                    break
                if 'OCF catalog checkpoint ' in line or 'OCF catalog witness ' in line:
                    # Only allowlisted structured fields reach diagnostics or
                    # the public artifact, never the untrusted raw marker line.
                    if catalog_record(line,catalog): save_catalog()
                    continue
                tail.append(line.rstrip())
                if any(marker in line for marker in diagnostic_markers):
                    diagnostics.append(line.rstrip())
                if 'Unhandled exception:' in line or 'EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK' in line:
                    exception_seen = True
                    exception_lines_left = 32
                if exception_lines_left:
                    exception_lines_left -= 1
                    classified = exception_classification(line)
                    if classified and classified not in exception_context and len(exception_context) < 16:
                        exception_context.append(classified)
                if 'VMServiceFlutterDriver: Connected to Flutter application.' in line:
                    # Pinned VMServiceFlutterDriver emits this only after
                    # extension availability and successful checkHealth().
                    catalog['driver_health_connected']=True
                    save_catalog()
                driver_text = _VERBOSE_PREFIX.sub('',line.strip(),count=1)
                if driver_text == 'All tests passed.' or driver_text.startswith('Failure Details:'):
                    catalog['integration_response_observed']=True
                    save_catalog()
                # Exact trace in pinned Flutter protocol_discovery.dart.
                # The first install reports protocol discovery. Cold attach
                # deliberately reuses an already running loopback service, so
                # require the pinned driver's actual successful connection.
                if not discovered and ('VM Service URL on device:' in line or
                                       'VMServiceFlutterDriver: Connected to Flutter application.' in line):
                    discovered = True
                    catalog['vm_service_discovered']=True
                    save_catalog()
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
            catalog['driver_finished'] = True
            catalog['driver_success'] = not reason and result == 0 and discovered
            save_catalog()
            if reason or result or not discovered:
                # Latest fixed catalog evidence survives even if the test did
                # not produce a normal integration receipt.
                if catalog['checkpoint'] is not None or catalog['terminal']:
                    print('OCF catalog bounded evidence: '+json.dumps(catalog,sort_keys=True))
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
            save_catalog()
            if process.poll() is None:
                signal_group(process, signal.SIGKILL)
                process.wait()
            reader.join(timeout=10)
            if not reader.is_alive():
                process.stdout.close()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--log', type=Path, required=True)
    parser.add_argument('--catalog-evidence', type=Path)
    parser.add_argument('--catalog-scope', choices=('representative','exhaustive'), default='exhaustive')
    parser.add_argument('--source')
    parser.add_argument('--phase', choices=('first','cold','corrupt'))
    parser.add_argument('--budget',choices=('standard','continuous-intel'),default='standard')
    parser.add_argument('--progress-container',type=Path)
    parser.add_argument('--shard-config',type=Path)
    parser.add_argument('--shard-run',type=int)
    parser.add_argument('--shard-index',type=int)
    parser.add_argument('--startup-seconds', type=float, default=240)
    parser.add_argument('--total-seconds', type=float, default=1140)
    parser.add_argument('command', nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command
    if command and command[0] == '--':
        command = command[1:]
    if (not command or not 0 < args.startup_seconds < args.total_seconds):
        parser.error('Require a command and positive ordered startup/total deadlines')
    if args.catalog_scope=='representative' and (args.budget!='standard' or args.catalog_evidence is None):
        parser.error('Representative catalog scope requires the ordinary bounded evidence route')
    if args.catalog_evidence is not None and (not args.source or not re.fullmatch(r'[0-9a-f]{40}',args.source) or not args.phase):
        parser.error('Catalog evidence requires exact source and driver phase')
    watchdog=None
    if args.budget=='continuous-intel':
        if (args.phase!='first' or args.total_seconds!=5520 or args.startup_seconds!=240 or
                args.progress_container is None or args.catalog_evidence is None or
                args.source is None or not re.fullmatch(r'[0-9a-f]{40}',args.source)):
            parser.error('Continuous Intel proof requires fixed first-phase budget and exact owned progress container')
        watchdog=continuous_watchdog(args.progress_container,args.source)
    elif args.progress_container is not None:
        parser.error('Progress monitor requires continuous Intel budget')
    if any(v is not None for v in (args.shard_config,args.shard_run,args.shard_index)):
        if (args.budget!='standard' or args.catalog_evidence is not None or args.phase is not None or
                args.total_seconds!=1140 or args.startup_seconds!=240 or args.shard_config is None or
                args.shard_run is None or args.shard_run<=0 or args.shard_index not in range(8) or
                args.source is None or not re.fullmatch(r'[0-9a-f]{40}',args.source)):
            parser.error('Shard progress requires exact standard budget and source-bound owned config')
        watchdog=shard_watchdog(args.shard_config,args.source,args.shard_run,args.shard_index)
    raise SystemExit(run(command, args.startup_seconds, args.total_seconds, args.log,
        catalog_path=args.catalog_evidence,source=args.source,phase=args.phase,progress_watchdog=watchdog,catalog_scope=args.catalog_scope))


if __name__ == '__main__':
    main()
