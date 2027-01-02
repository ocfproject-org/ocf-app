#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Strict distribution profile, actual signature entitlements, and exported TV payload evidence."""
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import sys
import uuid
import admission as a

NAME='OCFTVDistribution'
APPID=a.TEAM+'.'+a.BUNDLE
IDENTITY_KEYS={'application-identifier','com.apple.developer.team-identifier','get-task-allow','beta-reports-active','keychain-access-groups'}

def file_sha(p):return a.sha(p.read_bytes())
def date(x):
    a.require(isinstance(x,dt.datetime),'Missing profile validity');return x.replace(tzinfo=dt.timezone.utc) if x.tzinfo is None else x

def check_profile(p,admission,now=None):
    now=now or dt.datetime.now(dt.timezone.utc);e=p.get('Entitlements',{})
    a.require(p.get('UUID')==admission['uuid'] and p.get('TeamIdentifier')==[a.TEAM] and p.get('ApplicationIdentifierPrefix')==[a.TEAM],'Profile team/prefix/UUID mismatch')
    # Apple's API profileType TVOS_APP_STORE is separately admitted; decoded platform must identify tvOS.
    a.require(p.get('Platform')==['tvOS'] and not p.get('ProvisionedDevices') and 'ProvisionedDevices' not in p and p.get('ProvisionsAllDevices') is not True,'Profile not exact tvOS App Store distribution')
    a.require(date(p.get('CreationDate'))<=now<date(p.get('ExpirationDate')),'Profile expired/not yet valid')
    a.require(e.get('application-identifier')==APPID and e.get('com.apple.developer.team-identifier')==a.TEAM and e.get('get-task-allow') is False and e.get('beta-reports-active') is True,'Profile entitlement mismatch')
    cert=p.get('DeveloperCertificates');a.require(isinstance(cert,list) and len(cert)==1 and isinstance(cert[0],bytes) and a.sha(cert[0])==admission['certificate_sha256'],'Profile certificate mismatch')
    return e

def check_entitlements(e,profile):
    a.require(set(e)<=IDENTITY_KEYS and e.get('application-identifier')==APPID and e.get('com.apple.developer.team-identifier')==a.TEAM and e.get('get-task-allow') is False and e.get('beta-reports-active') is True,'Actual entitlement mismatch')
    if 'keychain-access-groups' in e:
        a.require(e['keychain-access-groups']==[APPID] and (APPID in profile.get('keychain-access-groups',[]) or a.TEAM+'.*' in profile.get('keychain-access-groups',[])),'Unexpected keychain access')

def check_info(info,build,verify=None):
    exact={'CFBundleIdentifier':a.BUNDLE,'CFBundleShortVersionString':a.VERSION,'CFBundleVersion':build,'CFBundleExecutable':NAME,'UIDeviceFamily':[3],'CFBundleSupportedPlatforms':['AppleTVOS'],'CFBundleDisplayName':'Open Consciousness Functions'}
    a.require(all(info.get(k)==v for k,v in exact.items()),'Actual IPA identity mismatch')
    if verify is not None and getattr(verify,'ORDINARY_PARITY',False):
        verify.check_permissions(info,parity=True)
    else:
        a.require(not any(k in info for k in ('NSMicrophoneUsageDescription','NSCameraUsageDescription','NSLocalNetworkUsageDescription','NSUserTrackingUsageDescription')),'Unadmitted permission')
    a.require(info.get('CFBundleIcons',{}).get('CFBundlePrimaryIcon')=='App Icon','Missing icon')

