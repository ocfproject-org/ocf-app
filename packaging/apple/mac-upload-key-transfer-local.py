#!/usr/bin/env python3
"""Local-only exact three-field ciphertext transfer. Never decrypt inner key."""
import base64
import datetime as dt
import importlib.util
import io
import json
import os
from pathlib import Path
import re
import secrets
import stat
import sys
import zipfile

P=Path(__file__).resolve().parent
def module(name):
    s=importlib.util.spec_from_file_location(name,P/(name+'.py'))
    m=importlib.util.module_from_spec(s);s.loader.exec_module(m);return m

m=module('mac-upload-key-transfer')
local=module('password-transfer-local')
gh=local.gh
BASE='repos/'+m.REPO
ARTIFACT='mac-upload-key-transfer-v1'

def environment(name,identity,branch,expected,read=gh):
    m.environment(name,identity,branch,lambda route:read(BASE+'/'+route))
    s=read(f'{BASE}/environments/{name}/secrets')
    actual={x['name'] for x in s['secrets']}
    m.require(actual==expected and s['total_count']==len(expected) and len(s['secrets'])==len(expected))

def source(read=gh):
    environment(m.SOURCE,m.SOURCE_ID,m.SOURCE_BRANCH_ID,m.SOURCE_NAMES,read)

def destination(expected,read=gh):
    environment(m.DEST,m.DEST_ID,m.DEST_BRANCH_ID,expected,read)
    p=read(f'{BASE}/environments/{m.DEST}/secrets/public-key')
    m.crypto.decode(p['key'],32);m.require(re.fullmatch(r'[A-Za-z0-9_-]{1,128}',p['key_id']))
    return p

