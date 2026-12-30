#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Fail-closed routing for exact held PR 591; anonymous except scoped job PR read."""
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
PATTERN = re.compile(r'^<!-- ocf-guided-native-proof: (ios|macos|linux|linux-app|windows|android|android-tv|android-migration|android-migration-full|windows-sdk|android-splits|android-splits-play-arm64|android-splits-play-only):([0-9a-f]{40}) -->$', re.M)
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
    'android-migration-full': frozenset(('android-migration-full',)),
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

JOB_PR_TOKEN_ENV = 'OCF_HELD_PR_READ_TOKEN'
MIGRATION_PHASES = ('build', 'guest')
MIGRATION_PLATFORMS = frozenset(('android-migration','android-migration-full'))
MAX_PHASE_AGE_SECONDS = 180


def read_live(token=None):
    # Fixed public metadata endpoint; default stays anonymous. Only the exact
    # migration workflow's explicit job-issued read-only token may be supplied
    # by main(), never via URL, CLI, persistent config or generic token env.
    class NoRedirect(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            return None
    headers={'Accept':'application/vnd.github+json',
             'User-Agent':'ocf-held-guided-proof',
             'Cache-Control':'no-cache, max-age=0','Pragma':'no-cache'}
    if token is not None:
        headers['Authorization']='Bearer '+token
        # Do not inherit a proxy from the step environment in authenticated
        # mode. Default TLS verification and strict no-redirect stay intact.
        opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),NoRedirect())
    else:
        opener=urllib.request.build_opener(NoRedirect())
    request=urllib.request.Request(URL,headers=headers,method='GET')
    with opener.open(request,timeout=15) as response:
        if response.geturl()!=URL:
            raise LiveMetadataError('redirect')
        raw=response.read((1<<20)+1)
        if len(raw)>1<<20:
            raise LiveMetadataError('response-bound')
    return json.loads(raw)


def migration_job_token(args,env):
    # Remove this single explicit step env from the router process before any
    # further operation; no other token env is consulted. Only a local string
    # survives for this bounded metadata request. Never output or persist it.
    token=env.pop(JOB_PR_TOKEN_ENV,None)
    if not args.use_job_pr_read_token:
        if token is not None:
            raise SystemExit('Held: unexpected job PR token outside explicit metadata step')
        return None
    split_step=(args.route_lane=='android-splits' or args.expect_split_mode in ANDROID_SPLIT_MODES.get(args.expect_platform, ()))
    if (args.expect_platform not in MIGRATION_PLATFORMS and args.route_lane not in MIGRATION_PLATFORMS and not split_step) or env.get('GITHUB_ACTIONS')!='true' or env.get('GITHUB_REPOSITORY')!=REPO or env.get('GITHUB_EVENT_NAME')!='pull_request':
        raise SystemExit('Held: job PR token is restricted to exact migration or split metadata steps')
    if token is None or token=='':
        raise SystemExit('Held: migration job PR read token missing')
    # GitHub installation tokens are opaque, including newer stateless formats.
    # Validate only RFC 6750 section 2.1 b64token header syntax; no prefix or
    # fixed legacy length assumption. Bound this local header to 8 KiB.
    if not isinstance(token,str) or len(token)>8192 or not re.fullmatch(r'[A-Za-z0-9._~+/-]+=*',token):
        raise SystemExit('Held: migration job PR read token malformed')
    return token


