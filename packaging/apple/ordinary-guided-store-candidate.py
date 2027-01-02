#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Source-bound ordinary Store candidate preparation only (not App Review admission)."""
from hashlib import sha256
from importlib import import_module
import io
import json
from pathlib import Path
import re
import stat
import subprocess
import zipfile

ROOT=Path(__file__).resolve().parents[2]
SELF='packaging/apple/ordinary-guided-store-candidate.py'
SOURCES_PROOF='packaging/apple/ordinary-apple-sources-proof.py'
POLICY='packaging/apple/ordinary-guided-store-candidate-policy.json'
STANDING='packaging/apple/public-store-delivery-standing-policy.json'
CAP='packaging/apple/production-feature-capabilities.json'
ROUTES={'ios-testflight':'ios','macos-store':'macos'}
REPO_ID=1481042039
PROOF_WORKFLOW='.github/workflows/apple-guided-native-host-proof.yml'
MEMBER='ocf-guided-apple-host-receipt.json'
LIMIT=128*1024
# Review the complete application-facing source domains, not just the renderer.
# Derived changelogs and the policy/receipt itself are outside this projection.
PROJECTION=('lib','native','pubspec.yaml','pubspec.lock','docs/third-party',
            'android/app/src/stillwater/assets','packaging/audio-sources',
            'packaging/prepare-apple-guided-visual.py','packaging/check-guided-release-content.py',
            'packaging/apple/guided-delivery-admission.py','packaging/apple/production-feature-plumbing.py',
            SELF,SOURCES_PROOF,CAP,'packaging/apple/prepare-production.py','packaging/apple/signed-mac-sources-ui',
            'packaging/apple/signing.sh','packaging/apple/mac-app-store-signing-core-v2.sh')
# This core must be byte-identical to the actual independently hosted proof.
CORE=('native/apple/GuidedVisualHost.swift','native/apple/GuidedVisualContract.swift',
      'native/apple/GuidedVisualDocuments.swift','lib/guided_native_viewport.dart',
      'android/app/src/stillwater/assets/stillwater/index.html',
      'android/app/src/stillwater/assets/stillwater-light-box/index.html',
      'android/app/src/stillwater/assets/stillwater-paths/index.html',
      'docs/third-party/stillwater','docs/third-party/stillwater-light-box','docs/third-party/stillwater-paths')
SOURCE_CORE=('native/audio_sources/apple','native/audio_sources/mega_folder_protocol.h',
             'native/audio_sources/mega_folder_session.cpp','native/audio_sources/mega_folder_session.h',
             'native/audio_sources/Package.swift','packaging/audio-sources/prepare-mega-apple-package.sh')


def require(ok,msg):
    if not ok:raise ValueError(msg)

def unique(pairs):
    result={}
    for k,v in pairs:
        require(k not in result,'Duplicate ordinary guided candidate member');result[k]=v
    return result

def parse(raw):return json.loads(raw,object_pairs_hook=unique)
def digest(raw):return sha256(raw).hexdigest()
def hexstr(v,n):return isinstance(v,str) and re.fullmatch('[a-f0-9]{'+str(n)+'}',v) and set(v)!={'0'}
def git(*args):return subprocess.check_output(['git','--no-replace-objects','-C',str(ROOT),*args])

def projection(source,platform,*,read_git=git):
    require(hexstr(source,40) and platform in ROUTES.values(),'Wrong ordinary candidate source')
    raw=read_git('ls-tree','-r','-z',source,'--',*PROJECTION,platform)
    require(bool(raw),'Product candidate source projection absent')
    return digest(raw)

def anchor_for(route,control,source,build,raw,row,*,read_git=git):
    # The existing ordinary queue independently checks the actual protected
    # source, floor and immutable dispatch. Rebind the reviewed projection to
    # that same real published anchor, not a guessed future candidate/source.
    policy=parse(read_git('show',control+':'+STANDING));platform={'ios-testflight':'IOS','macos-store':'MAC_OS'}[route]
    require(type(policy.get('schema')) is int and policy['schema']==1,'Invalid exact standing policy')
    p=policy['platforms'][platform]['product_parity']
    require(type(p) is dict and set(p)=={'qualified_source','minimum_build','receipt_sha256'} and hexstr(p['qualified_source'],40) and hexstr(p['receipt_sha256'],64) and type(p['minimum_build']) is int and 0<p['minimum_build']<=build,'Actual reviewed parity floor remains held')
    anchor=p['qualified_source'];tag='refs/tags/v0.1.0-alpha.'+str(p['minimum_build'])
    require(read_git('cat-file','-t',tag).strip()==b'commit' and read_git('rev-parse',tag).decode().strip()==anchor and anchor in read_git('rev-list','--first-parent',source).decode().splitlines(),'Actual reviewed parity floor is not on exact product ancestry')
    require(read_git('show',anchor+':'+POLICY)==raw and read_git('show',anchor+':'+SELF)==Path(__file__).read_bytes(),'Ordinary feature policy/helper differs from the reviewed parity anchor')
    require(projection(anchor,ROUTES[route],read_git=read_git)==row['product_projection_sha256'],'Ordinary guided parity anchor projection is not independently reviewed')
    return anchor,p['receipt_sha256']


