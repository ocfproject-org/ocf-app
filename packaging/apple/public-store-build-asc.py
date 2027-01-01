#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Observation of the existing OCF Store 1.0 drafts and exact builds; GET only.
Never reserves, signs, uploads, attaches, submits or changes any account setting.
Processed history is mandatory. Typed pending-history scope denials can be
reported as unknown, never as empty. The protected exclusive-uploader ledger,
not this observation, decides whether a fresh immutable allocation may proceed.
"""
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import urllib.parse

HERE = Path(__file__).resolve().parent

def load(name):
    spec = importlib.util.spec_from_file_location(name, HERE / (name + '.py'))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod

asc = load('internal-qa-asc')
metadata = load('store-required-metadata')
APP, BUNDLE, VERSIONS = metadata.APP, metadata.BUNDLE, metadata.VERSIONS
VERSION, AUDIENCE = '1.0', 'APP_STORE_ELIGIBLE'
# Upload alone never replaces a selected review build or a released train.
UPLOAD_STATES={'PREPARE_FOR_SUBMISSION','WAITING_FOR_REVIEW','IN_REVIEW','PENDING_DEVELOPER_RELEASE','REJECTED','METADATA_REJECTED','DEVELOPER_REJECTED','INVALID_BINARY'}
FIELDS = 'version,processingState,buildAudienceType,expired,usesNonExemptEncryption'
require = asc.require


def scope_entry(path, params=None):
    allowed = {'/v1/apps', '/v1/builds', f'/v1/apps/{APP}/appStoreVersions',
               f'/v1/apps/{APP}/betaGroups', f'/v1/apps/{APP}/buildUploads',
               f'/v1/apps/{APP}/relationships/buildUploads',
               *(f'/v1/appStoreVersions/{v}/build' for v in VERSIONS.values())}
    require(path in allowed or re.fullmatch(r'/v1/buildUploads/[A-Za-z0-9-]{1,128}',path), 'Unexpected public Store GET')
    scoped = {k: v for k, v in (params or {}).items() if k not in ('limit', 'cursor', 'sort')}
    return 'GET '+path+('?' + urllib.parse.urlencode(scoped, safe='[],') if scoped else '')
asc.scope_entry = scope_entry


def number(value):
    require(isinstance(value,str) and re.fullmatch(r'[1-9][0-9]{0,3}',value), 'Invalid exact build number')
    return int(value)


def attrs(row, kind, ident=None):
    require(isinstance(row,dict) and row.get('type')==kind and isinstance(row.get('id'),str)
            and re.fullmatch(r'[A-Za-z0-9-]{1,128}',row['id']) and
            (ident is None or row['id']==ident) and isinstance(row.get('attributes'),dict), 'Wrong resource identity')
    return row['attributes']


def draft(key, platform, read, *, upload_only=False):
    require(platform in VERSIONS,'Unexpected platform')
    rows=read(key,'/v1/apps',{'filter[bundleId]':BUNDLE,'fields[apps]':'bundleId','limit':'2'})
    require(len(rows)==1 and attrs(rows[0],'apps',APP).get('bundleId')==BUNDLE,'Wrong exact app')
    rows=read(key,f'/v1/apps/{APP}/appStoreVersions',{'filter[platform]':platform,'filter[versionString]':VERSION,
        'fields[appStoreVersions]':'platform,versionString,appStoreState,releaseType','limit':'2'})
    require(len(rows)==1,'Expected one existing draft')
    a=attrs(rows[0],'appStoreVersions',VERSIONS[platform])
    require(a.get('platform')==platform and a.get('versionString')==VERSION and a.get('appStoreState') in (UPLOAD_STATES if upload_only else {'PREPARE_FOR_SUBMISSION'})
            and a.get('releaseType')=='AFTER_APPROVAL','Existing editable Store 1.0 not verified')
    for row in read(key,f'/v1/apps/{APP}/betaGroups',{'fields[betaGroups]':'hasAccessToAllBuilds,publicLinkEnabled','limit':'200'}):
        a=attrs(row,'betaGroups')
        require(a.get('hasAccessToAllBuilds') is False and a.get('publicLinkEnabled') in (False,None),'Automatic or public assignment not reconciled')
    return VERSIONS[platform]


def builds(key,platform,read,build=None):
    params={'filter[app]':APP,'filter[preReleaseVersion.version]':VERSION,'filter[preReleaseVersion.platform]':platform,
            'fields[builds]':FIELDS,'limit':'200' if build is None else '2'}
    if build is not None:params['filter[version]']=build
    rows=read(key,'/v1/builds',params)
    require(len({row['id'] for row in rows})==len(rows),'Duplicate build identity')
    for row in rows:number(attrs(row,'builds').get('version'))
    return rows


def pending_uploads(key,platform,read,one):
    fields='cfBundleShortVersionString,cfBundleVersion,platform'
    try:
        uploads=read(key,f'/v1/apps/{APP}/buildUploads',{'filter[platform]':platform,
            'fields[buildUploads]':fields,'limit':'100'})
    except asc.ScopeMismatch:
        try:
            links=read(key,f'/v1/apps/{APP}/relationships/buildUploads',{'limit':'200'})
        except asc.ScopeMismatch:
            # Not a clear/empty history, no authorization. Only a caller
            # independently verifying exclusive-uploader and immutable positive
            # reservation can act on this explicitly unknown observation.
            return None,'BOTH_EXACT_SCOPE_MISMATCHES'
        seen=set();uploads=[]
        for link in links:
            require(isinstance(link,dict) and link.get('type')=='buildUploads'
                    and isinstance(link.get('id'),str) and re.fullmatch(r'[A-Za-z0-9-]{1,128}',link['id'])
                    and link['id'] not in seen,'Unexpected upload relationship')
            uid=link['id'];seen.add(uid)
            document=one(key,f'/v1/buildUploads/{uid}',{'fields[buildUploads]':fields})
            require(isinstance(document,dict) and isinstance(document.get('data'),dict),'Incomplete upload detail')
            row=document['data'];a=attrs(row,'buildUploads',uid)
            require(a.get('platform') in ('IOS','MAC_OS','TV_OS','VISION_OS'),'Unexpected upload detail platform')
            if a['platform']==platform:uploads.append(row)
    return uploads,'AUTHORITATIVE_RECONCILED'


def preflight(key,platform,build,read=asc.get,prior_burns=(),one=asc.get_document,*,upload_only=False):
    n=number(build); vid=draft(key,platform,read,upload_only=upload_only); rows=builds(key,platform,read)
    require(all(number(row['attributes']['version'])<n for row in rows),'Equal or higher build exists')
    pending,pending_status=pending_uploads(key,platform,read,one)
    uploads=() if pending is None else pending
    require(len({row['id'] for row in uploads})==len(uploads),'Duplicate upload identity')
    for row in uploads:
        a=attrs(row,'buildUploads')
        require(a.get('platform')==platform and isinstance(a.get('cfBundleShortVersionString'),str),'Wrong upload platform or version')
        used=number(a.get('cfBundleVersion'))
        require(a['cfBundleShortVersionString']!=VERSION or used<n,'Existing or pending upload equal/higher')
    for burned in prior_burns:
        require(number(burned)<n,'Ledger already reserved equal/higher build')
        exact=[r['attributes'] for r in rows if r['attributes']['version']==burned]
        require(len(exact)==1 and exact[0].get('processingState')=='VALID' and
                exact[0].get('buildAudienceType')==AUDIENCE,'Earlier immutable upload unresolved')
    return {'platform':platform,'version':VERSION,'version_record_id':vid,'build':build,
            'history_checked':pending is not None,'processed_history_checked':True,
            'pending_history_status':pending_status,'exclusive_ledger_required':True,'upload_authorized':False}


def observe(key,platform,build,read=asc.get,one=asc.get_document):
    number(build);vid=draft(key,platform,read);rows=builds(key,platform,read,build)
    require(len(rows)<=1,'Ambiguous exact build')
    selected=one(key,f'/v1/appStoreVersions/{vid}/build',{'fields[builds]':FIELDS})
    require(isinstance(selected,dict) and 'data' in selected,'Selected build relationship unknown')
    current=selected['data']
    if current is not None:attrs(current,'builds')
    out={'platform':platform,'version':VERSION,'version_record_id':vid,'build':build,'build_id':None,
         'processing':'NOT_OBSERVED','audience':None,'eligible':False,'attached':False,
         'selected_build_id':current['id'] if current is not None else None,'submission_authorized':False,
         'uses_non_exempt_encryption':None}
    if rows:
        row=rows[0];a=attrs(row,'builds');state=a.get('processingState');audience=a.get('buildAudienceType')
        require(a.get('version')==build and isinstance(a.get('expired'),bool) and state in
                ('PROCESSING','VALID','FAILED','INVALID') and audience in (None,'INTERNAL_ONLY',AUDIENCE),'Unknown exact build state')
        attached=current is not None and current['id']==row['id']
        if attached:require(current['attributes'].get('version')==build and current['attributes'].get('buildAudienceType')==audience,'Selected relationship changed')
        out.update(build_id=row['id'],processing=state,audience=audience,
                   eligible=state=='VALID' and audience==AUDIENCE and not a['expired'],attached=attached,
                   uses_non_exempt_encryption=a.get('usesNonExemptEncryption') if isinstance(a.get('usesNonExemptEncryption'),bool) else None)
    return out


def await_eligible(key,platform,build,read=asc.get,clock=time.monotonic,sleep=time.sleep,*,upload_only=False):
    number(build);draft(key,platform,read,upload_only=upload_only)
    deadline=clock()+300
    while clock()<deadline:
        rows=builds(key,platform,read,build)
        require(len(rows)<=1,'Ambiguous exact build')
        if rows:
            a=attrs(rows[0],'builds')
            require(a.get('version')==build and a.get('expired') is False and
                    a.get('processingState') in ('PROCESSING','VALID') and
                    a.get('buildAudienceType') in (None,AUDIENCE),'Wrong or failed exact Store build')
            if a['processingState']=='VALID':
                require(a['buildAudienceType']==AUDIENCE,'Apple did not admit Store eligible audience')
                draft(key,platform,read,upload_only=upload_only)
                return {'platform':platform,'version':VERSION,'build':build,'build_id':rows[0]['id'],
                        'eligible':True,'processing':'VALID','audience':AUDIENCE,
                        'submission_authorized':False}
        sleep(15)
    return {'platform':platform,'version':VERSION,'build':build,'eligible':False,
            'processing':'PENDING_OR_NOT_OBSERVED','submission_authorized':False}


if __name__=='__main__':
    try:
        require(len(sys.argv) in (5,6) and sys.argv[2] in ('preflight','observe','await-eligible'),'Unexpected operation')
        key,op,platform,build=Path(sys.argv[1]),*sys.argv[2:5]
        queued=False
        if op!='observe' and (os.environ.get('OCF_ORIGIN_RELEASE_RUN_ID') or os.environ.get('OCF_DELIVERY_QUEUE_INTENT_SHA256')):
            queued=load('public-store-source-admission').queue_evidence(os.environ) is not None
        if op=='preflight':
            prior=json.loads(sys.argv[5]) if len(sys.argv)==6 else []
            require(isinstance(prior,list) and len(set(prior))==len(prior),'Invalid prior reservation inventory')
            result=preflight(key,platform,build,prior_burns=prior,upload_only=queued)
        else:
            require(len(sys.argv)==5,'Unexpected observation arguments')
            result=observe(key,platform,build) if op=='observe' else await_eligible(key,platform,build,upload_only=queued)
        print(json.dumps(result,sort_keys=True))
        if op=='await-eligible' and not result['eligible']:sys.exit(2)
    except (ValueError,OSError,KeyError,TypeError,AttributeError,subprocess.CalledProcessError):
        sys.exit('Public Store history or build status not verified; no upload or attachment authorized.')