def migration_phase_valid(selected,phase,env,now):
    # A nonsecret receipt from the immediately preceding reviewed metadata
    # step. Re-evaluate the exact event independently in main() before use.
    if selected['platform'] not in MIGRATION_PLATFORMS or phase not in MIGRATION_PHASES:
        return False
    # The staged receipt stays byte-for-byte compatible. New independent
    # witnesses must present their own lane-bound receipt, never a staged
    # or different witness receipt even at the same source/run/phase.
    platform=env.get('OCF_HELD_LIVE_PLATFORM')
    if platform != (None if selected['platform']=='android-migration' else selected['platform']):return False
    run_id=env.get('GITHUB_RUN_ID','');attempt=env.get('GITHUB_RUN_ATTEMPT','');stamp=env.get('OCF_HELD_LIVE_VERIFIED_EPOCH','')
    if not re.fullmatch(r'[1-9][0-9]{0,19}',run_id) or attempt!='1' or not re.fullmatch(r'[0-9]{1,12}',stamp):return False
    return (env.get('GITHUB_ACTIONS')=='true' and env.get('GITHUB_REPOSITORY')==REPO and env.get('GITHUB_EVENT_NAME')=='pull_request'
            and env.get('OCF_HELD_LIVE_SOURCE')==selected['source'] and env.get('OCF_HELD_LIVE_PHASE')==phase
            and env.get('OCF_HELD_LIVE_RUN_ID')==run_id and env.get('OCF_HELD_LIVE_ATTEMPT')==attempt
            and 0<=now-int(stamp)<=MAX_PHASE_AGE_SECONDS)


def write_migration_phase(selected,phase,env):
    run_id=env.get('GITHUB_RUN_ID','');attempt=env.get('GITHUB_RUN_ATTEMPT','')
    if selected['platform'] not in MIGRATION_PLATFORMS or phase not in MIGRATION_PHASES or not re.fullmatch(r'[1-9][0-9]{0,19}',run_id) or attempt!='1':
        raise SystemExit('Held: invalid migration phase receipt identity')
    # Deliberately only public/review identity and timestamp, never token,
    # PR content, raw response or credential. GitHub step output is scoped to
    # this run and consumed by its immediately following token-free step.
    with Path(env['GITHUB_OUTPUT']).open('a',encoding='utf-8') as out:
        out.write(f'live_source={selected["source"]}\nlive_phase={phase}\nlive_run_id={run_id}\nlive_attempt={attempt}\nlive_verified_epoch={int(time.time())}\n')
        if selected['platform']!='android-migration':
            out.write(f'live_platform={selected["platform"]}\n')


def split_phase_valid(selected, mode, phase, env, now):
    if mode not in ANDROID_SPLIT_MODES.get(selected['platform'], ()) or phase not in MIGRATION_PHASES or phase == 'guest' and mode != 'play':
        return False
    run_id=env.get('GITHUB_RUN_ID',''); attempt=env.get('GITHUB_RUN_ATTEMPT',''); stamp=env.get('OCF_HELD_SPLIT_VERIFIED_EPOCH','')
    if not re.fullmatch(r'[1-9][0-9]{0,19}',run_id) or attempt!='1' or not re.fullmatch(r'[0-9]{1,12}',stamp):return False
    return (env.get('GITHUB_ACTIONS')=='true' and env.get('GITHUB_REPOSITORY')==REPO and env.get('GITHUB_EVENT_NAME')=='pull_request'
            and env.get('OCF_HELD_SPLIT_PLATFORM')==selected['platform'] and env.get('OCF_HELD_SPLIT_SOURCE')==selected['source']
            and env.get('OCF_HELD_SPLIT_MODE')==mode and env.get('OCF_HELD_SPLIT_PHASE')==phase
            and env.get('OCF_HELD_SPLIT_RUN_ID')==run_id and env.get('OCF_HELD_SPLIT_ATTEMPT')==attempt
            and 0<=now-int(stamp)<=MAX_PHASE_AGE_SECONDS)


def write_split_phase(selected,mode,phase,env):
    run_id=env.get('GITHUB_RUN_ID',''); attempt=env.get('GITHUB_RUN_ATTEMPT','')
    if mode not in ANDROID_SPLIT_MODES.get(selected['platform'], ()) or phase not in MIGRATION_PHASES or phase=='guest' and mode!='play' or not re.fullmatch(r'[1-9][0-9]{0,19}',run_id) or attempt!='1':
        raise SystemExit('Held: invalid split phase receipt identity')
    with Path(env['GITHUB_OUTPUT']).open('a',encoding='utf-8') as out:
        out.write(f'live_platform={selected["platform"]}\nlive_source={selected["source"]}\nlive_mode={mode}\nlive_phase={phase}\nlive_run_id={run_id}\nlive_attempt={attempt}\nlive_verified_epoch={int(time.time())}\n')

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

