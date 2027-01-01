#!/usr/bin/env python3
"""Verify the exact 363 consumed reservation and skipped provider send. Never release the burn."""
import hashlib
import json
from pathlib import Path

P=Path(__file__).resolve().parent
RECEIPT_SHA='78d7b63588549db6fa2ae498f312cf69902e86045b1a493628f4df03b6ebdaf6'
CONTROL='18e9dd627c30f0e6c0e131b0e1b85336c3da83d0'
SOURCE='d48b388f43f65d0bcf286a24e212dadcf21bb061'
RUN=53046979677
JOB=164260405064
WORKFLOW='.github/workflows/apple-tvos-store-autonomous.yml'
SIGNING='packaging/apple/tvos-release-draft/signing.sh'

def require(ok,reason):
    if not ok:raise ValueError(reason)

def receipt(path=P/'prior-363-no-send.json'):
    raw=path.read_bytes();require(hashlib.sha256(raw).hexdigest()==RECEIPT_SHA,'Exact prior 363 evidence digest mismatch')
    d=json.loads(raw)
    require(d['build']=='363' and d['source']==SOURCE and d['control']==CONTROL and d['run']==RUN and d['job']==JOB and d['reusable_build_number'] is False and d['conclusion']=='UPLOAD_STEP_SKIPPED_BEFORE_PROVIDER_VALIDATION_PENDING_HISTORY_UNKNOWN','Prior 363 immutable facts changed')
    return d

def verify(a,p,current_build,prior,read=None):
    if '363' not in prior:return set()
    require(int(current_build)>363 and p.get('prior_363_no_send_receipt_sha256')==RECEIPT_SHA,'Prior 363 consumed build is not admitted for fresh recovery')
    d=receipt();read=read or a.api;git=a.git
    for path,field in ((WORKFLOW,'workflow_blob'),(SIGNING,'signing_blob')):
        require(git('rev-parse',CONTROL+':'+path).stdout.decode().strip()==d[field],'Exact historical control bytes changed')
    run=read('actions/runs/'+str(RUN));job=read('actions/jobs/'+str(JOB))
    require(run.get('id')==RUN and run.get('path','').split('@')[0]==WORKFLOW and run.get('head_sha')==CONTROL and run.get('head_branch')=='main' and run.get('event')=='workflow_dispatch' and run.get('run_attempt')==1 and run.get('status')=='completed' and run.get('conclusion')=='failure','Exact historical run changed')
    require(job.get('id')==JOB and job.get('run_id')==RUN and job.get('head_sha')==CONTROL and job.get('name')=='signed-candidate' and job.get('status')=='completed' and job.get('conclusion')=='failure','Exact historical job changed')
    steps={x.get('name'):x.get('conclusion') for x in job.get('steps',[])}
    require(len(steps)==len(job.get('steps',[])) and all(steps.get(k)==v for k,v in d['steps'].items()),'Actual 363 build/skip/cleanup evidence changed')
    a.immutable();a.reserved(d['reservation_row'])
    print('TVOS_PRIOR_363_BURN_RETAINED_NO_SEND_VERIFIED pending_history_unknown')
    return {'363'}
