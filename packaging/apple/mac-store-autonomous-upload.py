#!/usr/bin/env python3
"""Exact one-shot Mac Store upload admission and nonsecret immutable burn.

No Apple credential writes. A reservation is consumed even on cancellation,
validation failure, or unknown outcome. It is never a delivery receipt.
"""
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys

P = Path(__file__).resolve().parent
ROOT = P.parents[1]
def load(name, path):
    spec = importlib.util.spec_from_file_location(name, P / path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module

proof = load('proof', 'mac-store-autonomous-proof-admission.py')
original = proof.original
guard = load('guard', 'autonomous-qa-github-guard.py')
REPO = original.REPO
WORKFLOW = '.github/workflows/apple-mac-store-autonomous-upload.yml'
PROOF = '.github/workflows/apple-mac-store-autonomous-proof.yml'
PRODUCT = original.PRODUCT
CONTROL = '009bdfb2ba35a250969d792dfdd416fba3f3e12b'
BUILD = 295
APP = '6852250373'
VERSION = '0.1.0'
REF = 'refs/tags/ocf-apple-ledger/v1/mac-upload-app-6852250373-0.1.0-295'
require = original.require

def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=True).encode()

def policy():
    d = json.loads((P/'mac-store-autonomous-upload-policy.json').read_text())
    require(d['schema']==1 and d['purpose']=='one exact Mac App Store eligible upload; no store submission, release, or tester assignment' and d['product']==PRODUCT and d['build']==BUILD and d['version']==VERSION and d['app_record']==APP and d['audience']=='APP_STORE_ELIGIBLE' and d['environment']==proof.ENV and d['immutable_rule']==30564774 and d['owner_authority']=='Michael explicitly approved automated verified Mac uploads; separate dedicated main-only lane; real signed-package proof required','Wrong upload policy')
    require(d['proof_run_sha256']=='e2dd45fafebc2b2fcb4f6007a3df118ee140cb11e13453a236cccd4b47ee1653' and d['proof_job_sha256']=='af43b31526348bf4f121efe1de654135fdf29e0e904dbb84033d9acff25958bf','Signed proof pin changed')
    require(original.digest(d['proof_run'])==d['proof_run_sha256'] and original.digest(d['proof_job'])==d['proof_job_sha256'],'Signed proof digest mismatch')
    return d

