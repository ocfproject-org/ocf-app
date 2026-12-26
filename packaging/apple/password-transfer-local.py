#!/usr/bin/env python3
"""One-time local-only GitHub sealed ciphertext handoff; no clear password."""
import importlib.util
import io
import base64
import json
import os
from pathlib import Path
import re
import secrets
import stat
import subprocess
import sys
import zipfile

P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('transfer',P/'password-transfer.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
BASE=f'repos/{m.REPO}'; ARTIFACT='apple-internal-qa-password-transfer-v1'; ENTRY='password-transfer.sealed'
NAMES={'APPLE_DISTRIBUTION_P12_BASE64','APPLE_PROVISIONING_PROFILE_BASE64','APPLE_UPLOAD_ISSUER_ID','APPLE_UPLOAD_KEY_ID','APPLE_UPLOAD_P8'}


def gh(path,method='GET',body=None,raw=False,run=subprocess.run):
    args=['gh','api','--method',method,path];data=None
    if body is not None:args+=['--input','-'];data=m.crypto.canonical(body)
    result=run(args,input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    m.require(result.returncode==0,'GitHub exact transfer API action failed')
    if raw:return result.stdout
    return json.loads(result.stdout) if result.stdout else None


def destination(put_already=False,read=gh):
    base=f'{BASE}/environments/{m.DEST}';e=read(base)
    m.require(e['id']==m.ENV_ID and e['name']==m.DEST and e['can_admins_bypass'] is False and e['deployment_branch_policy']=={'protected_branches':False,'custom_branch_policies':True} and not any(r['type']=='required_reviewers' for r in e['protection_rules']),'Destination protected environment changed')
    b=read(base+'/deployment-branch-policies');m.require(len(b['branch_policies'])==1 and b['branch_policies'][0]['name']=='main' and b['branch_policies'][0]['type']=='branch','Destination branch scope changed')
    s=read(base+'/secrets');names={x['name'] for x in s['secrets']};m.require(s['total_count']==len(names) and names==(NAMES|{m.SECRET} if put_already else NAMES),'Destination missing/unexpected secret set changed')
    public=read(base+'/secrets/public-key');m.crypto.decode(public['key'],32);m.require(re.fullmatch(r'[A-Za-z0-9_-]{1,128}',public['key_id']),'Invalid destination key ID')
    return public


def private_file(path):
    st=path.lstat();m.require(stat.S_ISREG(st.st_mode) and stat.S_IMODE(st.st_mode)==0o600 and st.st_uid==os.getuid() and not path.is_symlink(),'Outer private key file not protected')
    p=path.parent.lstat();m.require(stat.S_ISDIR(p.st_mode) and stat.S_IMODE(p.st_mode)==0o700 and p.st_uid==os.getuid() and not path.parent.is_symlink(),'Outer key directory not private')
    return path.read_bytes()


def prepare_local(directory,request_path):
    # Only invoke after actual owner approval. No secret source access.
    key=destination();m.require(not directory.exists() and not request_path.exists(),'One-time transfer path already exists')
    protected=Path.home()/'.local/share/ocf-apple-signing';root=protected.lstat();m.require(directory.parent.resolve()==protected.resolve() and stat.S_ISDIR(root.st_mode) and stat.S_IMODE(root.st_mode)==0o700 and root.st_uid==os.getuid() and not protected.is_symlink(),'Ephemeral private key must stay in protected local signing directory')
    os.umask(0o077);directory.mkdir(mode=0o700)
    pk,sk=m.crypto.Sodium().pair();fd=os.open(directory/'outer-private.key',os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
    with os.fdopen(fd,'wb') as f:f.write(sk)
    cfg={'schema':1,'admitted':True,'request_id':secrets.token_hex(16),'destination_key_id':key['key_id'],'destination_public_key':key['key'],'local_outer_public_key':m.crypto.b64(pk)}
    # Public request contains only actual destination and ephemeral public keys.
    request_path.write_bytes(m.crypto.canonical(cfg)+b'\n')
    print('ONE_TIME_LOCAL_PUBLIC_REQUEST_PREPARED_PRIVATE_KEY_RETAINED_LOCALLY')


def actual_run(run_id,workflow_sha,read=gh):
    run=read(f'{BASE}/actions/runs/{run_id}')
    m.require(run['id']==run_id and run['head_sha']==workflow_sha and run['head_branch']=='main' and run['event']=='workflow_dispatch' and run['run_attempt']==1 and run['status']=='completed' and run['conclusion']=='success' and run['path'].split('@')[0]=='.github/workflows/apple-password-transfer-once.yml','No exact successful protected transfer run')
    shared=read(f'{BASE}/environments/apple-testflight')
    m.require(shared['id']==32158349917 and shared['can_admins_bypass'] is False and shared['deployment_branch_policy']=={'protected_branches':False,'custom_branch_policies':True} and any(r.get('type')=='required_reviewers' and any(x.get('reviewer',{}).get('login')=='meramsey' for x in r.get('reviewers',[])) for r in shared['protection_rules']),'Existing shared owner-review protection changed')
    branches=read(f'{BASE}/environments/apple-testflight/deployment-branch-policies');m.require(len(branches['branch_policies'])==1 and branches['branch_policies'][0]['name']=='main','Existing shared branch scope changed')
    approvals=read(f'{BASE}/actions/runs/{run_id}/approvals')
    m.require(any(x.get('state')=='approved' and x.get('user',{}).get('login')=='meramsey' and any(e.get('name')=='apple-testflight' for e in x.get('environments',[])) for x in approvals),'Missing genuine shared environment owner approval')
    artifacts=read(f'{BASE}/actions/runs/{run_id}/artifacts');m.require(artifacts['total_count']==1 and len(artifacts['artifacts'])==1,'Unexpected transfer artifact set')
    a=artifacts['artifacts'][0];m.require(a['name']==ARTIFACT and a['expired'] is False and a['size_in_bytes']<=16384 and re.fullmatch(r'sha256:[0-9a-f]{64}',a.get('digest','')),'Wrong doubly encrypted transfer artifact')
    return a


def extract_outer(blob,expected_digest):
    m.require(m.crypto.digest(blob)==expected_digest.removeprefix('sha256:'),'Exact artifact ZIP digest changed')
    with zipfile.ZipFile(io.BytesIO(blob)) as z:
        info=z.infolist();m.require(len(info)==1 and info[0].filename==ENTRY and not info[0].is_dir() and 48<info[0].file_size<=8240,'Unexpected double-encrypted artifact contents')
        return z.read(info[0])


def transfer(run_id,workflow_sha,request_path,key_path,read=gh):
    cfg,dest,outer=m.request(request_path)
    consumed=key_path.parent/'consumed.json';m.require(not consumed.exists() and not consumed.is_symlink(),'One-time nonce already consumed')
    reviewed=read(f'{BASE}/contents/packaging/apple/password-transfer-request.json?ref={workflow_sha}')
    m.require(reviewed.get('encoding')=='base64' and json.loads(base64.b64decode(reviewed['content']))==cfg,'Local request differs from exact reviewed remote source')
    current=destination(read=read);m.require(current['key_id']==cfg['destination_key_id'] and current['key']==cfg['destination_public_key'],'Destination public key rotated')
    artifact=actual_run(run_id,workflow_sha,read)
    raw=read(f"{BASE}/actions/artifacts/{artifact['id']}/zip",raw=True)
    sk=private_file(key_path);m.require(len(sk)==32,'Invalid local private half')
    cipher=extract_outer(raw,artifact['digest']);put=m.crypto.unwrap_ciphertext_only(cipher,outer,sk,m.binding(cfg,workflow_sha,run_id))
    # Only GitHub's sealed inner encrypted_value is sent directly to GitHub.
    # No plaintext source password is ever available to this local process.
    read(f'{BASE}/environments/{m.DEST}/secrets/{m.SECRET}',method='PUT',body=put)
    destination(put_already=True,read=read)
    # Persist nonsecret consumed nonce before cleanup; a cleanup error must not
    # permit a second PUT even if destination secret is later manually removed.
    os.umask(0o077)
    with consumed.open('xb') as f:f.write(m.crypto.canonical({'request_id':cfg['request_id'],'run_id':run_id,'workflow_sha':workflow_sha,'destination_environment':m.DEST,'secret_name':m.SECRET,'artifact_id':artifact['id']}))
    # Only after exact present-name readback, delete owned public ciphertext
    # artifact and ephemeral private key. No other artifact or shared secret.
    read(f"{BASE}/actions/artifacts/{artifact['id']}",method='DELETE')
    key_path.unlink()
    print('DEDICATED_PASSWORD_NAME_PRESENT_ONLY_TRANSFER_ARTIFACT_AND_LOCAL_KEY_RETIRED')


def main():
    op=sys.argv[1]
    if op=='prepare-local':prepare_local(Path(sys.argv[2]),Path(sys.argv[3]))
    elif op=='put':
        run=sys.argv[2];workflow=sys.argv[3];m.require(re.fullmatch(r'[1-9][0-9]*',run) and re.fullmatch(r'[0-9a-f]{40}',workflow),'Invalid exact run/source')
        transfer(int(run),workflow,Path(sys.argv[4]),Path(sys.argv[5]))
    else:raise ValueError('Unknown one-time transfer operation')

if __name__=='__main__':
    try:main()
    except Exception:sys.exit('One-time ciphertext-only transfer refused; no password output')
