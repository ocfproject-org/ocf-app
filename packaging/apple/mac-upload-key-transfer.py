#!/usr/bin/env python3
"""Held exact three-secret Developer key transfer, ciphertext only."""
import importlib.util
import datetime as dt
import json
import os
from pathlib import Path
import re
import subprocess
import sys

P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('crypto',P/'password-transfer-crypto.py')
crypto=importlib.util.module_from_spec(spec);spec.loader.exec_module(crypto)
REPO='ocfproject-org/ocf-app'
SOURCE='apple-internal-qa-autonomous'
SOURCE_ID=32217001899; SOURCE_BRANCH_ID=72734280
DEST='apple-mac-store-autonomous'
DEST_ID=32259777212; DEST_BRANCH_ID=72797342
NAMES=('APPLE_UPLOAD_KEY_ID','APPLE_UPLOAD_ISSUER_ID','APPLE_UPLOAD_P8')
SOURCE_NAMES=set(NAMES)|{'APPLE_DISTRIBUTION_P12_BASE64','APPLE_DISTRIBUTION_P12_PASSWORD','APPLE_PROVISIONING_PROFILE_BASE64'}
DEST_NAMES={'APPLE_DISTRIBUTION_P12_BASE64','APPLE_DISTRIBUTION_P12_PASSWORD','APPLE_MAC_APP_STORE_PROVISIONING_PROFILE_BASE64','APPLE_MAC_INSTALLER_DISTRIBUTION_P12_BASE64','APPLE_MAC_INSTALLER_DISTRIBUTION_P12_PASSWORD'}
WORKFLOW='.github/workflows/apple-mac-upload-key-transfer-once.yml'
REQUEST=P/'mac-upload-key-transfer-request.json'
HELD={'schema':1,'admitted':False,'request_id':None,'destination_key_id':None,'destination_public_key':None,'local_outer_public_key':None,'issued_at_utc':None,'expires_at_utc':None}

def require(ok):
    if not ok:raise ValueError('Exact Mac Developer key transfer guard rejected')

def window(d,now=None):
    now=dt.datetime.now(dt.timezone.utc) if now is None else now
    stamps=[]
    for name in ('issued_at_utc','expires_at_utc'):
        value=d[name];require(isinstance(value,str) and re.fullmatch(r'[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z',value))
        stamps.append(dt.datetime.strptime(value,'%Y-%m-%dT%H:%M:%SZ').replace(tzinfo=dt.timezone.utc))
    issued,expires=stamps
    require(expires-issued==dt.timedelta(hours=4) and issued<=now<expires)
    return issued,expires

def request(path=REQUEST):
    d=json.loads(path.read_text());require(set(d)==set(HELD) and d['schema']==1 and d['admitted'] is True)
    require(re.fullmatch(r'[0-9a-f]{32}',d['request_id']) and re.fullmatch(r'[A-Za-z0-9_-]{1,128}',d['destination_key_id']))
    window(d)
    dest=crypto.decode(d['destination_public_key'],32);outer=crypto.decode(d['local_outer_public_key'],32)
    require(dest!=outer)
    return d,dest,outer

def binding(d,workflow,run,name):
    require(re.fullmatch(r'[0-9a-f]{40}',workflow) and type(run) is int and run>0 and name in NAMES)
    return {'schema':1,'request_id':d['request_id'],'repository':REPO,'source_environment':SOURCE,'source_environment_id':SOURCE_ID,'destination_environment':DEST,'destination_environment_id':DEST_ID,'secret_name':name,'destination_key_id':d['destination_key_id'],'destination_public_key_sha256':crypto.digest(crypto.decode(d['destination_public_key'],32)),'local_outer_public_key_sha256':crypto.digest(crypto.decode(d['local_outer_public_key'],32)),'workflow_sha':workflow,'run_id':run,'issued_at_utc':d['issued_at_utc'],'expires_at_utc':d['expires_at_utc']}

