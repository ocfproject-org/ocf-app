#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact held Apple successor. Never authorizes another lane or publishing."""
import argparse
import importlib.util
import json
import os
from pathlib import Path
import re
import urllib.error

_spec = importlib.util.spec_from_file_location('ocf_held_apple_route', Path(__file__).with_name('route-guided-native-proof.py'))
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
R.PR = 0  # Replaced only with the verified existing draft number before dispatch.
R.BRANCH = 'supervisor/guided-apple-native-successor-20261231'
R.URL = 'https://api.github.com/repos/ocfproject-org/ocf-app/pulls/0'
PLATFORMS = frozenset(('ios', 'macos'))
R.PATTERN = re.compile(r'^<!-- ocf-guided-native-proof: (ios|macos):([0-9a-f]{40}) -->$', re.M)

def select(event, attempt):
    if R.PR <= 0:
        return None
    result = R.route(event, attempt)
    return result if result and result['platform'] in PLATFORMS else None

def metadata_token(env):
    token = env.pop(R.JOB_PR_TOKEN_ENV, None)
    if (env.get('GITHUB_ACTIONS') != 'true' or env.get('GITHUB_REPOSITORY') != R.REPO
            or env.get('GITHUB_EVENT_NAME') != 'pull_request'):
        raise SystemExit('Held: exact apple job metadata context required')
    if not isinstance(token, str) or len(token) > 8192 or not re.fullmatch(r'[A-Za-z0-9._~+/-]+=*', token):
        raise SystemExit('Held: explicit apple job PR read token missing or malformed')
    return token

def main():
    p = argparse.ArgumentParser(description=__doc__)
    group = p.add_mutually_exclusive_group(required=True)
    group.add_argument('--route-lane', choices=['apple'])
    group.add_argument('--expect-platform', choices=sorted(PLATFORMS))
    args = p.parse_args()
    token = metadata_token(os.environ)
    path = Path(os.environ['GITHUB_EVENT_PATH'])
    if path.stat().st_size > 2 << 20:
        raise SystemExit('Held: event exceeds bound')
    selected = select(json.loads(path.read_bytes()), os.environ.get('GITHUB_RUN_ATTEMPT'))
    if selected is None:
        if args.expect_platform:
            raise SystemExit('Held: invalid exact apple authorization')
        print('Held: no newly authorized exact apple platform')
        return
    if args.expect_platform and selected['platform'] != args.expect_platform:
        raise SystemExit('Held: requested platform differs from exact apple marker')
    try:
        current = R.read_live_bounded(token)
    except (urllib.error.URLError, OSError, ValueError, TypeError, KeyError):
        raise SystemExit('Held: live apple draft metadata verification failed') from None
    if not R.live_matches(current, selected):
        raise SystemExit('Held: current exact apple marker or identity changed')
    if args.expect_platform:
        print('Current exact held apple marker verified for native entry')
        return
    with Path(os.environ['GITHUB_OUTPUT']).open('a', encoding='utf-8') as out:
        for key, value in selected.items():
            out.write(f'{key}={value}\n')
    print('One current held apple platform authorized; no other lane')

if __name__ == '__main__':
    main()
