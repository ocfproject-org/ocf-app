#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Separate the reviewed protected Store workflow from its exact published product.

Source/control binding only: no production-readiness override, signing, provider
history clearance, upload reservation, or submission permission. Existing product
staging independently replays the actual provider-published tag and frozen notes.
"""
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[2]
REPO='ocfproject-org/ocf-app'
WORKFLOWS={'.github/workflows/apple-testflight.yml','.github/workflows/apple-mac-app-store.yml',
           '.github/workflows/apple-mac-app-store-native-rehearsal-v2.yml',
           '.github/workflows/apple-autonomous-unsigned-rehearsal.yml'}
# Only this explicit Store control patch and the already-reviewed copyright-only
# maintenance can differ. No app, audio, libraries, locale packs, assets, or
# dependency source may change between the target published product and control.
CONTROL_PATHS=frozenset(WORKFLOWS | {
    '.github/workflows/apple-store-required-metadata.yml','.github/workflows/app-release-candidates.yml',
    'docs/milestones/APPLE_PRODUCTION_PREPARATION.md',
    'packaging/apple/mac-app-store-native-rehearsal-v2.sh','packaging/apple/mac-app-store-release.py',
    'packaging/apple/mac-app-store-signing.sh','packaging/apple/mac-app-store-signing-core-v2.sh',
    'packaging/apple/release.py','packaging/apple/signing.sh',
    'packaging/apple/public-store-build-asc.py','packaging/apple/public-store-source-admission.py',
    'packaging/apple/public-store-stage.sh',
    'packaging/apple/public-store-upload-reservation.py','packaging/apple/public-store-upload-policy.json',
    'packaging/apple/tests/test_public_store_upload_reservation.py',
    'packaging/apple/autonomous-qa-native-receipt.py','packaging/apple/tests/test_autonomous_qa_native_receipt.py',
    'packaging/apple/store-required-metadata.py','packaging/apple/tests/test_store_required_metadata.py',
    'packaging/apple/tests/test_mac_app_store_release.py','packaging/apple/tests/test_mac_store_payload_permissions.py',
    'packaging/apple/tests/test_release.py','packaging/apple/tests/test_public_store_build_asc.py',
    'packaging/apple/tests/test_public_store_source_admission.py',
    'packaging/play/admission.py','packaging/sync-repository-changelog.py',
    'packaging/tests/test_apple_metadata_no_release.py',
    'release-notes/fragments/install-apple-copyright-draft.txt',
    'release-notes/fragments/install-apple-public-store-source-control.txt',
    'release-notes/localized-fragments.json',
})


def require(value,message):
    if not value:raise ValueError(message)


def context(env):
    exact={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':REPO,'GITHUB_EVENT_NAME':'workflow_dispatch',
           'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1',
           'OCF_APPLE_VERSION':'1.0','OCF_APPLE_PUBLIC_STORE_VERSION':'1.0'}
    require(all(env.get(k)==v for k,v in exact.items()) and env.get('GITHUB_WORKFLOW_REF') in
            {REPO+'/'+w+'@refs/heads/main' for w in WORKFLOWS},'Exact protected public Store workflow required')
    control=env.get('OCF_APPROVED_WORKFLOW_SHA',''); product=env.get('OCF_REVIEWED_SHA','');build=env.get('OCF_APPLE_BUILD_NUMBER','')
    require(all(re.fullmatch(r'[0-9a-f]{40}',v) for v in (control,product)) and env.get('GITHUB_SHA')==control
            and re.fullmatch(r'[1-9][0-9]{0,3}',build) and re.fullmatch(r'[1-9][0-9]*',env.get('GITHUB_RUN_ID','')),
            'Exact reviewed control, product and released build required')
    return control,product,build


def verify_git(control,product,build,root=ROOT,git=None):
    if git is None:
        def git(*args):
            return subprocess.check_output(['git','--no-replace-objects','-C',str(root),*args],text=True).strip()
    require(git('rev-parse','HEAD')==control and git('status','--porcelain','--untracked-files=no')=='','Control checkout differs')
    require(git('remote','get-url','origin') in ('https://github.com/'+REPO,'https://github.com/'+REPO+'.git'),'Unexpected origin')
    ref='refs/tags/v0.1.0-alpha.'+build
    require(git('cat-file','-t',ref)=='commit' and git('rev-parse',ref)==product,
            'Exact released Preview tag must point directly to the reviewed product')
    require(product in git('rev-list','--first-parent',control).splitlines(),'Product is not on reviewed main first-parent history')
    if control!=product:
        for line in git('diff','--no-renames','--name-status',product,control).splitlines():
            parts=line.split('\t')
            require(len(parts)==2 and parts[0] in ('A','M') and parts[1] in CONTROL_PATHS,
                    'Unreviewed product/control change; use a new exact released product')
    return control,product,ref


def admission(env=None,root=ROOT,git=None):
    c,p,n=context(os.environ if env is None else env)
    verify_git(c,p,n,root,git)
    return c,p,n


if __name__=='__main__':
    try:admission();print('Exact public Store control and released product source matched; staging/other gates remain required.')
    except (ValueError,OSError,TypeError,KeyError,subprocess.CalledProcessError):
        sys.exit('Public Store product/control source admission rejected; no build or signing authorized.')