def policy(raw,route):
    if raw is None:return None
    v=parse(raw)
    require(type(v) is dict and set(v)=={'schema','routes'} and type(v['schema']) is int and v['schema']==1 and type(v['routes']) is dict and set(v['routes'])==set(ROUTES),'Invalid ordinary guided candidate policy')
    source_gate=import_module('ordinary-apple-sources-proof')
    for r,row in v['routes'].items():
        if row is None:continue
        require(type(row) is dict and set(row)=={'product_projection_sha256','host_source','host_run','host_job','artifact_id','artifact_sha256','provider_metadata_sha256','sources_evidence'} and hexstr(row['host_source'],40) and all(hexstr(row[k],64) for k in ('product_projection_sha256','artifact_sha256','provider_metadata_sha256')) and all(type(row[k]) is int and row[k]>0 for k in ('host_run','host_job','artifact_id')),'Invalid independently reviewed ordinary guided candidate pin')
        source_gate.record(row['sources_evidence'],ROUTES[r])
    return v['routes'][route]

def proof_path(route):return 'packaging/evidence/ordinary-apple-guided/'+route+'-host.zip'
def metadata_path(route):return 'packaging/evidence/ordinary-apple-guided/'+route+'-provider.json'
def sources_path(route):return 'packaging/evidence/ordinary-apple-guided/'+route+'-sources.zip'
def sources_metadata_path(route):return 'packaging/evidence/ordinary-apple-guided/'+route+'-sources-provider.json'

def archived_provider(raw,row):
    # Protected review independently reads back the live API and stores this
    # exact public metadata projection with the original ZIP. Signing reads
    # the immutable published bytes: expiry must not force a new native proof.
    require(0<len(raw)<=LIMIT and digest(raw)==row['provider_metadata_sha256'],'Reviewed provider metadata differs')
    values=parse(raw)
    paths={'actions/runs/'+str(row['host_run']),'actions/jobs/'+str(row['host_job']),'actions/artifacts/'+str(row['artifact_id'])}
    require(type(values) is dict and set(values)==paths,'Reviewed provider metadata inventory differs')
    return lambda path:json.dumps(values[path],sort_keys=True,separators=(',',':')).encode()


def verify_host_zip(raw,row,platform,*,get):
    """Original ZIP is durably reviewed and tracked, not downloaded during signing."""
    require(0<len(raw)<=LIMIT and digest(raw)==row['artifact_sha256'],'Original reviewed guided host ZIP mismatch')
    source=row['host_source'];runid=row['host_run'];jobid=row['host_job'];aid=row['artifact_id']
    run=parse(get('actions/runs/'+str(runid)))
    require(all(run.get(k)==v for k,v in {'id':runid,'head_sha':source,'event':'pull_request','head_branch':'supervisor/guided-apple-native-successor-20261231','run_attempt':1,'status':'completed','conclusion':'success'}.items()) and run.get('path','').split('@')[0]==PROOF_WORKFLOW and run.get('repository',{}).get('id')==REPO_ID and run.get('head_repository',{}).get('id')==REPO_ID,'Actual independently hosted guided run absent')
    job=parse(get('actions/jobs/'+str(jobid)))
    require(all(job.get(k)==v for k,v in {'id':jobid,'run_id':runid,'head_sha':source,'name':'aggregate','status':'completed','conclusion':'success'}.items()),'Actual aggregate job absent')
    for step in ('Validate both exact actual same-run native phase witnesses','Preserve only bounded public-safe complete native proof receipt'):
        matches=[s for s in job.get('steps',[]) if s.get('name')==step]
        require(len(matches)==1 and matches[0].get('conclusion')=='success','Actual aggregate verification job step absent')
    a=parse(get('actions/artifacts/'+str(aid)));w=a.get('workflow_run',{})
    require(a.get('id')==aid and a.get('name')=='ocf-apple-guided-native-'+platform+'-'+source and a.get('digest')=='sha256:'+row['artifact_sha256'] and a.get('size_in_bytes')==len(raw) and w.get('id')==runid and w.get('head_sha')==source and w.get('repository_id')==REPO_ID and w.get('head_repository_id')==REPO_ID,'Actual reviewed guided host artifact metadata differs')
    # The exact original bytes survive artifact download expiry. Never infer
    # that a previously downloaded ZIP is a new hosted/runtime verification.
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        rows=z.infolist()
        require(len(rows)==1 and rows[0].filename==MEMBER and not rows[0].is_dir() and not rows[0].flag_bits&1 and stat.S_IFMT(rows[0].external_attr>>16) in (0,stat.S_IFREG) and 0<rows[0].file_size<=16384,'Unexpected actual guided host ZIP member')
        actual=parse(z.read(rows[0]))
    host=import_module('verify-guided-native-host-receipt')
    require(actual==host.verify(actual['unmarked'],actual['marked'],platform,source),'Actual guided host evidence does not validate')
    return actual

