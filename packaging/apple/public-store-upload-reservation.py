#!/usr/bin/env python3
"""One public Store 1.0 upload allocation; immutable ref, no Apple credentials.

No admission is enabled in the template. The exact reviewed policy must
bind owner/exclusive authority and historical public-train burns. Read-only
provider observation is performed separately using the existing upload key.
"""
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys

P=Path(__file__).resolve().parent
ROOT=P.parents[1]
REPO='ocfproject-org/ocf-app'
APP='6852250373'
VERSION='1.0'
RULE=30564774
SHA=r'[0-9a-f]{40}'
DIGEST=r'[0-9a-f]{64}'
WORKFLOWS={
    'IOS': {'apple-testflight.yml','apple-internal-qa-ios.yml','apple-autonomous-qa.yml'},
    'MAC_OS': {'apple-mac-app-store.yml','apple-mac-store-autonomous-upload.yml'},
}

def load(name):
    spec=importlib.util.spec_from_file_location(name,P/(name+'.py'))
    m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m

source_admission=load('public-store-source-admission')
guard=load('autonomous-qa-github-guard')

def require(ok,message):
    if not ok:raise ValueError(message)

def canonical(obj):
    return json.dumps(obj,sort_keys=True,separators=(',',':')).encode()

def num(v):
    require(isinstance(v,str) and re.fullmatch(r'[1-9][0-9]{0,3}',v),'Invalid build number')
    return int(v)

def context(platform,env):
    require(platform in WORKFLOWS,'Wrong public platform')
    control,source,build=source_admission.context(env)
    standard='apple-testflight.yml' if platform=='IOS' else 'apple-mac-app-store.yml'
    require(env.get('GITHUB_WORKFLOW_REF')==REPO+'/.github/workflows/'+standard+'@refs/heads/main'
            and env.get('OCF_PUBLIC_UPLOAD_REQUESTED')=='true'
            and env.get('OCF_PUBLIC_UPLOAD_ENABLED')=='true'
            and env.get('OCF_PUBLIC_COMPETING_UPLOAD_ENABLED')=='false','Wrong exclusive public upload workflow/gates')
    return control,source,build

def policy(platform,source,build,path=P/'public-store-upload-policy.json'):
    d=json.loads(path.read_text())
    require(set(d)=={'schema','purpose','platforms'} and d['schema']==1
            and d['purpose']=='one exact App Store eligible upload per platform; no submission or distribution'
            and set(d['platforms'])==set(WORKFLOWS),'Invalid reviewed public upload policy')
    a=d['platforms'][platform]
    require(set(a)=={'admitted','source','build','exclusive_uploader','authority_receipt_sha256','known_burns'}
            and a['admitted'] is True and a['source']==source and a['build']==build
            and a['exclusive_uploader'] is True and isinstance(a['authority_receipt_sha256'],str)
            and re.fullmatch(DIGEST,a['authority_receipt_sha256']),'No reviewed exact exclusive-uploader authority')
    burns=a['known_burns']
    require(isinstance(burns,list) and len(set(burns))==len(burns) and all(num(n)<num(build) for n in burns),
            'Incomplete or unresolved known allocation history')
    return a

