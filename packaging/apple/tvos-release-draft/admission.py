#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Dormant protected-main tvOS lane. Unknown metadata always denies signing/upload."""
import hashlib
import io
import zipfile
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
REPO = 'ocfproject-org/ocf-app'
WORKFLOW = '.github/workflows/apple-tvos-store-autonomous.yml'
CANDIDATE_PROOF = '.github/workflows/apple-tvos-protected-candidate-proof.yml'
APP, PLATFORM, BUNDLE, TEAM, VERSION = '6852250373', 'TV_OS', 'org.ocfproject.ocf', 'B4N594FPL6', '1.0'
ENV = 'apple-tvos-store-autonomous'
AUDIENCE = 'APP_STORE_ELIGIBLE'

def require(ok, why):
    if not ok: raise ValueError(why)

def canonical(row):
    return json.dumps(row, sort_keys=True, separators=(',', ':'), ensure_ascii=True).encode()

def sha(s):
    return hashlib.sha256(s).hexdigest()

def hexvalue(s, n):
    return isinstance(s, str) and bool(re.fullmatch(r'[0-9a-f]{%d}' % n, s))

def buildvalue(s):
    return isinstance(s, str) and bool(re.fullmatch(r'[1-9][0-9]{0,17}', s))

def read_policy():
    return json.loads((HERE/'policy.json').read_text())

def check_policy(p, upload=False):
    exact = {'schema':1, 'app_record':APP, 'platform':PLATFORM, 'bundle':BUNDLE, 'team':TEAM,
             'version':VERSION, 'environment':ENV, 'audience':AUDIENCE, 'immutable_rule':30564774}
    require(all(p.get(k)==v for k,v in exact.items()) and p.get('admitted') is True, 'TV signing not admitted')
    require(isinstance(p.get('version_record_id'),str) and bool(re.fullmatch(r'[A-Za-z0-9-]{1,128}',p['version_record_id'])),'Actual TV version record ID missing')
    for n in ('environment_id','environment_branch_policy_id'):
        require(type(p.get(n)) is int and p[n]>0, 'Missing actual environment readback')
    c=p.get('candidate')
    require(isinstance(c,dict) and hexvalue(c.get('source'),40) and buildvalue(c.get('build')) and
            hexvalue(c.get('unsigned_artifact_sha256'),64) and type(c.get('unsigned_run')) is int and c['unsigned_run']>0 and
            type(c.get('unsigned_job')) is int and c['unsigned_job']>0 and
            hexvalue(c.get('unsigned_head'),40) and type(c.get('unsigned_artifact')) is int and c['unsigned_artifact']>0 and
            hexvalue(c.get('unsigned_receipt_sha256'),64), 'Missing immutable native archive proof/candidate')
    require(hexvalue(c.get('native_product_head'),40) and type(c.get('native_product_run')) is int and c['native_product_run']>0 and
            type(c.get('native_product_job')) is int and c['native_product_job']>0 and type(c.get('native_product_artifact')) is int and c['native_product_artifact']>0 and
            hexvalue(c.get('native_product_artifact_sha256'),64), 'Missing actual native simulator product proof')
    require(hexvalue(p.get('final_privacy_review_sha256'),64), 'Final privacy review not pinned')
    prof=p.get('profile_admission')
    require(isinstance(prof,dict) and prof.get('type')=='TVOS_APP_STORE' and prof.get('state')=='ACTIVE' and
            isinstance(prof.get('uuid'),str) and re.fullmatch(r'[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}',prof['uuid']) and
            hexvalue(prof.get('cms_sha256'),64) and hexvalue(prof.get('certificate_sha256'),64) and
            hexvalue(prof.get('provider_receipt_sha256'),64), 'Actual TVOS_APP_STORE profile receipt missing')
    if upload:
        proof=p.get('signed_proof')
        require(p.get('upload_admitted') is True and isinstance(proof,dict) and
                hexvalue(proof.get('source'),40) and proof['source']==c['source'] and proof.get('build')==c['build'] and
                hexvalue(proof.get('workflow'),40) and type(proof.get('run')) is int and proof['run']>0 and
                type(proof.get('job')) is int and proof['job']>0 and hexvalue(proof.get('receipt_sha256'),64) and type(proof.get('artifact')) is int and proof['artifact']>0 and
                hexvalue(proof.get('artifact_sha256'),64), 'Private signed proof not admitted')
    return c