def context(env):
    exact={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':REPO,'GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':REPO+'/'+WORKFLOW+'@refs/heads/main','OCF_MAC_UPLOAD_SCOPE':'mac-store-autonomous-upload-295','OCF_MAC_UPLOAD_ENABLED':'true','OCF_REVIEWED_SHA':PRODUCT,'OCF_APPLE_BUILD_NUMBER':str(BUILD),'OCF_APPLE_VERSION':VERSION}
    require(all(env.get(k)==v for k,v in exact.items()),'Wrong exact protected upload context')
    flags=('OCF_MAC_SIGNED_PROOF_ENABLED','OCF_MAC_LEGACY_PROOF_ENABLED','OCF_PUBLIC_STORE_SIGNING_ENABLED','OCF_PUBLIC_STORE_UPLOAD_ENABLED','OCF_DIRECT_MAC_SIGNING_ENABLED','OCF_DIRECT_NOTARIZATION_ENABLED','OCF_IOS_AUTONOMOUS_SIGNING_ENABLED','OCF_IOS_AUTONOMOUS_UPLOAD_ENABLED')
    require(not any(env.get(k)=='true' for k in flags),'Competing Apple delivery lane enabled')
    sha=env.get('OCF_APPROVED_WORKFLOW_SHA','')
    require(re.fullmatch(r'[0-9a-f]{40}',sha) and sha==env.get('GITHUB_SHA') and re.fullmatch(r'[1-9][0-9]*',env.get('GITHUB_RUN_ID','')),'Wrong protected workflow SHA or run')
    return sha

def git(*args,data=None,check=True):
    r=subprocess.run(['git','--no-replace-objects','-C',str(ROOT),*args],input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    if check:require(r.returncode==0,'Git exact metadata command failed')
    return r

def git_pins(sha):
    original.git_check(original.load_policy(),sha)
    git('merge-base','--is-ancestor',CONTROL,sha)
    for path in (PROOF,'packaging/apple/mac-app-store-signing-core.sh','packaging/apple/mac-app-store-signed-proof.sh','packaging/apple/mac-store-proof-native-verifier.py','packaging/apple/mac-app-store-proof-diagnostic.py','packaging/apple/mac-installer-leaf-extensions.py','packaging/apple/internal-qa-asc.py','packaging/apple/autonomous-qa-github-guard.py'):
        require(git('rev-parse',CONTROL+':'+path).stdout==git('rev-parse',sha+':'+path).stdout,'Pinned exact native proof or provider helper changed')
    require(git('remote','get-url','origin').stdout.decode().strip() in ('https://github.com/'+REPO,'https://github.com/'+REPO+'.git'),'Unexpected canonical origin')

def metadata(d,read=original.ci.receive):
    original.metadata(original.load_policy(),read=read)
    proof.environment(proof.policy(),read=read)
    run=read('actions/runs/52053187564')
    job=read('actions/jobs/160949166569')
    live_run={k:run[k] for k in d['proof_run']}
    live_job=original.ci.ordered_job_receipt(job)
    require(live_run==d['proof_run'] and live_job==d['proof_job'],'Actual signed proof run/steps changed')
    require(live_run['id']==52053187564 and live_run['head_sha']==CONTROL and live_run['run_attempt']==1 and live_run['status']=='completed' and live_run['conclusion']=='success' and live_run['path']==PROOF,'Wrong actual signed proof')
    require(live_job['id']==160949166569 and live_job['labels']==['macos-26-intel'] and live_job['conclusion']=='success','Wrong native signer proof')
    # Only a successful verified private package witness and cleanup authorize
    # this new exact build; the earlier private package itself was destroyed.
    names=[s['name'] for s in live_job['steps']]
    expected=['Build and verify signed universal Mac application and signed installer solely for proof','Require actual private signed package terminal witness, no delivery artifact','Remove all private signing state and signed package']
    require(all(n in names for n in expected) and [names.index(n) for n in expected]==sorted(names.index(n) for n in expected),'Missing actual terminal package and cleanup witness')

def immutable():
    cfg=json.loads((P/'autonomous-qa-policy.json').read_text())['ledger']
    require(cfg['immutable_rule']==30564774,'Immutable ruleset changed')
    guard.verify_remote_pinned_protection(cfg['pinned_rules']['immutable'])

def admission(env=None,check=True):
    env=dict(os.environ if env is None else env)
    d=policy();sha=context(env)
    if check:git_pins(sha);metadata(d);immutable()
    return d

def row(env):
    return {'schema':1,'kind':'mac-upload-burn-once','app':APP,'platform':'MAC_OS','version':VERSION,'build':BUILD,'audience':'APP_STORE_ELIGIBLE','source':PRODUCT,'workflow':context(env),'run':int(env['GITHUB_RUN_ID']),'attempt':1,'private_signed_proof_run':52053187564,'private_signed_proof_job':160949166569}

def remote_ref():
    lines=git('ls-remote','--refs','origin',REF).stdout.decode().splitlines()
    if not lines:return None
    require(len(lines)==1,'Ambiguous upload reservation')
    parts=lines[0].split('\t')
    require(len(parts)==2 and parts[1]==REF and re.fullmatch(r'[0-9a-f]{40}',parts[0]),'Unexpected upload reservation ref')
    return parts[0]

def verify_reserved(env):
    immutable()
    expected=canonical(row(env))
    obj=remote_ref()
    require(obj is not None,'Upload reservation missing')
    git('fetch','--no-tags','origin',REF)
    require(git('cat-file','-t',obj).stdout.strip()==b'blob' and git('cat-file','blob',obj).stdout==expected,'Upload reservation belongs to another run')
    require(remote_ref()==obj,'Upload reservation changed')

def reserve(env):
    # No Apple key in this job. Create an immutable distinct direct blob
    # atomically; never update, delete, force-push or reuse an existing ref.
    immutable()
    require(remote_ref() is None,'This build has already been consumed; manual reconciliation required')
    content=canonical(row(env))
    obj=git('hash-object','-w','--stdin',data=content).stdout.decode().strip()
    require(re.fullmatch(r'[0-9a-f]{40}',obj) and git('cat-file','-t',obj).stdout.strip()==b'blob','Reservation object invalid')
    result=git('push','--porcelain','origin',obj+':'+REF,check=False)
    require(result.returncode==0,'Atomic reservation failed; do not retry blindly')
    lines=[s for s in result.stdout.decode().splitlines() if s.startswith('*\t') and ('\t[new tag]' in s or '\t[new reference]' in s)]
    require(len(lines)==1 and lines[0].split('\t')[1].endswith(':'+REF),'Git did not confirm new immutable reservation')
    verify_reserved(env)

def main():
    require(len(sys.argv)==2 and sys.argv[1] in ('admit','reserve','reserved'),'Unknown operation')
    admission()
    if sys.argv[1]=='reserve':reserve(os.environ)
    elif sys.argv[1]=='reserved':verify_reserved(os.environ)
    print('EXACT_MAC_UPLOAD_'+sys.argv[1].upper()+'_VERIFIED')

if __name__=='__main__':
    try:main()
    except (ValueError,TypeError,KeyError,OSError,subprocess.CalledProcessError):
        sys.exit('Exact Mac upload admission or immutable reservation incomplete; no upload authorized.')
