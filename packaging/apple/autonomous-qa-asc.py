#!/usr/bin/env python3
"""Read-only future autonomous Apple reconciliation; no upload or credentials CLI."""
import importlib.util
from pathlib import Path
import re

P=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('scoped_asc',P/'internal-qa-asc.py')
asc=importlib.util.module_from_spec(spec);spec.loader.exec_module(asc)


def require(value,message):
    if not value: raise ValueError(message)


def number(value):
    require(isinstance(value,str) and re.fullmatch(r'[1-9][0-9]*',value),'Malformed Apple build number')
    return int(value)


def completed_rows(rows, baseline_rows, processed):
    # Each processed receipt already has genuine clean Apple INTERNAL_ONLY VALID
    # witness and exact number. Baseline binds actual historical server tuple(s).
    expected={int(n):tuple(value) for n,value in baseline_rows.items()}
    for n,row in processed.items():
        require(row['event']=='PROCESSED' and n not in expected,'Unreconciled processed record')
        expected[n]=(row['audience'],'VALID')
    seen={}
    for item in rows:
        require(item.get('type')=='builds','Unexpected completed build response')
        attrs=item['attributes']; n=number(attrs.get('version')); require(n not in seen,'Duplicate Apple build number')
        audience,state=attrs.get('buildAudienceType'),attrs.get('processingState')
        require(isinstance(attrs.get('expired'),bool),'Unknown Apple build expiration')
        seen[n]=(audience,state)
    require(seen==expected,'Apple completed builds differ from exact baseline/receipts')
    return sorted(seen)


def pending_rows(rows, version, baseline_uploads, processed):
    expected=set(baseline_uploads)|set(processed)
    seen=set()
    for row in rows:
        require(row.get('type')=='buildUploads','Unexpected pending upload response')
        attrs=row['attributes']; require(attrs.get('platform')=='IOS','Unexpected pending platform')
        v=attrs.get('cfBundleShortVersionString'); require(isinstance(v,str),'Missing upload version')
        if v==version:
            n=number(attrs.get('cfBundleVersion')); require(n not in seen,'Duplicate upload record requires reconciliation');seen.add(n)
    require(seen==expected,'Apple upload history differs from exact baseline/receipts')
    return 'AUTHORITATIVE_RECONCILED'


def reconcile(key, *, expected_app, version, baseline_rows, baseline_uploads, processed, read_list=asc.get, read_one=asc.get_document):
    require(re.fullmatch(r'[0-9]+',expected_app) and re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+',version),'Unexpected candidate identity')
    apps=read_list(key,'/v1/apps',{'filter[bundleId]':asc.BUNDLE,'fields[apps]':'bundleId','limit':'2'})
    require(len(apps)==1 and apps[0].get('id')==expected_app and apps[0].get('attributes',{}).get('bundleId')==asc.BUNDLE,'Exact production app changed')
    asc.check_groups(read_list(key,f'/v1/apps/{expected_app}/betaGroups',{'fields[betaGroups]':'hasAccessToAllBuilds,publicLinkEnabled,isInternalGroup','limit':'200'}))
    builds=read_list(key,'/v1/builds',{'filter[app]':expected_app,'filter[preReleaseVersion.version]':version,'filter[preReleaseVersion.platform]':'IOS','fields[builds]':'version,processingState,buildAudienceType,expired','limit':'200'})
    known=completed_rows(builds,baseline_rows,processed)
    fields='cfBundleShortVersionString,cfBundleVersion,platform'
    try:
        uploads=read_list(key,f'/v1/apps/{expected_app}/buildUploads',{'filter[platform]':'IOS','fields[buildUploads]':fields,'limit':'100'})
    except asc.ScopeMismatch:
        try:
            links=read_list(key,f'/v1/apps/{expected_app}/relationships/buildUploads',{'limit':'200'})
        except asc.ScopeMismatch:
            # Only caller's verified immutable exclusive-uploader state can use
            # this exact pair. This is NOT a claim the server has no uploads.
            return known,'BOTH_EXACT_SCOPE_MISMATCHES'
        seen=set(); uploads=[]
        for row in links:
            uid=row.get('id','');require(row.get('type')=='buildUploads' and re.fullmatch(r'[A-Za-z0-9-]{1,128}',uid) and uid not in seen,'Unexpected upload relationship')
            seen.add(uid); info=read_one(key,f'/v1/buildUploads/{uid}',{'fields[buildUploads]':fields}).get('data',{})
            require(info.get('id')==uid and info.get('type')=='buildUploads','Incomplete upload details')
            platform=info.get('attributes',{}).get('platform');require(platform in ('IOS','MAC_OS','TV_OS','VISION_OS'),'Unknown upload platform')
            if platform=='IOS':uploads.append(info)
    return known,pending_rows(uploads,version,baseline_uploads,processed)
