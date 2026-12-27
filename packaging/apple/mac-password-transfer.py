#!/usr/bin/env python3
"""One-time two-password transfer into the expressly approved Mac environment.
Only double-sealed ciphertext leaves the owner-reviewed source runner.
"""
import importlib.util,json,os,re,subprocess,sys
from pathlib import Path
P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('crypto',P/'password-transfer-crypto.py');crypto=importlib.util.module_from_spec(spec);spec.loader.exec_module(crypto)
REPO='ocfproject-org/ocf-app';DEST='apple-mac-store-autonomous';ENV_ID=32259777212;BRANCH_ID=72797342
NAMES=('APPLE_DISTRIBUTION_P12_PASSWORD','APPLE_MAC_INSTALLER_DISTRIBUTION_P12_PASSWORD')
WORKFLOW='.github/workflows/apple-mac-password-transfer-once.yml'

def require(ok):
    if not ok: raise ValueError('Exact Mac transfer guard rejected')

def request(path=P/'mac-password-transfer-request.json'):
    d=json.loads(path.read_text());require(set(d)=={'schema','admitted','request_id','destination_key_id','destination_public_key','local_outer_public_key'} and d['schema']==1 and d['admitted'] is True)
    require(re.fullmatch(r'[0-9a-f]{32}',d['request_id']) and re.fullmatch(r'[A-Za-z0-9_-]{1,128}',d['destination_key_id']))
    dest=crypto.decode(d['destination_public_key'],32);outer=crypto.decode(d['local_outer_public_key'],32);require(dest!=outer);return d,dest,outer

def binding(d,workflow,run,name):
    require(re.fullmatch(r'[0-9a-f]{40}',workflow) and type(run) is int and run>0 and name in NAMES)
    return {'schema':1,'request_id':d['request_id'],'repository':REPO,'destination_environment':DEST,'destination_environment_id':ENV_ID,'secret_name':name,'destination_key_id':d['destination_key_id'],'destination_public_key_sha256':crypto.digest(crypto.decode(d['destination_public_key'],32)),'local_outer_public_key_sha256':crypto.digest(crypto.decode(d['local_outer_public_key'],32)),'workflow_sha':workflow,'run_id':run}

def context(d,env):
    expected={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':REPO,'GITHUB_REF':'refs/heads/main','GITHUB_REF_PROTECTED':'true','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_RUN_ATTEMPT':'1','GITHUB_WORKFLOW_REF':REPO+'/'+WORKFLOW+'@refs/heads/main','OCF_MAC_TRANSFER_REQUEST':d['request_id'],'OCF_MAC_PASSWORD_TRANSFER_ENABLED':'true'}
    require(all(env.get(k)==v for k,v in expected.items()));sha=env.get('OCF_MAC_TRANSFER_WORKFLOW_SHA','');run=env.get('GITHUB_RUN_ID','');require(re.fullmatch(r'[0-9a-f]{40}',sha) and env.get('GITHUB_SHA')==sha and re.fullmatch(r'[1-9][0-9]*',run));return sha,int(run)

def gh(route):
    p=subprocess.run(['gh','api','repos/'+REPO+'/'+route],capture_output=True,check=False);require(p.returncode==0);return json.loads(p.stdout)

def unique(d,sha,run):
    result=gh(f'actions/workflows/apple-mac-password-transfer-once.yml/runs?event=workflow_dispatch&head_sha={sha}&per_page=100');rows=result['workflow_runs'];require(result['total_count']==len(rows)==1 and rows[0]['id']==run and rows[0]['run_attempt']==1)
    e=gh('environments/'+DEST);b=gh('environments/'+DEST+'/deployment-branch-policies');require(e['id']==ENV_ID and e['can_admins_bypass'] is False and e['deployment_branch_policy']=={'protected_branches':False,'custom_branch_policies':True} and [r['type'] for r in e['protection_rules']]==['branch_policy'] and b['total_count']==1 and b['branch_policies'][0]['id']==BRANCH_ID and b['branch_policies'][0]['name']=='main' and b['branch_policies'][0]['type']=='branch')
    shared=gh('environments/apple-testflight');require(shared['id']==32158349917 and shared['can_admins_bypass'] is False and any(r['type']=='required_reviewers' and any(x.get('reviewer',{}).get('login')=='meramsey' for x in r.get('reviewers',[])) for r in shared['protection_rules']))

def main():
    d,dest,outer=request();sha,run=context(d,os.environ);unique(d,sha,run)
    if sys.argv[1]=='check': print('MAC_PASSWORD_TRANSFER_EXACT_REQUEST_ADMITTED');return
    require(sys.argv[1]=='seal');out=Path(sys.argv[2]);require(not out.exists() and not out.is_symlink());os.umask(0o077);out.mkdir(mode=0o700)
    for name in NAMES:
        secret=os.environ.pop(name,None);require(isinstance(secret,str) and bool(secret));data=crypto.transfer_payload(secret.encode(),dest,outer,binding(d,sha,run,name));(out/(name+'.sealed')).write_bytes(data)
    print('MAC_TWO_PASSWORDS_DOUBLE_SEALED_ONLY')

if __name__=='__main__':
    try:main()
    except Exception:sys.exit('Mac one-time ciphertext-only transfer rejected; no password output')
