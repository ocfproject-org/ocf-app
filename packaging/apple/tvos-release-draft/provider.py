#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"Verify the exact existing record and complete TV upload history; GET only."
import importlib.util
import os
from pathlib import Path
import re
import sys
import time
import urllib.parse
import admission as a

spec=importlib.util.spec_from_file_location('asc',a.HERE.parent/'internal-qa-asc.py')
asc=importlib.util.module_from_spec(spec);spec.loader.exec_module(asc)

def scope_entry(path, params=None):
    a.require(path in ('/v1/apps','/v1/builds',f'/v1/apps/{a.APP}/appStoreVersions',f'/v1/apps/{a.APP}/buildUploads',f'/v1/apps/{a.APP}/betaGroups'), 'Unadmitted TV GET path')
    scoped={k:v for k,v in (params or {}).items() if k not in ('limit','cursor','sort')}
    return 'GET '+path+('?' + urllib.parse.urlencode(scoped,safe='[],') if scoped else '')
asc.scope_entry=scope_entry

def records(key,read=asc.get,version_id=None):
    apps=read(key,'/v1/apps',{'filter[bundleId]':a.BUNDLE,'fields[apps]':'bundleId','limit':'2'})
    a.require(len(apps)==1 and apps[0].get('id')==a.APP and apps[0].get('attributes',{}).get('bundleId')==a.BUNDLE,'Wrong app record')
    versions=read(key,f'/v1/apps/{a.APP}/appStoreVersions',{'filter[platform]':a.PLATFORM,'filter[versionString]':a.VERSION,'fields[appStoreVersions]':'platform,versionString,appStoreState,releaseType','limit':'2'})
    a.require(len(versions)==1 and (version_id is None or versions[0].get('id')==version_id) and versions[0].get('attributes')=={'platform':a.PLATFORM,'versionString':a.VERSION,'appStoreState':'PREPARE_FOR_SUBMISSION','releaseType':'AFTER_APPROVAL'}, 'Exact TV 1.0 editable record not verified')
    groups=read(key,f'/v1/apps/{a.APP}/betaGroups',{'fields[betaGroups]':'hasAccessToAllBuilds,publicLinkEnabled,isInternalGroup','limit':'200'})
    asc.check_groups(groups)
    builds=read(key,'/v1/builds',{'filter[app]':a.APP,'filter[preReleaseVersion.version]':a.VERSION,'filter[preReleaseVersion.platform]':a.PLATFORM,'fields[builds]':'version,processingState,buildAudienceType,expired','limit':'200'})
    # API scope/permission failure is not absence. No manual fallback in autonomous lane.
    uploads=read(key,f'/v1/apps/{a.APP}/buildUploads',{'filter[platform]':a.PLATFORM,'fields[buildUploads]':'cfBundleShortVersionString,cfBundleVersion,platform,state','limit':'100'})
    for u in uploads:
        x=u.get('attributes',{});a.require(x.get('platform')==a.PLATFORM and isinstance(x.get('cfBundleShortVersionString'),str) and a.buildvalue(x.get('cfBundleVersion')) and isinstance(x.get('state'),dict),'Incomplete TV upload history')
    for b in builds:a.require(a.buildvalue(b.get('attributes',{}).get('version')),'Unknown build number')
    return builds,uploads

def preflight(key,build,read=asc.get,prior=(),version_id=None):
    builds,uploads=records(key,read,version_id)
    a.require(all(int(b['attributes']['version'])<int(build) for b in builds),'Existing build equal/higher')
    a.require(all(int(u['attributes']['cfBundleVersion'])<int(build) for u in uploads if u['attributes']['cfBundleShortVersionString']==a.VERSION),'Existing or pending upload equal/higher')
    # Any earlier immutable burn with no valid provider build is unresolved.
    # Never step past an ambiguous upload/cancellation silently.
    for n in prior:
        matches=[b['attributes'] for b in builds if b['attributes']['version']==n]
        a.require(len(matches)==1 and matches[0].get('processingState')=='VALID' and matches[0].get('buildAudienceType')==a.AUDIENCE,'Earlier immutable TV burn unresolved')

def reconcile(key,build,read=asc.get,version_id=None):
    builds,uploads=records(key,read,version_id)
    actual=[b for b in builds if b['attributes']['version']==build]
    exact=[u for u in uploads if u['attributes']['cfBundleShortVersionString']==a.VERSION and u['attributes']['cfBundleVersion']==build]
    a.require(len(actual)<=1 and len(exact)<=1,'Ambiguous provider record')
    if not actual:return False
    attrs=actual[0]['attributes'];a.require(attrs.get('buildAudienceType')==a.AUDIENCE and attrs.get('expired') is False,'Unexpected TV build audience/expiration')
    a.require(attrs.get('processingState') not in ('FAILED','INVALID'),'Provider rejected build')
    return attrs.get('processingState')=='VALID'

def main():
    key=Path(sys.argv[1]);op=sys.argv[2];p=a.read_policy();c=a.context(os.environ,p,True)
    if op in ('preflight','preflight-reserved'):
        prior=a.previous_burns(a.row(os.environ,p),allow_current=op=='preflight-reserved');preflight(key,c['build'],prior=prior,version_id=p['version_record_id']);print('TVOS_PROVIDER_PREFLIGHT_VERIFIED')
    elif op=='reconcile':
        # Poll only GET; a timeout/unknown outcome burns number and requires reconciliation, never re-upload.
        for attempt in range(10):
            if reconcile(key,c['build'],version_id=p['version_record_id']):print('TVOS_PROVIDER_VALID_APP_STORE_ELIGIBLE');return
            if attempt<9:time.sleep(30)
        raise ValueError('Processing not verified')
    else:raise ValueError('Unexpected operation')

if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,OSError,TypeError,IndexError):sys.exit('TVOS provider history/state unavailable or incompatible; no new upload authorized.')
