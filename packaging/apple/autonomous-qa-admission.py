#!/usr/bin/env python3
"""Held autonomous iOS QA admission; default policy is deliberately unadmitted."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

ROOT=Path(__file__).resolve().parents[2]
POLICY=ROOT/'packaging/apple/autonomous-qa-policy.json'
SHA=re.compile(r'[0-9a-f]{40}\Z'); HEX=re.compile(r'[0-9a-f]{64}\Z')


def require(condition,message):
    if not condition:raise ValueError(message)


def read_policy(path=POLICY):
    cfg=json.loads(path.read_text())
    require(isinstance(cfg,dict) and set(cfg)=={'schema','admitted','standing_policy','baseline','ledger','candidate'},'Malformed policy')
    require(cfg['schema']==1 and cfg['admitted'] is True,'Autonomous policy not yet admitted; no privileged job')
    standing=cfg['standing_policy']; require(isinstance(standing,dict) and set(standing)=={'epoch','owner_receipt_sha256','exclusive_uploader','audience','active','environment_id','branch_policy_id'},'Incomplete standing policy')
    require(HEX.fullmatch(standing['epoch']) and HEX.fullmatch(standing['owner_receipt_sha256']) and standing['exclusive_uploader'] is True and standing['audience']=='INTERNAL_ONLY' and standing['active'] is True and type(standing['environment_id']) is int and standing['environment_id']>0 and type(standing['branch_policy_id']) is int and standing['branch_policy_id']>0,'Standing internal policy unavailable')
    baseline=cfg['baseline'];require(isinstance(baseline,dict) and set(baseline)=={'app_record','bundle','team','platform','version','maximum_allocated','completed','uploads','evidence_sha256'},'Missing actual reconciled baseline')
    require(re.fullmatch(r'[0-9]+',baseline['app_record']) and baseline['bundle']=='org.ocfproject.ocf' and baseline['team']=='B4N594FPL6' and baseline['platform']=='IOS' and baseline['version']=='0.1.0','Production version train changed')
    require(type(baseline['maximum_allocated']) is int and baseline['maximum_allocated']>=285 and HEX.fullmatch(baseline['evidence_sha256']) and isinstance(baseline['completed'],dict) and isinstance(baseline['uploads'],list),'Actual historical baseline unavailable')
    ids=cfg['ledger'];require(isinstance(ids,dict) and set(ids)=={'immutable_rule','pinned_rules','capability_receipt_sha256'},'Actual protected ledger setup missing')
    require(type(ids['immutable_rule']) is int and ids['immutable_rule']>0 and HEX.fullmatch(ids['capability_receipt_sha256']),'Missing actual rule and storage proof')
    pinned=ids['pinned_rules'];require(isinstance(pinned,dict) and isinstance(pinned.get('direct_blob_immutability_proof'),str) and HEX.fullmatch(pinned['direct_blob_immutability_proof']),'Direct-blob immutable ref proof not yet admitted; no privileged job')
    require(cfg['candidate'] is None,'Static per-build candidate is forbidden; use verified dispatch receipt')
    return cfg


def candidate_receipt(env, baseline):
    raw=env.get('OCF_AUTONOMOUS_CANDIDATE_RECEIPT','')
    require(isinstance(raw,str) and 1<=len(raw)<=4096,'Missing bounded nonsecret candidate receipt')
    candidate=json.loads(raw)
    fields={'source','tag','build','release_receipt_sha256','ci_receipt_sha256','runner_receipt_sha256','runner_label','ci_head','ci_check_ids','runner_job_id'}
    require(isinstance(candidate,dict) and set(candidate) in (fields,fields|{'runner_attested_receipt'}),'Missing actual dynamic candidate evidence')
    if 'runner_attested_receipt' in candidate:
        require(isinstance(candidate['runner_attested_receipt'],dict),'Malformed actual attested runner receipt')
    require(raw==json.dumps(candidate,sort_keys=True,separators=(',',':'),ensure_ascii=True),'Noncanonical candidate receipt')
    require(SHA.fullmatch(candidate['source']) and type(candidate['build']) is int and candidate['build']>baseline['maximum_allocated'] and candidate['tag']==f"v0.1.0-alpha.{candidate['build']}" and candidate['runner_label'] in ('macos-26','macos-26-intel') and all(HEX.fullmatch(candidate[k]) for k in ('release_receipt_sha256','ci_receipt_sha256','runner_receipt_sha256')),'Invalid exact candidate/source/runner receipts')
    require(SHA.fullmatch(candidate['ci_head']) and isinstance(candidate['ci_check_ids'],list) and len(candidate['ci_check_ids'])>=3 and all(type(n) is int and n>0 for n in candidate['ci_check_ids']) and len(set(candidate['ci_check_ids']))==len(candidate['ci_check_ids']) and type(candidate['runner_job_id']) is int and candidate['runner_job_id']>0,'Missing actual independent check and native rehearsal IDs')
    require(candidate['source']==env.get('OCF_REVIEWED_SHA') and str(candidate['build'])==env.get('OCF_APPLE_BUILD_NUMBER'),'Dispatch candidate/source/build changed')
    return candidate


def check_context(cfg,env):
    expected={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_RUN_ATTEMPT':'1','OCF_AUTONOMOUS_QA_ENABLED':'true','OCF_AUTONOMOUS_QA_UPLOAD_ENABLED':'true','OCF_INTERNAL_QA_SCOPE':'owner-only-ios-autonomous','OCF_REVIEWED_SHA':cfg['candidate']['source'],'OCF_APPLE_VERSION':cfg['baseline']['version'],'OCF_APPLE_BUILD_NUMBER':str(cfg['candidate']['build'])}
    require(all(env.get(k)==v for k,v in expected.items()),'Exact standing protected source/run admission failed')
    control=env.get('OCF_APPROVED_WORKFLOW_SHA','');require(SHA.fullmatch(control) and env.get('GITHUB_SHA')==control and env.get('GITHUB_WORKFLOW_REF')=='ocfproject-org/ocf-app/.github/workflows/apple-autonomous-qa.yml@refs/heads/main' and re.fullmatch(r'[1-9][0-9]*',env.get('GITHUB_RUN_ID','')),'Wrong protected workflow/attempt')
    for name,value in (('OCF_APPLE_BUNDLE_ID',cfg['baseline']['bundle']),('OCF_APPLE_TEAM_ID',cfg['baseline']['team'])):
        require(env.get(name,value)==value,'Production identity changed')
    return control


def check_git(cfg,control):
    def git(*args):return subprocess.check_output(['git','--no-replace-objects','-C',str(ROOT),*args],text=True).strip()
    source=cfg['candidate']['source'];require(git('rev-parse','HEAD')==control,'Workflow checkout changed')
    require(git('rev-parse',cfg['candidate']['tag']+'^{}')==source,'Immutable release tag mismatch')
    subprocess.run(['git','--no-replace-objects','-C',str(ROOT),'merge-base','--is-ancestor',source,control],check=True)
    require(git('rev-parse',cfg['candidate']['ci_head']+'^{tree}')==git('rev-parse',source+'^{tree}'),'Independent CI source tree differs from immutable candidate')
    require(git('rev-parse',f'{source}:packaging/apple/release.py')==git('rev-parse',f'{control}:packaging/apple/release.py'),'Exact product signature verifier changed')


def verify_dedicated_environment(standing,run=subprocess.run):
    def read(suffix):
        result=run(['gh','api','-H','Cache-Control: no-cache, no-store','-H','Pragma: no-cache',f'repos/ocfproject-org/ocf-app/environments/apple-internal-qa-autonomous{suffix}?ocf_probe={time.time_ns()}'],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
        require(result.returncode==0,'Dedicated environment metadata unavailable')
        return json.loads(result.stdout)
    meta=read('');branches=read('/deployment-branch-policies')
    require(meta.get('id')==standing['environment_id'] and meta.get('name')=='apple-internal-qa-autonomous' and meta.get('can_admins_bypass') is False and meta.get('deployment_branch_policy')=={'protected_branches':False,'custom_branch_policies':True},'Dedicated environment identity/protection changed')
    rules=meta.get('protection_rules');require(isinstance(rules,list) and len(rules)==1 and rules[0].get('type')=='branch_policy','Dedicated environment standing review policy changed')
    rows=branches.get('branch_policies');require(branches.get('total_count')==1 and isinstance(rows,list) and len(rows)==1 and rows[0].get('id')==standing['branch_policy_id'] and rows[0].get('name')=='main' and rows[0].get('type')=='branch','Dedicated main-only branch policy changed')


def admission(path=POLICY,env=None,check=True):
    cfg=read_policy(path);actual=dict(os.environ if env is None else env);cfg['candidate']=candidate_receipt(actual,cfg['baseline']);control=check_context(cfg,actual)
    if check:
        check_git(cfg,control)
        verify_dedicated_environment(cfg['standing_policy'])
    return cfg

if __name__=='__main__':
    try:admission();print('AUTONOMOUS_INTERNAL_POLICY_EXACT_SOURCE_ADMISSION_MATCHED')
    except (ValueError,OSError,KeyError,TypeError,subprocess.CalledProcessError):sys.exit('Autonomous internal QA admission not ready; no Apple credentials permitted')
