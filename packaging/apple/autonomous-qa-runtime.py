#!/usr/bin/env python3
"""Held future runtime orchestration. Only exact admitted hosted context allowed."""
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

P=Path(__file__).resolve().parent

def load(name):
    spec=importlib.util.spec_from_file_location(name.replace('-','_'),P/(name+'.py'))
    obj=importlib.util.module_from_spec(spec);sys.modules[spec.name]=obj;spec.loader.exec_module(obj);return obj

ad=load('autonomous-qa-admission');core=load('autonomous-qa-ledger');storemod=load('autonomous-qa-github-ledger');apple=load('autonomous-qa-asc')

def require(value,message):
    if not value:raise ValueError(message)


def context():
    cfg=ad.admission();b=cfg['baseline'];s=cfg['standing_policy'];l=cfg['ledger']
    train=core.Train(b['app_record'],b['bundle'],b['team'],b['platform'],b['version'])
    # The store itself must verify actual protected context and rule capability;
    # only then can its result establish storage admission in the pure policy.
    store=storemod.GitHubLedger(ad.ROOT,train.key(),immutable_rule=l['immutable_rule'],pinned_rules=l['pinned_rules'])
    verified=store.verified_capabilities()
    completed=tuple(sorted(int(n) for n in b['completed']))
    policy=core.Policy(train,s['epoch'],b['maximum_allocated'],b['evidence_sha256'],completed,s['exclusive_uploader'],s['active'],verified)
    rows=store.rows();core.validate_history(policy,rows)
    return cfg,policy,store,rows


def processed_rows(policy,rows):
    _,_,records=core.validate_history(policy,rows)
    return {n:row for n,row in records.items() if row['event']=='PROCESSED'}


def read_apple(cfg,policy,rows,key):
    b=cfg['baseline']
    return apple.reconcile(key,expected_app=b['app_record'],version=b['version'],baseline_rows=b['completed'],baseline_uploads=b['uploads'],processed=processed_rows(policy,rows))


def candidate_matches(cfg,row):
    c=cfg['candidate'];return row['source']==c['source'] and row['workflow']==os.environ['GITHUB_SHA'] and row['run']==int(os.environ['GITHUB_RUN_ID']) and row['attempt']==1 and row['build']==c['build'] and row['audience']=='INTERNAL_ONLY' and row['release_receipt']==c['release_receipt_sha256'] and row['ci_receipt']==c['ci_receipt_sha256']


def plan(cfg,policy,rows,key):
    known,pending=read_apple(cfg,policy,rows,key);c=cfg['candidate']
    row=core.prepare_reservation(policy,rows,source=c['source'],workflow=os.environ['GITHUB_SHA'],run=int(os.environ['GITHUB_RUN_ID']),build=c['build'],audience='INTERNAL_ONLY',release_receipt=c['release_receipt_sha256'],ci_receipt=c['ci_receipt_sha256'],known_server_builds=known,pending_state=pending)
    return {'known':known,'pending':pending,'row':row}


def load_plan(path,cfg,policy,rows):
    obj=json.loads(path.read_text());require(isinstance(obj,dict) and set(obj)=={'known','pending','row'},'Malformed actual read-only plan')
    row=obj['row'];require(candidate_matches(cfg,row),'Plan not bound to current exact candidate')
    expected=core.prepare_reservation(policy,rows,source=row['source'],workflow=row['workflow'],run=row['run'],build=row['build'],audience=row['audience'],release_receipt=row['release_receipt'],ci_receipt=row['ci_receipt'],known_server_builds=obj['known'],pending_state=obj['pending'])
    require(expected==row,'Ledger advanced or plan changed')
    return row


def check_intent(cfg,policy,rows):
    _,last,_=core.validate_history(policy,rows);require(last is not None and last['event']=='UPLOAD_INTENT' and candidate_matches(cfg,last),'No attested immutable upload intent for exact run')
    return last


def audience(cfg,key):
    # Exact verified app identity scoped read, not guessed successful upload.
    b=cfg['baseline'];c=cfg['candidate'];app=b['app_record']
    require(apple.asc.app_id(key)==app,'App record changed after upload')
    params={'filter[app]':app,'filter[preReleaseVersion.version]':b['version'],'filter[preReleaseVersion.platform]':'IOS','fields[builds]':'version,processingState,buildAudienceType,expired','limit':'200','filter[version]':str(c['build'])}
    deadline=time.monotonic()+300
    while time.monotonic()<deadline:
        matches=apple.asc.get(key,'/v1/builds',params);require(len(matches)<=1,'Ambiguous processed build')
        if matches:
            item=matches[0];attrs=item['attributes'];require(item.get('type')=='builds' and attrs.get('version')==str(c['build']) and attrs.get('expired') is False,'Unexpected build receipt')
            require(attrs.get('buildAudienceType') in (None,'INTERNAL_ONLY') and attrs.get('processingState') in ('PROCESSING','VALID'),'Apple internal audience or processing failed or unknown')
            if attrs.get('processingState')=='VALID':
                require(attrs.get('buildAudienceType')=='INTERNAL_ONLY','Valid Apple build lacks genuine internal-only audience')
                return core.digest({'app':app,'platform':'IOS','version':b['version'],'build':c['build'],'apple_build_id':item['id'],'audience':'INTERNAL_ONLY','state':'VALID'})
        time.sleep(15)
    return 'PENDING'


