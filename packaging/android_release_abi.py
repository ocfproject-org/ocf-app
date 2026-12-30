#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Select release ABIs only from an exact reviewed product-source marker.

Historical sources without the marker and held candidates are always dual.
A qualified marker is a future protected-main reviewed activation, not a
runner flag or a substitute for physical, updater, CI or signing checks.
"""
import argparse
import json
from pathlib import Path
import re
import subprocess

MARKER = 'packaging/android-release-abi-policy.json'
LEGACY = ('arm64-v8a', 'x86_64')
TRIPLE = ('armeabi-v7a', *LEGACY)
LEGACY_PROFILE = 'arm64-x64'
TRIPLE_PROFILE = 'armv7-arm64-x64'
QUALIFICATION = {'physical_tv', 'play_split_runtime', 'direct_update_rollback', 'required_ci', 'reviewed_activation'}
PENDING_QUALIFICATION = {'tv_package_and_regression_review','play_shaped_split_pre_delivery','existing_backup_and_cert_compatibility','required_ci','reviewed_preview_alpha_activation'}
PENDING_SCOPES = frozenset({'preview-alpha-candidates','github-preview','play-alpha'})
HEX = re.compile(r'[a-f0-9]{64}\Z')
SHA = re.compile(r'[a-f0-9]{40}\Z')


def unique(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError('Duplicate Android ABI release policy field')
        result[key] = value
    return result


def profile(raw, scope=None):
    if raw is None:
        return LEGACY_PROFILE
    if not 0 < len(raw) <= 4096:
        raise ValueError('Unbounded Android ABI release policy')
    value = json.loads(raw, object_pairs_hook=unique)
    if not isinstance(value, dict) or set(value) != {'schema', 'activation', 'qualification'} or type(value['schema']) is not int or value['schema'] != 1:
        raise ValueError('Unexpected Android ABI release policy')
    evidence = value['qualification']
    if value['activation'] == 'held' and evidence == {}:
        return LEGACY_PROFILE
    if (value['activation'] == 'qualified' and isinstance(evidence, dict) and set(evidence) == QUALIFICATION
            and all(isinstance(h, str) and HEX.fullmatch(h) and h != '0' * 64 for h in evidence.values())
            and len(set(evidence.values())) == len(QUALIFICATION)):
        return TRIPLE_PROFILE
    if (value['activation']=='preview-alpha-pending-store' and scope in PENDING_SCOPES and isinstance(evidence,dict) and set(evidence)==PENDING_QUALIFICATION and all(isinstance(h,str) and HEX.fullmatch(h) and h!='0'*64 for h in evidence.values()) and len(set(evidence.values()))==len(PENDING_QUALIFICATION)):
        return TRIPLE_PROFILE
    raise ValueError('Android ARMv7 activation requires reviewed independent qualification receipts')


def from_git(repo, source, scope=None):
    if not SHA.fullmatch(source):
        raise ValueError('Expected exact source SHA for ABI release policy')
    git = ['git', '--no-replace-objects', '-C', str(repo)]
    rows = subprocess.check_output([*git, 'ls-tree', '-z', source, '--', MARKER])
    if not rows:
        return profile(None)
    match = re.fullmatch(rb'100(?:644|755) blob ([a-f0-9]{40})\t' + re.escape(MARKER.encode()) + b'\0', rows)
    if not match:
        raise ValueError('Unsafe source ABI release marker')
    return profile(subprocess.check_output([*git, 'cat-file', 'blob', match[1].decode()]),scope)


def from_tree(root,scope=None):
    path = Path(root) / MARKER
    if path.is_symlink() or path.parent.is_symlink():
        raise ValueError('Symlinked Android ABI release marker')
    if not path.exists():
        return profile(None)
    if not path.is_file():
        raise ValueError('Invalid Android ABI release marker')
    return profile(path.read_bytes(),scope)


def abis(selected):
    if selected == LEGACY_PROFILE:
        return LEGACY
    if selected == TRIPLE_PROFILE:
        return TRIPLE
    raise ValueError('Unknown Android release ABI profile')


def candidate_profile(candidate, product, scope=None):
    selected = from_tree(product,scope)
    if candidate.get('android_abi_profile', LEGACY_PROFILE) != selected:
        raise ValueError('Android ABI receipt does not match exact product source')
    return selected


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument('--source')
    parser.add_argument('--candidate', type=Path)
    parser.add_argument('--scope', choices=sorted(PENDING_SCOPES))
    args = parser.parse_args()
    try:
        if args.source and not args.candidate:
            print(from_git(args.repo, args.source,args.scope))
        elif args.candidate and not args.source:
            print(candidate_profile(json.loads(args.candidate.read_bytes(), object_pairs_hook=unique), args.repo,args.scope))
        else:
            parser.error('Specify exactly one source SHA or candidate receipt')
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        parser.error(str(exc))
