#!/usr/bin/env python3
"""Read-only diagnostic admission for consumed exact Mac build 295."""
import importlib.util
import os
from pathlib import Path
import re
import subprocess
import sys

P = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location('upload', P/'mac-store-autonomous-upload.py')
u = importlib.util.module_from_spec(spec)
spec.loader.exec_module(u)
require = u.require
WORKFLOW = '.github/workflows/apple-mac-store-validation-diagnostic.yml'
SCOPE = 'mac-store-validation-diagnostic-295'
FAILED_CONTROL = 'fe61ce85befa2a7e1315f8114ed1eecd33620812'
FAILED_RUN = 52059843615
FAILED_JOB = 160971261041
CONSUMED_BLOB = '71b8df6bcb688ea44319d7b56356e9d374e1e774'
RUN = {'id': FAILED_RUN, 'path': u.WORKFLOW, 'head_branch': 'main',
       'head_sha': FAILED_CONTROL, 'status': 'completed', 'conclusion': 'failure',
       'event': 'workflow_dispatch', 'run_attempt': 1}
JOB = {'id': FAILED_JOB, 'name': 'signed-upload', 'head_sha': FAILED_CONTROL,
       'run_id': FAILED_RUN, 'status': 'completed', 'conclusion': 'failure',
       'labels': ['macos-26-intel']}
STEPS = [(1, 'Set up job', 'success'),
         (2, 'Run actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683', 'success'),
         (3, 'Run actions/download-artifact@d3f86a106a0bac45b974a628896c90dbdf5c8093', 'success'),
         (4, 'Recheck exact source, immutable reservation and pinned toolchain', 'success'),
         (5, 'Import only approved app and installer signing material', 'success'),
         (6, 'Build and verify exact signed universal Mac app and package', 'success'),
         (7, 'Validate exact Mac package and upload once; reconcile actual audience', 'failure'),
         (8, 'Remove all private signing state and signed package', 'success'),
         (16, 'Post Run actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683', 'success'),
         (17, 'Complete job', 'success')]

def context(env):
    expected = {'GITHUB_ACTIONS': 'true', 'GITHUB_REPOSITORY': u.REPO,
                'GITHUB_EVENT_NAME': 'workflow_dispatch', 'GITHUB_REF': 'refs/heads/main',
                'GITHUB_REF_PROTECTED': 'true', 'GITHUB_RUN_ATTEMPT': '1',
                'GITHUB_WORKFLOW_REF': u.REPO+'/'+WORKFLOW+'@refs/heads/main',
                'OCF_MAC_VALIDATION_SCOPE': SCOPE, 'OCF_MAC_VALIDATION_ENABLED': 'true',
                'OCF_REVIEWED_SHA': u.PRODUCT, 'OCF_APPLE_BUILD_NUMBER': str(u.BUILD),
                'OCF_APPLE_VERSION': u.VERSION}
    require(all(env.get(k) == v for k,v in expected.items()), 'Wrong exact diagnostic context')
    competing = ('OCF_MAC_UPLOAD_ENABLED', 'OCF_MAC_SIGNED_PROOF_ENABLED', 'OCF_MAC_LEGACY_PROOF_ENABLED',
                 'OCF_PUBLIC_STORE_SIGNING_ENABLED', 'OCF_PUBLIC_STORE_UPLOAD_ENABLED',
                 'OCF_DIRECT_MAC_SIGNING_ENABLED', 'OCF_DIRECT_NOTARIZATION_ENABLED',
                 'OCF_IOS_AUTONOMOUS_SIGNING_ENABLED', 'OCF_IOS_AUTONOMOUS_UPLOAD_ENABLED')
    require(not any(env.get(k) == 'true' for k in competing), 'Competing Apple delivery lane')
    sha = env.get('OCF_APPROVED_WORKFLOW_SHA', '')
    require(re.fullmatch(r'[0-9a-f]{40}', sha) and sha == env.get('GITHUB_SHA') and
            re.fullmatch(r'[1-9][0-9]*', env.get('GITHUB_RUN_ID', '')) and
            int(env['GITHUB_RUN_ID']) != FAILED_RUN, 'Wrong diagnostic control or run')
    return sha

def failed_metadata(read=u.original.ci.receive):
    run=read('actions/runs/'+str(FAILED_RUN))
    job=read('actions/jobs/'+str(FAILED_JOB))
    require({k:run[k] for k in RUN} == RUN and {k:job[k] for k in JOB} == JOB,
            'Prior exact terminal failure changed')
    steps=job['steps']
    require(all(s['status'] == 'completed' for s in steps) and
            [(s['number'],s['name'],s['conclusion']) for s in steps] == STEPS,
            'Prior archive/validation/cleanup evidence changed')

def consumed_reservation():
    u.immutable()
    expected = {'schema': 1, 'kind': 'mac-upload-burn-once', 'app': u.APP,
                'platform': 'MAC_OS', 'version': u.VERSION, 'build': u.BUILD,
                'audience': 'APP_STORE_ELIGIBLE', 'source': u.PRODUCT,
                'workflow': FAILED_CONTROL, 'run': FAILED_RUN, 'attempt': 1,
                'private_signed_proof_run': 52053187564, 'private_signed_proof_job': 160949166569}
    require(u.remote_ref() == CONSUMED_BLOB, 'Exact previous reservation absent or changed')
    u.git('fetch', '--no-tags', 'origin', u.REF)  # local download only
    require(u.git('cat-file','-t',CONSUMED_BLOB).stdout.strip() == b'blob' and
            u.git('cat-file','blob',CONSUMED_BLOB).stdout == u.canonical(expected) and
            u.remote_ref() == CONSUMED_BLOB, 'Wrong immutable previous reservation')

def admission(env=None,check=True):
    sha=context(dict(os.environ if env is None else env))
    d=u.policy()
    if check:
        u.git_pins(sha)
        u.git('merge-base','--is-ancestor',FAILED_CONTROL,sha)
        for path in (u.WORKFLOW,'packaging/apple/mac-store-autonomous-upload.py',
                     'packaging/apple/mac-store-autonomous-upload-policy.json',
                     'packaging/apple/mac-store-autonomous-asc.py',
                     'packaging/apple/mac-store-autonomous-signing.sh'):
            require(u.git('rev-parse',FAILED_CONTROL+':'+path).stdout ==
                    u.git('rev-parse',sha+':'+path).stdout,'Prior protected upload helper changed')
        u.metadata(d)
        failed_metadata()
        consumed_reservation()
    return d

if __name__=='__main__':
    try:
        admission()
        print('EXACT_MAC_295_CONSUMED_RESERVATION_READ_ONLY_VALIDATION_ADMITTED')
    except (ValueError, TypeError, KeyError, OSError, subprocess.SubprocessError):
        sys.exit('Exact Mac diagnostic admission failed; no validation or upload authorized.')
