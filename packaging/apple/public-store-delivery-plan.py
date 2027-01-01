#!/usr/bin/env python3
"""Credential-free Apple Store delivery event admission and queue planning.

Pure planner; does not publish, reserve an upload, sign, submit, or dispatch.
Wire the plan to the reviewed immutable queue writer and standing qualification
only after each platform's first real Store eligibility has been demonstrated.
"""
import importlib
import json
import re
import sys
from pathlib import Path

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
history=importlib.import_module('public_release_history')
REPO='ocfproject-org/ocf-app'
REPO_ID=1481042039
ORIGIN='.github/workflows/app-release-candidates.yml'
PLATFORMS={'IOS':'apple-testflight.yml','MAC_OS':'apple-mac-app-store.yml','TV_OS':'apple-tvos-store-autonomous.yml'}
CANDIDATE_JOBS={'IOS':'candidate','MAC_OS':'candidate','TV_OS':'signed-candidate'}
UPLOAD_STEPS={'IOS':'Validate with Apple and upload the verified IPA','MAC_OS':'Validate and upload only the exact verified package','TV_OS':'Validate and upload exact verified TV candidate once; reconcile actual processing'}
SHA=re.compile(r'[0-9a-f]{40}\Z')
ALPHA=re.compile(r'v0\.1\.0-alpha\.([1-9][0-9]{0,3})\Z')
ACTIVE={'queued','requested','waiting','pending','in_progress'}
TERMINAL={'VALID_ELIGIBLE','BURNED_NOT_SENT','SUPERSEDED'}

def require(ok,message):
    if not ok:raise ValueError(message)


def verified_origin(run_id, control, read, git):
    require(type(run_id) is int and run_id>0 and SHA.fullmatch(control),'Invalid exact release event')
    row=read(f'actions/runs/{run_id}')
    source=row.get('head_sha','')
    require(row.get('id')==run_id and row.get('path','').split('@')[0]==ORIGIN
            and row.get('repository',{}).get('id')==REPO_ID and row.get('head_repository',{}).get('id')==REPO_ID
            and row.get('head_branch')=='main' and row.get('event')=='push' and row.get('status')=='completed'
            and row.get('conclusion')=='success' and row.get('run_attempt')==1 and SHA.fullmatch(source),
            'Not the exact successful original main release run')
    require(source in git('rev-list','--first-parent',control).splitlines(),'Published product not on current protected first-parent chain')
    jobs=read(f'actions/runs/{run_id}/attempts/1/jobs?per_page=100')
    rows=jobs.get('jobs')
    require(isinstance(rows,list) and jobs.get('total_count')==len(rows),'Incomplete exact release job inventory')
    h=[j for j in rows if j.get('name')=='Confirm complete immutable published history']
    tags=[x for x in git('tag','--points-at',source).splitlines() if ALPHA.fullmatch(x)]
    # Metadata/changelog-only main maintenance does not create a new release.
    if not tags and (not h or len(h)==1 and h[0].get('conclusion')=='skipped'):
        return None
    require(len(tags)==1 and len(h)==1 and h[0].get('status')=='completed' and h[0].get('conclusion')=='success'
            and h[0].get('run_id')==run_id and h[0].get('head_sha')==source,'Ordinary published release proof missing')
    tag=tags[0];build=int(ALPHA.fullmatch(tag)[1])
    remote=read('git/ref/tags/'+tag)
    require(remote.get('ref')=='refs/tags/'+tag and remote.get('object',{}).get('type')=='commit' and remote['object'].get('sha')==source,
            'Exact immutable lightweight product tag changed')
    release=read('releases/tags/'+tag)
    history.verified_entry(release,source)
    require(type(release.get('id')) is int and release['id']>0,'Missing actual published release id')
    return {'origin_run':run_id,'source':source,'tag':tag,'build':build,'release_id':release['id']}


def standing_eligible(platform, candidate, policy, flags):
    require(platform in PLATFORMS,'Unadmitted platform')
    s=policy.get(platform,{})
    # Activation is a reviewed platform capability, not a human per-build pin.
    # Same release can advance one enabled target while another remains held.
    return (s.get('admitted') is True and s.get('exclusive_uploader') is True
            and s.get('marketing')=='1.0' and s.get('first_eligible_build_verified') is True
            and type(s.get('minimum_build')) is int and candidate['build']>=s['minimum_build']
            and isinstance(s.get('authority_receipt_sha256'),str)
            and re.fullmatch(r'[0-9a-f]{64}',s['authority_receipt_sha256']) is not None
            and flags.get(platform) is True)


def queued(candidate, policy, flags):
    if candidate is None:return []
    return [dict(candidate,platform=p,marketing='1.0',audience='APP_STORE_ELIGIBLE')
            for p in PLATFORMS if standing_eligible(p,candidate,policy,flags)]


def next_delivery(platform, records):
    """Select the first unresolved queue record, never leapfrog unknown send.

    Records must already have been independently reconstructed from the
    reviewed immutable per-platform queue/dispatch/burn ledger and actual
    Github/provider receipts. This does not prove record storage/authenticity.
    """
    require(platform in PLATFORMS,'Unadmitted platform')
    entries=[r for r in records if r['platform']==platform]
    require(len({r['build'] for r in entries})==len(entries),'Duplicate queue build')
    for row in sorted(entries,key=lambda r:r['build']):
        state=row['state']
        if state in TERMINAL:continue
        require(state in ('QUEUED','DISPATCH_INTENT','DISPATCHED','RESERVED','ACCEPTED_PROCESSING','UNKNOWN'),'Unexpected delivery state')
        if state=='QUEUED':return row
        return None
    return None


def dispatch_inputs(platform, item, control):
    require(platform in PLATFORMS and item['platform']==platform and SHA.fullmatch(control)
            and SHA.fullmatch(item['source']) and item['tag']==f"v0.1.0-alpha.{item['build']}"
            and item['marketing']=='1.0' and item['audience']=='APP_STORE_ELIGIBLE'
            and type(item['origin_run']) is int and item['origin_run']>0,'Invalid exact queued platform delivery')
    # New origin_run input must be read back and verified by the existing
    # protected Store workflow before its immutable upload reservation.
    if platform=='TV_OS':
        return {'workflow':PLATFORMS[platform],'ref':'main','inputs':{
            'reviewed_product_sha':item['source'],'reviewed_workflow_sha':control,
            'build_number':str(item['build']),'origin_release_run_id':str(item['origin_run']),'mode':'upload'}}
    field='upload_to_testflight' if platform=='IOS' else 'upload_to_app_store_connect'
    return {'workflow':PLATFORMS[platform],'ref':'main','inputs':{
        'reviewed_sha':item['source'],'reviewed_control_sha':control,
        'version':'1.0','build_number':str(item['build']),
        'origin_release_run_id':str(item['origin_run']),field:'true'}}
