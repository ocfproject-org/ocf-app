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
import tempfile
import struct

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
    require(c['unsigned_head']==c['source']==c['native_product_head'] and
            c['unsigned_run']==c['native_product_run'] and c['unsigned_job']!=c['native_product_job'] and
            c['unsigned_artifact']!=c['native_product_artifact'],
            'Both exact protected-main native proofs must be from one candidate run')
    if p.get('proof_only') is True:
        require(not upload and p.get('upload_admitted') is False and p.get('signed_proof') is None and
                p.get('final_privacy_review_sha256') is None and
                all(hexvalue(p.get(k),64) for k in ('proof_privacy_review_sha256','proof_build_review_sha256')),
                'Proof-only policy cannot admit upload or final privacy')
        require(type(c.get('source_checks_job')) is int and c['source_checks_job']>0 and
                c['source_checks_job'] not in (c['unsigned_job'],c['native_product_job']) and
                set(c.get('native_receipts',{}))=={'test-summary.json','attachment-manifest.json','product-receipt.txt'} and
                all(hexvalue(v,64) for v in c['native_receipts'].values()),'Exact source/native proof receipts absent')
    else:
        require(hexvalue(p.get('final_privacy_review_sha256'),64), 'Final privacy review not pinned')
    prof=p.get('profile_admission')
    require(isinstance(prof,dict) and prof.get('type')=='TVOS_APP_STORE' and prof.get('state')=='ACTIVE' and
            isinstance(prof.get('uuid'),str) and re.fullmatch(r'[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}',prof['uuid']) and
            hexvalue(prof.get('cms_sha256'),64) and hexvalue(prof.get('certificate_sha256'),64) and
            hexvalue(prof.get('provider_receipt_sha256'),64) and
            isinstance(prof.get('provider_profile_id'),str) and
            bool(re.fullmatch(r'[A-Za-z0-9-]{1,128}',prof['provider_profile_id'])), 'Actual TVOS_APP_STORE profile receipt missing')
    if upload:
        require(p.get('pending_upload_history_policy','REQUIRED') in ('REQUIRED','OPTIONAL_EXACT_SCOPE_MISMATCH'), 'Unknown pending upload history policy')
        proof=p.get('signed_proof')
        require(p.get('upload_admitted') is True and isinstance(proof,dict) and
                hexvalue(proof.get('source'),40) and proof['source']==c['source'] and proof.get('build')==c['build'] and
                hexvalue(proof.get('workflow'),40) and type(proof.get('run')) is int and proof['run']>0 and
                type(proof.get('job')) is int and proof['job']>0 and hexvalue(proof.get('receipt_sha256'),64) and type(proof.get('artifact')) is int and proof['artifact']>0 and
                hexvalue(proof.get('artifact_sha256'),64), 'Private signed proof not admitted')
    return c

def standing_context(env,p,upload):
    # Retain the actual first eligible TV profile/privacy and signing identity;
    # the new build must instead be the exact ordinary queued release.
    check_policy(p,True)
    require(upload and env.get('OCF_TVOS_MODE')=='upload' and env.get('OCF_TVOS_SIGNING_ENABLED')=='true'
            and env.get('OCF_TVOS_UPLOAD_ENABLED')=='true','Standing TV upload disabled')
    source=load('standing_source',HERE.parent/'public-store-source-admission.py')
    q=source.queue_evidence(env)
    require(q is not None and q['item']['platform']==PLATFORM and q['item']['source']==env.get('OCF_TVOS_SOURCE_SHA')
            and str(q['item']['build'])==env.get('OCF_TVOS_BUILD') and env.get('OCF_TVOS_VERSION')==VERSION,
            'Wrong exact standing TV source/build')
    source.verify_git(env['GITHUB_SHA'],q['item']['source'],str(q['item']['build']),queued=q)
    return {'source':q['item']['source'],'build':str(q['item']['build']),'queue':q}

def context(env,p,upload=False):
    if env.get('OCF_ORIGIN_RELEASE_RUN_ID') or env.get('OCF_DELIVERY_QUEUE_INTENT_SHA256'):
        return standing_context(env,p,upload)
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
    if p.get('proof_only') is True:
        require(env.get('OCF_TVOS_UPLOAD_ENABLED')!='true','Proof-only lane refuses enabled upload')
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

