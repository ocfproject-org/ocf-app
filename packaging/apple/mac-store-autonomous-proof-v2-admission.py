#!/usr/bin/env python3
"""Exact .322 signed-only proof admission; no upload, reservation or Apple API."""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys

P=Path(__file__).resolve().parent
ROOT=P.parents[1]
def load(name,file):
    spec=importlib.util.spec_from_file_location(name,P/file)
    m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m
prior=load('prior','mac-store-autonomous-proof-admission.py')
original=prior.original
ci=original.ci
require=original.require
digest=original.digest
PRODUCT='955d1c2f79f303af5e049d28ed281a000ae9ed8a'
TAG='v0.1.0-alpha.322'
BUILD=322
WORKFLOW='.github/workflows/apple-mac-store-autonomous-proof-v2.yml'
NATIVE_WORKFLOW='.github/workflows/apple-mac-app-store-native-rehearsal-v2.yml'
POLICY=P/'mac-store-autonomous-proof-v2-policy.json'
POLICY_SHA='e4a71f6a3d98b0473185fa75305f60e273b49534ab7d10b14048f04c23ef9bda'
SCOPE='mac-store-autonomous-proof-v2-only'
COMPETING=('OCF_MAC_LEGACY_PROOF_ENABLED','OCF_MAC_SIGNED_PROOF_ENABLED','OCF_MAC_UPLOAD_ENABLED',
           'OCF_MAC_VALIDATION_ENABLED','OCF_MAC_RECONCILIATION_ENABLED','OCF_PUBLIC_STORE_SIGNING_ENABLED',
           'OCF_PUBLIC_STORE_UPLOAD_ENABLED','OCF_DIRECT_MAC_SIGNING_ENABLED','OCF_DIRECT_NOTARIZATION_ENABLED',
           'OCF_IOS_AUTONOMOUS_SIGNING_ENABLED','OCF_IOS_AUTONOMOUS_UPLOAD_ENABLED')
PRODUCT_HELPERS=(NATIVE_WORKFLOW,'packaging/apple/release.py','packaging/apple/mac-app-store-release.py',
    'packaging/apple/mac-store-proof-native-verifier.py','packaging/apple/mac-app-store-proof-diagnostic.py',
    'packaging/apple/mac-installer-leaf-extensions.py','packaging/apple/mac-app-store-signing-core.sh',
    'packaging/apple/mac-app-store-signing-core-v2.sh','packaging/apple/mac-store-payload-permissions.py',
    'packaging/apple/mac-app-store-native-rehearsal-v2.sh','packaging/apple/mac-app-store-runtime-check.sh',
    'packaging/apple/verify-runtime-native-exports.py','packaging/apple/verify-ordinary-native-exports.py',
    'packaging/apple/verify-native-localized-permissions.py','packaging/apple/prepare-production.py',
    'packaging/apple/stage-production.sh','packaging/regular-locale-payload.py',
    'packaging/regular-locale-pins.json','packaging/prepare-apple-regular-locale.py',
    'packaging/register-regular-locale-payload.py',
    'packaging/stage-localized-release-notes.py','macos/Runner/Release.entitlements',
    'macos/Runner/Info.plist','macos/Runner.xcodeproj/project.pbxproj')
def policy(path=POLICY):
    raw=path.read_bytes()
    require(hashlib.sha256(raw).hexdigest()==POLICY_SHA,'Exact public evidence pin changed')
    d=json.loads(raw);c=d['candidate']
    require(d['schema']==1 and c['source']==PRODUCT and c['tag']==TAG and c['build']==BUILD and
            c['ci_head']==PRODUCT and c['native_run']['id']==52073905635 and
            c['jobs'][1]['id']==161015257597 and c['jobs'][0]['id']==161014748634 and c['runner']=='macos-26' and
            c['stage_artifact_id']==17961556881 and c['stage_files']==36,'Wrong fresh candidate')
    return d
def context(env):
    exact={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':original.REPO,'GITHUB_EVENT_NAME':'workflow_dispatch',
           'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1',
           'GITHUB_WORKFLOW_REF':original.REPO+'/'+WORKFLOW+'@refs/heads/main','OCF_MAC_SIGNED_PROOF_SCOPE':SCOPE,
           'OCF_MAC_SIGNED_PROOF_V2_ENABLED':'true','OCF_REVIEWED_SHA':PRODUCT,'OCF_APPLE_BUILD_NUMBER':str(BUILD),
           'OCF_APPLE_VERSION':'0.1.0'}
    require(all(env.get(k)==v for k,v in exact.items()) and all(env.get(k)!='true' for k in COMPETING),'Wrong proof context or competing delivery lane')
    control=env.get('OCF_APPROVED_WORKFLOW_SHA','')
    require(re.fullmatch(r'[0-9a-f]{40}',control) and env.get('GITHUB_SHA')==control and
            re.fullmatch(r'[1-9][0-9]*',env.get('GITHUB_RUN_ID','')),'Wrong protected control')
    return control