def git(*args,data=None,check=True):
    r=subprocess.run(['git','--no-replace-objects','-C',str(ROOT),*args],input=data,
                     stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    if check:require(r.returncode==0,'Git reservation operation failed')
    return r

def gh(path):
    r=subprocess.run(['gh','api',f'repos/{REPO}/'+path],stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
    require(r.returncode==0,'Independent GitHub delivery observation unavailable')
    return json.loads(r.stdout)

def independent_exclusive(platform,run,read=gh):
    # Independent actual current GitHub run observations; no competing upload
    # in progress, queued or waiting. Explicit owner policy also covers outside
    # GitHub/manual uploaders, which these read-only observations cannot see.
    for status in ('in_progress','queued','waiting','requested','pending'):
        d=read('actions/runs?status='+status+'&per_page=100')
        rows=d.get('workflow_runs')
        require(isinstance(rows,list) and d.get('total_count')==len(rows),'Incomplete current uploader inventory')
        for r in rows:
            path=r.get('path','').split('@')[0]
            if path in {'.github/workflows/'+w for w in WORKFLOWS[platform]}:
                require(r.get('id')==run,'Independent competing upload run is active')
    # Shared existing owner-reviewed protected environment. Compare exact
    # previously reviewed identity/branch/reviewer from existing policy.
    expected=json.loads((P/'mac-app-store-signed-proof-policy.json').read_text())['environment']
    e=read('environments/apple-testflight');b=read('environments/apple-testflight/deployment-branch-policies')
    require(e.get('name')=='apple-testflight' and e.get('id')==expected['id']
            and e.get('can_admins_bypass') is False
            and e.get('deployment_branch_policy')=={'protected_branches':False,'custom_branch_policies':True},'Existing protected environment changed')
    rules=e.get('protection_rules',[])
    require(sorted(r.get('type') for r in rules)==['branch_policy','required_reviewers'],'Existing reviewer protection changed')
    reviewers=next(r['reviewers'] for r in rules if r['type']=='required_reviewers')
    require(len(reviewers)==1 and reviewers[0].get('type')=='User'
            and reviewers[0]['reviewer'].get('id')==expected['reviewer_id']
            and reviewers[0]['reviewer'].get('login')==expected['required_reviewers'][0],'Existing owner reviewer changed')
    rows=b.get('branch_policies',[])
    require(b.get('total_count')==1 and len(rows)==1 and rows[0].get('id')==expected['branch_policy_id']
            and rows[0].get('name')=='main' and rows[0].get('type')=='branch','Existing main-only environment changed')

def immutable():
    cfg=json.loads((P/'autonomous-qa-policy.json').read_text())['ledger']
    require(cfg['immutable_rule']==RULE and cfg['pinned_rules']['immutable']['id']==RULE,'Immutable rule identity changed')
    guard.verify_remote_pinned_protection(cfg['pinned_rules']['immutable'])

def prefix(platform):
    return f'refs/tags/ocf-apple-ledger/v1/public-upload-app-{APP}-{platform}-{VERSION}-'

def refs(platform):
    p=prefix(platform);lines=git('ls-remote','--refs','origin',p+'*').stdout.decode().splitlines();out={}
    for line in lines:
        obj,ref=line.split('\t')
        require(re.fullmatch(SHA,obj) and ref.startswith(p),'Malformed immutable public reservation')
        n=ref[len(p):];num(n)
        require(n not in out,'Duplicate immutable public allocation')
        out[n]=obj
    return out

def row(platform,control,source,build,run,authority):
    return {'schema':1,'app':APP,'bundle':'org.ocfproject.ocf','platform':platform,
            'marketing':VERSION,'build':build,'audience':'APP_STORE_ELIGIBLE',
            'source':source,'control':control,'run':run,'attempt':1,
            'purpose':'ONE_USE_PUBLIC_STORE_UPLOAD','authority_receipt_sha256':authority}

def readback(platform,expected):
    n=expected['build'];found=refs(platform);obj=found.get(n)
    require(obj is not None,'No exact immutable public reservation')
    git('fetch','--no-tags','origin',prefix(platform)+n)
    require(git('cat-file','-t',obj).stdout.strip()==b'blob'
            and git('cat-file','blob',obj).stdout==canonical(expected),'Reservation is not owned by this exact run')
    require(refs(platform)==found,'Immutable reservation inventory changed')
    prior=sorted((x for x in found if x!=n),key=num)
    require(all(num(x)<num(n) for x in prior),'Equal or greater reservation exists')
    return prior

def reserve(platform,expected):
    n=expected['build'];found=refs(platform)
    require(all(num(x)<num(n) for x in found),'Public build already consumed or a later allocation exists')
    blob=git('hash-object','-w','--stdin',data=canonical(expected)).stdout.decode().strip()
    require(re.fullmatch(SHA,blob) and git('cat-file','-t',blob).stdout.strip()==b'blob','Invalid immutable reservation object')
    dest=prefix(platform)+n
    result=git('push','--porcelain','origin',blob+':'+dest,check=False)
    require(result.returncode==0,'Atomic reservation failed; no retry')
    saw=[s for s in result.stdout.decode().splitlines() if s.startswith('*\t') and ('\t[new tag]' in s or '\t[new reference]' in s)]
    require(len(saw)==1 and saw[0].split('\t')[1].endswith(':'+dest),'No new immutable ref confirmation')
    return readback(platform,expected)

def no_send_prior(platform,n,obj,read=gh):
    """Only an exact independently observed never-started provider step closes
    a prior burn. The immutable tag remains; ambiguous attempted validation or
    upload must be reconciled at Apple, never guessed from workflow failure."""
    git('fetch','--no-tags','origin',prefix(platform)+n)
    require(git('cat-file','-t',obj).stdout.strip()==b'blob','Prior public reservation is not a direct blob')
    raw=git('cat-file','blob',obj).stdout;record=json.loads(raw)
    require(isinstance(record,dict) and raw==canonical(record),'Prior public reservation is not canonical')
    expected=row(platform,record.get('control'),record.get('source'),n,record.get('run'),record.get('authority_receipt_sha256'))
    require(record==expected and re.fullmatch(SHA,record['control']) and re.fullmatch(SHA,record['source'])
            and type(record['run']) is int and record['run']>0 and re.fullmatch(DIGEST,record['authority_receipt_sha256']),'Prior public reservation identity incomplete')
    run=read('actions/runs/'+str(record['run']))
    path='.github/workflows/'+('apple-testflight.yml' if platform=='IOS' else 'apple-mac-app-store.yml')
    require(run.get('id')==record['run'] and run.get('head_sha')==record['control']
            and run.get('head_branch')=='main' and run.get('event')=='workflow_dispatch'
            and run.get('run_attempt')==1 and run.get('path','').split('@')[0]==path,
            'Prior upload run identity changed')
    if run.get('status')!='completed':return False
    data=read('actions/runs/'+str(record['run'])+'/jobs?filter=latest&per_page=100');jobs=data.get('jobs')
    require(isinstance(jobs,list) and data.get('total_count')==len(jobs),'Incomplete prior actual job observation')
    candidates=[j for j in jobs if j.get('name')=='candidate']
    if len(candidates)!=1:return False
    j=candidates[0]
    require(j.get('run_id')==record['run'] and j.get('head_sha')==record['control']
            and j.get('status')=='completed','Wrong prior terminal candidate job')
    step='Validate with Apple and upload the verified IPA' if platform=='IOS' else 'Validate and upload only the exact verified package'
    matches=[x for x in j.get('steps',[]) if x.get('name')==step]
    return len(matches)==1 and matches[0].get('status')=='completed' and matches[0].get('conclusion')=='skipped'


def admission(platform,op):
    control,source,build=context(platform,os.environ);run=int(os.environ['GITHUB_RUN_ID'])
    q=source_admission.queue_evidence(os.environ)
    source_admission.verify_git(control,source,build,queued=q)
    if q is None:a=policy(platform,source,build)
    else:
        item=q['item'];require(item['platform']==platform and item['source']==source and item['build']==num(build),'Wrong standing upload allocation')
        a={'authority_receipt_sha256':item['authority_receipt_sha256'],'known_burns':[]}
    independent_exclusive(platform,run)
    immutable()
    expected=row(platform,control,source,build,run,a['authority_receipt_sha256'])
    found=reserve(platform,expected) if op=='reserve' else readback(platform,expected)
    # Exact skipped provider steps can be reconciled as consumed-not-sent.
    # Keep all other prior burns for the mandatory provider VALID check.
    actual=refs(platform)
    closed={n for n in found if no_send_prior(platform,n,actual[n])}
    return sorted((set(found)|set(a['known_burns']))-closed,key=num)

if __name__=='__main__':
    try:
        require(len(sys.argv)==3 and sys.argv[1] in ('reserve','verify'),'Unknown reservation operation')
        prior=admission(sys.argv[2],sys.argv[1]);print(json.dumps(prior,separators=(',',':')))
    except (ValueError,OSError,TypeError,KeyError,AttributeError,subprocess.CalledProcessError):
        sys.exit('Exact immutable public upload reservation or exclusive authority not verified; no upload.')