def job_no_send(job):
    """Independent Actions job metadata; zero-step or explicitly skipped uploader.

    Any started upload step or ambiguous/missing job remains UNKNOWN. Never
    infer no network transmission from failed validation or generic cancellation.
    """
    require(isinstance(job,dict) and job.get('status')=='completed' and job.get('name')=='candidate','No terminal exact candidate job witness')
    steps=job.get('steps');require(isinstance(steps,list),'Incomplete candidate steps')
    if not steps:return not job.get('runner_name') and job.get('conclusion') in ('cancelled','skipped','failure')
    upload=[s for s in steps if s.get('name')=='Upload exact marked internal IPA']
    return len(upload)==1 and upload[0].get('status')=='completed' and upload[0].get('conclusion')=='skipped'


def classify_acceptance(job,package,accepted,witness):
    upload=[step for step in job.get('steps',[]) if step.get('name')=='Upload exact marked internal IPA']
    accepted_ok=len(upload)==1 and upload[0].get('status')=='completed' and upload[0].get('conclusion')=='success' and re.fullmatch(r'[0-9a-f]{64}',package) and re.fullmatch(r'[0-9a-f]{64}',accepted)
    if accepted_ok and job.get('conclusion')=='success' and re.fullmatch(r'[0-9a-f]{64}',witness):return 'PROCESSED'
    if accepted_ok and witness in ('PENDING',''):
        # Actual upload step accepted; subsequent read-only processing check
        # may be pending or temporarily fail. Keep exact package reservation
        # blocked for later read-only confirmation; never send bytes again.
        return 'ACCEPTED_PROCESSING'
    return 'BURNED_NOT_SENT' if job_no_send(job) else 'UNKNOWN'


