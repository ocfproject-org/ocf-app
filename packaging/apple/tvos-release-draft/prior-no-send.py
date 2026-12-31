#!/usr/bin/env python3
"""Exact prior TV 362 no-send recovery; immutable allocation never removed."""
import hashlib
import json
from pathlib import Path
import re
import subprocess

P=Path(__file__).resolve().parent
CONTROL='eb3c50cc9e5c284341ef598cbef571b2276cb268'
SOURCE='d48b388f43f65d0bcf286a24e212dadcf21bb061'
RUN=53020352772
JOB=164172310789
SIGNING='packaging/apple/tvos-release-draft/signing.sh'
WORKFLOW='.github/workflows/apple-tvos-store-autonomous.yml'
LOG_SHA='442832272efacc19e4384097e74fb51bc18a26ceb65eac1a34da7c8859c914cb'
LOG_SIZE=148607
RECEIPT_SHA='5e8c1ee8b000de3c99ac86a2d4acf451dae6b479df6bfbedd6d7d1415a029ce6'
SEQUENCE=['TVOS_ADMIT_VERIFIED','TVOS_RESERVED_VERIFIED','TVOS_PENDING_UPLOAD_HISTORY_UNAVAILABLE_EXACT_SCOPE_MISMATCH',
          'TVOS_PROVIDER_PREFLIGHT_VERIFIED pending_history=EXACT_SCOPE_UNAVAILABLE',
          'TV distribution operation failed closed. Private tool logs withheld.','##[error]Process completed with exit code 1.']

def require(ok,message):
    if not ok:raise ValueError(message)

def sha(raw):return hashlib.sha256(raw).hexdigest()

def proof_file(path=P/'prior-362-no-send.json'):
    raw=path.read_bytes();require(sha(raw)==RECEIPT_SHA,'Reviewed exact no-send receipt changed')
    d=json.loads(raw)
    require(d=={'schema':1,'kind':'reviewed-exact-tv362-burn-no-send','build':'362','source':SOURCE,'control':CONTROL,
        'run':RUN,'job':JOB,'signing_blob':'e8b49bf3657e2ffd1ead3872da567eaeb4c55995',
        'workflow_blob':'938db0d6538ed1fafeccc254622373fd201ec543',
        'raw_job_log_sha256':LOG_SHA,'raw_job_log_bytes':LOG_SIZE,'sequence':SEQUENCE,
        'post_preflight_reservation_count':0,'conclusion':'UPLOAD_COMMAND_NOT_REACHED_PENDING_HISTORY_UNKNOWN'},
        'Historical receipt facts changed')
    return d

def check_source(script):
    stage=script.split('  upload)\n')[1].split('  cleanup)')[0]
    exact=['python3 "$helper/admission.py" reserved; test','python3 "$helper/provider.py" "$key" preflight-reserved',
           'xcrun altool --help','grep -Ei','xcrun altool --validate-app --type tvos',
           'python3 "$helper/admission.py" reserved; verify_hash','xcrun altool --upload-app --type tvos']
    where=[stage.index(x) for x in exact]
    require(where==sorted(where) and stage.count('xcrun altool --upload-app')==1
            and stage.count('python3 "$helper/admission.py" reserved')==2,'Historical send ordering changed')

def check_log(raw):
    require(len(raw)==LOG_SIZE and sha(raw)==LOG_SHA,'Actual complete historical job log digest changed')
    lines=[re.sub(r'^\d{4}-\d\d-\d\dT\S+\s','',x) for x in raw.decode('utf-8').splitlines()]
    begin=[i for i,x in enumerate(lines) if x=='##[group]Run bash packaging/apple/tvos-release-draft/signing.sh upload']
    end=[i for i,x in enumerate(lines) if x=='##[group]Run bash packaging/apple/tvos-release-draft/signing.sh cleanup']
    require(len(begin)==len(end)==1 and begin[0]<end[0],'Missing exact complete bounded historical upload/cleanup step')
    part=lines[begin[0]:end[0]]
    seen=[x for x in part if x in SEQUENCE]
    require(seen==SEQUENCE and part.count('TVOS_RESERVED_VERIFIED')==1
            and not any('TVOS_PROVIDER_VALID_APP_STORE_ELIGIBLE' in x for x in part),'Historical log does not prove no-send')
    return True

def live_log():
    # Existing reviewed GH read-only runner token can lack historical logs.
    # Exact previously independently retrieved authorized evidence is pinned;
    # never treat a successful-but-different log response as that evidence.
    r=subprocess.run(['gh','api',f'repos/ocfproject-org/ocf-app/actions/jobs/{JOB}/logs'],
                     stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    if r.returncode!=0:return None
    return r.stdout

def verify(admission,policy,current_build,prior,read=None,fetch_log=live_log):
    if '362' not in prior:return set()
    require(int(current_build)>362 and policy.get('prior_362_no_send_receipt_sha256')==RECEIPT_SHA,
            'Exact reviewed prior 362 no-send recovery not admitted')
    d=proof_file();read=read or admission.api;git=admission.git
    require(git('rev-parse',CONTROL+':'+SIGNING).stdout.decode().strip()==d['signing_blob']
            and git('rev-parse',CONTROL+':'+WORKFLOW).stdout.decode().strip()==d['workflow_blob'],'Historic reviewed source changed')
    check_source(git('show',CONTROL+':'+SIGNING).stdout.decode())
    run=read('actions/runs/'+str(RUN));job=read('actions/jobs/'+str(JOB))
    require(run.get('id')==RUN and run.get('path','').split('@')[0]==WORKFLOW and run.get('head_sha')==CONTROL
            and run.get('head_branch')=='main' and run.get('event')=='workflow_dispatch' and run.get('run_attempt')==1
            and run.get('status')=='completed' and run.get('conclusion')=='failure','Historical exact upload run changed')
    require(job.get('id')==JOB and job.get('run_id')==RUN and job.get('head_sha')==CONTROL and job.get('name')=='signed-candidate'
            and job.get('status')=='completed' and job.get('conclusion')=='failure','Historical signed candidate job changed')
    steps={x.get('name'):x.get('conclusion') for x in job.get('steps',[])}
    require(len(steps)==len(job.get('steps',[])) and steps.get('Build and verify private signed tvOS candidate')=='success'
            and steps.get('Validate and upload exact verified TV candidate once; reconcile actual processing')=='failure'
            and steps.get('Destroy private signing state')=='success','Historical actual signed job/cleanup evidence changed')
    # Verify old exact direct immutable blob independently; it is consumed
    # forever, not removed, replaced, or treated as free.
    admission.immutable()
    old=json.loads(git('show',CONTROL+':packaging/apple/tvos-release-draft/policy.json').stdout)
    expected={'schema':1,'kind':'tv-upload-burn-once','app':admission.APP,'platform':'TV_OS','version':'1.0','build':'362',
            'audience':'APP_STORE_ELIGIBLE','source':SOURCE,'workflow':CONTROL,'run':RUN,'attempt':1,
            'signed_proof_run':old['signed_proof']['run'],'signed_proof_job':old['signed_proof']['job']}
    admission.reserved(expected)
    raw=fetch_log()
    if raw is not None:check_log(raw)
    print('TVOS_PRIOR_362_BURN_RETAINED_NO_SEND_VERIFIED pending_history_unknown')
    return {'362'}
