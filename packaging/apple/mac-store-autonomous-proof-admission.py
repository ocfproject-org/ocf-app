#!/usr/bin/env python3
"""Owner-authorized separate exact Mac proof; never uploads or bypasses other lanes."""
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys

P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('original',P/'mac-app-store-signed-proof-admission.py')
original=importlib.util.module_from_spec(spec);spec.loader.exec_module(original)
WORKFLOW='.github/workflows/apple-mac-store-autonomous-proof.yml'
SCOPE='mac-store-autonomous-proof-only'
ENV='apple-mac-store-autonomous'

def policy(path=P/'mac-store-autonomous-proof-policy.json'):
    d=json.loads(path.read_text())
    original.require(d=={'schema':1,'admitted':True,'purpose':'owner-approved autonomous exact Mac signed-only proof; no upload or delivery','environment':{'name':ENV,'id':32259777212,'branch_policy_id':72797342,'branch':'main'},'scope':SCOPE,'owner_authorization':'automate verified Mac uploads using separate main-only environment, existing gates intact'},'Dedicated proof not admitted')
    return d

def environment(d,read=original.ci.receive):
    e=read('environments/'+ENV);b=read('environments/'+ENV+'/deployment-branch-policies')
    original.require(e.get('id')==d['environment']['id'] and e.get('name')==ENV and e.get('can_admins_bypass') is False and e.get('deployment_branch_policy')=={'protected_branches':False,'custom_branch_policies':True} and [r.get('type') for r in e.get('protection_rules',[])]==['branch_policy'],'Dedicated protected-main environment changed')
    rows=b.get('branch_policies',[])
    original.require(b.get('total_count')==1 and len(rows)==1 and rows[0].get('id')==d['environment']['branch_policy_id'] and rows[0].get('name')=='main' and rows[0].get('type')=='branch','Dedicated main-only branch changed')

def admission(env=None,check=True):
    env=dict(os.environ if env is None else env); d=policy(); c=original.load_policy()
    original.require(env.get('OCF_MAC_LEGACY_PROOF_ENABLED')!='true','Legacy proof also enabled')
    control=original.context(c,env,workflow=WORKFLOW,scope=SCOPE)
    if check:
        original.git_check(c,control)
        original.metadata(c) # Existing shared owner-review protection must remain unchanged.
        environment(d)
    return d

if __name__=='__main__':
    try:admission(); print('EXACT_OWNER_AUTHORIZED_AUTONOMOUS_MAC_SIGNED_ONLY_PROOF_ADMITTED')
    except (ValueError,OSError,KeyError,TypeError,subprocess.CalledProcessError):sys.exit('Autonomous Mac proof not admitted; no signing credentials permitted')
