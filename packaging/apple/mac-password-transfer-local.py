#!/usr/bin/env python3
"""Move only destination-encrypted two-password ciphertext, never decrypt plaintext."""
import base64,importlib.util,io,json,sys,zipfile
from pathlib import Path
P=Path(__file__).resolve().parent

def module(name):
    s=importlib.util.spec_from_file_location(name,P/(name+'.py'));m=importlib.util.module_from_spec(s);s.loader.exec_module(m);return m
m=module('mac-password-transfer'); local=module('password-transfer-local'); gh=local.gh
BASE='repos/'+m.REPO
PUBLIC_INPUTS={'APPLE_DISTRIBUTION_P12_BASE64','APPLE_MAC_APP_STORE_PROVISIONING_PROFILE_BASE64','APPLE_MAC_INSTALLER_DISTRIBUTION_P12_BASE64'}

def destination(cfg, expected, read=gh):
    path=f'{BASE}/environments/{m.DEST}';e=read(path);b=read(path+'/deployment-branch-policies');m.require(e['id']==m.ENV_ID and e['can_admins_bypass'] is False and e['deployment_branch_policy']=={'protected_branches':False,'custom_branch_policies':True} and [r['type'] for r in e['protection_rules']]==['branch_policy'] and b['total_count']==1 and b['branch_policies'][0]['id']==m.BRANCH_ID and b['branch_policies'][0]['name']=='main')
    p=read(path+'/secrets/public-key');m.require(p['key_id']==cfg['destination_key_id'] and p['key']==cfg['destination_public_key']);s=read(path+'/secrets');actual={x['name'] for x in s['secrets']};m.require(actual==expected and s['total_count']==len(expected))

def actual_artifact(sha,run,read=gh):
    row=read(f'{BASE}/actions/runs/{run}');m.require(row['head_sha']==sha and row['head_branch']=='main' and row['event']=='workflow_dispatch' and row['run_attempt']==1 and row['status']=='completed' and row['conclusion']=='success' and row['path'].split('@')[0]==m.WORKFLOW)
    a=read(f'{BASE}/actions/runs/{run}/approvals');m.require(any(x.get('state')=='approved' and x.get('user',{}).get('login')=='meramsey' and any(e.get('name')=='apple-testflight' for e in x.get('environments',[])) for x in a))
    result=read(f'{BASE}/actions/runs/{run}/artifacts');m.require(result['total_count']==len(result['artifacts'])==1);r=result['artifacts'][0];m.require(r['name']=='mac-password-transfer-v1' and r['expired'] is False and 0<r['size_in_bytes']<=32768 and len(r.get('digest',''))==71);return r

def transfer(sha,run,request,key,read=gh):
    cfg,dest,outer=m.request(request);consumed=key.parent/'consumed.json';m.require(not consumed.exists() and not consumed.is_symlink());reviewed=read(f'{BASE}/contents/packaging/apple/mac-password-transfer-request.json?ref={sha}');m.require(reviewed['encoding']=='base64' and json.loads(base64.b64decode(reviewed['content']))==cfg)
    destination(cfg,PUBLIC_INPUTS,read);a=actual_artifact(sha,run,read);blob=read(f'{BASE}/actions/artifacts/{a["id"]}/zip',raw=True);m.require(m.crypto.digest(blob)==a['digest'].removeprefix('sha256:'))
    inputs={name+'.sealed' for name in m.NAMES};sk=local.private_file(key);m.require(len(sk)==32)
    with zipfile.ZipFile(io.BytesIO(blob)) as z:
        entries=z.infolist();m.require(len(entries)==len(inputs) and {i.filename for i in entries}==inputs and all(not i.is_dir() and 48<i.file_size<=8240 for i in entries));sealed={n:m.crypto.unwrap_ciphertext_only(z.read(n+'.sealed'),outer,sk,m.binding(cfg,sha,run,n)) for n in m.NAMES}
    # Consume the one-time request before any PUT, so a partial error never retries blindly.
    with consumed.open('xb') as f:f.write(m.crypto.canonical({'request_id':cfg['request_id'],'workflow_sha':sha,'run_id':run,'artifact_id':a['id'],'secret_names':list(m.NAMES)}))
    current=set(PUBLIC_INPUTS)
    for name in m.NAMES:
        destination(cfg,current,read);read(f'{BASE}/environments/{m.DEST}/secrets/{name}',method='PUT',body=sealed[name]);current.add(name);destination(cfg,current,read)
    read(f'{BASE}/actions/artifacts/{a["id"]}',method='DELETE');key.unlink();print('MAC_DEDICATED_TWO_PASSWORD_NAMES_PRESENT_CIPHERTEXT_AND_OUTER_KEY_RETIRED')

if __name__=='__main__':
    try:transfer(sys.argv[1],int(sys.argv[2]),Path(sys.argv[3]),Path(sys.argv[4]))
    except Exception:sys.exit('Mac encrypted transfer refused; reconcile destination names before any retry')
