#!/usr/bin/env python3
"""One-time held hosted transfer. No plaintext file, logging or output."""
import importlib.util
import json
import os
from pathlib import Path
import re
import sys
import subprocess

P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('transfer_crypto',P/'password-transfer-crypto.py');crypto=importlib.util.module_from_spec(spec);spec.loader.exec_module(crypto)
DEST='apple-internal-qa-autonomous';ENV_ID=32217001899;SECRET='APPLE_DISTRIBUTION_P12_PASSWORD';REPO='ocfproject-org/ocf-app'


def require(ok,message):
    if not ok:raise ValueError(message)


def request(path=P/'password-transfer-request.json'):
    cfg=json.loads(path.read_text());require(isinstance(cfg,dict) and set(cfg)=={'schema','admitted','request_id','destination_key_id','destination_public_key','local_outer_public_key'},'Malformed one-time request')
    require(cfg['schema']==1 and cfg['admitted'] is True,'Password transfer not explicitly admitted')
    require(re.fullmatch(r'[0-9a-f]{32}',cfg['request_id']) and re.fullmatch(r'[A-Za-z0-9_-]{1,128}',cfg['destination_key_id']),'Invalid exact destination request/key ID')
    dest=crypto.decode(cfg['destination_public_key'],32);outer=crypto.decode(cfg['local_outer_public_key'],32);require(dest!=outer,'Independent transfer keys required')
    return cfg,dest,outer


def binding(cfg,workflow,run):
    require(re.fullmatch(r'[0-9a-f]{40}',workflow) and type(run) is int and run>0,'Invalid exact transfer run')
    return {'schema':1,'request_id':cfg['request_id'],'repository':REPO,'destination_environment':DEST,'destination_environment_id':ENV_ID,'secret_name':SECRET,'destination_key_id':cfg['destination_key_id'],'destination_public_key_sha256':crypto.digest(crypto.decode(cfg['destination_public_key'],32)),'local_outer_public_key_sha256':crypto.digest(crypto.decode(cfg['local_outer_public_key'],32)),'workflow_sha':workflow,'run_id':run}


def context(env,cfg):
    expected={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':REPO,'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':REPO+'/.github/workflows/apple-password-transfer-once.yml@refs/heads/main','OCF_TRANSFER_REQUEST':cfg['request_id'],'OCF_PASSWORD_TRANSFER_ENABLED':'true'}
    require(all(env.get(k)==v for k,v in expected.items()),'Wrong protected source transfer scope')
    workflow=env.get('OCF_TRANSFER_WORKFLOW_SHA','');require(re.fullmatch(r'[0-9a-f]{40}',workflow) and env.get('GITHUB_SHA')==workflow,'Exact transfer workflow source changed')
    run=env.get('GITHUB_RUN_ID','');require(re.fullmatch(r'[1-9][0-9]*',run),'Invalid transfer workflow run')
    return binding(cfg,workflow,int(run))


def unique_run(bound,run=subprocess.run):
    result=run(['gh','api',f"repos/{REPO}/actions/workflows/apple-password-transfer-once.yml/runs?event=workflow_dispatch&head_sha={bound['workflow_sha']}&per_page=100"],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(result.returncode==0,'Cannot verify one-time workflow history')
    data=json.loads(result.stdout);runs=data.get('workflow_runs');require(isinstance(runs,list) and data.get('total_count')==len(runs)==1 and runs[0].get('id')==bound['run_id'] and runs[0].get('run_attempt')==1,'Duplicate or ambiguous one-time transfer run')


def main():
    cfg,dest,outer=request();bound=context(os.environ,cfg)
    operation=sys.argv[1]
    if operation=='check':unique_run(bound);print('ONE_TIME_EXACT_TRANSFER_REQUEST_ADMITTED_NO_SECRET_READ');return
    require(operation=='seal','Unknown operation');unique_run(bound);out=Path(sys.argv[2]);require(not out.exists() and not out.is_symlink(),'Transfer output path exists')
    secret=os.environ.pop('OCF_TRANSFER_SOURCE_PASSWORD',None);require(isinstance(secret,str) and bool(secret),'Source protected password unavailable')
    result=crypto.transfer_payload(secret.encode(),dest,outer,bound)
    os.umask(0o077);out.write_bytes(result)
    print('DOUBLE_SEALED_DESTINATION_CIPHERTEXT_ONLY')

if __name__=='__main__':
    try:main()
    except Exception:sys.exit('One-time transfer refused; no raw password output')
