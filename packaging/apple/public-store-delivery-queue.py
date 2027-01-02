#!/usr/bin/env python3
"""Durable protected Apple delivery queue; source-only, standing policy off.

The queue is separate from actual one-use upload allocation. All storage
objects are direct immutable Git blobs. No Apple credentials or provider
mutation in this connector. Review approval remains on the existing signer.
"""
import hashlib
import io
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import time
import zipfile
import sys

P=Path(__file__).resolve().parent
ROOT=P.parents[1]
REPO='ocfproject-org/ocf-app'
WORKFLOW='.github/workflows/apple-store-delivery-queue.yml'
APP='6852250373'
PREFIX=f'refs/tags/ocf-apple-ledger/v1/public-delivery-queue-app-{APP}-'
SHA=re.compile(r'[0-9a-f]{40}\Z')
DIGEST=re.compile(r'[0-9a-f]{64}\Z')

def load(name):
    spec=importlib.util.spec_from_file_location(name,P/(name+'.py'))
    m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m

plan=load('public-store-delivery-plan')

def require(ok,msg):
    if not ok:raise ValueError(msg)

def canonical(x):
    return json.dumps(x,sort_keys=True,separators=(',',':')).encode()

def digest(x):
    return hashlib.sha256(canonical(x)).hexdigest()

def item_key(platform,build):
    require(platform in plan.PLATFORMS and type(build) is int and 0<build<=9999,'Bad queue platform/build')
    return f'{PREFIX}{platform}-1.0-{build}/'

def record_ref(item,kind,attempt=None):
    allowed={'queued','intent','send-start','dispatched','no-send','pre-reserve-failure','terminal'}
    require(kind in allowed and ((kind in {'queued','terminal'} and attempt is None)
            or (kind not in {'queued','terminal'} and type(attempt) is int and 0<attempt<=1000)),'Invalid event ref')
    return item_key(item['platform'],item['build'])+kind+(f'-{attempt}' if attempt is not None else '')

def queue_item(row,policy):
    require(row['platform'] in plan.PLATFORMS,'Platform denied')
    s=policy[row['platform']]
    return {'schema':1,'event':'QUEUED','platform':row['platform'],'marketing':'1.0',
            'build':row['build'],'tag':row['tag'],'source':row['source'],'origin_run':row['origin_run'],
            'release_id':row['release_id'],'audience':'APP_STORE_ELIGIBLE',
            'authority_receipt_sha256':s['authority_receipt_sha256']}

def checked_item(item,control,policy,flags,read,git):
    require(item.get('event')=='QUEUED' and item.get('schema')==1,'Not an ordinary queue item')
    candidate=plan.verified_origin(item['origin_run'],control,read,git)
    require(candidate is not None and plan.standing_eligible(item['platform'],candidate,policy,flags,git),'Standing/actual release admission absent')
    require(item==queue_item(dict(candidate,platform=item['platform']),policy),'Queued release/authority changed')
    return item

def context(env,platform=None):
    exact={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':REPO,'GITHUB_REF':'refs/heads/main',
           'GITHUB_REF_PROTECTED':'true','GITHUB_WORKFLOW_REF':REPO+'/'+WORKFLOW+'@refs/heads/main','GITHUB_RUN_ATTEMPT':'1'}
    require(all(env.get(k)==v for k,v in exact.items()) and env.get('GITHUB_EVENT_NAME') in ('workflow_run','workflow_dispatch','schedule'),
            'Not the exact protected main queue workflow')
    control=env.get('GITHUB_SHA','');run=env.get('GITHUB_RUN_ID','')
    require(SHA.fullmatch(control) and re.fullmatch(r'[1-9][0-9]*',run),'Invalid exact queue run')
    return control,int(run)

def policy_file(path=P/'public-store-delivery-standing-policy.json'):
    d=json.loads(path.read_text())
    require(set(d)=={'schema','purpose','platforms'} and d['schema']==1
            and d['purpose']=='automatic verified ordinary Apple Store build delivery; never review submission'
            and set(d['platforms'])==set(plan.PLATFORMS),'Malformed standing policy')
    for row in d['platforms'].values():plan.parity_floor(row)
    return d['platforms']