# Native screenshots have historically occupied >60 MB in the artifact. Do not
# reuse the small JSON receipt limit, and do not merely trust the artifact name
# or hosted job status. Stream a bounded exact archive, then inspect its contents
# without extracting any member onto disk.
NATIVE_ARCHIVE_LIMIT = 256 * 1024 * 1024
NATIVE_UNPACK_LIMIT = 512 * 1024 * 1024
NATIVE_PNG_LIMIT = 32 * 1024 * 1024
NATIVE_SCREENSHOTS = {
    '01-library-en-US', '02-playing-en-US', '03-paused-seek-en-US', '04-guide-en-US',
    '05-settings-arrival-en-US', '05-settings-en-US', 'catalog-all-en-US',
    'catalog-cue-en-US', 'catalog-favorites-en-US', 'catalog-page2-en-US',
    'visual-practice-manual-en-US', 'visual-practice-fullscreen-en-US',
    'visual-practice-audio-independent-en-US',
} | {f'{page}-{locale}' for page in ('library','guide','catalog','function')
     for locale in ('en-US','es','pt-BR','fr','zh-Hans')}

def verify_native_archive(file, source, receipt_hashes=None):
    with zipfile.ZipFile(file) as z:
        names=z.namelist()
        require(len(names)==len(set(names)) and len(names)<=200 and
                sum(i.file_size for i in z.infolist())<=NATIVE_UNPACK_LIMIT,
                'Ambiguous or oversized native artifact')
        require(all(not n.startswith('/') and '..' not in n.split('/') and '\\' not in n
                    for n in names),'Unexpected native artifact member path')
        def member(name, limit):
            require(names.count(name)==1 and z.getinfo(name).file_size<=limit,
                    'Missing or oversized native artifact member')
            return z.read(name)
        require(member('source.txt',128).decode().strip()==source,
                'Native Simulator source mismatch')
        for name,digest in (receipt_hashes or {}).items():
            require(sha(member(name,100_000))==digest,'Native reviewed receipt mismatch')
        summary=json.loads(member('test-summary.json',100_000))
        require(summary.get('passedTests')==4 and summary.get('failedTests')==0 and
                summary.get('skippedTests')==0,'Native remote tests missing or failed')
        require(member('product-receipt.txt',1024).startswith(b'PASS native device SDK, actual Simulator'),
                'Native product gate witness missing')
        seen=set(); images=set()
        for line in member('screenshot-receipts.txt',100_000).decode().splitlines():
            name, dimensions, digest, filename=line.split()
            require(name in NATIVE_SCREENSHOTS and name not in seen and hexvalue(digest,64) and
                    re.fullmatch(r'[A-Za-z0-9_.-]+\.png',filename) and filename not in images,
                    'Ambiguous native screenshot witness')
            image=member('screenshots/'+filename,NATIVE_PNG_LIMIT)
            require(len(image)>=24 and image[:16]==b'\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR',
                    'Invalid native screenshot header')
            width,height=struct.unpack('>II',image[16:24])
            require(width>=1920 and height>=1080 and width*9==height*16 and
                    dimensions==f'{width}x{height}' and sha(image)==digest,
                    'Native screenshot geometry/hash mismatch')
            seen.add(name);images.add(filename)
        require(seen==NATIVE_SCREENSHOTS,'Missing required native screenshot routes')

def native_artifact(artifact_id, archive_digest, source, receipt_hashes=None):
    h=hashlib.sha256()
    with tempfile.TemporaryFile() as file:
        with subprocess.Popen(['gh','api',f'repos/{REPO}/actions/artifacts/{artifact_id}/zip'],
                              stdout=subprocess.PIPE,stderr=subprocess.DEVNULL) as process:
            total=0
            try:
                while True:
                    chunk=process.stdout.read(1024*1024)
                    if not chunk: break
                    total+=len(chunk)
                    require(total<=NATIVE_ARCHIVE_LIMIT,'Native proof archive exceeds bound')
                    h.update(chunk);file.write(chunk)
                require(process.wait()==0 and h.hexdigest()==archive_digest,
                        'Actual native proof artifact checksum mismatch')
            finally:
                if process.poll() is None:process.kill()
            file.seek(0)
            verify_native_archive(file,source,receipt_hashes)

def load(name,path):
    spec=importlib.util.spec_from_file_location(name,path); mod=importlib.util.module_from_spec(spec);spec.loader.exec_module(mod);return mod

def immutable():
    baseline=json.loads((HERE.parent/'autonomous-qa-policy.json').read_text())['ledger']['pinned_rules']['immutable']
    require(baseline['id']==30564774,'Ledger pin mismatch')
    load('guard',HERE.parent/'autonomous-qa-github-guard.py').verify_remote_pinned_protection(baseline)

