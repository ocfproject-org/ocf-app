#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Exact held desktop successor. Never authorizes an Android/Apple lane or publishing."""
import argparse
import importlib.util
import json
import os
from pathlib import Path
import re
import urllib.error

_spec = importlib.util.spec_from_file_location('ocf_held_desktop_route', Path(__file__).with_name('route-guided-native-proof.py'))
R = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(R)
R.PR = 601
R.BRANCH = 'supervisor/guided-desktop-ordinary-20261230'
R.URL = 'https://api.github.com/repos/ocfproject-org/ocf-app/pulls/601'
PLATFORMS = frozenset(('linux', 'linux-app', 'windows', 'windows-sdk', 'windows-app', 'linux-package', 'windows-package'))
# This override belongs only to this exact desktop successor's private module.
R.PATTERN = re.compile(r'^<!-- ocf-guided-native-proof: (linux|linux-app|windows|windows-sdk|windows-app|linux-package|windows-package):([0-9a-f]{40}) -->$', re.M)

# Separate fixed review-only draft, reuses the existing package runner lanes.
_spec_review=importlib.util.spec_from_file_location('ocf_held_ordinary_review_route',Path(__file__).with_name('route-guided-native-proof.py'))
Q=importlib.util.module_from_spec(_spec_review);_spec_review.loader.exec_module(Q)
Q.PR=634;Q.BRANCH='supervisor/guided-desktop-ordinary-admission-20270101'
Q.URL='https://api.github.com/repos/ocfproject-org/ocf-app/pulls/634'
Q.PATTERN=re.compile(r'^<!-- ocf-guided-native-proof: (linux-package):([0-9a-f]{40}) -->$',re.M)

def select(event, attempt):
    router=Q if isinstance(event,dict) and event.get('number')==Q.PR else R
    result = router.route(event, attempt)
    if not result or result['platform'] not in PLATFORMS:
        return None
    if result['platform'] in ('windows-app','windows-package'):
        digest = R.WINDOWS_WEBVIEW2_SHA256
        if not isinstance(digest, str) or re.fullmatch(r'[0-9a-f]{64}', digest) is None:
            return None
        result['webview2_sha256'] = digest
    if router is Q:result['review_scope']='ordinary-candidate-634'
    return result

def metadata_token(env):
    token = env.pop(R.JOB_PR_TOKEN_ENV, None)
    if (env.get('GITHUB_ACTIONS') != 'true' or env.get('GITHUB_REPOSITORY') != R.REPO
            or env.get('GITHUB_EVENT_NAME') != 'pull_request'):
        raise SystemExit('Held: exact desktop job metadata context required')
    if not isinstance(token, str) or len(token) > 8192 or not re.fullmatch(r'[A-Za-z0-9._~+/-]+=*', token):
        raise SystemExit('Held: explicit desktop job PR read token missing or malformed')
    return token

def main():
    p = argparse.ArgumentParser(description=__doc__)
    group = p.add_mutually_exclusive_group(required=True)
    group.add_argument('--route-lane', choices=['desktop'])
    group.add_argument('--expect-platform', choices=sorted(PLATFORMS))
    args = p.parse_args()
    token = metadata_token(os.environ)
    path = Path(os.environ['GITHUB_EVENT_PATH'])
    if path.stat().st_size > 2 << 20:
        raise SystemExit('Held: event exceeds bound')
    selected = select(json.loads(path.read_bytes()), os.environ.get('GITHUB_RUN_ATTEMPT'))
    if selected is None:
        if args.expect_platform:
            raise SystemExit('Held: invalid exact desktop authorization')
        print('Held: no newly authorized exact desktop platform')
        return
    if args.expect_platform and selected['platform'] != args.expect_platform:
        raise SystemExit('Held: requested platform differs from exact desktop marker')
    try:
        router=Q if selected.get('review_scope')=='ordinary-candidate-634' else R
        current = router.read_live_bounded(token)
    except (urllib.error.URLError, OSError, ValueError, TypeError, KeyError):
        raise SystemExit('Held: live desktop draft metadata verification failed') from None
    if not router.live_matches(current, selected):
        raise SystemExit('Held: current exact desktop marker or identity changed')
    if args.expect_platform:
        print('Current exact held desktop marker verified for native entry')
        return
    with Path(os.environ['GITHUB_OUTPUT']).open('a', encoding='utf-8') as out:
        for key, value in selected.items():
            out.write(f'{key}={value}\n')
    print('One current held desktop platform authorized; no other lane')

if __name__ == '__main__':
    main()