def context(d,env):
    window(d)
    expected={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':REPO,'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':REPO+'/'+WORKFLOW+'@refs/heads/main','OCF_MAC_KEY_TRANSFER_REQUEST':d['request_id'],'OCF_MAC_KEY_TRANSFER_ENABLED':'true'}
    require(all(env.get(k)==v for k,v in expected.items()))
    for k in ('OCF_MAC_UPLOAD_ENABLED','OCF_MAC_PROOF_ENABLED','OCF_IOS_SIGN_ENABLED','OCF_IOS_UPLOAD_ENABLED','OCF_OTHER_PASSWORD_TRANSFER_ENABLED','OCF_OTHER_MAC_PASSWORD_TRANSFER_ENABLED'):
        require(env.get(k)!='true')
    sha=env.get('OCF_MAC_KEY_TRANSFER_WORKFLOW_SHA','');run=env.get('GITHUB_RUN_ID','')
    require(re.fullmatch(r'[0-9a-f]{40}',sha) and env.get('GITHUB_SHA')==sha and re.fullmatch(r'[1-9][0-9]*',run))
    return sha,int(run)

def gh(route):
    r=subprocess.run(['gh','api','repos/'+REPO+'/'+route],capture_output=True,check=False)
    require(r.returncode==0)
    return json.loads(r.stdout)

def environment(name,identity,branch,read=gh):
    e=read('environments/'+name);b=read('environments/'+name+'/deployment-branch-policies')
    require(e['id']==identity and e['name']==name and e['can_admins_bypass'] is False and e['deployment_branch_policy']=={'protected_branches':False,'custom_branch_policies':True} and [r['type'] for r in e['protection_rules']]==['branch_policy'])
    require(b['total_count']==1 and len(b['branch_policies'])==1 and b['branch_policies'][0]['id']==branch and b['branch_policies'][0]['name']=='main' and b['branch_policies'][0]['type']=='branch')

def unique(d,sha,run,read=gh):
    # One exact workflow lifetime, not merely one execution per new main SHA.
    result=read('actions/workflows/apple-mac-upload-key-transfer-once.yml/runs?event=workflow_dispatch&per_page=100')
    rows=result['workflow_runs']
    require(result['total_count']==len(rows)==1 and rows[0]['id']==run and rows[0]['head_sha']==sha and rows[0]['head_branch']=='main' and rows[0]['run_attempt']==1)
    environment(SOURCE,SOURCE_ID,SOURCE_BRANCH_ID,read)
    environment(DEST,DEST_ID,DEST_BRANCH_ID,read)

def seal_values(d,dest,outer,sha,run,out,env=os.environ):
    require(not out.exists() and not out.is_symlink())
    # Validate all three exact expected fields before creating any ciphertext.
    values={name:env.pop(name,None) for name in NAMES}
    require(re.fullmatch(r'[A-Z0-9]{10}',values['APPLE_UPLOAD_KEY_ID'] or '') and re.fullmatch(r'[A-Fa-f0-9]{8}(-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}',values['APPLE_UPLOAD_ISSUER_ID'] or ''))
    key=values['APPLE_UPLOAD_P8'];require(isinstance(key,str) and '-----BEGIN PRIVATE KEY-----' in key and '-----END PRIVATE KEY-----' in key and 1<=len(key.encode())<=1024)
    os.umask(0o077);out.mkdir(mode=0o700)
    for name in NAMES:
        secret=values.pop(name)
        data=crypto.transfer_payload(secret.encode(),dest,outer,binding(d,sha,run,name))
        (out/(name+'.sealed')).write_bytes(data)

def main():
    d,dest,outer=request();sha,run=context(d,os.environ);unique(d,sha,run)
    if sys.argv[1]=='check':print('MAC_DEVELOPER_KEY_TRANSFER_EXACT_REQUEST_ADMITTED');return
    require(sys.argv[1]=='seal' and len(sys.argv)==3)
    seal_values(d,dest,outer,sha,run,Path(sys.argv[2]))
    print('MAC_THREE_DEVELOPER_FIELDS_DOUBLE_SEALED_ONLY')

if __name__=='__main__':
    try:main()
    except Exception:sys.exit('Mac one-time Developer key ciphertext transfer rejected; no secret output')