def verify_proof_reviews(p,c,privacy,build):
    exact={'source':c['source'],'app':APP,'platform':PLATFORM,'version_record':p['version_record_id'],'version':VERSION}
    require(all(privacy.get(k)==v and build.get(k)==v for k,v in exact.items()),'Proof identity mismatch')
    require(privacy.get('status')=='SOURCE_REVIEWED_FOR_PRIVATE_PROOF' and
            privacy.get('final_privacy_approved') is False and privacy.get('provider_upload_allowed') is False and
            hexvalue(privacy.get('privacy_manifest_sha256'),64),'Proof-only privacy review missing')
    deferred=(p.get('proof_only') is True and c['build']=='364' and
              build.get('provider_history_observation')=='DEFERRED_TO_EXACT_UPLOAD_PREFLIGHT' and
              'processed_builds' in build and build['processed_builds'] is None and
              build.get('pending_uploads_http_status') is None)
    require(build.get('build')==c['build'] and build.get('version_state')=='PREPARE_FOR_SUBMISSION' and
            (deferred or (build.get('processed_builds')==[] and build.get('pending_uploads_http_status')==403)) and
            'pending_uploads' in build and build['pending_uploads'] is None and
            build.get('provider_upload_allowed') is False and build.get('reservation_created') is False,
            'Proof-only receipt must preserve actual or explicitly deferred provider history')
    prior=build.get('ledger_burns')
    require(isinstance(prior,list) and all(buildvalue(n) and int(n)<int(c['build']) for n in prior) and len(prior)==len(set(prior)),
            'Invalid reviewed TV ledger history')
    require(previous_burns({'build':c['build']})==set(prior),'TV ledger changed after proof review')

def validate_363_altool_capability(review,c,proof):
    # Actual modern CLI evidence from successful credential-free pinned
    # runner capture. The older --type parser intentionally returned null;
    # current installed altool(1) declares --platform appletvos.
    require(c['build'] in ('363','364') and proof['build']==c['build'],'Unexpected modern TV proof build')
    expect={'schema':2,'build':c['build'],'source':c['source'],'workflow':proof['workflow'],
            'run':proof['run'],'job':proof['job'],'evidence_access':'INDEPENDENT_AUTHORIZED_REVIEWED_LOG'}
    require(isinstance(review,dict) and set(review)==set(expect)|{'raw_job_log_sha256','raw_job_log_bytes','witness'}
            and all(review.get(k)==v for k,v in expect.items()) and hexvalue(review.get('raw_job_log_sha256'),64)
            and type(review.get('raw_job_log_bytes')) is int and 0<review['raw_job_log_bytes']<4_000_000,
            'Actual TV 363 modern altool capability receipt absent')
    w=review['witness']
    fixed={'xcode_version':'26.5','xcode_build':'17F42','altool_version':'26.40.1 (174001)',
           'platform_flag':'--platform','platform':'appletvos','validate_form':'--validate-app <file>',
           'upload_form':'--upload-app -f <file>','api_key_flag':'--api-key','api_issuer_flag':'--api-issuer',
           'output_format':'json','identity_flags':['--apple-id','--bundle-id','--bundle-version','--bundle-short-version-string'],
           'provider_public_id':'NOT_REQUIRED_FOR_JWT'}
    require(isinstance(w,dict) and set(w)==set(fixed)|{'probes'} and all(w.get(k)==v for k,v in fixed.items()),'Actual modern altool syntax changed')
    probes=w['probes'];names=['xcode-version','altool-path','general-help','validate-help','upload-help','installed-man','xcode-man']
    require(isinstance(probes,list) and [x.get('probe') for x in probes]==names and all(
        set(x)=={'probe','exit_code','bytes','sha256','timed_out','truncated'} and type(x['exit_code']) is int
        and x['exit_code']==(1 if x['probe'] in ('validate-help','upload-help') else 0)
        and type(x['bytes']) is int and 0<x['bytes']<131072 and hexvalue(x['sha256'],64)
        and x['timed_out'] is False and x['truncated'] is False for x in probes),'Complete actual public CLI probes required')
    return review