def prepare_local(directory,request_path,read=gh):
    # Only after root's exact transfer scope/authorization. No source key
    # material read. Local request becomes public only after separate review.
    m.require(not directory.exists() and not directory.is_symlink() and request_path.name==m.REQUEST.name and request_path.is_file() and not request_path.is_symlink() and json.loads(request_path.read_text())==m.HELD)
    source(read);key=destination(m.DEST_NAMES,read)
    protected=Path.home()/'.local/share/ocf-apple-signing';root=protected.lstat()
    m.require(directory.parent.resolve()==protected.resolve() and stat.S_ISDIR(root.st_mode) and stat.S_IMODE(root.st_mode)==0o700 and root.st_uid==os.getuid() and not protected.is_symlink())
    os.umask(0o077);directory.mkdir(mode=0o700)
    pk,sk=m.crypto.Sodium().pair()
    fd=os.open(directory/'outer-private.key',os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
    with os.fdopen(fd,'wb') as f:f.write(sk)
    issued=dt.datetime.now(dt.timezone.utc).replace(microsecond=0);expires=issued+dt.timedelta(hours=4)
    cfg={'issued_at_utc':issued.strftime('%Y-%m-%dT%H:%M:%SZ'),'expires_at_utc':expires.strftime('%Y-%m-%dT%H:%M:%SZ'),'schema':1,'admitted':True,'request_id':secrets.token_hex(16),'destination_key_id':key['key_id'],'destination_public_key':key['key'],'local_outer_public_key':m.crypto.b64(pk)}
    request_path.write_bytes(m.crypto.canonical(cfg)+b'\n')
    print('MAC_DEVELOPER_PUBLIC_REQUEST_PREPARED; private outer key retained locally')

def actual_artifact(sha,run,read=gh):
    row=read(f'{BASE}/actions/runs/{run}')
    m.require(row['id']==run and row['head_sha']==sha and row['head_branch']=='main' and row['event']=='workflow_dispatch' and row['run_attempt']==1 and row['status']=='completed' and row['conclusion']=='success' and row['path'].split('@')[0]==m.WORKFLOW)
    m.unique({},sha,run,lambda route:read(BASE+'/'+route))
    result=read(f'{BASE}/actions/runs/{run}/jobs');jobs=result['jobs']
    m.require(result['total_count']==len(jobs)==1 and jobs[0]['name']=='transfer' and jobs[0]['conclusion']=='success' and jobs[0]['status']=='completed' and jobs[0]['head_sha']==sha and jobs[0]['run_id']==run)
    steps=jobs[0]['steps'];m.require(all(s['status']=='completed' and s['conclusion']=='success' for s in steps))
    names=[s['name'] for s in steps]
    expected=['Verify exact reviewed protected source and destination and public keys','Double seal only the three existing Developer upload key fields','Run actions/upload-artifact@ea165f8d65b6e75b540449e92b4886f43607fa02','Remove only temporary ciphertext']
    m.require(all(n in names for n in expected) and [names.index(n) for n in expected]==sorted(names.index(n) for n in expected))
    result=read(f'{BASE}/actions/runs/{run}/artifacts')
    m.require(result['total_count']==len(result['artifacts'])==1)
    a=result['artifacts'][0]
    m.require(a['name']==ARTIFACT and a['expired'] is False and 0<a['size_in_bytes']<=32768 and re.fullmatch(r'sha256:[0-9a-f]{64}',a.get('digest','')))
    return a

def transfer(sha,run,request,key,read=gh):
    cfg,dest,outer=m.request(request)
    consumed=key.parent/'consumed.json';m.require(not consumed.exists() and not consumed.is_symlink())
    reviewed=read(f'{BASE}/contents/packaging/apple/mac-upload-key-transfer-request.json?ref={sha}')
    m.require(reviewed['encoding']=='base64' and json.loads(base64.b64decode(reviewed['content']))==cfg)
    def verify_dest(names):
        p=destination(names,read);m.require(p['key_id']==cfg['destination_key_id'] and p['key']==cfg['destination_public_key'])
    source(read);verify_dest(m.DEST_NAMES)
    a=actual_artifact(sha,run,read)
    blob=read(f'{BASE}/actions/artifacts/{a["id"]}/zip',raw=True)
    m.require(m.crypto.digest(blob)==a['digest'].removeprefix('sha256:'))
    inputs={name+'.sealed' for name in m.NAMES}
    sk=local.private_file(key);m.require(len(sk)==32)
    with zipfile.ZipFile(io.BytesIO(blob)) as z:
        entries=z.infolist();m.require(len(entries)==len(inputs) and {i.filename for i in entries}==inputs and all(not i.is_dir() and 48<i.file_size<=8240 for i in entries))
        sealed={n:m.crypto.unwrap_ciphertext_only(z.read(n+'.sealed'),outer,sk,m.binding(cfg,sha,run,n)) for n in m.NAMES}
    # Consume before any PUT: ambiguous partial writes never retry blindly.
    with consumed.open('xb') as f:f.write(m.crypto.canonical({'request_id':cfg['request_id'],'workflow_sha':sha,'run_id':run,'artifact_id':a['id'],'secret_names':list(m.NAMES)}))
    current=set(m.DEST_NAMES)
    for name in m.NAMES:
        m.window(cfg);source(read);verify_dest(current)
        read(f'{BASE}/environments/{m.DEST}/secrets/{name}',method='PUT',body=sealed[name])
        current.add(name);verify_dest(current)
    source(read)
    read(f'{BASE}/actions/artifacts/{a["id"]}',method='DELETE')
    key.unlink()
    print('MAC_THREE_DEVELOPER_UPLOAD_NAMES_PRESENT; SOURCE_NAMES_UNCHANGED; CIPHERTEXT_AND_OUTER_KEY_RETIRED')

if __name__=='__main__':
    try:
        if sys.argv[1]=='prepare-local' and len(sys.argv)==4:prepare_local(Path(sys.argv[2]),Path(sys.argv[3]))
        elif sys.argv[1]=='put' and len(sys.argv)==6:
            m.require(re.fullmatch(r'[0-9a-f]{40}',sys.argv[2]) and re.fullmatch(r'[1-9][0-9]*',sys.argv[3]))
            transfer(sys.argv[2],int(sys.argv[3]),Path(sys.argv[4]),Path(sys.argv[5]))
        else:raise ValueError('Unknown operation')
    except Exception:sys.exit('Mac encrypted Developer key transfer refused; reconcile exact destination names before any retry')
