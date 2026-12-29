#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Fail-closed, credential-free routing for the existing exact held PR 591."""
import argparse
import json
import math
import os
from pathlib import Path
import re
import time
import urllib.error
import urllib.request

REPO = 'ocfproject-org/ocf-app'
BRANCH = 'supervisor/guided-visual-main-sanitized'
PR = 591
BASE = 'main'
MARKER = 'ocf-guided-native-proof:'
MARKER_FAMILY = re.compile(r'\bocf-guided-(?:native-proof|apple-host|desktop-host)\b', re.I)
PATTERN = re.compile(r'^<!-- ocf-guided-native-proof: (ios|macos|linux|linux-app|windows|android|android-tv|android-migration|windows-sdk|android-splits|android-splits-play-arm64|android-splits-play-only):([0-9a-f]{40}) -->$', re.M)
# Held native qualification ONLY: exact official Microsoft.Web.WebView2
# 1.0.2903.40 bytes independently reviewed after actual signature-only run
# 52486333349 / job 162373248038 (source eb63bf1, artifact 18130376575).
# A PR body may never provide the hash. The native job repeats the same
# strict signature verification against fresh bytes before SDK staging.
# This is not the separate protected production signature-receipt policy.
WINDOWS_WEBVIEW2_SHA256 = 'ef128016dd1e51c59178c827ed5b8aa3322c57afa8675d930f8109505542ad74'
URL = 'https://api.github.com/repos/ocfproject-org/ocf-app/pulls/591'
MAX_BODY = 65536
ANDROID_SPLIT_MODES = {
    'android-splits': ('play', 'armv7', 'arm64', 'x64'),
    'android-splits-play-arm64': ('play', 'arm64'),
    'android-splits-play-only': ('play',),
}
ROUTE_LANES = {
    'apple': frozenset(('ios', 'macos')),
    'desktop': frozenset(('linux', 'linux-app', 'windows', 'windows-sdk')),
    'android': frozenset(('android','android-tv')),
    'android-migration': frozenset(('android-migration',)),
    'android-splits': frozenset(ANDROID_SPLIT_MODES),
}

class LiveMetadataError(ValueError):
    """Closed diagnostic reasons only; never expose metadata or URLs."""

def marker(body):
    if not isinstance(body, str) or len(body) > MAX_BODY:
        return None
    if len(MARKER_FAMILY.findall(body)) != 1:
        return None
    matches = PATTERN.findall(body)
    return matches[0] if len(matches) == 1 else None

def exact_pr(pr):
    try:
        return (pr['number'] == PR and pr['draft'] is True and pr['state'] == 'open'
                and pr['head']['repo']['full_name'] == REPO and pr['head']['ref'] == BRANCH
                and pr['base']['repo']['full_name'] == REPO and pr['base']['ref'] == BASE
                and isinstance(pr['head']['sha'], str)
                and re.fullmatch(r'[0-9a-f]{40}', pr['head']['sha']) is not None)
    except (KeyError, TypeError):
        return False

def route(event, attempt):
    try:
        if (attempt != '1' or event['action'] != 'edited'
                or event['repository']['full_name'] != REPO or event['number'] != PR):
            return None
        pr = event['pull_request']
        old = event['changes']['body']['from']
        if not exact_pr(pr) or (old is not None and not isinstance(old, str)):
            return None
        if isinstance(old, str) and len(old) > MAX_BODY:
            return None
        selected = marker(pr['body'])
        if selected is None:
            return None
        platform, sha = selected
        if sha != pr['head']['sha']:
            return None
        # Re-editing an unrelated paragraph with the old authorization still
        # present cannot requeue this platform. Remove/replace marker first.
        if f'<!-- {MARKER} {platform}:{sha} -->' in (old or ''):
            return None
        if platform == 'windows':
            digest = WINDOWS_WEBVIEW2_SHA256
            if not isinstance(digest, str) or re.fullmatch(r'[0-9a-f]{64}', digest) is None:
                return None
        return {'platform': platform, 'source': sha,
                'webview2_sha256': WINDOWS_WEBVIEW2_SHA256 if platform == 'windows' else ''}
    except (KeyError, TypeError):
        return None

def live_matches(current, selected):
    return (exact_pr(current) and current['head']['sha'] == selected['source']
            and marker(current.get('body')) == (selected['platform'], selected['source']))

def read_live():
    # Fixed public metadata endpoint, no Auth header, no credential or PR body
    # passed into a shell. If private, rate-limited, redirected, unavailable,
    # malformed, or stale, no native runner may proceed.
    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            return None
    request = urllib.request.Request(URL, headers={'Accept':'application/vnd.github+json',
                                                    'User-Agent':'ocf-held-guided-proof',
                                                    'Cache-Control':'no-cache, max-age=0',
                                                    'Pragma':'no-cache'})
    opener = urllib.request.build_opener(NoRedirect())
    with opener.open(request, timeout=15) as response:
        raw = response.read((1 << 20) + 1)
        if response.geturl() != URL:
            raise LiveMetadataError('redirect')
        if len(raw) > 1 << 20:
            raise LiveMetadataError('response-bound')
    return json.loads(raw)

# One server-directed retry at most, bounded by the runner's proof deadline.
# GitHub REST rate-limit guidance requires honoring both Retry-After and reset.
# Never retry an ordinary denial, mismatching response, or malformed metadata.
MAX_RATE_WAIT = 180
# Diagnostic only: never shorten a longer server wait to this maximum.
MAX_RATE_HINT = 86400