def policy_receipts(p,c):
    if p.get('proof_only') is True:
        privacy=(HERE/'proof-privacy-review.json').read_bytes()
        build=(HERE/'proof-build-review.json').read_bytes()
        require(sha(privacy)==p['proof_privacy_review_sha256'] and sha(build)==p['proof_build_review_sha256'],'Proof receipt digest mismatch')
        review=json.loads(privacy)
        verify_proof_reviews(p,c,review,json.loads(build))
    else:
        privacy=(HERE/'privacy-review.json').read_bytes()
        require(sha(privacy)==p['final_privacy_review_sha256'],'Final privacy receipt digest mismatch')
        review=json.loads(privacy)
        require(all(review.get(k)==v for k,v in {'status':'APPROVED','source':c['source'],'app':APP,'platform':PLATFORM,'version_record':p['version_record_id'],'version':VERSION}.items()) and
                hexvalue(review.get('privacy_manifest_sha256'),64),'Missing exact final privacy review')
        if c['build'] in ('363','364'):
            proof=p['signed_proof'];cap=(HERE/f"altool-capability-{c['build']}.json").read_bytes()
            require(sha(cap)==p.get('altool_capability_review_sha256'),'Exact TV 363 altool receipt digest mismatch')
            validate_363_altool_capability(json.loads(cap),c,proof)
            require(all(review.get(k)==v for k,v in {'build':c['build'],'signed_payload_verified':True,
                'signed_proof_run':proof['run'],'signed_proof_job':proof['job'],
                'signed_proof_receipt_sha256':proof['receipt_sha256'],'provider_disclosure_submission_authorized':False}.items()),'Final TV 363 privacy review not bound to actual proof')
    manifest=git('show',c['source']+':tvos/distribution/PrivacyInfo.xcprivacy').stdout
    require(sha(manifest)==review['privacy_manifest_sha256'],'Reviewed privacy manifest changed')
    prof=p['profile_admission']; raw=(HERE/'profile-provider-receipt.json').read_bytes()
    require(sha(raw)==prof['provider_receipt_sha256'],'TV profile receipt digest mismatch')
    evidence=json.loads(raw)
    verify_profile_receipt(evidence,prof)

def verify_profile_receipt(evidence,prof):
    # Match the independently retrieved provider verification receipt's actual
    # field names. Do not invent a second representation or accept a local-only
    # CMS digest masquerading as independently matched ACTIVE provider bytes.
    expected={'profile_type':'TVOS_APP_STORE','profile_state':'ACTIVE',
              'profile_uuid':prof['uuid'],'provider_profile_id':prof['provider_profile_id'],
              'bundle':BUNDLE,'team':TEAM,'certificate_sha256':prof['certificate_sha256'],
              'cms_sha256':prof['cms_sha256'],'provider_bytes_identical':True,
              'platform':['tvOS']}
    require(all(evidence.get(k)==v for k,v in expected.items()) and
            evidence.get('provider_bytes_identical') is True and
            isinstance(evidence.get('expiry'),str) and
            bool(re.fullmatch(r'\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z',evidence['expiry'])),
            'Unreviewed provider profile receipt')

def reviewed_ordinary_privacy(c, manifest, floor, raw):
    # The existing parity receipt is the one-time reviewed product anchor,
    # not a new per-build approval. Actual provider and payload evidence is
    # needed for the changed feature/manifest before this file is created.
    require(sha(raw)==floor.get('receipt_sha256'),'Ordinary TV privacy receipt not bound to parity floor')
    row=json.loads(raw)
    fields={'schema','status','qualified_source','privacy_manifest_sha256','info_plist_sha256',
            'unsigned_archive_receipt_sha256','native_sources_receipt_sha256','guided_receipt_sha256'}
    require(set(row)==fields and row['schema']==1 and row['status']=='REVIEWED_TV_ORDINARY_PRIVACY' and
            row['qualified_source']==floor.get('qualified_source') and hexvalue(row['qualified_source'],40) and
            all(hexvalue(row[key],64) for key in fields if key.endswith('_sha256')) and
            row['privacy_manifest_sha256']==sha(manifest),'Exact reviewed ordinary TV privacy/native qualification missing')
    info=git('show',c['source']+':tvos/distribution/Info.plist').stdout
    require(sha(info)==row['info_plist_sha256'],'Ordinary TV permission declaration changed; review actual product')
    require(git('cat-file','-e',c['source']+':packaging/apple/tvos-ordinary-distribution-inputs.sh',check=False).returncode==0,
            'Ordinary TV native product recipe missing')


