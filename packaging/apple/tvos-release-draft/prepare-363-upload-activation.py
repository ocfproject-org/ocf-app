#!/usr/bin/env python3
"""Prepare the exact reviewed 363 upload-only control in an isolated checkout.
No push, provider mutation, signing, upload, flags, or credential access.
Inputs must be genuine successful private-proof run/job/artifact and bounded
independently retrieved altool capability witness, not draft placeholders.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

import admission as a

D=a.HERE
ROOT=a.ROOT
KEY='install-tvos-store-upload-363.txt'
TEXT='Prepare verified Apple TV build 363 for a single App Store Connect upload, preserving prior consumed build 362 and leaving Android and desktop releases unchanged.'
LOCALES={
 'es':'Preparar la compilación verificada 363 de Apple TV para una única carga en App Store Connect, conservando la compilación 362 ya consumida y sin modificar las versiones de Android y escritorio.',
 'pt-BR':'Preparar a compilação verificada 363 do Apple TV para um único envio ao App Store Connect, preservando a compilação 362 já utilizada e mantendo inalteradas as versões para Android e desktop.',
 'fr':'Préparer le build Apple TV 363 vérifié pour un seul envoi à App Store Connect, en conservant le build 362 déjà utilisé et sans modifier les versions Android et de bureau.',
 'zh-Hans':'准备已验证的 Apple TV 构建版本 363，仅向 App Store Connect 上传一次，保留已使用的构建编号 362，并保持 Android 和桌面版本不变。'}
PRIOR='5e8c1ee8b000de3c99ac86a2d4acf451dae6b479df6bfbedd6d7d1415a029ce6'
PROOF_STEP='Capture actual pinned altool public usage before signing'
REQUIRED_STEPS=(PROOF_STEP,'Build and verify private signed tvOS candidate','Require signed proof witness without uploading','Destroy private signing state','Private proof nonsecret receipt only')

def json_bytes(obj):return (json.dumps(obj,sort_keys=True,ensure_ascii=False,indent=2)+'\n').encode()
def sha(raw):return hashlib.sha256(raw).hexdigest()
def require(ok,msg):
    if not ok:raise ValueError(msg)

def base_policy(p):
    require(p.get('candidate',{}).get('build')=='363' and p.get('proof_only') is True
            and p.get('upload_admitted') is False and p.get('signed_proof') is None
            and p.get('final_privacy_review_sha256') is None and p.get('proof_activation_review_sha256') is None
            and p.get('prior_362_no_send_receipt_sha256')==PRIOR,'Not exact reviewed 363 private recovery policy')
    return p['candidate']

def live_log(job):
    r=subprocess.run(['gh','api',f'repos/{a.REPO}/actions/jobs/{job}/logs'],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    return r.stdout if r.returncode==0 else None

def verify_altool_log(raw,witness):
    require(isinstance(raw,bytes) and len(raw)==witness['raw_job_log_bytes'] and sha(raw)==witness['raw_job_log_sha256'],'Actual selected private proof log changed')
    lines=raw.decode('utf-8').splitlines()
    records=[];parts={};active=None
    for line in lines:
        if 'TVOS_PUBLIC_ALTOOL_USAGE_BEGIN {' in line:
            require(active is None,'Overlapping actual usage probes')
            row=json.loads(line.split('TVOS_PUBLIC_ALTOOL_USAGE_BEGIN ',1)[1]);records.append(row);active=row['probe'];parts[active]=[]
        elif 'TVOS_PUBLIC_ALTOOL_USAGE_END ' in line:
            require(active==line.split('TVOS_PUBLIC_ALTOOL_USAGE_END ',1)[1].strip(),'Actual public usage boundary changed');active=None
        elif active is not None:
            parts[active].append(re.sub(r'^\S+\s','',line))
    require(active is None and records==witness['witness']['probes'],'Actual public altool probe inventory changed')
    general='\n'.join(parts['general-help']);manual='\n'.join(parts['installed-man']);xman='\n'.join(parts['xcode-man'])
    require('Version 26.40.1 (174001)' in general and 'altool --validate-app <file>' in general and
            'altool --upload-app -f <file>' in general and '--api-key <string>' in general and '--api-issuer <id>' in general and
            '--output-format {xml | json | normal}' in general,'Actual modern command usage missing')
    for text in (manual,xman):
        require('-t, --platform {macos | ios | appletvos | visionos}' in text and '--validate-app <file>' in text
                and '--bundle-id' in text and '--apple-id' in text and '--bundle-version' in text and '--bundle-short-version-' in text
                and 'using username/app-password authentication' in text,'Actual installed altool manual syntax missing')
    require(any('TVOS_PUBLIC_ALTOOL_USAGE_CAPTURE_COMPLETE informational_private_proof_no_provider_operation' in x for x in lines),'Actual complete public probe marker absent')

def actual_proof(p,control,run,job,artifact,receipt_digest,witness,read=a.api,artifact_read=a.artifact_receipt,read_log=live_log):
    c=base_policy(p)
    require(a.hexvalue(control,40) and all(type(x) is int and x>0 for x in (run,job,artifact)) and a.hexvalue(receipt_digest,64),'Actual proof inputs absent')
    sr=read('actions/runs/'+str(run));sj=read('actions/jobs/'+str(job));ar=read('actions/artifacts/'+str(artifact))
    require(sr.get('id')==run and sr.get('path','').split('@')[0]==a.WORKFLOW and sr.get('head_sha')==control
        and sr.get('head_branch')=='main' and sr.get('event')=='workflow_dispatch' and sr.get('run_attempt')==1
        and sr.get('status')=='completed' and sr.get('conclusion')=='success','Actual exact private proof run not verified')
    require(sj.get('id')==job and sj.get('run_id')==run and sj.get('head_sha')==control
        and sj.get('name')=='signed-candidate' and sj.get('status')=='completed' and sj.get('conclusion')=='success','Actual exact signed job not verified')
    steps={s.get('name'):s.get('conclusion') for s in sj.get('steps',[])}
    require(len(steps)==len(sj.get('steps',[])) and all(steps.get(n)=='success' for n in REQUIRED_STEPS)
            and not any('upload exact verified' in n.lower() for n in steps),'Private proof steps incomplete or actual upload attempted')
    dig=ar.get('digest','')
    require(ar.get('id')==artifact and ar.get('name')=='tvos-private-signed-proof-receipt'
        and ar.get('expired') is False and ar.get('workflow_run',{}).get('id')==run
        and re.fullmatch(r'sha256:[0-9a-f]{64}',dig),'Actual private signed receipt artifact missing')
    signed=artifact_read(artifact,dig[7:],'signed-receipt.json',receipt_digest)
    expect={'source':c['source'],'workflow':control,'run':run,'mode':'proof','app':a.APP,'platform':a.PLATFORM,
            'version':a.VERSION,'build':'363','signed_archive_verified':True,'signed_payload_verified':True,'provider_upload_verified':False}
    require(all(signed.get(k)==v for k,v in expect.items()) and a.hexvalue(signed.get('ipa_sha256'),64),'Actual signed proof receipt mismatch')
    a.validate_363_altool_capability(witness,c,{'workflow':control,'run':run,'job':job,'build':'363','source':c['source']})
    raw=read_log(job)
    if raw is not None:verify_altool_log(raw,witness)
    return {'source':c['source'],'workflow':control,'run':run,'job':job,'build':'363','artifact':artifact,
            'artifact_sha256':dig[7:],'receipt_sha256':receipt_digest}

def prepare(p,proof,witness,before,after,manifest):
    c=base_policy(p)
    a.validate_363_altool_capability(witness,c,proof)
    require(set(before)==set(after)==set(a.SIGNED_CONTROL_FILES),'Incomplete control hash inventory')
    require(before[a.SIGNED_CONTROL_FILES[2]]==after[a.SIGNED_CONTROL_FILES[2]] and
            a.nonupload_signing_bytes(before[a.SIGNED_CONTROL_FILES[1]])==a.nonupload_signing_bytes(after[a.SIGNED_CONTROL_FILES[1]]),
            'Signed construction/verification bytes changed')
    review={'status':'REVIEWED_UPLOAD_ONLY_ACTIVATION','source':proof['source'],'proof_workflow':proof['workflow'],
            'proof_run':proof['run'],'proof_job':proof['job'],'build':'363',
            'before':{k:sha(v) for k,v in before.items()},'after':{k:sha(v) for k,v in after.items()}}
    privacy={'app':a.APP,'platform':a.PLATFORM,'privacy_manifest_sha256':sha(manifest),'provider_disclosure_submission_authorized':False,
        'scope':'Internal final signed-payload review for binary upload only. No App Store Privacy questionnaire change, review submission or public release. Native source, unsigned archive and private signed payload inspection verified exact manifest, allowed resources, symbols and entitlements; native app is local offline lessons and independent visual practice, not full recording sync.',
        'signed_payload_verified':True,'signed_proof_receipt_sha256':proof['receipt_sha256'],'signed_proof_run':proof['run'],
        'signed_proof_job':proof['job'],'build':'363','source':c['source'],'status':'APPROVED','version':a.VERSION,'version_record':p['version_record_id']}
    r,priv,al=json_bytes(review),json_bytes(privacy),json_bytes(witness)
    new=dict(p,proof_only=False,upload_admitted=True,signed_proof=proof,
             final_privacy_review_sha256=sha(priv),proof_activation_review_sha256=sha(r),
             altool_capability_review_sha256=sha(al))
    return {'policy.json':json_bytes(new),'activation-review.json':r,'privacy-review.json':priv,'altool-capability-363.json':al}

def note_projection(existing):
    note=(TEXT+'\n').encode()
    require(KEY not in existing['fragments'],'363 activation note already exists')
    existing['fragments'][KEY]={'text':TEXT,'source_sha256':sha(note),'locales':LOCALES}
    return note,existing

def main():
    parser=argparse.ArgumentParser();parser.add_argument('--proof-run',type=int,required=True);parser.add_argument('--proof-job',type=int,required=True)
    parser.add_argument('--artifact',type=int,required=True);parser.add_argument('--receipt-sha256',required=True)
    parser.add_argument('--altool-witness',type=Path,required=True)
    args=parser.parse_args()
    # This is intentionally an explicit source-only generation step in a
    # detached isolated checkout. No active workflow or credentials used.
    branch=a.git('symbolic-ref','-q','HEAD',check=False)
    require(branch.returncode!=0,'Use detached isolated proof-control checkout, not a live branch')
    control=a.git('rev-parse','HEAD').stdout.decode().strip()
    changed=set(a.git('diff','--no-renames','--name-only','HEAD').stdout.decode().splitlines())
    changed.update(a.git('ls-files','--others','--exclude-standard').stdout.decode().splitlines())
    expected={'.github/workflows/apple-tvos-product-rehearsal.yml','.github/workflows/apple-tvos-release-draft-fixtures.yml','.github/workflows/apple-tvos-protected-candidate-proof.yml',
              'packaging/apple/tvos-release-draft/admission.py','packaging/apple/tvos-release-draft/signing.sh',
              'packaging/apple/tvos-release-draft/prepare-363-upload-activation.py',
              'packaging/apple/tests/test_tvos_363_upload_activation.py',
              'packaging/apple/tests/test_tvos_362_recovery.py','packaging/apple/tests/test_tvos_public_altool_usage.py',
              'packaging/sync-repository-changelog.py','packaging/tests/test_tvos_proof_no_release.py'}
    require(changed==expected,'Unexpected isolated activation preparation changes')
    p=a.read_policy();witness=json.loads(args.altool_witness.read_bytes())
    proof=actual_proof(p,control,args.proof_run,args.proof_job,args.artifact,args.receipt_sha256,witness)
    before={k:a.git('show',control+':'+k).stdout for k in a.SIGNED_CONTROL_FILES}
    after={k:(ROOT/k).read_bytes() for k in a.SIGNED_CONTROL_FILES}
    after[a.WORKFLOW]=(D/'apple-tvos-store-autonomous.yml.in').read_bytes()
    require(after[a.WORKFLOW]!=before[a.WORKFLOW] and b'OCF_TVOS_MODE: proof' in before[a.WORKFLOW] and
            b'signing.sh upload' not in before[a.WORKFLOW] and b'secrets.APPLE_UPLOAD_' not in before[a.WORKFLOW],
            'Original actual proof workflow was not private signing-only')
    manifest=a.git('show',p['candidate']['source']+':tvos/distribution/PrivacyInfo.xcprivacy').stdout
    prepared=prepare(p,proof,witness,before,after,manifest)
    localized=ROOT/'release-notes/localized-fragments.json';note,projection=note_projection(json.loads(localized.read_text()))
    dest=ROOT/'release-notes/fragments'/KEY
    require(not dest.exists(),'Exact activation note already exists')
    for k,v in prepared.items():(D/k).write_bytes(v)
    (ROOT/a.WORKFLOW).write_bytes(after[a.WORKFLOW]);dest.write_bytes(note)
    localized.write_text(json.dumps(projection,ensure_ascii=False,indent=2)+'\n')
    print('Prepared source-only 363 activation with exact actual proof; no push, signing, upload or flag change.')

if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,OSError,TypeError,subprocess.CalledProcessError):sys.exit('Exact 363 private proof activation preparation failed; no source authorization.')
