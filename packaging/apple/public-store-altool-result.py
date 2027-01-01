#!/usr/bin/env python3
"""Bounded fixed-token provider result for the exact signed ordinary payload."""
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import sys

P = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('diag', P / 'mac-store-validation-diagnostic.py')
diag = importlib.util.module_from_spec(spec)
spec.loader.exec_module(diag)

def result(platform, stage, raw, rc, payload_sha):
    if platform not in ('IOS', 'MAC_OS') or stage not in ('validation', 'upload') or not re.fullmatch(r'[a-f0-9]{64}', payload_sha):
        raise ValueError('Invalid exact delivery witness')
    value = diag.classify(raw, rc)
    value.update(platform=platform, stage=stage, payload_sha256=payload_sha,
                 private_log_sha256=hashlib.sha256(raw).hexdigest(),
                 outcome='COMMAND_ACCEPTED' if rc == 0 else 'COMMAND_NOT_CONFIRMED')
    return value

if __name__ == '__main__':
    try:
        platform, stage, file, rc, digest = sys.argv[1:]
        print('APPLE_ALTOOL_RESULT ' + json.dumps(result(platform, stage, diag.read_private(Path(file)), int(rc), digest), sort_keys=True, separators=(',', ':')))
    except (ValueError, TypeError, KeyError, OSError, OverflowError, RecursionError):
        sys.exit('Apple altool result unavailable; private log withheld.')