def public_job_witness(run=None, workflow=None):
    run=run or os.environ['GITHUB_RUN_ID']; workflow=workflow or os.environ['GITHUB_SHA'];require(re.fullmatch(r'[1-9][0-9]*',run),'Invalid current run')
    result=subprocess.run(['gh','api',f'repos/ocfproject-org/ocf-app/actions/runs/{run}/jobs?filter=latest&per_page=100'],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(result.returncode==0,'Actual current job receipt unavailable')
    data=json.loads(result.stdout);jobs=data.get('jobs');require(isinstance(jobs,list) and data.get('total_count')==len(jobs),'Incomplete current run jobs')
    matches=[j for j in jobs if j.get('name')=='candidate'];require(len(matches)==1,'Ambiguous current candidate job')
    job=matches[0];require(job.get('run_id')==int(run) and job.get('head_sha')==workflow,'Wrong candidate run/source')
    return job


def no_send_recovery(policy,rows,origin_run):
    _,last,_=core.validate_history(policy,rows)
    require(last is not None and last['event'] in ('RESERVED','UPLOAD_INTENT','UNKNOWN') and last['run']==origin_run,'No exact unresolved original allocation')
    result=subprocess.run(['gh','api',f'repos/ocfproject-org/ocf-app/actions/runs/{origin_run}'],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(result.returncode==0,'Original protected run unavailable')
    run=json.loads(result.stdout)
    require(run.get('id')==origin_run and run.get('run_attempt')==1 and run.get('head_sha')==last['workflow'] and run.get('head_branch')=='main' and run.get('event')=='workflow_dispatch' and run.get('status')=='completed' and run.get('path','').split('@')[0]=='.github/workflows/apple-autonomous-qa.yml','Original exact run not terminal protected workflow')
    job=public_job_witness(str(origin_run),last['workflow'])
    require(job_no_send(job),'Actual upload may have started; authoritative Apple reconciliation needed')
    view={'job':job.get('id'),'run':job.get('run_id'),'status':job.get('status'),'conclusion':job.get('conclusion'),'runner':job.get('runner_name'),'steps':[{k:s.get(k) for k in ('name','status','conclusion','started_at')} for s in job.get('steps',[])]}
    return core.transition(policy,rows,'BURNED_NOT_SENT',witness=core.digest(view),writer_workflow=os.environ['GITHUB_SHA'],writer_run=int(os.environ['GITHUB_RUN_ID']))


def write_json(path,obj):
    require(not path.exists() and not path.is_symlink(),'Unexpected retained record path');path.write_bytes(core.json.dumps(obj,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode())


def main():
    cfg,policy,store,rows=context();operation=sys.argv[1]
    if operation=='plan':write_json(Path(sys.argv[3]),plan(cfg,policy,rows,Path(sys.argv[2])))
    elif operation=='reservation':write_json(Path(sys.argv[3]),load_plan(Path(sys.argv[2]),cfg,policy,rows))
    elif operation=='append':
        raw=Path(sys.argv[2]).read_bytes();row=json.loads(raw);require(raw==storemod.canonical(row) and candidate_matches(cfg,row),'Noncanonical or wrong candidate record')
        core.validate_history(policy,rows+[row]);core.compare_and_append(store,store.head_digest(),row)
    elif operation=='recover-no-send':
        require(re.fullmatch(r'[1-9][0-9]*',sys.argv[2]),'Invalid original run')
        write_json(Path(sys.argv[3]),no_send_recovery(policy,rows,int(sys.argv[2])))
    elif operation=='append-recovery':
        require(re.fullmatch(r'[1-9][0-9]*',sys.argv[2]),'Invalid original run')
        expected=no_send_recovery(policy,rows,int(sys.argv[2]));raw=Path(sys.argv[3]).read_bytes()
        require(raw==storemod.canonical(expected),'Recovery record changed since actual job verification')
        core.compare_and_append(store,store.head_digest(),expected)
    elif operation=='intent':
        require(rows and rows[-1]['event']=='RESERVED' and candidate_matches(cfg,rows[-1]),'Missing current exact reservation')
        write_json(Path(sys.argv[2]),core.transition(policy,rows,'UPLOAD_INTENT'))
    elif operation=='intent-check':check_intent(cfg,policy,rows);print('Exact attested immutable intent verified before signing credentials')
    elif operation=='preflight':
        check_intent(cfg,policy,rows);known,pending=read_apple(cfg,policy,rows,Path(sys.argv[2]));require(cfg['candidate']['build'] not in known and pending in ('AUTHORITATIVE_RECONCILED','BOTH_EXACT_SCOPE_MISMATCHES'),'Unexpected current Apple state')
        print('Exact internal-only autonomous ledger and live API preflight verified')
    elif operation=='audience':
        check_intent(cfg,policy,rows);print(audience(cfg,Path(sys.argv[2])))
    elif operation=='processing-read':
        require(re.fullmatch(r'[1-9][0-9]*',sys.argv[2]),'Invalid original processing run')
        last=rows[-1] if rows else {};c=cfg['candidate']
        require(last.get('event')=='ACCEPTED_PROCESSING' and last.get('run')==int(sys.argv[2]) and last.get('source')==c['source'] and last.get('build')==c['build'],'No exact accepted processing allocation')
        print(audience(cfg,Path(sys.argv[3])))
    elif operation in ('processing-receipt','append-processing'):
        require(re.fullmatch(r'[1-9][0-9]*',sys.argv[2]),'Invalid prior processing run')
        last=rows[-1] if rows else {};c=cfg['candidate'];witness=os.environ.get('OCF_PROCESSING_WITNESS','')
        require(last.get('event')=='ACCEPTED_PROCESSING' and last.get('run')==int(sys.argv[2]) and last.get('source')==c['source'] and last.get('build')==c['build'] and re.fullmatch(r'[0-9a-f]{64}',witness),'No exact independent processed witness')
        expected=core.transition(policy,rows,'PROCESSED',package=last['package'],witness=witness,writer_workflow=os.environ['GITHUB_SHA'],writer_run=int(os.environ['GITHUB_RUN_ID']))
        if operation=='processing-receipt':write_json(Path(sys.argv[3]),expected)
        else:
            require(Path(sys.argv[3]).read_bytes()==storemod.canonical(expected),'Processing receipt changed')
            core.compare_and_append(store,store.head_digest(),expected)
    elif operation=='receipt':
        check_intent(cfg,policy,rows);job=public_job_witness()
        package=os.environ.get('OCF_CANDIDATE_PACKAGE_SHA','');witness=os.environ.get('OCF_CANDIDATE_APPLE_WITNESS','');accepted=os.environ.get('OCF_CANDIDATE_ACCEPTED','')
        event=classify_acceptance(job,package,accepted,witness)
        if event=='PROCESSED':
            row=core.transition(policy,rows,'PROCESSED',package=package,witness=core.digest({'apple':witness,'job':job['id'],'run':job['run_id']}))
        elif event=='ACCEPTED_PROCESSING':
            row=core.transition(policy,rows,'ACCEPTED_PROCESSING',package=package,witness=core.digest({'accepted':accepted,'job':job['id'],'run':job['run_id']}))
        else:
            view={'job':job.get('id'),'run':job.get('run_id'),'status':job.get('status'),'conclusion':job.get('conclusion'),'steps':[{k:s.get(k) for k in ('name','status','conclusion','started_at')} for s in job.get('steps',[])]}
            row=core.transition(policy,rows,event,witness=core.digest(view))
        write_json(Path(sys.argv[2]),row)
    else:raise ValueError('Unknown held runtime operation')

if __name__=='__main__':
    try:main()
    except (ValueError,OSError,KeyError,TypeError,subprocess.CalledProcessError):sys.exit('Autonomous internal QA admission/ledger/reconciliation refused; no blind upload or retry')