def rate_wait(error, now, *, report_excess=False):
    if error.code not in (403, 429):
        return 'http-other', None
    headers = error.headers or {}
    retry = headers.get('Retry-After')
    remaining = headers.get('X-RateLimit-Remaining')
    reset = headers.get('X-RateLimit-Reset')
    # HTTPMessage handles header casing; mocked mappings use canonical names.
    if remaining == '0':
        if not isinstance(reset, str) or not re.fullmatch(r'[0-9]{1,12}', reset):
            return 'http-rate-reset-invalid', None
        delay = max(1, math.ceil(int(reset) - now) + 1)
    elif retry is not None:
        delay = 1
    elif error.code == 429:
        delay = 61
    else:
        return 'http-denied', None
    if retry is not None:
        if not isinstance(retry, str) or not re.fullmatch(r'[0-9]{1,9}', retry):
            return 'http-rate-retry-invalid', None
        delay = max(delay, int(retry) + 1)
    if delay <= MAX_RATE_WAIT:
        return 'http-rate-wait', delay
    # Print only derived bounded integers, never raw headers, URLs or text.
    # A larger/unrepresentable wait gets no misleading truncated hint.
    if report_excess and MAX_RATE_WAIT < delay <= MAX_RATE_HINT and 0 <= now <= 4102444800:
        print(f'Held rate hint: wait_seconds={delay} not_before_epoch_seconds={math.ceil(now)+delay}')
    return 'http-rate-wait-exceeds-bound', None

def read_live_bounded():
    try:
        return read_live()
    except urllib.error.HTTPError as exc:
        if exc.code not in (403, 429):
            raise
        reason, delay = rate_wait(exc, time.time(), report_excess=True)
        if delay is None:
            raise LiveMetadataError(reason) from None
        print('Live metadata rate-limited; honoring one bounded server-directed wait')
        time.sleep(delay)
    try:
        return read_live()
    except urllib.error.HTTPError as exc:
        if exc.code in (403, 429):
            rate_wait(exc, time.time(), report_excess=True)
            raise LiveMetadataError('http-rate-or-denied-after-wait') from None
        raise

def main():
    p = argparse.ArgumentParser(description=__doc__)
    mode = p.add_mutually_exclusive_group()
    mode.add_argument('--expect-platform', choices=['ios','macos','linux','linux-app','windows','android','android-tv','android-migration','windows-sdk',*ANDROID_SPLIT_MODES])
    mode.add_argument('--route-lane', choices=tuple(ROUTE_LANES))
    p.add_argument('--expect-split-mode', choices=ANDROID_SPLIT_MODES['android-splits'])
    args = p.parse_args()
    if args.expect_platform in ('android-splits-play-arm64','android-splits-play-only') and args.expect_split_mode is None:
        p.error('Selective Android split preflight requires one explicit scoped mode')
    if args.expect_split_mode is not None and args.expect_split_mode not in ANDROID_SPLIT_MODES.get(args.expect_platform, ()):
        p.error('Requested Android split mode is outside the fixed selected platform scope')
    path = Path(os.environ['GITHUB_EVENT_PATH'])
    if path.stat().st_size > 2 << 20:
        raise SystemExit('Held: event exceeds bound')
    selected = route(json.loads(path.read_bytes()), os.environ.get('GITHUB_RUN_ATTEMPT'))
    if selected is None:
        if args.expect_platform:
            raise SystemExit('Held: invalid, stale or absent exact platform authorization')
        print('Held: no newly authorized exact platform')
        return
    if args.route_lane and selected['platform'] not in ROUTE_LANES[args.route_lane]:
        print('Held: exact event marker belongs to a different native proof lane')
        return
    if args.expect_platform and selected['platform'] != args.expect_platform:
        raise SystemExit('Held: requested platform differs from exact marker')
    try:
        current = read_live_bounded()
    except urllib.error.HTTPError as exc:
        # No response details, URL, raw body, headers or credentials in logs.
        code = exc.code
        reason = ('http-rate-or-denied' if code in (403, 429) else
                  'http-unavailable' if isinstance(code, int) and 500 <= code <= 599 else
                  'http-redirect' if isinstance(code, int) and 300 <= code <= 399 else
                  'http-other')
        raise SystemExit(f'Held: live exact draft verification failed ({reason})') from None
    except LiveMetadataError as exc:
        allowed = ('redirect', 'response-bound', 'http-denied',
                   'http-rate-reset-invalid', 'http-rate-retry-invalid',
                   'http-rate-wait-exceeds-bound', 'http-rate-or-denied-after-wait')
        reason = str(exc) if str(exc) in allowed else 'response-invalid'
        raise SystemExit(f'Held: live exact draft verification failed ({reason})') from None
    except OSError:
        raise SystemExit('Held: live exact draft verification failed (transport)') from None
    except (ValueError, TypeError, KeyError):
        raise SystemExit('Held: live exact draft verification failed (metadata-invalid)') from None
    if not live_matches(current, selected):
        # A changed/revoked marker, head, or draft identity must hold outright;
        # do not retry mismatching content or rely on the event snapshot.
        reason = ('draft-identity' if not exact_pr(current) else
                  'head-mismatch' if current['head']['sha'] != selected['source'] else
                  'marker-mismatch')
        raise SystemExit(f'Held: live exact draft verification failed ({reason})')
    if args.expect_platform:
        print('Current exact held marker verified for native entry')
        return
    with Path(os.environ['GITHUB_OUTPUT']).open('a', encoding='utf-8') as out:
        for key, value in selected.items():
            out.write(f'{key}={value}\n')
    print('One current held platform authorized; no other native platform')

if __name__ == '__main__':
    main()
