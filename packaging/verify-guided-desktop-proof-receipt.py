#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bounded synthetic desktop native proof receipt: retain failure, never promote it."""
import argparse
import base64
import hashlib
import json
from pathlib import Path
import re
import stat

MAX = 64 * 1024
SCENES = (('stillwater', 'stillwater'), ('stillwater', 'energyBar'),
          ('light-and-box', 'trip'), ('light-and-box', 'box'), ('paths', 'paths'))
PHASES = {'capability', 'create', 'initial-pixels', 'renderer-ready', 'offline',
          'cue', 'input', 'changed-pixels', 'suspend', 'resume-resize',
          'dispose', 'scene-complete', 'complete'}
PIXELS = {'frames', 'changes', 'width', 'height', 'samples', 'nonblack', 'varied', 'inputs'}
NATIVE = {'schemeServed', 'loadEvent', 'initAttempts', 'initResult', 'failedCode',
          'initialized', 'visible', 'snapshotPending', 'snapshotAttempts',
          'snapshotReturns', 'snapshotErrors', 'consecutiveCaptureErrors',
          'noAllocation', 'surfaceStatus', 'mapped', 'realized',
          'allocatedWidth', 'allocatedHeight', 'copyCalls', 'copyMissing',
          'copyPresented'}
RECEIPT = {'schema', 'source', 'terminal', 'passed', 'completed', 'receipts',
           'phase', 'activeScene', 'lastEvidence', 'failure'}
SCENE = {'scene', 'mode', 'before', 'changed', 'resized', 'disposed',
         'syntheticFetch', 'cueReadback', 'pathsCameraReadback'}

def require(ok):
    if not ok:
        raise ValueError('invalid bounded desktop proof checkpoint')

def integer(v, lo, hi):
    return type(v) is int and lo <= v <= hi

def pixels(value, empty=False, platform="linux"):
    require(isinstance(value, dict))
    if empty and not value:
        return
    require(platform in ('linux','windows'))
    require(value.keys() == (PIXELS | NATIVE if platform == 'linux' else PIXELS))
    require(all(integer(v, -1 if k in {'loadEvent', 'initResult', 'surfaceStatus'} else 0, 10**9)
                for k, v in value.items()))
    require(value['width'] <= 1920 and value['height'] <= 1080)
    # Proof-only Linux native evidence added on the real host, not from a
    # caller-provided screenshot or guessed status. Failure can precede it.
    if platform == 'linux':
        require(all(value[k] in (0, 1) for k in
                    ('initialized', 'visible', 'snapshotPending', 'mapped', 'realized')))
        require(value['failedCode'] in range(6) and value['initResult'] in (-1, 0, 1))

def scene(value, i, platform="linux"):
    require(isinstance(value, dict) and value.keys() == SCENE)
    require((value['scene'], value['mode']) == SCENES[i])
    require(value['disposed'] is True and value['syntheticFetch'] == 'rejected'
            and value['cueReadback'] is True and value['pathsCameraReadback'] is (i == 4))
    for name in ('before', 'changed', 'resized'):
        pixels(value[name], platform=platform)
    before, changed, resized = (value[k] for k in ('before', 'changed', 'resized'))
    require(before['frames'] >= 3 and before['nonblack'] > 20 and before['varied'] > 20)
    require(changed['changes'] > before['changes'] and changed['inputs'] >= 3)
    require(resized['frames'] > changed['frames'] and resized['width'] != changed['width']
            and resized['varied'] > 20)

def distinct_pairs(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result)
        result[key] = value
    return result

def checkpoint(raw, source, platform="linux"):
    require(0 < len(raw) <= MAX and platform in ("linux","windows")
            and re.fullmatch(r"[a-f0-9]{40}", source) is not None)
    v = json.loads(raw, object_pairs_hook=distinct_pairs)
    require(isinstance(v, dict) and v.keys() == RECEIPT)
    require(type(v['schema']) is int and v['schema'] == 1 and v['source'] == source and type(v['terminal']) is bool
            and type(v['passed']) is bool and integer(v['activeScene'], -1, 4)
            and v['phase'] in PHASES and v['failure'] in (None, 'timeout', 'platform', 'assertion', 'other')
            and integer(v['completed'], 0, 5) and isinstance(v['receipts'], list)
            and len(v['receipts']) == v['completed'])
    for i, row in enumerate(v['receipts']):
        scene(row, i, platform)
    pixels(v['lastEvidence'], empty=True, platform=platform)
    if v['passed']:
        require(v['terminal'] is True and v['failure'] is None and v['phase'] == 'complete'
                and v['completed'] == 5 and v['activeScene'] == 4)
    elif v['terminal']:
        require(v['failure'] is not None)
    else:
        require(v['failure'] is None)
    return v

def result(app, source, code, platform="linux"):
    require(re.fullmatch(r'[a-f0-9]{40}', source) is not None
            and platform in ('linux','windows'))
    if platform == 'windows':
        # .NET Process.ExitCode is signed Int32; retain the bounded actual
        # native value (including crash codes), never turn it into success.
        exit_code = int(code) if re.fullmatch(r'(?:0|-?[1-9][0-9]{0,9})', code) else None
        if exit_code is not None and not -(2**31) <= exit_code < 2**31:
            exit_code = None
    else:
        exit_code = int(code) if re.fullmatch(r'[0-9]{1,3}', code) else None
        if exit_code is not None and exit_code > 255:
            exit_code = None
    out = {'schema': 1, 'source': source, 'nativeProcessExitCode': exit_code,
           'passed': False, 'status': 'missing-checkpoint', 'observations': None}
    if platform == 'windows':
        out['platform'] = 'windows'
        out['originalSha256'] = None
        out['originalBase64'] = None
    try:
        mode = app.lstat().st_mode
        require(stat.S_ISREG(mode) and 0 < app.stat().st_size <= MAX)
        with app.open('rb') as f:
            raw = f.read(MAX + 1)
        data = checkpoint(raw, source, platform)
        if platform == 'windows':
            # Preserve the original <=64 KiB native bytes recoverably in
            # the same bounded artifact, only after closed schema/source
            # validation. Never upload the raw checkpoint path separately.
            out['originalSha256'] = hashlib.sha256(raw).hexdigest()
            out['originalBase64'] = base64.b64encode(raw).decode('ascii')
        out['observations'] = data
        out['passed'] = exit_code == 0 and data['terminal'] and data['passed']
        out['status'] = 'passed' if out['passed'] else 'native-proof-held'
    except FileNotFoundError:
        pass
    except (OSError, ValueError, TypeError, OverflowError, RecursionError):
        out['status'] = 'invalid-checkpoint'
    return out

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('app_receipt', type=Path)
    p.add_argument('output', type=Path)
    p.add_argument('--source', required=True)
    p.add_argument('--exit-code', required=True)
    p.add_argument('--platform', choices=('linux','windows'), default='linux')
    a = p.parse_args()
    value = result(a.app_receipt, a.source, a.exit_code, a.platform)
    with a.output.open('x', encoding='utf-8') as stream:
        json.dump(value, stream, sort_keys=True, separators=(',', ':'))
        stream.write('\n')
    print('Guided ' + a.platform + ' native proof: ' + value['status'])
    if not value['passed']:
        raise SystemExit(1)

if __name__ == '__main__':
    main()
