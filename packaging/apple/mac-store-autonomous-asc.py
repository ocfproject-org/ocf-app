#!/usr/bin/env python3
"""Read-only exact MAC_OS provider preflight and processed audience witness."""
import importlib.util
from pathlib import Path
import re
import subprocess
import sys
import time

P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('reader',P/'internal-qa-asc.py')
asc=importlib.util.module_from_spec(spec);spec.loader.exec_module(asc)
APP='6852250373'
PLATFORM='MAC_OS'
VERSION='0.1.0'
BUILD='295'
require=asc.require
FIELDS='cfBundleShortVersionString,cfBundleVersion,platform'

def app(key,read=asc.get):
    rows=read(key,'/v1/apps',{'filter[bundleId]':asc.BUNDLE,'fields[apps]':'bundleId','limit':'2'})
    require(len(rows)==1 and rows[0].get('type')=='apps' and rows[0].get('id')==APP and rows[0].get('attributes',{}).get('bundleId')==asc.BUNDLE,'Wrong exact app')
    return APP

def builds(key,read=asc.get,exact=False):
    params={'filter[app]':APP,'filter[preReleaseVersion.version]':VERSION,'filter[preReleaseVersion.platform]':PLATFORM,'fields[builds]':'version,processingState,buildAudienceType,expired','limit':'200'}
    if exact:params['filter[version]']=BUILD
    return read(key,'/v1/builds',params)

def uploads(key,read=asc.get,one=asc.get_document):
    try:
        rows=read(key,f'/v1/apps/{APP}/buildUploads',{'filter[platform]':PLATFORM,'fields[buildUploads]':FIELDS,'limit':'100'})
    except asc.ScopeMismatch:
        # Exact collection scope rejection is not evidence of absence. Use
        # the complete independently documented relationship and read details.
        links=read(key,f'/v1/apps/{APP}/relationships/buildUploads',{'limit':'200'})
        seen=set(); rows=[]
        for x in links:
            uid=x.get('id','');require(x.get('type')=='buildUploads' and re.fullmatch(r'[A-Za-z0-9-]{1,128}',uid) and uid not in seen,'Invalid upload relationship')
            seen.add(uid); detail=one(key,f'/v1/buildUploads/{uid}',{'fields[buildUploads]':FIELDS}).get('data',{})
            require(detail.get('id')==uid and detail.get('type')=='buildUploads','Incomplete upload details')
            p=detail.get('attributes',{}).get('platform');require(p in ('IOS','MAC_OS','TV_OS','VISION_OS'),'Unknown upload platform')
            if p==PLATFORM:rows.append(detail)
    seen=set()
    for row in rows:
        attr=row.get('attributes',{});uid=row.get('id','')
        require(row.get('type')=='buildUploads' and re.fullmatch(r'[A-Za-z0-9-]{1,128}',uid) and uid not in seen and attr.get('platform')==PLATFORM and isinstance(attr.get('cfBundleShortVersionString'),str) and re.fullmatch(r'[1-9][0-9]*',attr.get('cfBundleVersion','')),'Malformed Mac upload history')
        seen.add(uid)
    return rows

def groups(key,read=asc.get):
    rows=read(key,f'/v1/apps/{APP}/betaGroups',{'fields[betaGroups]':'hasAccessToAllBuilds,publicLinkEnabled,isInternalGroup','limit':'200'})
    require(all(row.get('type')=='betaGroups' and row.get('attributes',{}).get('publicLinkEnabled') is False and isinstance(row.get('attributes',{}).get('isInternalGroup'),bool) for row in rows),'Unverified or public tester group')
    asc.check_groups(rows)

def preflight(key,read=asc.get,one=asc.get_document):
    app(key,read);groups(key,read)
    # First upload on exact version train: no completed or pending build.
    # Unknown (including 403 on both queries) is never equivalent to empty.
    require(builds(key,read)==[],'Mac version train already has completed build(s); reconcile')
    rows=uploads(key,read,one)
    require(not any(x['attributes']['cfBundleShortVersionString']==VERSION for x in rows),'Existing Mac upload on version train; reconcile')
    print('MAC_OS_EXACT_PROVIDER_HISTORY_EMPTY_AND_NO_AUTO_TESTER_ASSIGNMENT')

def audience(key,read=asc.get,clock=time.monotonic,sleep=time.sleep):
    app(key,read);deadline=clock()+300
    while clock()<deadline:
        rows=builds(key,read,exact=True)
        require(len(rows)<=1,'Ambiguous exact Mac build')
        if rows:
            row=rows[0];a=row.get('attributes',{})
            require(row.get('type')=='builds' and a.get('version')==BUILD and a.get('expired') is False,'Unexpected exact build metadata')
            require(a.get('buildAudienceType') in (None,'APP_STORE_ELIGIBLE'),'Wrong Mac build audience')
            require(a.get('processingState') in ('PROCESSING','VALID'),'Failed or unknown Apple processing state')
            if a.get('buildAudienceType')=='APP_STORE_ELIGIBLE' and a.get('processingState')=='VALID':
                groups(key,read)
                print('APPLE_MAC_OS_BUILD_295_APP_STORE_ELIGIBLE_VALID; no review, release or tester assignment; install unverified')
                return
        sleep(15)
    raise ValueError('Mac processing not confirmed; no retry')

if __name__=='__main__':
    try:
        require(len(sys.argv)==3 and sys.argv[2] in ('preflight','audience'),'Unexpected operation')
        (preflight if sys.argv[2]=='preflight' else audience)(Path(sys.argv[1]))
    except (ValueError,TypeError,KeyError,OSError,subprocess.CalledProcessError):
        sys.exit('Mac provider history, audience or account state not fully verified; stop; do not retry upload.')
