#!/usr/bin/env python3
"""Build canonical public-safe attested terminal proof of actual unsigned device."""
import argparse
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys

P=Path(__file__).resolve().parent
CHECKS=['pinned_host_xcode_sdk_export','exact_published_notes','unsigned_production_identity','packaged_privacy_source','exact_locale_payload','native_localized_permissions','arm64_physical_ios_binaries','ordinary_runtime_ffi_exports_no_labs']
HASH_KEYS={'notes','locale_receipt','info','privacy','runner_binary','app_framework','flutter_framework','native_permission_sources','runtime_exports'}


def require(ok,message):
    if not ok:raise ValueError(message)


def load(name):
    spec=importlib.util.spec_from_file_location(name,P/(name+'.py'));obj=importlib.util.module_from_spec(spec);spec.loader.exec_module(obj);return obj


def canonical(v):return json.dumps(v,sort_keys=True,separators=(',',':'),ensure_ascii=True).encode()


def digest(v):return hashlib.sha256(canonical(v)).hexdigest()


def file_hash(path):
    require(path.is_file() and not path.is_symlink(),'Missing actual device receipt binary/resource')
    h=hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda:f.read(1024*1024),b''):h.update(chunk)
    return h.hexdigest()


def native_receipt(root,app,notes,exports,source,build,runner,env,public_store_marketing_version=None):
    require(env.get('GITHUB_ACTIONS')=='true' and env.get('GITHUB_REPOSITORY')=='ocfproject-org/ocf-app' and env.get('GITHUB_REF')=='refs/heads/main' and env.get('GITHUB_REF_PROTECTED')=='true' and env.get('GITHUB_EVENT_NAME')=='workflow_dispatch' and env.get('GITHUB_RUN_ATTEMPT')=='1' and env.get('GITHUB_WORKFLOW_REF')=='ocfproject-org/ocf-app/.github/workflows/apple-autonomous-unsigned-rehearsal.yml@refs/heads/main' and env.get('GITHUB_JOB')=='device-package','Untrusted runner receipt context')
    control=env.get('GITHUB_SHA','');run=env.get('GITHUB_RUN_ID','')
    require(re.fullmatch(r'[0-9a-f]{40}',source) and re.fullmatch(r'[0-9a-f]{40}',control) and re.fullmatch(r'[1-9][0-9]*',run) and type(build) is int and build>0 and runner in ('macos-26','macos-26-intel'),'Invalid exact runner evidence binding')
    marketing='0.1.0'
    if public_store_marketing_version is not None:
        require(public_store_marketing_version=='1.0' and env.get('OCF_APPLE_VERSION')=='1.0' and env.get('OCF_APPLE_PUBLIC_STORE_VERSION')=='1.0'
                and env.get('OCF_APPROVED_WORKFLOW_SHA')==control and env.get('OCF_REVIEWED_SHA')==source
                and env.get('OCF_APPLE_BUILD_NUMBER')==str(build),'Public Store receipt scope mismatch')
        marketing='1.0'
    host=subprocess.check_output(['uname','-m'],text=True).strip();require(host==('x86_64' if runner=='macos-26-intel' else 'arm64'),'Wrong runner host architecture')
    xcode=subprocess.check_output(['xcodebuild','-version'],text=True).splitlines();require(xcode==['Xcode 26.5','Build version 17F42'],'Wrong pinned Xcode')
    sdk=subprocess.check_output(['xcrun','--sdk','iphoneos','--show-sdk-version'],text=True).strip();require(re.fullmatch(r'26\.[0-9]+(?:\.[0-9]+)?',sdk),'Wrong iPhone SDK')
    info=plistlib.loads((app/'Info.plist').read_bytes());require(tuple(info[k] for k in ('CFBundleIdentifier','CFBundleShortVersionString','CFBundleVersion','DTXcodeBuild'))==('org.ocfproject.ocf',marketing,str(build),'17F42') and info['CFBundleSupportedPlatforms']==['iPhoneOS'] and info['DTSDKName'].startswith('iphoneos26.') and info['CFBundleDisplayName']=='OCF' and info['CFBundleName']=='OCF' and not (app/'embedded.mobileprovision').exists(),'Wrong unsigned production device identity')
    privacy=app/'PrivacyInfo.xcprivacy';require(plistlib.loads(privacy.read_bytes())==plistlib.loads((root/'ios/Runner/PrivacyInfo.xcprivacy').read_bytes()),'Packaged privacy mismatch')
    assets=app/'Frameworks/App.framework/flutter_assets';actual_notes=assets/'CHANGELOG.md';require(file_hash(actual_notes)==file_hash(notes),'Frozen notes mismatch')
    subprocess.run([sys.executable,str(root/'packaging/regular-locale-payload.py'),'--channel','apple-ios-production','--app-revision',source,'--version-name',f'0.1.0-alpha.{build}','--version-code',str(build),'verify-apple-tree',str(assets)],cwd=root,check=True)
    permissions=load('verify-native-localized-permissions');permissions.verify(root,app,'ios');locales=list(permissions.source_locales(root));native_values={lang:permissions.read_strings(app/f'{lang}.lproj/InfoPlist.strings') for lang in locales}
    exe=info['CFBundleExecutable'];require(re.fullmatch(r'[A-Za-z0-9_.-]+',exe) and exe not in ('.','..'),'Invalid device executable name');binaries={'runner_binary':app/exe,'app_framework':app/'Frameworks/App.framework/App','flutter_framework':app/'Frameworks/Flutter.framework/Flutter'}
    for binary in binaries.values():
        require(subprocess.check_output(['xcrun','lipo','-archs',str(binary)],text=True).strip()=='arm64','Wrong physical device architecture')
        require(re.search(r'(?m)^\s*platform IOS\s*$',subprocess.check_output(['xcrun','vtool','-show-build',str(binary)],text=True)),'Wrong physical iOS build metadata')
    abi=load('verify-runtime-native-exports').verify(root,binaries['runner_binary'],exports.read_text())
    hashes={k:file_hash(v) for k,v in binaries.items()};hashes.update({'notes':file_hash(actual_notes),'locale_receipt':file_hash(assets/'assets/locale-package/receipt.json'),'info':file_hash(app/'Info.plist'),'privacy':file_hash(privacy),'native_permission_sources':digest(native_values),'runtime_exports':file_hash(exports)})
    require(set(hashes)==HASH_KEYS,'Unexpected native receipt hash inventory')
    receipt={'schema':2,'kind':'unsigned_ios_device_terminal','source':source,'tag':f'v0.1.0-alpha.{build}','build':build,'workflow_sha':control,'run_id':int(run),'job':'device-package','runner_label':runner,'host_arch':host,'xcode_build':'17F42','sdk':sdk,'bundle':'org.ocfproject.ocf','device_arch':'arm64','ordinary_abi_count':abi,'locales':locales,'checks':CHECKS,'hashes':hashes,'unsigned':True}
    if marketing=='1.0':
        receipt.update(schema=3,kind='unsigned_ios_public_store_device_terminal',native_marketing_version=marketing)
    return receipt


def main():
    a=argparse.ArgumentParser();a.add_argument('product',type=Path);a.add_argument('app',type=Path);a.add_argument('notes',type=Path);a.add_argument('exports',type=Path);a.add_argument('source');a.add_argument('build',type=int);a.add_argument('runner');a.add_argument('output',type=Path);a.add_argument('--public-store-marketing-version',choices=['1.0']);args=a.parse_args();require(not args.output.exists() and not args.output.is_symlink(),'Unexpected prior receipt path');receipt=native_receipt(args.product,args.app,args.notes,args.exports,args.source,args.build,args.runner,os.environ,args.public_store_marketing_version);args.output.write_bytes(canonical(receipt));print('ATTESTABLE_UNSIGNED_IOS_NATIVE_TERMINAL_RECEIPT_CREATED '+digest(receipt))

if __name__=='__main__':
    try:main()
    except (ValueError,OSError,TypeError,KeyError,subprocess.CalledProcessError,plistlib.InvalidFileException):sys.exit('Unsigned actual native terminal receipt refused')
