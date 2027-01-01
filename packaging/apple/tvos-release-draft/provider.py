#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"Verify the exact existing record and available TV upload history; GET only."
import importlib.util
import json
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
spec_prior=importlib.util.spec_from_file_location('prior_no_send',a.HERE/'prior-no-send.py')
prior_no_send=importlib.util.module_from_spec(spec_prior);spec_prior.loader.exec_module(prior_no_send)
spec_prior_363=importlib.util.spec_from_file_location('prior_363_no_send',a.HERE/'prior-363-no-send.py')
prior_363_no_send=importlib.util.module_from_spec(spec_prior_363);spec_prior_363.loader.exec_module(prior_363_no_send)

def records(key,read=asc.get,version_id=None,*,allow_pending_scope_mismatch=False,upload_only=False):
    apps=read(key,'/v1/apps',{'filter[bundleId]':a.BUNDLE,'fields[apps]':'bundleId','limit':'2'})
    a.require(len(apps)==1 and apps[0].get('id')==a.APP and apps[0].get('attributes',{}).get('bundleId')==a.BUNDLE,'Wrong app record')
    versions=read(key,f'/v1/apps/{a.APP}/appStoreVersions',{'filter[platform]':a.PLATFORM,'filter[versionString]':a.VERSION,'fields[appStoreVersions]':'platform,versionString,appStoreState,releaseType','limit':'2'})
    a.require(len(versions)==1 and (version_id is None or versions[0].get('id')==version_id),'Exact TV 1.0 record not verified')
    attrs=versions[0].get('attributes',{});states={'PREPARE_FOR_SUBMISSION'}
    if upload_only:states=a.load('public_store_read',a.HERE.parent/'public-store-build-asc.py').UPLOAD_STATES
    a.require(attrs=={'platform':a.PLATFORM,'versionString':a.VERSION,'appStoreState':attrs.get('appStoreState'),'releaseType':'AFTER_APPROVAL'} and attrs.get('appStoreState') in states,'Wrong TV Store version train or review state')
    groups=read(key,f'/v1/apps/{a.APP}/betaGroups',{'fields[betaGroups]':'hasAccessToAllBuilds,publicLinkEnabled,isInternalGroup','limit':'200'})
    asc.check_groups(groups)
    builds=read(key,'/v1/builds',{'filter[app]':a.APP,'filter[preReleaseVersion.version]':a.VERSION,'filter[preReleaseVersion.platform]':a.PLATFORM,'fields[builds]':'version,processingState,buildAudienceType,expired','limit':'200'})
    # Pending uploads are supplemental collision evidence. Only the specific
    # documented scope mismatch may be recorded as unavailable, never as empty.
    # The exact app/version, groups, processed builds and immutable burns remain
    # mandatory, as do provider validation and the one-shot transmission.
    try:
        uploads=read(key,f'/v1/apps/{a.APP}/buildUploads',{'filter[platform]':a.PLATFORM,'fields[buildUploads]':'cfBundleShortVersionString,cfBundleVersion,platform,state','limit':'100'})
    except asc.ScopeMismatch:
        if not allow_pending_scope_mismatch: raise
        uploads=None
        print('TVOS_PENDING_UPLOAD_HISTORY_UNAVAILABLE_EXACT_SCOPE_MISMATCH')
    for u in uploads if uploads is not None else ():
        x=u.get('attributes',{});a.require(x.get('platform')==a.PLATFORM and isinstance(x.get('cfBundleShortVersionString'),str) and a.buildvalue(x.get('cfBundleVersion')) and isinstance(x.get('state'),dict),'Incomplete TV upload history')
    for b in builds:a.require(a.buildvalue(b.get('attributes',{}).get('version')),'Unknown build number')
    return builds,uploads