def check_payload(root,private,app,policy,build,verify):
    check_info(plistlib.loads((app/'Info.plist').read_bytes()),build,verify)
    parity=getattr(verify,'ORDINARY_PARITY',False)
    a.require(not any(app.rglob('*.appex')) and not any(app.rglob('*.dylib')) and not any(app.rglob('*.framework')),'Unadmitted nested code')
    a.require(not any(x.is_symlink() for x in app.rglob('*')),'Unexpected symlink payload')
    allowed={Path(x).name for x in verify.RESOURCES}|{'Info.plist','PkgInfo','Assets.car',NAME,'embedded.mobileprovision','_CodeSignature/CodeResources'}
    if parity: allowed |= verify.check_guided_bundle(root,app)
    actual={x.relative_to(app).as_posix() for x in app.rglob('*') if x.is_file()}
    a.require(actual<=allowed,'Unreviewed bundled file; do not admit new payload')
    prof=policy['profile_admission'];a.require(file_sha(app/'embedded.mobileprovision')==prof['cms_sha256'],'Actual embedded profile differs')
    parsed=check_profile(plistlib.loads((private/'embedded-profile.plist').read_bytes()),prof)
    a.require(file_sha(private/'signing-leaf0')==prof['certificate_sha256'],'Actual signing leaf mismatch')
    check_entitlements(plistlib.loads((private/'entitlements.plist').read_bytes()),parsed)
    for rp in verify.RESOURCES:
        expected=root/rp; actual=app/expected.name
        a.require(actual.is_file() and file_sha(actual)==file_sha(expected),'Reviewed bundle resource mismatch')
    assets=json.loads((private/'assets.json').read_text());names={x.get('Name','') for x in assets if isinstance(x,dict)}
    a.require({'App Icon','Top Shelf Image','Top Shelf Image Wide'}<=names and (app/'Assets.car').stat().st_size>0,'Missing native assets')
    if parity:
        verify.check_symbols((private/'imports.txt').read_text(),(private/'exports.txt').read_text(),parity=True,sources_symbols=(private/'sources-symbols.txt').read_text())
    else:
        verify.check_symbols((private/'imports.txt').read_text(),(private/'exports.txt').read_text())

def main():
    op=sys.argv[1];private=Path(sys.argv[2]);p=a.read_policy();c=a.context(os.environ,p,os.environ.get('OCF_TVOS_MODE')=='upload')
    if op=='profile':
        a.require(file_sha(private/'input.mobileprovision')==p['profile_admission']['cms_sha256'],'Input profile CMS mismatch')
        check_profile(plistlib.loads((private/'input-profile.plist').read_bytes()),p['profile_admission']);print(p['profile_admission']['uuid']);return
    if op=='export-options':
        options={'method':'app-store-connect','destination':'export','signingStyle':'manual','teamID':a.TEAM,'signingCertificate':'Apple Distribution','provisioningProfiles':{a.BUNDLE:p['profile_admission']['uuid']},'manageAppVersionAndBuildNumber':False,'stripSwiftSymbols':False,'uploadSymbols':False,'testFlightInternalTestingOnly':False}
        with (private/'ExportOptions.plist').open('xb') as f:plistlib.dump(options,f)
        return
    a.require(op in ('payload','archive'),'Unknown operation');source=Path(sys.argv[3]);app=Path(sys.argv[4]);verify=a.load('verify',source/'packaging/apple/tvos-distribution-verify.py')
    check_payload(source,private,app,p,c['build'],verify)
    if op=='archive':
        archive=app.parents[2];info=plistlib.loads((archive/'Info.plist').read_bytes()).get('ApplicationProperties',{})
        a.require(info.get('ApplicationPath')=='Applications/OCFTVDistribution.app' and info.get('CFBundleIdentifier')==a.BUNDLE and info.get('CFBundleShortVersionString')==a.VERSION and info.get('CFBundleVersion')==c['build'],'Signed archive identity mismatch')
        return
    # Nonsecret portable witness: no profile bytes/signature/certificate/raw private logs.
    receipt={'schema':1,'app':a.APP,'platform':a.PLATFORM,'version':a.VERSION,'build':c['build'],'source':c['source'],'workflow':os.environ['GITHUB_SHA'],'run':int(os.environ['GITHUB_RUN_ID']),'mode':os.environ['OCF_TVOS_MODE'],'ipa_sha256':file_sha(private/'verified.ipa'),'signed_archive_verified':True,'signed_payload_verified':True,'provider_upload_verified':False}
    with (private/'signed-receipt.json').open('xb') as f:f.write(a.canonical(receipt))

if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,OSError,TypeError,IndexError):sys.exit('TV distribution payload/profile/entitlement verification failed.')