def context(env,p,upload=False):
    c=check_policy(p,upload)
    exact={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':REPO,'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true',
           'GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':REPO+'/'+WORKFLOW+'@refs/heads/main',
           'OCF_TVOS_SIGNING_ENABLED':'true','OCF_TVOS_SOURCE_SHA':c['source'],'OCF_TVOS_VERSION':VERSION,
           'OCF_TVOS_BUILD':c['build']}
    require(all(env.get(k)==v for k,v in exact.items()),'Unadmitted protected context')
    require(hexvalue(env.get('GITHUB_SHA'),40) and env.get('GITHUB_SHA')==env.get('OCF_APPROVED_WORKFLOW_SHA') and
            buildvalue(env.get('GITHUB_RUN_ID')),'Control SHA/run mismatch')
    require(env.get('OCF_TVOS_MODE')==('upload' if upload else 'proof'), 'Wrong scope')
    if upload: require(env.get('OCF_TVOS_UPLOAD_ENABLED')=='true','Upload disabled')
    return c

def git(*args,data=None,check=True):
    r=subprocess.run(['git','--no-replace-objects','-C',str(ROOT),*args], input=data, stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    if check: require(r.returncode==0,'Exact git read/write failed')
    return r

def api(path):
    r=subprocess.run(['gh','api','-H','Cache-Control: no-cache, no-store',f'repos/{REPO}/{path}'],stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    require(r.returncode==0,'Required GitHub metadata inaccessible')
    return json.loads(r.stdout)

def artifact_receipt(artifact_id, archive_digest, filename, receipt_digest):
    r=subprocess.run(['gh','api',f'repos/{REPO}/actions/artifacts/{artifact_id}/zip'],stdout=subprocess.PIPE,stderr=subprocess.PIPE)
    require(r.returncode==0 and len(r.stdout)<2_000_000 and sha(r.stdout)==archive_digest,'Actual proof artifact checksum mismatch')
    with zipfile.ZipFile(io.BytesIO(r.stdout)) as z:
        require(z.namelist().count(filename)==1 and z.getinfo(filename).file_size<100_000,'Invalid receipt member')
        raw=z.read(filename)
    require(sha(raw)==receipt_digest,'Receipt digest mismatch')
    return json.loads(raw)

def load(name,path):
    spec=importlib.util.spec_from_file_location(name,path); mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod

def immutable():
    baseline=json.loads((HERE.parent/'autonomous-qa-policy.json').read_text())['ledger']['pinned_rules']['immutable']
    require(baseline['id']==30564774,'Ledger pin mismatch')
    load('guard',HERE.parent/'autonomous-qa-github-guard.py').verify_remote_pinned_protection(baseline)

def policy_receipts(p,c):
    # These do not exist in the disabled draft. Admission requires actual reviewed
    # nonsecret immutable receipts committed separately on protected main.
    privacy=(HERE/'privacy-review.json').read_bytes()
    require(sha(privacy)==p['final_privacy_review_sha256'],'Final privacy receipt digest mismatch')
    review=json.loads(privacy)
    require(all(review.get(k)==v for k,v in {'status':'APPROVED','source':c['source'],'app':APP,'platform':PLATFORM,'version_record':p['version_record_id'],'version':VERSION}.items()) and
            hexvalue(review.get('privacy_manifest_sha256'),64),'Missing exact final privacy review')
    manifest=git('show',c['source']+':tvos/distribution/PrivacyInfo.xcprivacy').stdout
    require(sha(manifest)==review['privacy_manifest_sha256'],'Reviewed privacy manifest changed')
    prof=p['profile_admission']; raw=(HERE/'profile-provider-receipt.json').read_bytes()
    require(sha(raw)==prof['provider_receipt_sha256'],'TV profile receipt digest mismatch')
    evidence=json.loads(raw)
    require(all(evidence.get(k)==v for k,v in {'profileType':'TVOS_APP_STORE','profileState':'ACTIVE','uuid':prof['uuid'],'bundle':BUNDLE,'team':TEAM,'certificate_sha256':prof['certificate_sha256'],'cms_sha256':prof['cms_sha256']}.items()),'Unreviewed provider profile receipt')

def metadata(p,c,env,upload=False,read=api):
    control=env['GITHUB_SHA'];policy_receipts(p,c)
    actual=read('environments/'+ENV)
    require(actual.get('id')==p['environment_id'] and actual.get('name')==ENV and actual.get('deployment_branch_policy')==
            {'protected_branches':False,'custom_branch_policies':True},'Environment not exact main-only custom restriction')
    require(not actual.get('protection_rules') or all(r.get('type')=='branch_policy' for r in actual['protection_rules']),'Unexpected deployment review policy')
    rules=read('environments/'+ENV+'/deployment-branch-policies')
    require(rules.get('total_count')==1 and len(rules.get('branch_policies',[]))==1 and
            rules['branch_policies'][0].get('id')==p['environment_branch_policy_id'] and rules['branch_policies'][0].get('name')=='main' and
            rules['branch_policies'][0].get('type')=='branch','Environment accepts another branch')
    run=read('actions/runs/'+str(c['unsigned_run']));job=read('actions/jobs/'+str(c['unsigned_job']))
    require(run.get('head_sha')==c['unsigned_head'] and run.get('path') in ('.github/workflows/apple-tvos-distribution-archive-proof.yml',CANDIDATE_PROOF) and
            run.get('conclusion')=='success' and run.get('status')=='completed' and run.get('run_attempt')==1 and
            job.get('run_id')==c['unsigned_run'] and job.get('name')=='unsigned-archive' and job.get('conclusion')=='success' and
            any(s.get('name')=='Archive exact native device payload and compile actual layered assets (no signing)' and s.get('conclusion')=='success' for s in job.get('steps',[])), 'Native unsigned run not verified')
    if run['path']==CANDIDATE_PROOF:require(run.get('head_branch')=='main' and run.get('event')=='workflow_dispatch','New native proof not from protected-main dispatch')
    a=read('actions/artifacts/'+str(c['unsigned_artifact']))
    require(a.get('digest')=='sha256:'+c['unsigned_artifact_sha256'] and a.get('name')=='tvos-distribution-unsigned-archive-evidence' and
            a.get('expired') is False and a.get('workflow_run',{}).get('id')==c['unsigned_run'],'Unsigned artifact mismatch/expired')
    receipt=artifact_receipt(c['unsigned_artifact'],c['unsigned_artifact_sha256'],'archive-proof.json',c['unsigned_receipt_sha256'])
    require(receipt.get('source')==c['unsigned_head'] and receipt.get('review_only') is True and receipt.get('store_upload_allowed') is False and
            receipt.get('product',{}).get('CFBundleIdentifier')==BUNDLE and receipt.get('product',{}).get('CFBundleSupportedPlatforms')==['AppleTVOS'], 'Unsigned receipt identity mismatch')
    nr=read('actions/runs/'+str(c['native_product_run']));nj=read('actions/jobs/'+str(c['native_product_job']))
    require(nr.get('head_sha')==c['native_product_head'] and nr.get('path') in ('.github/workflows/apple-tvos-product-rehearsal.yml',CANDIDATE_PROOF) and
            nr.get('run_attempt')==1 and nr.get('conclusion')=='success' and nr.get('status')=='completed' and nj.get('run_id')==c['native_product_run'] and
            nj.get('name')=='product-native' and nj.get('conclusion')=='success' and
            any(step.get('name')=='Build actual native tvOS product and run real Simulator remote tests' and step.get('conclusion')=='success' for step in nj.get('steps',[])), 'Actual native Simulator product gates not verified')
    if nr['path']==CANDIDATE_PROOF:require(nr.get('head_branch')=='main' and nr.get('event')=='workflow_dispatch','New Simulator proof not from protected-main dispatch')
    na=read('actions/artifacts/'+str(c['native_product_artifact']))
    require(na.get('name')=='tvos-native-product-evidence' and na.get('digest')=='sha256:'+c['native_product_artifact_sha256'] and na.get('expired') is False and
            na.get('workflow_run',{}).get('id')==c['native_product_run'],'Native Simulator proof artifact missing/changed')
    if upload:
        proof=p['signed_proof']; sr=read('actions/runs/'+str(proof['run'])); sj=read('actions/jobs/'+str(proof['job']))
        require(sr.get('path')==WORKFLOW and sr.get('head_sha')==proof['workflow'] and sr.get('head_branch')=='main' and sr.get('event')=='workflow_dispatch' and sr.get('run_attempt')==1 and sr.get('conclusion')=='success' and sr.get('status')=='completed' and
                sj.get('run_id')==proof['run'] and sj.get('name')=='signed-candidate' and sj.get('conclusion')=='success' and
                all(any(s.get('name')==n and s.get('conclusion')=='success' for s in sj.get('steps',[])) for n in ('Build and verify private signed tvOS candidate','Require signed proof witness without uploading','Destroy private signing state')),
                'Private signed proof not verified')
        artifact=read('actions/artifacts/'+str(proof['artifact']))
        require(artifact.get('name')=='tvos-private-signed-proof-receipt' and artifact.get('digest')=='sha256:'+proof['artifact_sha256'] and artifact.get('expired') is False and artifact.get('workflow_run',{}).get('id')==proof['run'],'Private receipt artifact missing')
        signed=artifact_receipt(proof['artifact'],proof['artifact_sha256'],'signed-receipt.json',proof['receipt_sha256'])
        require(all(signed.get(k)==v for k,v in {'source':c['source'],'workflow':proof['workflow'],'run':proof['run'],'mode':'proof','app':APP,'platform':PLATFORM,'version':VERSION,'build':c['build'],'signed_archive_verified':True,'signed_payload_verified':True,'provider_upload_verified':False}.items()) and hexvalue(signed.get('ipa_sha256'),64),'Private signed receipt mismatch')
        git('merge-base','--is-ancestor',proof['workflow'],control)
        for path in (WORKFLOW,'packaging/apple/tvos-release-draft/signing.sh','packaging/apple/tvos-release-draft/payload.py','packaging/apple/tvos-release-draft/provider.py','packaging/apple/tvos-release-draft/admission.py'):
            require(git('rev-parse',proof['workflow']+':'+path).stdout==git('rev-parse',control+':'+path).stdout,'Signing/upload code changed after private proof; repeat actual private proof')
    require(git('rev-parse','HEAD').stdout.decode().strip()==control,'Control checkout mismatch')
    git('merge-base','--is-ancestor',c['source'],control)
    git('merge-base','--is-ancestor',c['unsigned_head'],c['source'])
    git('merge-base','--is-ancestor',c['native_product_head'],c['source'])
    for path in ('tvos/product','native','assets/ambience/rain.flac','assets/starter/stereo-check-left.wav','assets/starter/stereo-check-right.wav','assets/branding/ocf-app-icon-full-1024.png','packaging/apple/tvos-product-rehearsal.sh'):
        require(git('rev-parse',c['native_product_head']+':'+path).stdout==git('rev-parse',c['source']+':'+path).stdout,'Native Simulator product inputs changed; rerun real native proof')
    # No changes in reviewed playback/product or unsigned verification inputs between proof and candidate.
    for path in ('tvos/product','tvos/distribution/Assets.xcassets','tvos/distribution/PrivacyInfo.xcprivacy','tvos/distribution/Info.plist','tvos/distribution/Release.xcconfig','native','assets/ambience/rain.flac','assets/starter/stereo-check-left.wav','assets/starter/stereo-check-right.wav','assets/branding/ocf-app-icon-full-1024.png'):
        require(git('rev-parse',c['unsigned_head']+':'+path).stdout==git('rev-parse',c['source']+':'+path).stdout,'Reviewed native input changed; repeat exact unsigned proof')
    require(git('remote','get-url','origin').stdout.decode().strip() in ('https://github.com/'+REPO,'https://github.com/'+REPO+'.git'),'Unexpected origin')

def row(env,p):
    c=context(env,p,True)
    return {'schema':1,'kind':'tv-upload-burn-once','app':APP,'platform':PLATFORM,'version':VERSION,'build':c['build'],'audience':AUDIENCE,
            'source':c['source'],'workflow':env['GITHUB_SHA'],'run':int(env['GITHUB_RUN_ID']),'attempt':1,'signed_proof_run':p['signed_proof']['run'],'signed_proof_job':p['signed_proof']['job']}

def ref(row):
    return f"refs/tags/ocf-apple-ledger/v1/tv-upload-app-{APP}-{VERSION}-{row['build']}"

def remote_ref(name):
    lines=git('ls-remote','--refs','origin',name).stdout.decode().splitlines()
    if not lines:return None
    require(len(lines)==1,'Ambiguous immutable ref')
    v=lines[0].split('\t');require(len(v)==2 and v[1]==name and hexvalue(v[0],40),'Invalid ref');return v[0]

def previous_burns(r, allow_current=False):
    prefix=f"refs/tags/ocf-apple-ledger/v1/tv-upload-app-{APP}-{VERSION}-"
    lines=git('ls-remote','--refs','origin',prefix+'*').stdout.decode().splitlines()
    prior=set()
    for line in lines:
        fields=line.split('\t');require(len(fields)==2 and hexvalue(fields[0],40) and fields[1].startswith(prefix),'Malformed immutable TV history')
        number=fields[1][len(prefix):];require(buildvalue(number) and number not in prior,'Malformed TV build ref')
        if number==r['build']:
            require(allow_current,'Current TV build already consumed')
            reserved(r);continue
        require(int(number)<int(r['build']),'TV ledger already consumed equal/higher version build')
        prior.add(number)
    return prior

def reserved(r):
    immutable();name=ref(r);obj=remote_ref(name);require(obj is not None,'No reservation')
    git('fetch','--no-tags','origin',name)
    require(git('cat-file','-t',obj).stdout.strip()==b'blob' and git('cat-file','blob',obj).stdout==canonical(r) and remote_ref(name)==obj,'Reservation belongs to another run')

def reserve(r):
    immutable();name=ref(r);require(remote_ref(name) is None,'Build already consumed; no retry')
    obj=git('hash-object','-w','--stdin',data=canonical(r)).stdout.decode().strip();require(hexvalue(obj,40),'Invalid object')
    result=git('push','--porcelain','origin',obj+':'+name,check=False)
    require(result.returncode==0 and any(s.startswith('*\t') and s.split('\t')[1].endswith(':'+name) for s in result.stdout.decode().splitlines()),'Atomic create not confirmed; do not retry')
    reserved(r)

def main():
    op=sys.argv[1];require(op in ('admit','reserve','reserved'),'Unknown action')
    p=read_policy(); env=os.environ; upload=env.get('OCF_TVOS_MODE')=='upload';c=context(env,p,upload);metadata(p,c,env,upload);immutable()
    if op=='reserve':reserve(row(env,p))
    elif op=='reserved':reserved(row(env,p))
    print('TVOS_'+op.upper()+'_VERIFIED')

if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,OSError,TypeError,IndexError,subprocess.CalledProcessError):sys.exit('tvOS admission failed closed; no signing/upload authorized.')