def inputs(archive,route,control,source,build,read_source,env,*,read_git=git):
    """Return None for legacy held/unmarked, otherwise exact ordinary candidate inputs.

    Caller is the ordinary source-admitted workflow, not a standalone signer.
    Existing legacy full delivery policy and all provider/one-use gates remain.
    """
    raw=read_source(POLICY,optional=True)
    if raw is None:
        require(not (archive/POLICY).exists() and not (archive/POLICY).is_symlink(),'Untracked ordinary guided candidate policy')
        return None
    gate=import_module('guided-delivery-admission')
    require(gate.assets.regular(archive,POLICY,16384)==raw,'Ordinary guided policy differs from exact published product')
    row=policy(raw,route)
    if row is None:return None
    require(re.fullmatch('[1-9][0-9]*',env.get('OCF_ORIGIN_RELEASE_RUN_ID','')) and hexstr(env.get('OCF_DELIVERY_QUEUE_INTENT_SHA256'),64),'Ordinary candidate must use the verified standing Store queue')
    require(read_source(SELF)==Path(__file__).read_bytes() and gate.assets.regular(archive,SELF)==read_source(SELF),'Ordinary candidate helper differs from selected product')
    platform=ROUTES[route]
    # Queue source admission already independently verifies exact protected
    # control, first-parent product, immutable public tag and actual dispatch.
    d={'source':source,'build':build,'tag':f'v0.1.0-alpha.{build}','native_marketing_version':'1.0'}
    require(gate.check_context(d,route,{**env,'OCF_APPROVED_WORKFLOW_SHA':control})==control,'Wrong ordinary production candidate context')
    anchor,review=anchor_for(route,control,source,build,raw,row,read_git=read_git)
    for path in CORE:
        require(read_git('ls-tree','-r','-z',row['host_source'],'--',path)==read_git('ls-tree','-r','-z',source,'--',path)!=b'','Guided core differs from actual hosted proof: '+path)
    source_review=row['sources_evidence']
    for path in SOURCE_CORE:
        require(read_git('ls-tree','-r','-z',source_review['source'],'--',path)==read_git('ls-tree','-r','-z',anchor,'--',path)==read_git('ls-tree','-r','-z',source,'--',path)!=b'','Sources core requires new independently reviewed parity anchor: '+path)
    source_gate=import_module('ordinary-apple-sources-proof')
    require(read_source(SOURCES_PROOF)==Path(source_gate.__file__).read_bytes() and gate.assets.regular(archive,SOURCES_PROOF)==read_source(SOURCES_PROOF) and read_git('show',anchor+':'+SOURCES_PROOF)==read_source(SOURCES_PROOF),'Reviewed Sources evidence helper differs')
    sp=sources_path(route);mp=sources_metadata_path(route);source_zip=read_source(sp);source_metadata=read_source(mp)
    require(gate.assets.regular(archive,sp,LIMIT)==source_zip and gate.assets.regular(archive,mp,LIMIT)==source_metadata,'Original Sources proof differs from published product')
    source_state=source_gate.verify(source_zip,source_metadata,source_review,platform)
    path=proof_path(route);proof=read_source(path)
    require(gate.assets.regular(archive,path,LIMIT)==proof,'Actual reviewed host ZIP differs from exact product')
    metadata=read_source(metadata_path(route))
    require(gate.assets.regular(archive,metadata_path(route),LIMIT)==metadata,'Actual reviewed provider metadata differs from exact product')
    verify_host_zip(proof,row,platform,get=archived_provider(metadata,row))
    channel=f'apple-{platform}-production'
    # The independently staged published history and locale payload are
    # verified by the existing ordinary stage; derive pins from those bytes.
    locale=gate.locale.receipt(gate.locale.load_pins(),channel,source,f'0.1.0-alpha.{build}',build)
    locale_raw=gate.locale.encode(locale)
    require(gate.assets.regular(archive,gate.locale.RECEIPT)==locale_raw,'Exact ordinary staged locale receipt differs')
    frozen=gate.assets.regular(archive,'CHANGELOG.md')
    temp=env.get('RUNNER_TEMP','');require(bool(temp),'Missing isolated ordinary public stage')
    stage=Path(temp)/'ocf-apple-public-stage'
    require(gate.assets.regular(stage,'notes/bundled-changelog.md')==frozen,'Exact verified public frozen history differs')
    d.update({'locale_receipt_sha256':digest(locale_raw),'frozen_history_sha256':digest(frozen),
              'qualification':'ordinary-store-candidate-only','reviewed_host':row,'reviewed_anchor':anchor,'reviewed_parity_receipt_sha256':review,'sources_proof_state':source_state,
              'physical_verified':False,'upgrade_verified':False,'picker_verified':False,
              'app_review_authorized':False,'distribution_authorized':False})
    return gate,d,channel