def preflight(key,build,read=asc.get,prior=(),version_id=None,*,allow_pending_scope_mismatch=False,verified_no_send=(),upload_only=False):
    builds,uploads=records(key,read,version_id,allow_pending_scope_mismatch=allow_pending_scope_mismatch,upload_only=upload_only)
    a.require(all(int(b['attributes']['version'])<int(build) for b in builds),'Existing build equal/higher')
    if uploads is not None:
        a.require(all(int(u['attributes']['cfBundleVersion'])<int(build) for u in uploads if u['attributes']['cfBundleShortVersionString']==a.VERSION),'Existing or pending upload equal/higher')
    a.require(set(verified_no_send)<=set(prior) and all(a.buildvalue(n) and int(n)<int(build) for n in prior),'Unknown/equal/higher no-send burn scope')
    # Any earlier immutable burn with no valid provider build is unresolved.
    # Never step past an ambiguous upload/cancellation silently.
    for n in prior:
        matches=[b['attributes'] for b in builds if b['attributes']['version']==n]
        if n in verified_no_send:
            # A verified never-sent command may still have created an earlier
            # validation-only AWAITING_UPLOAD row. Never infer empty history;
            # any processed build or contrary upload state requires review.
            a.require(not matches,'Actual processed build conflicts with prior no-send evidence')
            if uploads is not None:
                prior_rows=[u['attributes'] for u in uploads if u['attributes']['cfBundleShortVersionString']==a.VERSION and u['attributes']['cfBundleVersion']==n]
                a.require(len(prior_rows)<=1 and all(x['state'].get('state') in ('AWAITING_UPLOAD','FAILED') for x in prior_rows),'Prior upload state conflicts with no-send evidence')
        else:
            a.require(len(matches)==1 and matches[0].get('processingState')=='VALID' and matches[0].get('buildAudienceType')==a.AUDIENCE,'Earlier immutable TV burn unresolved')
    return 'API_VERIFIED' if uploads is not None else 'EXACT_SCOPE_UNAVAILABLE'

def reconcile(key,build,read=asc.get,version_id=None,*,allow_pending_scope_mismatch=False):
    builds,uploads=records(key,read,version_id,allow_pending_scope_mismatch=allow_pending_scope_mismatch)
    actual=[b for b in builds if b['attributes']['version']==build]
    exact=None if uploads is None else [u for u in uploads if u['attributes']['cfBundleShortVersionString']==a.VERSION and u['attributes']['cfBundleVersion']==build]
    a.require(len(actual)<=1 and (exact is None or len(exact)<=1),'Ambiguous provider record')
    if not actual:return False
    attrs=actual[0]['attributes'];a.require(attrs.get('buildAudienceType')==a.AUDIENCE and attrs.get('expired') is False,'Unexpected TV build audience/expiration')
    a.require(attrs.get('processingState') not in ('FAILED','INVALID'),'Provider rejected build')
    return attrs.get('processingState')=='VALID'

def main():
    key=Path(sys.argv[1]);op=sys.argv[2];p=a.read_policy();c=a.context(os.environ,p,True)
    allow_pending = p.get('pending_upload_history_policy') == 'OPTIONAL_EXACT_SCOPE_MISMATCH'
    if op in ('preflight','preflight-reserved'):
        prior=a.previous_burns(a.row(os.environ,p),allow_current=op=='preflight-reserved')
        proven=prior_no_send.verify(a,p,c['build'],prior) if '362' in prior and p.get('prior_362_no_send_receipt_sha256') is not None else set()
        if '363' in prior and p.get('prior_363_no_send_receipt_sha256') is not None:
            proven |= prior_363_no_send.verify(a,p,c['build'],prior)
        state=preflight(key,c['build'],prior=prior,version_id=p['version_record_id'],allow_pending_scope_mismatch=allow_pending,verified_no_send=proven,upload_only=c.get('queue') is not None)
        print('TVOS_PROVIDER_PREFLIGHT_VERIFIED pending_history='+state)
    elif op=='reconcile':
        if c.get('queue') is not None:
            m=a.load('public_store_read',a.HERE.parent/'public-store-build-asc.py')
            result=m.await_eligible(key,a.PLATFORM,c['build'],upload_only=True)
            a.require(result.get('eligible') is True,'Actual TV eligibility not observed')
            print(json.dumps(result,sort_keys=True));return
        # Poll only GET; a timeout/unknown outcome burns number and requires reconciliation, never re-upload.
        for attempt in range(10):
            if reconcile(key,c['build'],version_id=p['version_record_id'],allow_pending_scope_mismatch=allow_pending):print('TVOS_PROVIDER_VALID_APP_STORE_ELIGIBLE');return
            if attempt<9:time.sleep(30)
        raise ValueError('Processing not verified')
    else:raise ValueError('Unexpected operation')

if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,OSError,TypeError,IndexError):sys.exit('TVOS provider history/state unavailable or incompatible; no new upload authorized.')