def read_live_bounded(token=None):
    # Never fall back from authenticated to anonymous on denial/rate-limit.
    reader=read_live if token is None else lambda: read_live(token)
    try:
        return reader()
    except urllib.error.HTTPError as exc:
        if exc.code not in (403, 429):
            raise
        reason, delay = rate_wait(exc, time.time(), report_excess=True)
        if delay is None:
            raise LiveMetadataError(reason) from None
        print('Live metadata rate-limited; honoring one bounded server-directed wait')
        time.sleep(delay)
    try:
        return reader()
    except urllib.error.HTTPError as exc:
        if exc.code in (403, 429):
            rate_wait(exc, time.time(), report_excess=True)
            raise LiveMetadataError('http-rate-or-denied-after-wait') from None
        raise

def main():
    p = argparse.ArgumentParser(description=__doc__)
    mode = p.add_mutually_exclusive_group()
    mode.add_argument('--expect-platform', choices=['ios','macos','linux','linux-app','windows','android','android-tv','android-migration','android-migration-full','windows-sdk',*ANDROID_SPLIT_MODES])
    mode.add_argument('--route-lane', choices=tuple(ROUTE_LANES))
    p.add_argument('--expect-split-mode', choices=ANDROID_SPLIT_MODES['android-splits'])
    p.add_argument('--use-job-pr-read-token', action='store_true')
    p.add_argument('--migration-live-phase', choices=MIGRATION_PHASES)
    p.add_argument('--check-migration-phase-proof', choices=MIGRATION_PHASES)
    p.add_argument('--split-live-phase', choices=MIGRATION_PHASES)
    p.add_argument('--check-split-phase-proof', choices=MIGRATION_PHASES)
    args = p.parse_args()
    if args.split_live_phase or args.check_split_phase_proof:
        if args.expect_split_mode not in ANDROID_SPLIT_MODES.get(args.expect_platform, ()) or args.migration_live_phase or args.check_migration_phase_proof or args.split_live_phase and args.check_split_phase_proof or bool(args.split_live_phase)!=args.use_job_pr_read_token or ('guest' in (args.split_live_phase,args.check_split_phase_proof) and args.expect_split_mode!='play'):
            p.error('Split phase requires its exact mode and explicit metadata/token-free step')
    if args.migration_live_phase and (not args.use_job_pr_read_token or args.expect_platform not in MIGRATION_PLATFORMS or args.check_migration_phase_proof):
        p.error('Migration phase receipt requires its explicit authenticated metadata step')
    if args.check_migration_phase_proof and (args.use_job_pr_read_token or args.expect_platform not in MIGRATION_PLATFORMS or args.migration_live_phase):
        p.error('Migration phase check is token-free and exact migration only')
    token=migration_job_token(args,os.environ)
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
    if args.check_split_phase_proof:
        if not split_phase_valid(selected,args.expect_split_mode,args.check_split_phase_proof,os.environ,time.time()):
            raise SystemExit('Held: absent/stale/mismatched earlier live split phase proof')
        print('Exact event and immediately preceding live split phase verified (token-free)')
        return
    if args.check_migration_phase_proof:
        if not migration_phase_valid(selected,args.check_migration_phase_proof,os.environ,time.time()):
            raise SystemExit('Held: absent/stale/mismatched earlier live migration phase proof')
        print('Exact event and immediately preceding live migration phase verified (token-free)')
        return
    try:
        current = read_live_bounded() if token is None else read_live_bounded(token)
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
        if args.split_live_phase:
            write_split_phase(selected,args.expect_split_mode,args.split_live_phase,os.environ)
        if args.migration_live_phase:
            write_migration_phase(selected,args.migration_live_phase,os.environ)
        print('Current exact held marker verified for native entry')
        return
    with Path(os.environ['GITHUB_OUTPUT']).open('a', encoding='utf-8') as out:
        for key, value in selected.items():
            out.write(f'{key}={value}\n')
    print('One current held platform authorized; no other native platform')

if __name__ == '__main__':
    main()