def git_check(control):
    def git(*args):
        return subprocess.check_output(['git','--no-replace-objects','-C',str(ROOT),*args],text=True).strip()
    require(git('rev-parse','HEAD')==control and git('rev-parse',TAG+'^{}')==PRODUCT,'Exact control/product tag changed')
    subprocess.run(['git','--no-replace-objects','-C',str(ROOT),'merge-base','--is-ancestor',PRODUCT,control],check=True)
    for path in PRODUCT_HELPERS:
        require(git('rev-parse',PRODUCT+':'+path)==git('rev-parse',control+':'+path),'Product verifier changed')
def metadata(d,read=ci.receive):
    c=d['candidate']
    ci.verify_checks(d,read=read)
    raw=read('actions/runs/52073905635')
    run={k:raw[k] for k in ('id','path','head_branch','head_sha','status','conclusion','event','run_attempt')}
    require(run==c['native_run'] and digest(run)==c['native_run_sha256'],'Unsigned run receipt changed')
    jobs=[ci.ordered_job_receipt(read('actions/jobs/'+str(j['id']))) for j in c['jobs']]
    require(jobs==c['jobs'] and digest(jobs)==c['jobs_sha256'],'Unsigned ordered gate evidence changed')
    # The independently inspected exact raw public logs and stage ZIP are
    # pinned in the immutable policy. Hosted cross-run raw logs may be denied;
    # live exact successful ordered steps and fixed public artifact metadata
    # are mandatory instead of accepting caller-supplied alternate receipts.
    artifact=read('actions/artifacts/'+str(c['stage_artifact_id']))
    a=artifact.get('workflow_run',{})
    require(artifact.get('id')==c['stage_artifact_id'] and artifact.get('name')=='mac-store-native-rehearsal-v2-public-stage' and
            artifact.get('digest')=='sha256:'+c['stage_artifact_sha256'] and a.get('id')==run['id'] and
            a.get('head_branch')=='main' and a.get('head_sha')==PRODUCT,'Exact public artifact metadata changed')
    release=read('releases/tags/'+TAG);tag=read('git/ref/tags/'+TAG)
    require(release.get('id')==c['release_id'] and release.get('tag_name')==TAG and release.get('target_commitish')==PRODUCT and
            release.get('prerelease') is True and release.get('draft') is False and bool(release.get('published_at')) and
            isinstance(release.get('body'),str) and hashlib.sha256(release['body'].encode()).hexdigest()==c['release_body_sha256'] and
            tag.get('ref')=='refs/tags/'+TAG and tag.get('object',{}).get('type')=='commit' and
            tag.get('object',{}).get('sha')==PRODUCT,'Published frozen product changed')
    # Do not change or ignore the existing shared required-reviewer environment.
    original.metadata(original.load_policy(),read=read)
    prior.environment(prior.policy(),read=read)
def stage_check(d,stage):
    require(stage.is_dir() and not stage.is_symlink(),'Missing stage')
    manifest={}
    for p in stage.rglob('*'):
        require(not p.is_symlink(),'Unexpected stage symlink')
        if p.is_dir():continue
        require(p.is_file(),'Unexpected stage entry')
        manifest[p.relative_to(stage).as_posix()]=hashlib.sha256(p.read_bytes()).hexdigest()
    c=d['candidate']
    require(len(manifest)==c['stage_files'] and digest(manifest)==c['stage_manifest_sha256'] and
            manifest.get('notes/bundled-changelog.md')==c['release_receipt_sha256'],'Stage differs from actual unsigned rehearsal')
def admission(env=None,check=True,stage=None):
    d=policy();control=context(dict(os.environ if env is None else env))
    if check:git_check(control);metadata(d)
    if stage is not None:stage_check(d,stage)
    return d
if __name__=='__main__':
    try:
        require(len(sys.argv) in (1,2),'Unexpected arguments')
        admission(stage=Path(sys.argv[1]) if len(sys.argv)==2 else None)
        print('EXACT_MAC_322_V2_SIGNED_ONLY_PROOF_ADMITTED_NO_PROVIDER_MUTATION')
    except (ValueError,OSError,TypeError,KeyError,subprocess.CalledProcessError):
        sys.exit('Fresh Mac signed-only proof remains held; no signing or delivery authorized.')