class GitStore:
    """Only the reviewed immutable namespace; raw conflicting refs fail closed."""
    def __init__(self,root=ROOT):
        self.root=root
    def git(self,*args,data=None,check=True):
        r=subprocess.run(['git','--no-replace-objects','-C',str(self.root),*args],
                         input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
        if check:require(r.returncode==0,'Git immutable queue operation failed')
        return r
    def protection(self):
        guard=load('autonomous-qa-github-guard')
        cfg=json.loads((P/'autonomous-qa-policy.json').read_text())['ledger']
        require(cfg['immutable_rule']==30564774,'Immutable ruleset identity changed')
        guard.verify_remote_pinned_protection(cfg['pinned_rules']['immutable'])
    def refs(self,prefix):
        require(prefix.startswith(PREFIX),'Queue namespace mismatch')
        rows={}
        for line in self.git('ls-remote','--refs','origin',prefix+'*').stdout.decode().splitlines():
            obj,path=line.split('\t')
            require(SHA.fullmatch(obj) and path.startswith(prefix) and path not in rows,'Invalid queue ref inventory')
            rows[path]=obj
        return rows
    def get(self,ref):
        require(ref.startswith(PREFIX),'Queue namespace mismatch')
        matches=self.refs(ref)
        if ref not in matches:return None
        obj=matches[ref];self.git('fetch','--no-tags','origin',ref)
        require(self.git('cat-file','-t',obj).stdout.strip()==b'blob','Non-blob queue ref')
        raw=self.git('cat-file','blob',obj).stdout;value=json.loads(raw)
        require(isinstance(value,dict) and canonical(value)==raw and self.refs(ref).get(ref)==obj,'Noncanonical or changed immutable record')
        return value
    def upload_floor_clear(self,platform,build):
        # Inspect the same immutable namespace used by the real upload
        # allocator. A consumed build or any later allocation bars recovery.
        require(platform in ('IOS','MAC_OS'),'Unsupported pre-reservation recovery platform')
        prefix=f'refs/tags/ocf-apple-ledger/v1/public-upload-app-{APP}-{platform}-1.0-'
        rows={}
        for line in self.git('ls-remote','--refs','origin',prefix+'*').stdout.decode().splitlines():
            obj,ref=line.split('\t')
            require(SHA.fullmatch(obj) and ref.startswith(prefix) and re.fullmatch(r'[1-9][0-9]{0,3}',ref[len(prefix):]),'Malformed public allocation history')
            n=int(ref[len(prefix):]);require(n not in rows,'Duplicate public allocation history');rows[n]=obj
        return all(n<build for n in rows)

    def create(self,ref,value):
        self.protection()
        old=self.get(ref)
        if old is not None:
            require(old==value,'Conflicting immutable queue record')
            return False
        obj=self.git('hash-object','-w','--stdin',data=canonical(value)).stdout.decode().strip()
        require(SHA.fullmatch(obj) and self.git('cat-file','-t',obj).stdout.strip()==b'blob','Invalid immutable queue object')
        result=self.git('push','--porcelain','origin',obj+':'+ref,check=False)
        new=[z for z in result.stdout.decode().splitlines() if z.startswith('*\t') and ('\t[new tag]' in z or '\t[new reference]' in z)]
        if result.returncode!=0 or len(new)!=1 or not new[0].split('\t')[1].endswith(':'+ref):
            # Only the exact winner is idempotent. Unknown outcome stops.
            require(self.get(ref)==value,'Atomic queue record not confirmed')
            return False
        require(self.get(ref)==value,'New immutable queue receipt mismatch')
        return True

class GitHub:
    def run(self,args,data=None):
        r=subprocess.run(['gh','api',*args],input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
        require(r.returncode==0,'GitHub operation unconfirmed; do not retry send')
        return json.loads(r.stdout)
    def read(self,path):
        return self.run(['--method','GET',f'repos/{REPO}/{path}'])
    def terminal_receipt(self,run):
        require(type(run) is int and run>0,'Invalid terminal artifact run')
        data=self.read(f'actions/runs/{run}/artifacts?per_page=100')
        rows=data.get('artifacts')
        require(isinstance(rows,list) and len(rows)==data.get('total_count'),'Incomplete terminal receipt artifact inventory')
        name=f'ocf-apple-public-store-terminal-{run}'
        matches=[r for r in rows if r.get('name')==name]
        require(len(matches)<=1,'Ambiguous actual Store terminal artifact')
        if not matches:return None
        a=matches[0];size=a.get('size_in_bytes')
        require(a.get('expired') is False and type(size) is int and 0<size<=65536
                and isinstance(a.get('digest'),str) and re.fullmatch(r'sha256:[0-9a-f]{64}',a['digest'])
                and a.get('workflow_run',{}).get('id')==run,'Invalid bounded actual terminal artifact metadata')
        # No extraction: inspect the bounded provider ZIP bytes and one
        # canonical JSON leaf before reading any data.
        aid=a.get('id');require(type(aid) is int and aid>0,'Missing actual terminal artifact identity')
        result=subprocess.run(['gh','api','--method','GET',f'repos/{REPO}/actions/artifacts/{aid}/zip'],
                              stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
        require(result.returncode==0 and 0<len(result.stdout)<=65536
                and 'sha256:'+hashlib.sha256(result.stdout).hexdigest()==a['digest'],'Actual terminal artifact digest mismatch')
        with zipfile.ZipFile(io.BytesIO(result.stdout)) as z:
            entries=z.infolist()
            require(len(entries)==1 and entries[0].filename=='provider-terminal.json'
                    and not entries[0].is_dir() and 0<entries[0].file_size<=16384,'Unexpected terminal artifact contents')
            raw=z.read(entries[0])
        proof=json.loads(raw)
        require(isinstance(proof,dict) and canonical(proof)==raw,'Noncanonical provider terminal receipt')
        return proof

    def dispatch(self,request):
        require(request['workflow'] in plan.PLATFORMS.values() and request['ref']=='main','Wrong dispatch target')
        return self.run(['--method','POST','-H','X-GitHub-Api-Version: 2026-03-10',
            f"repos/{REPO}/actions/workflows/{request['workflow']}/dispatches",'--input','-'],
            data=canonical({'ref':'main','inputs':request['inputs']}))


def enqueue(store,rows,policy):
    # One fixed canonical record per platform/build regardless of duplicate
    # workflow_run events or queue worker run IDs.
    return [store.create(record_ref(item,'queued'),item) for item in (queue_item(r,policy) for r in rows)]

def enqueue_independent(store,rows,policy):
    outcomes=[]
    for row in rows:
        try:created=enqueue(store,[row],policy)[0]
        except ValueError: state='BLOCKED_IMMUTABLE_QUEUE'
        else:state='QUEUED' if created else 'DUPLICATE'
        outcomes.append({'platform':row['platform'],'build':row['build'],'state':state})
    return outcomes

def intent_for(item,attempt,control,worker):
    require(SHA.fullmatch(control) and type(worker) is int and worker>0,'Invalid intent origin')
    return {'schema':1,'event':'DISPATCH_INTENT','queue_sha256':digest(item),'platform':item['platform'],
            'build':item['build'],'attempt':attempt,'control':control,'worker_run':worker}

def title(item,intent):
    return f"OCF public {item['platform']} 1.0 {item['build']} origin {item['origin_run']} intent {digest(intent)}"

def request(item,intent):
    req=plan.dispatch_inputs(item['platform'],item,intent['control'])
    req['inputs']['delivery_queue_intent_sha256']=digest(intent)
    return req

def check_intent(item,intent):
    require(intent==intent_for(item,intent['attempt'],intent['control'],intent['worker_run'])
            and type(intent['attempt']) is int and 0<intent['attempt']<=1000,'Wrong immutable dispatch intent')
    return intent

def target_run(item,intent,row):
    require(type(row.get('id')) is int and row['id']>0 and row.get('head_sha')==intent['control']
            and row.get('head_branch')=='main' and row.get('event')=='workflow_dispatch'
            and row.get('run_attempt')==1 and row.get('path','').split('@')[0]=='.github/workflows/'+plan.PLATFORMS[item['platform']]
            and row.get('repository',{}).get('id')==plan.REPO_ID and row.get('head_repository',{}).get('id')==plan.REPO_ID
            and row.get('display_title')==title(item,intent)
            and row.get('actor',{}).get('login')=='github-actions[bot]' and row.get('actor',{}).get('type')=='Bot',
            'Dispatched run metadata does not match exact trusted workload intent')
    return row['id']

def receipts(store,item):
    result={}
    for name in store.refs(item_key(item['platform'],item['build'])):
        tail=name.split('/')[-1]
        require(re.fullmatch(r'(?:queued|terminal|(?:intent|send-start|dispatched|no-send|pre-reserve-failure)-[1-9][0-9]{0,3})',tail),'Unknown queue event')
        result[tail]=store.get(name)
    require(result.get('queued')==item,'Immutable queue item missing or changed')
    return result

def next_intent(store,github,item,control,worker):
    r=receipts(store,item)
    if 'terminal' in r:return None
    nums=sorted(int(k.split('-')[-1]) for k in r if k.startswith('intent-'))
    require(nums==list(range(1,len(nums)+1)),'Missing/reordered dispatch intent')
    for n in nums:
        check_intent(item,r[f'intent-{n}'])
        if f'no-send-{n}' in r:
            require(f'send-start-{n}' not in r and f'dispatched-{n}' not in r,'No-send conflicts with possible transmission')
            require(r[f'no-send-{n}']==no_send_witness(github,item,r[f'intent-{n}']),'No-send witness scope changed')
        elif f'pre-reserve-failure-{n}' in r:
            require(r[f'pre-reserve-failure-{n}']==pre_reserve_failure_witness(store,github,item,r[f'intent-{n}'],check_allocation=not any(m>n for m in nums)),'Unverified prior pre-reservation failure')
        else:
            # Both a persisted dispatch and an ambiguous send are unresolved.
            return None
    attempt=len(nums)+1
    new=intent_for(item,attempt,control,worker)
    if store.create(record_ref(item,'intent',attempt),new):return new
    return None

def send(store,github,item,intent,control,worker):
    check_intent(item,intent)
    require(intent['control']==control and intent['worker_run']==worker,'Only the original dispatch worker may send')
    n=intent['attempt'];r=receipts(store,item)
    require(r.get(f'intent-{n}')==intent and 'terminal' not in r and f'no-send-{n}' not in r and f'dispatched-{n}' not in r,
            'Dispatch intent already settled or invalid')
    if n>1 and 'pre-reserve-failure-1' in r:
        require(store.upload_floor_clear(item['platform'],item['build']),'Build allocated before safe recovery send')
    # Main may have moved since the queued control was staged. Never dispatch
    # ref main under a different protected control commit.
    main=github.read('git/ref/heads/main')
    require(main.get('ref')=='refs/heads/main' and main.get('object',{}).get('type')=='commit'
            and main['object'].get('sha')==control,'Protected main advanced before send')
    started={'schema':1,'event':'SEND_START','intent_sha256':digest(intent)}
    if not store.create(record_ref(item,'send-start',n),started):
        return None
    # Any exception after this point is ambiguous. No second POST.
    try:
        response=github.dispatch(request(item,intent))
        run=response.get('workflow_run_id')
        require(type(run) is int and run>0,'Dispatch response missing exact returned run ID')
        actual=github.read('actions/runs/'+str(run))
        require(target_run(item,intent,actual)==run,'Returned run ID changed')
        receipt={'schema':1,'event':'DISPATCHED','intent_sha256':digest(intent),'run_id':run}
        store.create(record_ref(item,'dispatched',n),receipt)
        return receipt
    except (ValueError,TypeError,KeyError,AttributeError,OSError,subprocess.CalledProcessError):
        # An accepted POST can lack a usable response. Reconcile only the
        # unique exact trusted downstream run; never issue another POST.
        return await_dispatch_receipt(store,github,item,intent)

def reconcile_dispatch(store,github,item,intent):
    """Read-only GitHub observation; only immutable local receipt may be added."""
    check_intent(item,intent);n=intent['attempt'];r=receipts(store,item)
    require(r.get(f'intent-{n}')==intent,'No exact intent')
    if f'dispatched-{n}' in r:return r[f'dispatched-{n}']
    if f'no-send-{n}' in r:return None
    if f'send-start-{n}' not in r:return None
    wf=plan.PLATFORMS[item['platform']]
    data=github.read(f'actions/workflows/{wf}/runs?event=workflow_dispatch&head_sha={intent["control"]}&per_page=100')
    rows=data.get('workflow_runs')
    require(isinstance(rows,list) and len(rows)==data.get('total_count'),'Incomplete reconciliation search')
    matches=[row for row in rows if row.get('display_title')==title(item,intent)]
    require(len(matches)<=1,'Duplicate matching dispatches; hold')
    if not matches:return None # absence is not permission to resend
    run=target_run(item,intent,matches[0])
    require(target_run(item,intent,github.read('actions/runs/'+str(run)))==run,'Run metadata changed')
    receipt={'schema':1,'event':'DISPATCHED','intent_sha256':digest(intent),'run_id':run}
    store.create(record_ref(item,'dispatched',n),receipt)
    return receipt

def await_dispatch_receipt(store,github,item,intent,*,deadline_seconds=180,pause=time.sleep,clock=time.monotonic):
    deadline=clock()+deadline_seconds
    while clock()<deadline:
        receipt=reconcile_dispatch(store,github,item,intent)
        if receipt is not None:return receipt
        pause(5)
    raise ValueError('Dispatch transmission remains ambiguous; no second POST')


def pre_reserve_failure_witness(store,github,item,intent,*,check_allocation=True):
    # Permit exactly one recovery of the first iOS/macOS downstream attempt
    # only when GitHub proves it stopped before any upload allocation.
    require(item['platform'] in ('IOS','MAC_OS') and intent['attempt']==1,'Pre-reservation retry not eligible')
    r=receipts(store,item);receipt=r.get('dispatched-1');require(isinstance(receipt,dict),'No original exact dispatch')
    run=receipt.get('run_id');verify_downstream(store,github,item,intent,run)
    past=github.read(f'actions/runs/{run}')
    require(past.get('status')=='completed' and past.get('conclusion')=='failure','Original downstream not a terminal failed first attempt')
    data=github.read(f'actions/runs/{run}/jobs?filter=latest&per_page=100');jobs=data.get('jobs')
    require(isinstance(jobs,list) and len(jobs)==data.get('total_count'),'Incomplete downstream job inventory')
    by_name={j.get('name'):j for j in jobs}; expected={'production-payload','reserve-once','candidate'} | ({'authorization'} if item['platform']=='IOS' else set())
    require(len(by_name)==len(jobs) and set(by_name)==expected,'Unexpected downstream job graph')
    require(all(j.get('status')=='completed' and j.get('run_id')==run and j.get('head_sha')==intent['control'] and j.get('run_attempt')==1 and type(j.get('id')) is int and j['id']>0 for j in jobs),'Changed downstream job identity')
    stage=by_name['production-payload']; step='Stage exact published production content without signing credentials' if item['platform']=='IOS' else 'Stage exact reviewed production content without signing credentials'
    failed=[x for x in stage.get('steps',[]) if x.get('name')==step]
    require(stage.get('conclusion')=='failure' and len(failed)==1 and failed[0].get('status')=='completed' and failed[0].get('conclusion')=='failure','Not an exact pre-signing staging failure')
    if item['platform']=='IOS':require(by_name['authorization'].get('conclusion')=='success','Original authorization not verified')
    for name in ('reserve-once','candidate'):
        j=by_name[name];require(j.get('conclusion')=='skipped' and not j.get('steps') and not j.get('runner_name'),'Allocation/signing/Apple action not proven wholly skipped')
    require(github.terminal_receipt(run) is None,'Unexpected terminal provider evidence')
    if check_allocation:require(store.upload_floor_clear(item['platform'],item['build']),'Build already allocated or later reservation exists')
    return {'schema':1,'event':'PRE_RESERVATION_FAILURE','intent_sha256':digest(intent),'run_id':run,'stage_job_id':stage['id'],'reserve_job_id':by_name['reserve-once']['id'],'candidate_job_id':by_name['candidate']['id'],'stage_conclusion':'failure','reserve_conclusion':'skipped','candidate_conclusion':'skipped'}

def no_send_witness(github,item,intent):
    check_intent(item,intent)
    original=github.read('actions/runs/'+str(intent['worker_run']))
    require(original.get('id')==intent['worker_run'] and original.get('head_sha')==intent['control']
            and original.get('head_branch')=='main' and original.get('run_attempt')==1 and original.get('status')=='completed'
            and original.get('path','').split('@')[0]==WORKFLOW and original.get('event') in ('workflow_run','workflow_dispatch','schedule')
            and original.get('repository',{}).get('id')==plan.REPO_ID and original.get('head_repository',{}).get('id')==plan.REPO_ID,
            'Original protected dispatch worker not terminal')
    data=github.read(f'actions/runs/{intent["worker_run"]}/jobs?filter=latest&per_page=100')
    jobs=data.get('jobs')
    require(isinstance(jobs,list) and data.get('total_count')==len(jobs),'Incomplete original dispatcher job')
    jobname='Dispatch '+item['platform']+' Store build'
    matching=[j for j in jobs if j.get('name')==jobname and j.get('head_sha')==intent['control'] and j.get('run_id')==intent['worker_run']]
    require(len(matching)==1 and matching[0].get('status')=='completed','No exact terminal dispatcher job')
    steps=[x for x in matching[0].get('steps',[]) if x.get('name')=='Send exact queued Store workflow once']
    require(len(steps)==1 and steps[0].get('status')=='completed' and steps[0].get('conclusion')=='skipped','Provider dispatch step not proven never started')
    witness={'schema':1,'event':'NO_SEND','intent_sha256':digest(intent),'run_id':intent['worker_run'],
             'job_id':matching[0].get('id'),'step_conclusion':'skipped'}
    require(type(witness['job_id']) is int and witness['job_id']>0,'Missing actual dispatcher job ID')
    return witness

def prove_no_send(store,github,item,intent):
    """New attempt only when original dispatcher definitively never ran POST."""
    check_intent(item,intent);n=intent['attempt'];r=receipts(store,item)
    require(r.get(f'intent-{n}')==intent and f'send-start-{n}' not in r and f'dispatched-{n}' not in r,
            'Possible dispatch transmission; read-only reconcile')
    witness=no_send_witness(github,item,intent)
    store.create(record_ref(item,'no-send',n),witness)
    return witness

def verify_downstream(store,github,item,intent,run_id):
    """Downstream checks actual immutable run ownership before upload reservation."""
    check_intent(item,intent);r=receipts(store,item);n=intent['attempt']
    expected={'schema':1,'event':'DISPATCHED','intent_sha256':digest(intent),'run_id':run_id}
    require(r.get(f'intent-{n}')==intent and r.get(f'dispatched-{n}')==expected and
            r.get(f'send-start-{n}')=={'schema':1,'event':'SEND_START','intent_sha256':digest(intent)},
            'No exact immutable dispatch receipt; wait/read-only reconciliation required')
    require(target_run(item,intent,github.read('actions/runs/'+str(run_id)))==run_id,'Wrong downstream run ownership')
    return expected

def terminal_shape(item,intent,run_id,proof):
    expected={'schema':1,'event':'VALID_ELIGIBLE','queue_sha256':digest(item),'intent_sha256':digest(intent),
              'run_id':run_id,'source':item['source'],'platform':item['platform'],'marketing':'1.0','build':item['build'],
              'processing':'VALID','audience':'APP_STORE_ELIGIBLE','eligible':True,'submission_authorized':False}
    require(set(proof)==set(expected)|{'build_id','package_sha256'} and all(proof.get(k)==v for k,v in expected.items())
            and isinstance(proof['build_id'],str) and re.fullmatch(r'[A-Za-z0-9-]{1,128}',proof['build_id'])
            and isinstance(proof['package_sha256'],str) and DIGEST.fullmatch(proof['package_sha256']),'Invalid actual terminal provider receipt')
    return proof

def verify_terminal(store,github,item,proof,attest):
    r=receipts(store,item)
    intents=[v for k,v in r.items() if k.startswith('intent-') and digest(v)==proof.get('intent_sha256')]
    require(len(intents)==1,'Terminal receipt has no exact queue intent')
    intent=intents[0];run=proof.get('run_id')
    verify_downstream(store,github,item,intent,run)
    terminal_shape(item,intent,run,proof)
    past=github.read(f'actions/runs/{run}')
    require(past.get('status')=='completed' and past.get('conclusion')=='success','Actual Store delivery not terminal success')
    data=github.read(f'actions/runs/{run}/jobs?filter=latest&per_page=100')
    jobs=data.get('jobs')
    require(isinstance(jobs,list) and len(jobs)==data.get('total_count'),'Incomplete actual Store delivery jobs')
    candidate=[j for j in jobs if j.get('name')==plan.CANDIDATE_JOBS[item['platform']] and j.get('status')=='completed' and j.get('conclusion')=='success'
               and j.get('run_id')==run and j.get('head_sha')==intent['control']]
    require(len(candidate)==1,'Exact Store candidate not successful')
    step=plan.UPLOAD_STEPS[item['platform']]
    observed=[x for x in candidate[0].get('steps',[]) if x.get('name')==step and x.get('status')=='completed' and x.get('conclusion')=='success']
    require(len(observed)==1,'Actual Store upload/processing step not verified')
    require(attest(proof,intent,item) is True,'Actual protected downstream terminal attestation failed')
    return proof

def terminal_attestation(proof,intent,item):
    with tempfile.TemporaryDirectory() as d:
        path=Path(d)/'provider-terminal.json';path.write_bytes(canonical(proof))
        wf=REPO+'/.github/workflows/'+plan.PLATFORMS[item['platform']]
        args=['gh','attestation','verify',str(path),'--repo',REPO,'--signer-workflow',wf,
              '--source-ref','refs/heads/main','--source-digest',intent['control'],'--signer-digest',intent['control'],
              '--deny-self-hosted-runners','--predicate-type','https://slsa.dev/provenance/v1','--format','json']
        result=subprocess.run(args,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
        if result.returncode:return False
        response=json.loads(result.stdout)
        return isinstance(response,list) and bool(response)

def record_terminal(store,github,item,proof,attest=terminal_attestation):
    verify_terminal(store,github,item,proof,attest)
    store.create(record_ref(item,'terminal'),proof)
    return proof

def select(store,github,platform,items,attest=terminal_attestation):
    """Independent ordering; skip only independently verified terminal proof."""
    require(platform in plan.PLATFORMS,'Unadmitted platform')
    for item in sorted((x for x in items if x['platform']==platform),key=lambda x:x['build']):
        r=receipts(store,item)
        if 'terminal' in r:
            verify_terminal(store,github,item,r['terminal'],attest)
            continue
        intents=[k for k in r if k.startswith('intent-')]
        if not intents:return item,'READY'
        for k in intents:
            n=k.split('-')[-1]
            if f'pre-reserve-failure-{n}' in r:
                require(r[f'pre-reserve-failure-{n}']==pre_reserve_failure_witness(store,github,item,r[k],check_allocation=not any(int(x.split('-')[-1])>int(n) for x in intents)),'Unverified prior pre-reservation failure')
                continue
            if f'no-send-{n}' not in r:return item,'RECONCILE'
            require(f'send-start-{n}' not in r and f'dispatched-{n}' not in r
                    and r[f'no-send-{n}']==no_send_witness(github,item,r[k]),'Unverified prior no-send')
        return item,'READY'
    return None,'EMPTY'

def recover_head(store,github,platform,items,attest=terminal_attestation):
    item,state=select(store,github,platform,items,attest)
    if state!='RECONCILE':return {'state':state,'item':item}
    r=receipts(store,item)
    intents=[v for k,v in r.items() if k.startswith('intent-') and f"no-send-{v['attempt']}" not in r and f"pre-reserve-failure-{v['attempt']}" not in r]
    require(len(intents)==1,'Ambiguous active dispatch attempt')
    intent=intents[0];n=intent['attempt']
    if f'send-start-{n}' not in r:
        try:prove_no_send(store,github,item,intent)
        except ValueError:return {'state':'WAITING_NO_SEND_PROOF','item':item}
        return {'state':'RECOVERED_NO_SEND','item':item}
    receipt=reconcile_dispatch(store,github,item,intent)
    if receipt is None:return {'state':'UNKNOWN_DISPATCH','item':item}
    run=receipt['run_id']
    proof=github.terminal_receipt(run)
    if proof is None:
        if item['platform'] in ('IOS','MAC_OS') and n==1:
            try:witness=pre_reserve_failure_witness(store,github,item,intent)
            except ValueError:pass
            else:
                store.create(record_ref(item,'pre-reserve-failure',n),witness)
                return {'state':'RECOVERED_PRE_RESERVATION_FAILURE','item':item,'run_id':run}
        return {'state':'WAITING_TERMINAL_PROVIDER_EVIDENCE','item':item,'run_id':run}
    record_terminal(store,github,item,proof,attest)
    return {'state':'VALID_ELIGIBLE','item':item,'run_id':run}

def inventory(store,platform):
    p=f'{PREFIX}{platform}-1.0-'
    return [store.get(ref) for ref in store.refs(p) if re.fullmatch(re.escape(p)+r'[1-9][0-9]{0,3}/queued',ref)]

def catch_up(store,github,control,policy,flags,git):
    """Recover missed/cancelled workflow_run enqueue from exact published
    ordinary release inventory, not release-created event or latest alias."""
    floors={p:plan.standing_floor(p,policy,flags) for p in plan.PLATFORMS}
    enabled=[p for p in plan.PLATFORMS if floors[p] is not None]
    if not enabled:return []
    # Do not look up deficient historical product origins below the actual
    # independently reviewed parity floor. They cannot block a later eligible
    # build, nor may a catch-up enqueue them when another platform qualifies.
    minimum=min(floors[p] for p in enabled)
    published=[];seen=set()
    for page in range(1,21):
        rows=github.read(f'releases?per_page=100&page={page}')
        require(isinstance(rows,list) and len(rows)<=100,'Malformed actual published release inventory')
        for release in rows:
            tag=release.get('tag_name','');match=plan.ALPHA.fullmatch(tag)
            if not match or release.get('draft') is not False or release.get('prerelease') is not True or not release.get('published_at'):continue
            build=int(match[1])
            if build<minimum:continue
            require(tag not in seen,'Duplicate published release');seen.add(tag);published.append((build,tag))
        if len(rows)<100:break
    else:raise ValueError('Incomplete bounded published release inventory')
    outcomes=[]
    for build,tag in sorted(published):
        missing=[p for p in enabled if build>=floors[p]
                 and store.get(item_key(p,build)+'queued') is None]
        if not missing:continue
        try:
            ref=github.read('git/ref/tags/'+tag)
            require(ref.get('ref')=='refs/tags/'+tag and ref.get('object',{}).get('type')=='commit'
                    and SHA.fullmatch(ref['object'].get('sha','')),'Published tag changed')
            source=ref['object']['sha']
            data=github.read(f'actions/workflows/app-release-candidates.yml/runs?event=push&branch=main&head_sha={source}&status=completed&per_page=100')
            runs=data.get('workflow_runs')
            require(isinstance(runs,list) and len(runs)==data.get('total_count'),'Incomplete original release-run lookup')
            originals=[r for r in runs if r.get('head_sha')==source and r.get('run_attempt')==1 and r.get('event')=='push'
                       and r.get('head_branch')=='main' and r.get('status')=='completed'
                       and r.get('conclusion') in plan.ORIGIN_CONCLUSIONS]
            require(len(originals)==1,'No unique terminal original release run')
            candidate=plan.verified_origin(originals[0]['id'],control,github.read,git)
            require(candidate is not None and candidate['tag']==tag and candidate['source']==source,'Recovered origin does not match published tag')
        except (ValueError,TypeError,KeyError,AttributeError,subprocess.CalledProcessError):
            outcomes.extend({'platform':p,'build':build,'state':'BLOCKED_ORIGIN_EVIDENCE'} for p in missing)
            continue
        for row in plan.queued(candidate,policy,flags,git):
            if row['platform'] in missing:
                # Independent platform allocation; a conflict cannot suppress
                # the other platform or silently become a successful enqueue.
                try:created=enqueue(store,[row],policy)[0]
                except ValueError:
                    outcomes.append({'platform':row['platform'],'build':build,'state':'BLOCKED_IMMUTABLE_QUEUE'})
                else:outcomes.append({'platform':row['platform'],'build':build,'state':'QUEUED' if created else 'DUPLICATE'})
    return outcomes

def downstream_context(platform,build,intent_sha,env):
    # Actual immutable origin and dispatch identity; used at every signer gate.
    require(platform in plan.PLATFORMS and type(build) is int and 0<build<=9999,'Expected exact downstream platform/build')
    exact={'GITHUB_ACTIONS':'true','GITHUB_REPOSITORY':REPO,'GITHUB_REF':'refs/heads/main',
           'GITHUB_REF_PROTECTED':'true','GITHUB_EVENT_NAME':'workflow_dispatch','GITHUB_RUN_ATTEMPT':'1',
           'GITHUB_WORKFLOW_REF':REPO+'/.github/workflows/'+plan.PLATFORMS[platform]+'@refs/heads/main',
           'OCF_APPLE_VERSION':'1.0','OCF_APPLE_PUBLIC_STORE_VERSION':'1.0',
           'OCF_PUBLIC_UPLOAD_REQUESTED':'true','OCF_PUBLIC_UPLOAD_ENABLED':'true'}
    require(all(env.get(k)==v for k,v in exact.items()) and DIGEST.fullmatch(intent_sha)
            and env.get('OCF_DELIVERY_QUEUE_INTENT_SHA256')==intent_sha and env.get('OCF_APPLE_BUILD_NUMBER')==str(build),
            'Wrong protected downstream queue context')
    control=env.get('GITHUB_SHA','');run=env.get('GITHUB_RUN_ID','')
    require(SHA.fullmatch(control) and re.fullmatch(r'[1-9][0-9]*',run) and env.get('OCF_APPROVED_WORKFLOW_SHA')==control,'Wrong exact downstream control/run')
    store=GitStore();github=GitHub();policy=policy_file()
    flags={p:env.get('OCF_AUTOMATIC_'+p+'_STORE_ENABLED')=='true' for p in plan.PLATFORMS}
    require(store.git('rev-parse','HEAD').stdout.decode().strip()==control,'Downstream checkout changed')
    git=lambda *a:store.git(*a).stdout.decode().strip()
    item=store.get(item_key(platform,build)+'queued')
    checked_item(item,control,policy,flags,github.read,git)
    require(item['source']==env.get('OCF_REVIEWED_SHA') and str(item['origin_run'])==env.get('OCF_ORIGIN_RELEASE_RUN_ID'),'Wrong exact ordinary origin release')
    # The dispatched worker may start before returned run ID becomes visible
    # to the queue writer. Bounded read-only wait; no duplicate dispatch.
    limit=time.monotonic()+300
    while time.monotonic()<limit:
        r=receipts(store,item)
        candidates=[v for k,v in r.items() if k.startswith('intent-') and digest(v)==intent_sha]
        require(len(candidates)==1,'No exact immutable dispatch intent')
        intent=candidates[0]
        if f"dispatched-{intent['attempt']}" in r:
            receipt=verify_downstream(store,github,item,intent,int(run))
            return {'item':item,'intent':intent,'dispatch':receipt}
        time.sleep(5)
    raise ValueError('Immutable dispatch run receipt not yet confirmed')

def downstream_cli(env):
    require(len(sys.argv)==5 and sys.argv[2] in plan.PLATFORMS,'Expected exact downstream platform, build and intent')
    value=downstream_context(sys.argv[2],int(sys.argv[3]),sys.argv[4],env)
    print(json.dumps(value['dispatch']))

def cli():
    env=os.environ
    if len(sys.argv)>1 and sys.argv[1]=='verify-downstream':
        downstream_cli(env);return
    control,worker=context(env)
    store=GitStore();github=GitHub();policy=policy_file()
    flags={p:env.get('OCF_AUTOMATIC_'+p+'_STORE_ENABLED')=='true' for p in plan.PLATFORMS}
    require(store.git('rev-parse','HEAD').stdout.decode().strip()==control,'Queue checkout changed')
    current=github.read('git/ref/heads/main')
    require(current.get('object',{}).get('sha')==control and current.get('object',{}).get('type')=='commit','Queue control is stale')
    git=lambda *a:store.git(*a).stdout.decode().strip()
    require(len(sys.argv)>=2,'Missing queue operation');op=sys.argv[1]
    if op=='enqueue':
        require(len(sys.argv)==2 and env.get('GITHUB_EVENT_NAME')=='workflow_run','Only original workflow-run event may enqueue')
        event=json.loads(Path(env['GITHUB_EVENT_PATH']).read_text())
        require(event.get('action')=='completed','Not completed original release event')
        origin=event['workflow_run']['id']
        if not any(plan.standing_floor(p,policy,flags) is not None for p in plan.PLATFORMS):
            print(json.dumps({'outcomes':[{'platform':p,'state':'HELD_PRODUCT_PARITY' if flags[p] and policy[p].get('admitted') is True else 'DISABLED'} for p in plan.PLATFORMS]}));return
        c=plan.verified_origin(origin,control,github.read,git)
        print(json.dumps({'outcomes':enqueue_independent(store,plan.queued(c,policy,flags,git),policy)}));return
    if op=='catch-up':
        require(len(sys.argv)==2,'Unexpected catch-up argument')
        print(json.dumps(catch_up(store,github,control,policy,flags,git)));return
    require(len(sys.argv)>=3 and sys.argv[2] in plan.PLATFORMS,'Missing queue platform')
    platform=sys.argv[2]
    if not flags[platform] or policy[platform].get('admitted') is not True:
        print(json.dumps({'state':'DISABLED','platform':platform}));return
    items=inventory(store,platform)
    if op=='recover':
        require(len(sys.argv)==3,'Unexpected recovery argument')
        print(json.dumps(recover_head(store,github,platform,items)));return
    if op=='plan':
        require(len(sys.argv)==3,'Unexpected plan argument')
        if plan.standing_floor(platform,policy,flags) is None:
            print(json.dumps({'state':'HELD_PRODUCT_PARITY','platform':platform}));return
        # Recovery is mandatory before choosing a queue head: a missed B
        # cannot be overtaken by a persisted C, even after controller restart.
        recovery=catch_up(store,github,control,policy,flags,git)
        items=inventory(store,platform)
        item,state=select(store,github,platform,items)
        blocked=[x for x in recovery if x['platform']==platform and x['state'].startswith('BLOCKED')
                 and (item is None or x['build']<=item['build'])]
        if blocked:
            print(json.dumps({'state':'BLOCKED_EARLIER_RELEASE','platform':platform,'outcomes':blocked}));return
        if item is not None:checked_item(item,control,policy,flags,github.read,git)
        result={'state':state,'item':item}
        if state=='READY':result['intent']=next_intent(store,github,item,control,worker)
        print(json.dumps(result));return
    require(len(sys.argv)>=4 and re.fullmatch(r'[1-9][0-9]{0,3}',sys.argv[3]),'Missing exact build')
    build=int(sys.argv[3]);matches=[x for x in items if x['build']==build]
    require(len(matches)==1,'No exact queued build');item=checked_item(matches[0],control,policy,flags,github.read,git)
    if op=='record-terminal':
        require(len(sys.argv)==5,'Missing attested provider receipt')
        proof=json.loads(Path(sys.argv[4]).read_text())
        print(json.dumps(record_terminal(store,github,item,proof)));return
    require(len(sys.argv)==5 and re.fullmatch(r'[1-9][0-9]{0,3}',sys.argv[4]),'Missing exact dispatch attempt')
    n=int(sys.argv[4]);intent=store.get(record_ref(item,'intent',n));require(intent is not None,'Missing immutable dispatch intent')
    if op=='send':
        first,state=select(store,github,platform,items)
        require(first==item and state=='RECONCILE','An earlier queue item remains unresolved')
        result=send(store,github,item,intent,control,worker)
    elif op=='reconcile':result=reconcile_dispatch(store,github,item,intent)
    elif op=='prove-no-send':result=prove_no_send(store,github,item,intent)
    else:raise ValueError('Unknown queue operation')
    print(json.dumps(result))

if __name__=='__main__':
    try:cli()
    except (ValueError,OSError,TypeError,KeyError,AttributeError,subprocess.CalledProcessError):
        sys.exit('Apple automatic queue evidence incomplete; no automatic retry or provider upload.')
