#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Separate the reviewed protected Store workflow from its exact published product.

Source/control binding only: no production-readiness override, signing, provider
history clearance, upload reservation, or submission permission. Existing product
staging independently replays the actual provider-published tag and frozen notes.
"""
import os
import importlib.util
from pathlib import Path
import re
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[2]
REPO='ocfproject-org/ocf-app'
WORKFLOWS={'.github/workflows/apple-testflight.yml','.github/workflows/apple-mac-app-store.yml',
           '.github/workflows/apple-mac-app-store-native-rehearsal-v2.yml',
           '.github/workflows/apple-autonomous-unsigned-rehearsal.yml','.github/workflows/apple-tvos-store-autonomous.yml'}
# Only this explicit Store control patch and the already-reviewed copyright-only
# maintenance can differ. No app, audio, libraries, locale packs, assets, or
# dependency source may change between the target published product and control.
GUIDED_CONTROL_RECEIPTS={f'packaging/apple/guided-delivery-evidence/{route}/{name}.json'
                         for route in ('ios-testflight','macos-store')
                         for name in ('host','content','physical','archive','signing','upgrade','review','existing-admission')}
CONTROL_PATHS=frozenset(WORKFLOWS | GUIDED_CONTROL_RECEIPTS | {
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
    'release-notes/fragments/fix-apple-frozen-production-prepare.txt',
    'release-notes/fragments/fix-apple-exact-native-marketing-version.txt',
    'packaging/apple/public-store-native-marketing.py',
    'packaging/apple/guided-delivery-policy.json',
    'packaging/apple/public-store-delivery-admission.py',
    'packaging/apple/tests/test_public_store_delivery_admission.py',
    'release-notes/fragments/fix-apple-direct-store-delivery.txt',
    'release-notes/localized-fragments.json',
    'packaging/tests/test_public_store_control_no_release.py',
    # Reviewed post-.362 tvOS-only controls and this dormant delivery queue.
    '.github/workflows/apple-tvos-product-rehearsal.yml',
    '.github/workflows/apple-tvos-protected-candidate-proof.yml',
    '.github/workflows/apple-tvos-release-draft-fixtures.yml',
    '.github/workflows/apple-tvos-store-autonomous.yml',
    'docs/milestones/APPLE_STORE_AUTOMATIC_DELIVERY_PLAN.md',
    'docs/milestones/APPLE_TVOS_362_NO_SEND_RECOVERY.md',
    'docs/milestones/ORDINARY_STORE_DELIVERY_CATCHUP.md',
    'packaging/apple/public-store-altool-result.py',
    'packaging/apple/public-store-delivery-plan.py',
    'packaging/apple/public-store-delivery-queue.py',
    'packaging/apple/public-store-queue-terminal.py',
    'packaging/apple/tests/test_public_store_queue_terminal.py',
    'packaging/apple/public-store-delivery-standing-policy.json',
    'packaging/apple/tests/fixture_tv362_upload_order.txt',
    'packaging/apple/tests/test_mac_store_signed_only_proof.py',
    'packaging/apple/tests/test_public_store_altool_result.py',
    'packaging/apple/tests/test_public_store_delivery_plan.py',
    'packaging/apple/tests/test_public_store_delivery_queue.py',
    'packaging/apple/tests/test_tvos_362_recovery.py',
    'packaging/apple/tests/test_tvos_363_upload_activation.py',
    'packaging/apple/tests/test_tvos_public_altool_usage.py',
    'packaging/apple/tests/test_tvos_release_draft.py',
    'packaging/apple/tvos-release-draft/README.md',
    'packaging/apple/tvos-release-draft/activation-review.json',
    'packaging/apple/tvos-release-draft/admission.py',
    'packaging/apple/tvos-release-draft/altool-capability-363.json',
    'packaging/apple/tvos-release-draft/altool-capability-364.json',
    'packaging/apple/tvos-release-draft/prepare-364-upload-activation.py',
    'packaging/apple/tests/test_tvos_364_upload_activation.py',
    'release-notes/fragments/install-tvos-store-upload-364.txt',
    'packaging/apple/tvos-release-draft/altool-diagnostic.py',
    'packaging/apple/tvos-release-draft/altool-public-usage.py',
    'packaging/apple/tvos-release-draft/apple-tvos-store-autonomous.yml.in',
    'packaging/apple/tvos-release-draft/policy.json',
    'packaging/apple/tvos-release-draft/prepare-363-upload-activation.py',
    'packaging/apple/tvos-release-draft/prior-362-no-send.json',
    'packaging/apple/tvos-release-draft/prior-363-no-send.json',
    'packaging/apple/tvos-release-draft/prior-363-no-send.py',
    'release-notes/fragments/install-tvos-store-recovery-364.txt',
    'packaging/apple/tvos-release-draft/prior-no-send.py',
    'packaging/apple/tvos-release-draft/privacy-review.json',
    'packaging/apple/tvos-release-draft/profile-provider-receipt.json',
    'packaging/apple/tvos-release-draft/proof-build-review.json',
    'packaging/apple/tvos-release-draft/proof-privacy-review.json',
    'packaging/apple/tvos-release-draft/provider.py',
    'packaging/apple/tvos-release-draft/signing.sh',
    'packaging/apple/workflow-templates/apple-store-delivery-queue.yml.template',
    '.github/workflows/apple-store-delivery-queue.yml',
    'release-notes/fragments/fix-apple-standing-store-delivery.txt',
    'packaging/ordinary-store-delivery-seams.py',
    'packaging/play/recovery-scope-policy.json',
    'packaging/play/recovery_scope.py',
    'packaging/play/test_recovery_scope.py',
    'packaging/tests/test_ordinary_store_delivery_seams.py',
    'packaging/tests/test_tvos_proof_no_release.py',
    'release-notes/fragments/install-tvos-private-signed-proof.txt',
    'release-notes/fragments/install-tvos-store-preflight-auth-363.txt',
    'release-notes/fragments/install-tvos-store-public-cli-proof-363.txt',
    'release-notes/fragments/install-tvos-store-recovery-363.txt',
    'release-notes/fragments/install-tvos-store-upload-362.txt',
    'release-notes/fragments/install-tvos-store-upload-363.txt',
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


def queue_evidence(env):
    origin=env.get('OCF_ORIGIN_RELEASE_RUN_ID','')
    intent=env.get('OCF_DELIVERY_QUEUE_INTENT_SHA256','')
    if not origin and not intent:return None
    require(re.fullmatch(r'[1-9][0-9]*',origin) and re.fullmatch(r'[a-f0-9]{64}',intent),
            'Both exact queue origin and intent are required')
    c,p,n=context(env)
    workflow=env.get('GITHUB_WORKFLOW_REF','')
    platforms={REPO+'/.github/workflows/apple-testflight.yml@refs/heads/main':'IOS',
               REPO+'/.github/workflows/apple-mac-app-store.yml@refs/heads/main':'MAC_OS',
               REPO+'/.github/workflows/apple-tvos-store-autonomous.yml@refs/heads/main':'TV_OS'}
    require(workflow in platforms,'Not a standing Store upload workflow')
    spec=importlib.util.spec_from_file_location('public_store_queue',Path(__file__).resolve().parent/'public-store-delivery-queue.py')
    q=importlib.util.module_from_spec(spec);spec.loader.exec_module(q)
    evidence=q.downstream_context(platforms[workflow],int(n),intent,env)
    require(evidence['item']['source']==p and evidence['intent']['control']==c and evidence['dispatch']['run_id']==int(env['GITHUB_RUN_ID']),
            'Queue identity differs from the exact reviewed source/control/run')
    return evidence


def verify_git(control,product,build,root=ROOT,git=None,queued=None):
    if git is None:
        def git(*args):
            return subprocess.check_output(['git','--no-replace-objects','-C',str(root),*args],text=True).strip()
    require(git('rev-parse','HEAD')==control and git('status','--porcelain','--untracked-files=no')=='','Control checkout differs')
    require(git('remote','get-url','origin') in ('https://github.com/'+REPO,'https://github.com/'+REPO+'.git'),'Unexpected origin')
    ref='refs/tags/v0.1.0-alpha.'+build
    require(git('cat-file','-t',ref)=='commit' and git('rev-parse',ref)==product,
            'Exact released Preview tag must point directly to the reviewed product')
    require(product in git('rev-list','--first-parent',control).splitlines(),'Product is not on reviewed main first-parent history')
    if queued is not None:
        require(queued['item']['source']==product and queued['item']['build']==int(build) and queued['intent']['control']==control,
                'Verified queue source mismatch')
    if control!=product and queued is None:
        for line in git('diff','--no-renames','--name-status',product,control).splitlines():
            parts=line.split('\t')
            require(len(parts)==2 and parts[0] in ('A','M') and parts[1] in CONTROL_PATHS,
                    'Unreviewed product/control change; use a new exact released product')
    return control,product,ref


def admission(env=None,root=ROOT,git=None):
    env=os.environ if env is None else env
    c,p,n=context(env)
    verify_git(c,p,n,root,git,queued=queue_evidence(env))
    return c,p,n


if __name__=='__main__':
    try:admission();print('Exact public Store control and released product source matched; staging/other gates remain required.')
    except (ValueError,OSError,TypeError,KeyError,subprocess.CalledProcessError):
        sys.exit('Public Store product/control source admission rejected; no build or signing authorized.')