def standing_metadata(p,c,env,read=api,*,native=True):
    # An ordinary released source is authorized only if its actual privacy
    # declaration is still the reviewed baseline. Profile bytes and signature
    # are independently checked again by payload.py when the app is signed.
    policy_receipts(p,p['candidate'])
    manifest=git('show',c['source']+':tvos/distribution/PrivacyInfo.xcprivacy').stdout
    historical=git('show',p['candidate']['source']+':tvos/distribution/PrivacyInfo.xcprivacy').stdout
    parity=manifest!=historical
    if parity:
        standing=json.loads((HERE.parent/'public-store-delivery-standing-policy.json').read_bytes())
        receipt=HERE/'ordinary-privacy-review.json'
        require(receipt.is_file(),'TV privacy declaration changed; review the actual new release')
        reviewed_ordinary_privacy(c,manifest,standing['platforms'][PLATFORM]['product_parity'],receipt.read_bytes())
    actual=read('environments/'+ENV);rules=read('environments/'+ENV+'/deployment-branch-policies')
    require(actual.get('id')==p['environment_id'] and actual.get('name')==ENV and actual.get('can_admins_bypass') is False
            and actual.get('deployment_branch_policy')=={'protected_branches':False,'custom_branch_policies':True}
            and all(r.get('type')=='branch_policy' for r in actual.get('protection_rules',[])),
            'TV protected deployment environment changed')
    require(rules.get('total_count')==1 and len(rules.get('branch_policies',[]))==1
            and rules['branch_policies'][0].get('id')==p['environment_branch_policy_id']
            and rules['branch_policies'][0].get('name')=='main' and rules['branch_policies'][0].get('type')=='branch','Wrong TV deployment branch')
    run=int(env['GITHUB_RUN_ID']);control=env['GITHUB_SHA']
    for status in ('in_progress','queued','waiting','requested','pending'):
        rows=read('actions/runs?status='+status+'&per_page=100')
        require(rows.get('total_count')==len(rows.get('workflow_runs',[])),'Incomplete exclusive TV uploader inventory')
        require(all(r.get('id')==run for r in rows.get('workflow_runs',[]) if r.get('path','').split('@')[0]==WORKFLOW),'Competing TV uploader active')
    if not native:return
    jobs=read(f'actions/runs/{run}/jobs?filter=latest&per_page=100')
    rows=jobs.get('jobs',[]); require(jobs.get('total_count')==len(rows),'Incomplete actual standing TV job inventory')
    matched=[j for j in rows if j.get('name')=='standing-native' and j.get('run_id')==run and j.get('head_sha')==control and j.get('status')=='completed' and j.get('conclusion')=='success']
    require(len(matched)==1 and any(x.get('name')=='Run actual native TV product and remote tests' and x.get('conclusion')=='success' for x in matched[0].get('steps',[])),
            'Exact same-run native TV product acceptance missing')
    inv=read(f'actions/runs/{run}/artifacts?per_page=100'); arts=inv.get('artifacts',[])
    require(inv.get('total_count')==len(arts),'Incomplete TV native receipt inventory')
    matched=[a for a in arts if a.get('name')==f'tvos-standing-native-{run}' and a.get('expired') is False]
    require(len(matched)==1,'Missing unique standing native TV receipt')
    a=matched[0]; require(type(a.get('id')) is int and 0<a.get('size_in_bytes',0)<=65536 and re.fullmatch('sha256:[a-f0-9]{64}',a.get('digest',''))
            and a.get('workflow_run',{}).get('id')==run and a.get('workflow_run',{}).get('head_sha')==control,'TV native receipt identity/digest mismatch')
    result=subprocess.run(['gh','api','--method','GET',f'repos/{REPO}/actions/artifacts/{a["id"]}/zip'],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(result.returncode==0 and len(result.stdout)<=65536 and 'sha256:'+sha(result.stdout)==a['digest'],'TV native receipt ZIP changed')
    with zipfile.ZipFile(io.BytesIO(result.stdout)) as z:
        entries=z.infolist();require(len(entries)==1 and entries[0].filename=='standing-native.json' and 0<entries[0].file_size<=16384,'Wrong TV native receipt member')
        proof=json.loads(z.read(entries[0]))
    common={'source':c['source'],'build':c['build'],'control':control,'run':run,'native_product_passed':True,'failed_tests':0,'skipped_tests':0,'physical':False}
    if parity:
        expected={**common,'schema':2,'passed_tests':4,'guided_tests':1,'sources_tests':2}
        digests={'summary_sha256','product_receipt_sha256','guided_summary_sha256','guided_receipt_sha256','sources_summary_sha256','sources_receipt_sha256','guided_manifest_sha256'}
    else:
        expected={**common,'schema':1,'passed_tests':4}
        digests={'summary_sha256','product_receipt_sha256'}
    require(set(proof)==set(expected)|digests and all(proof.get(k)==v for k,v in expected.items())
            and all(hexvalue(proof[k],64) for k in digests),'Native TV source/actual result receipt mismatch')


def metadata(p,c,env,upload=False,read=api):
    if c.get('queue') is not None:return standing_metadata(p,c,env,read)
    control=env['GITHUB_SHA'];policy_receipts(p,c)
    actual=read('environments/'+ENV)
    require(actual.get('id')==p['environment_id'] and actual.get('name')==ENV and actual.get('deployment_branch_policy')==
            {'protected_branches':False,'custom_branch_policies':True} and actual.get('can_admins_bypass') is False,'Environment not exact main-only custom restriction')
    require(not actual.get('protection_rules') or all(r.get('type')=='branch_policy' for r in actual['protection_rules']),'Unexpected deployment review policy')
    rules=read('environments/'+ENV+'/deployment-branch-policies')
    require(rules.get('total_count')==1 and len(rules.get('branch_policies',[]))==1 and
            rules['branch_policies'][0].get('id')==p['environment_branch_policy_id'] and rules['branch_policies'][0].get('name')=='main' and
            rules['branch_policies'][0].get('type')=='branch','Environment accepts another branch')
    run=read('actions/runs/'+str(c['unsigned_run']));job=read('actions/jobs/'+str(c['unsigned_job']))
    require(run.get('head_sha')==c['unsigned_head'] and run.get('path')==CANDIDATE_PROOF and
            run.get('conclusion')=='success' and run.get('status')=='completed' and run.get('run_attempt')==1 and
            job.get('run_id')==c['unsigned_run'] and job.get('name')=='unsigned-archive' and job.get('conclusion')=='success' and
            any(s.get('name')=='Archive exact native device payload and compile actual layered assets (no signing)' and s.get('conclusion')=='success' for s in job.get('steps',[])), 'Native unsigned run not verified')
    require(run.get('head_branch')=='main' and run.get('event')=='workflow_dispatch','Native proof not from protected-main dispatch')
    a=read('actions/artifacts/'+str(c['unsigned_artifact']))
    require(a.get('digest')=='sha256:'+c['unsigned_artifact_sha256'] and a.get('name')=='tvos-distribution-unsigned-archive-evidence' and
            a.get('expired') is False and a.get('workflow_run',{}).get('id')==c['unsigned_run'],'Unsigned artifact mismatch/expired')
    receipt=artifact_receipt(c['unsigned_artifact'],c['unsigned_artifact_sha256'],'archive-proof.json',c['unsigned_receipt_sha256'])
    require(receipt.get('source')==c['source'] and receipt.get('review_only') is True and receipt.get('store_upload_allowed') is False and
            receipt.get('signing_identity_verified') is False and receipt.get('version')=='0.0.2' and receipt.get('build')=='2' and
            receipt.get('product',{}).get('CFBundleIdentifier')==BUNDLE and receipt.get('product',{}).get('CFBundleSupportedPlatforms')==['AppleTVOS'], 'Unsigned receipt identity mismatch')
    nr=read('actions/runs/'+str(c['native_product_run']));nj=read('actions/jobs/'+str(c['native_product_job']))
    require(nr.get('head_sha')==c['native_product_head'] and nr.get('path')==CANDIDATE_PROOF and
            nr.get('run_attempt')==1 and nr.get('conclusion')=='success' and nr.get('status')=='completed' and nj.get('run_id')==c['native_product_run'] and
            nj.get('name')=='product-native' and nj.get('conclusion')=='success' and
            any(step.get('name')=='Build actual native tvOS product and run real Simulator remote tests' and step.get('conclusion')=='success' for step in nj.get('steps',[])), 'Actual native Simulator product gates not verified')
    require(nr.get('head_branch')=='main' and nr.get('event')=='workflow_dispatch','Simulator proof not from protected-main dispatch')
    na=read('actions/artifacts/'+str(c['native_product_artifact']))
    require(na.get('name')=='tvos-native-product-evidence' and na.get('digest')=='sha256:'+c['native_product_artifact_sha256'] and na.get('expired') is False and
            na.get('workflow_run',{}).get('id')==c['native_product_run'],'Native Simulator proof artifact missing/changed')
    if p.get('proof_only') is True:
        checks=read('actions/jobs/'+str(c['source_checks_job']))
        require(checks.get('run_id')==c['unsigned_run'] and checks.get('name')=='source-checks' and checks.get('conclusion')=='success' and
                all(any(step.get('name')==name and step.get('conclusion')=='success' for step in checks.get('steps',[]))
                    for name in ('Verify exact source and existing TV fixture gates','Verify offline native audio and independent layer mute')),
                'Exact source-check gate missing')
        native_artifact(c['native_product_artifact'],c['native_product_artifact_sha256'],c['source'],c['native_receipts'])
    else:
        native_artifact(c['native_product_artifact'],c['native_product_artifact_sha256'],c['source'])
    if upload:
        proof=p['signed_proof']; sr=read('actions/runs/'+str(proof['run'])); sj=read('actions/jobs/'+str(proof['job']))
        require(sr.get('path')==WORKFLOW and sr.get('head_sha')==proof['workflow'] and sr.get('head_branch')=='main' and sr.get('event')=='workflow_dispatch' and sr.get('run_attempt')==1 and sr.get('conclusion')=='success' and sr.get('status')=='completed' and
                sj.get('run_id')==proof['run'] and sj.get('name')=='signed-candidate' and sj.get('conclusion')=='success' and
                all(any(s.get('name')==n and s.get('conclusion')=='success' for s in sj.get('steps',[])) for n in ('Build and verify private signed tvOS candidate','Require signed proof witness without uploading','Destroy private signing state')),
                'Private signed proof not verified')
        if c['build'] in ('363','364'):
            require(any(s.get('name')=='Capture actual pinned altool public usage before signing' and s.get('conclusion')=='success' for s in sj.get('steps',[])),
                    'Actual signed runner TV 363 altool capability step missing')
        artifact=read('actions/artifacts/'+str(proof['artifact']))
        require(artifact.get('name')=='tvos-private-signed-proof-receipt' and artifact.get('digest')=='sha256:'+proof['artifact_sha256'] and artifact.get('expired') is False and artifact.get('workflow_run',{}).get('id')==proof['run'],'Private receipt artifact missing')
        signed=artifact_receipt(proof['artifact'],proof['artifact_sha256'],'signed-receipt.json',proof['receipt_sha256'])
        require(all(signed.get(k)==v for k,v in {'source':c['source'],'workflow':proof['workflow'],'run':proof['run'],'mode':'proof','app':APP,'platform':PLATFORM,'version':VERSION,'build':c['build'],'signed_archive_verified':True,'signed_payload_verified':True,'provider_upload_verified':False}.items()) and hexvalue(signed.get('ipa_sha256'),64),'Private signed receipt mismatch')
        git('merge-base','--is-ancestor',proof['workflow'],control)
        verify_signed_control(p,proof,control)
    require(git('rev-parse','HEAD').stdout.decode().strip()==control,'Control checkout mismatch')
    git('merge-base','--is-ancestor',c['source'],control)
    git('merge-base','--is-ancestor',c['unsigned_head'],c['source'])
    git('merge-base','--is-ancestor',c['native_product_head'],c['source'])
    for path in ('tvos/product','native','assets/ambience/rain.flac','assets/starter/stereo-check-left.wav','assets/starter/stereo-check-right.wav','assets/branding/ocf-app-icon-full-1024.png','packaging/apple/tvos-product-rehearsal.sh'):
        require(git('rev-parse',c['native_product_head']+':'+path).stdout==git('rev-parse',c['source']+':'+path).stdout,'Native Simulator product inputs changed; rerun real native proof')
    # No changes in reviewed playback/product or unsigned verification inputs between proof and candidate.
    for path in ('tvos/product','tvos/distribution/Assets.xcassets','tvos/distribution/PrivacyInfo.xcprivacy','tvos/distribution/Info.plist','tvos/distribution/Release.xcconfig','native','assets/ambience/rain.flac','assets/starter/stereo-check-left.wav','assets/starter/stereo-check-right.wav','assets/branding/ocf-app-icon-full-1024.png'):
        require(git('rev-parse',c['unsigned_head']+':'+path).stdout==git('rev-parse',c['source']+':'+path).stdout,'Reviewed native input changed; repeat exact unsigned proof')
    if p.get('proof_only') is True:
        for path in ('tvos','native','assets/ambience/rain.flac','assets/starter/stereo-check-left.wav','assets/starter/stereo-check-right.wav','assets/branding/ocf-app-icon-full-1024.png'):
            require(git('rev-parse',c['source']+':'+path).stdout==git('rev-parse',control+':'+path).stdout,'Reviewed product differs from protected control; repeat proof')
    require(git('remote','get-url','origin').stdout.decode().strip() in ('https://github.com/'+REPO,'https://github.com/'+REPO+'.git'),'Unexpected origin')

SIGNED_CONTROL_FILES=(WORKFLOW,'packaging/apple/tvos-release-draft/signing.sh',
                      'packaging/apple/tvos-release-draft/payload.py',
                      'packaging/apple/tvos-release-draft/provider.py',
                      'packaging/apple/tvos-release-draft/admission.py')
ACTIVATION_REVIEW='packaging/apple/tvos-release-draft/activation-review.json'
UPLOAD_TEMPLATE='packaging/apple/tvos-release-draft/apple-tvos-store-autonomous.yml.in'


def nonupload_signing_bytes(script):
    # Only a uniquely delimited upload case may differ. All actual source,
    # provisioning, archive, export, signature inspection and cleanup bytes
    # must be those executed successfully in the exact private proof.
    start=b'\n  upload)\n';end=b'\n  cleanup)\n'
    require(script.count(start)==script.count(end)==1,'Unexpected signing case structure')
    before,rest=script.split(start);_,after=rest.split(end)
    return before+start+end+after


def verify_signed_control(p,proof,control):
    # Identical code remains admitted without a transition receipt. Activating
    # a dormant upload template necessarily changes an unused proof workflow
    # and provider code. Bind that exact protected review, not a blanket waiver.
    before={x:git('show',proof['workflow']+':'+x).stdout for x in SIGNED_CONTROL_FILES}
    after={x:git('show',control+':'+x).stdout for x in SIGNED_CONTROL_FILES}
    if before==after:return
    expected=p.get('proof_activation_review_sha256')
    raw=git('show',control+':'+ACTIVATION_REVIEW).stdout
    require(hexvalue(expected,64) and sha(raw)==expected,'Exact upload activation review absent')
    review=json.loads(raw)
    exact={'status':'REVIEWED_UPLOAD_ONLY_ACTIVATION','source':proof['source'],
           'proof_workflow':proof['workflow'],'proof_run':proof['run'],
           'proof_job':proof['job'],'build':proof['build'],
           'before':{k:sha(v) for k,v in before.items()},
           'after':{k:sha(v) for k,v in after.items()}}
    require(review==exact,'Reviewed proof-to-upload control bytes changed')
    signing=SIGNED_CONTROL_FILES[1];payload=SIGNED_CONTROL_FILES[2]
    require(before[payload]==after[payload] and
            nonupload_signing_bytes(before[signing])==nonupload_signing_bytes(after[signing]),
            'Actual signed-package construction or verification changed; repeat proof')
    require(after[WORKFLOW]==git('show',control+':'+UPLOAD_TEMPLATE).stdout,
            'Active upload workflow differs from reviewed template')
    require(b'OCF_TVOS_MODE: proof' in before[WORKFLOW] and
            b'signing.sh upload' not in before[WORKFLOW] and b'secrets.APPLE_UPLOAD_' not in before[WORKFLOW],
            'Prior receipt was not from the private signing-only workflow')
    # The exact workflow and admission policy are protected-reviewed; actual
    # upload mode independently rebuilds and checks the signed payload again.


def row(env,p):
    c=context(env,p,True)
    if c.get('queue') is not None:
        q=c['queue'];return {'schema':1,'kind':'tv-standing-upload-burn-once','app':APP,'platform':PLATFORM,'version':VERSION,'build':c['build'],'audience':AUDIENCE,'source':c['source'],'workflow':env['GITHUB_SHA'],'run':int(env['GITHUB_RUN_ID']),'attempt':1,'origin_run':q['item']['origin_run'],'queue_intent_sha256':env['OCF_DELIVERY_QUEUE_INTENT_SHA256']}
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
    op=sys.argv[1];require(op in ('admit','reserve','reserved','admit-origin'),'Unknown action')
    p=read_policy(); env=os.environ; upload=env.get('OCF_TVOS_MODE')=='upload';c=context(env,p,upload)
    if op=='admit-origin':
        require(c.get('queue') is not None,'Origin-only admission cannot authorize a manual upload');standing_metadata(p,c,env,native=False)
    else:metadata(p,c,env,upload)
    immutable()
    if op=='reserve':reserve(row(env,p))
    elif op=='reserved':reserved(row(env,p))
    print('TVOS_'+op.upper()+'_VERIFIED')

if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,OSError,TypeError,IndexError,subprocess.CalledProcessError,zipfile.BadZipFile,UnicodeError):sys.exit('tvOS admission failed closed; no signing/upload authorized.')
