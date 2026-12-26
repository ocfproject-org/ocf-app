#!/usr/bin/env python3
"""Actual read-only GitHub check/run evidence admission for held future candidate."""
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import subprocess
import sys

P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('admission',P/'autonomous-qa-admission.py');ad=importlib.util.module_from_spec(spec);spec.loader.exec_module(ad)
REPO='ocfproject-org/ocf-app'
REQUIRED={'Flutter analysis and Linux widget regression','Measured Visualizer regressions','Check feature documentation and screenshot links'}
RUNNER_WORKFLOW='.github/workflows/apple-autonomous-unsigned-rehearsal.yml'


def require(value,message):
    if not value:raise ValueError(message)


def receive(path, *, raw=False, run=subprocess.run):
    result=run(['gh','api',f'repos/{REPO}/'+path],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(result.returncode==0,'Required actual CI evidence unavailable')
    return result.stdout if raw else json.loads(result.stdout)


def digest(value):return hashlib.sha256(json.dumps(value,sort_keys=True,separators=(',',':')).encode()).hexdigest()


def verify_checks(cfg,read=receive):
    c=cfg['candidate']; actual=read('rules/branches/main')
    contexts=set()
    for rule in actual:
        if rule.get('type')=='required_status_checks':
            for row in rule['parameters']['required_status_checks']:
                require(row.get('integration_id')==15368,'Unexpected required CI integration');contexts.add(row['context'])
    require(REQUIRED<=contexts,'Protected main required checks missing')
    checks=[];seen=set()
    for cid in c['ci_check_ids']:
        row=read(f'check-runs/{cid}')
        require(row.get('id')==cid and row.get('head_sha')==c['ci_head'] and row.get('status')=='completed' and row.get('conclusion')=='success' and row.get('app',{}).get('id')==15368 and row.get('name') not in seen,'Wrong source/check or unsuccessful exact CI')
        seen.add(row['name']);checks.append({k:row[k] for k in ('id','name','head_sha','status','conclusion')})
    require(contexts<=seen,'Required protected CI evidence incomplete')
    require(digest(sorted(checks,key=lambda x:x['id']))==c['ci_receipt_sha256'],'Protected CI receipt digest changed')


def verify_runner(cfg,read=receive,verify_workflow=None):
    c=cfg['candidate'];job=read(f"actions/jobs/{c['runner_job_id']}")
    require(job.get('id')==c['runner_job_id'] and job.get('name')=='device-package' and job.get('status')=='completed' and job.get('conclusion')=='success' and job.get('labels')==[c['runner_label']] and job.get('runner_name'),'Actual exact chosen runner rehearsal unsuccessful')
    run=read(f"actions/runs/{job['run_id']}")
    require(run.get('path','').split('@')[0]==RUNNER_WORKFLOW and run.get('status')=='completed' and run.get('conclusion')=='success' and run.get('head_sha')==job.get('head_sha') and run.get('head_branch')=='main' and run.get('event')=='workflow_dispatch','Unexpected no-secret runner rehearsal workflow')
    if verify_workflow is None:
        def verify_workflow(source):
            require(re.fullmatch(r'[0-9a-f]{40}',source),'Invalid actual rehearsal control SHA')
            subprocess.run(['git','--no-replace-objects','-C',str(ad.ROOT),'merge-base','--is-ancestor',source,'HEAD'],check=True)
            read_blob=lambda rev:subprocess.check_output(['git','--no-replace-objects','-C',str(ad.ROOT),'rev-parse',rev+':'+RUNNER_WORKFLOW],text=True).strip()
            require(read_blob(source)==read_blob('HEAD'),'Actual runner rehearsal workflow changed')
    verify_workflow(run['head_sha'])
    raw=read(f"actions/jobs/{job['id']}/logs",raw=True)
    require(hashlib.sha256(raw).hexdigest()==c['runner_receipt_sha256'],'Actual native proof log digest changed')
    line=f"AUTONOMOUS_UNSIGNED_DEVICE_CAPABILITY_PASS {c['source']} {c['build']} {c['runner_label']} XCODE_26_5_17F42"
    # Only actual terminal echo, not script source in the job log.
    require(any(re.search(r'Z '+re.escape(line)+r'$',s) for s in raw.decode().splitlines()),'Actual exact product/runner native device witness missing')


def main():
    cfg=ad.admission();verify_checks(cfg);verify_runner(cfg);print('EXACT_REQUIRED_CI_AND_NATIVE_RUNNER_RECEIPTS_VERIFIED')

if __name__=='__main__':
    try:main()
    except (ValueError,OSError,TypeError,KeyError,subprocess.CalledProcessError):sys.exit('Independent exact CI/native candidate evidence failed; no privileged Apple job')
