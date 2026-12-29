#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Bounded observations for held hosted synthetic Android QA, not release admission."""
import argparse
import hashlib
import importlib
import json
from pathlib import Path
import re
import xml.etree.ElementTree as ET
from zipfile import ZipFile

ROOT=Path(__file__).resolve().parents[1]
manifest_check=importlib.import_module('check-android-installer-manifest')
ASSETS=importlib.import_module('check-guided-android-assets')
ABIS={'play':('armeabi-v7a','arm64-v8a','x86_64'),'armv7':('armeabi-v7a',),'arm64':('arm64-v8a',),'x64':('x86_64',)}
NATIVE={'libapp.so','libflutter.so','libocf_engine.so','libocf_labs_projectm.so','libprojectM-4.so','libc++_shared.so'}
VERSION='0.1.0-alpha.990022'
HEX=re.compile(r'[a-f0-9]{64}\Z')
ALLOWED={'scope-receipt.json','package-receipt.json','static-split-receipt.json','play-split-install-receipt.json','play-split-version-receipt.json','play-runtime-receipt.txt',
         'fixture-transfer.json','installed-version.txt','followed-phase-300.json','followed-phase-600.json','external-storage-readiness.json',
         'launcher-anr-recovery.json','adb-errors.json','ordinary-launch.txt','ordinary-relaunch.txt'}
SCREENSHOTS={'owned-guest-pixel-launcher-anr','ordinary-module-menu','detailed-energy-heart','detailed-energy-retained','appearance-saved',
             'detailed-rebal','audio-visual-playing','audio-visual-independent-paused-seek','audio-visual-paused-seek','saved-audio-options-restored','failure-screen'}
SCREENSHOTS|={f'{prefix}-ocf-qa-{suffix}.wav' for prefix in ('ocf-selected','documents-title-before') for suffix in ('bed','narration','ambience')}
TOTAL_LIMIT=24<<20
MAX_TEXT=128<<10
MAX_PNG=2<<20


def require(value,message):
    if not value:raise ValueError(message)


def digest(path):
    require(path.is_file() and not path.is_symlink(),'Expected regular observation input')
    with path.open('rb') as f:return stream_digest(f)


def stream_digest(f):
    h=hashlib.sha256()
    for data in iter(lambda:f.read(1<<20),b''):h.update(data)
    return h.hexdigest()


def read(path,limit=MAX_TEXT):
    require(path.is_file() and not path.is_symlink() and 0<path.stat().st_size<=limit,'Missing, redirected or oversized observation')
    return path.read_bytes()


def write(path,row):
    path.write_text(json.dumps(row,sort_keys=True,indent=2)+'\n')


def base(source,mode):
    require(re.fullmatch(r'[a-f0-9]{40}',source) and source!='0'*40 and mode in ABIS,'Expected exact source and fixed held mode')
    return {'schema':1,'source':source,'mode':mode,'scope':'held-synthetic-hosted-android-qualification',
            'publication_authorized':False,'admitted':False,'production_signer_verified':False,'store_delivery_verified':False,
            'physical_runtime_verified':False,'upgrade_rollback_verified':False,'frozen_release_notes_verified':False}


def scope(source,mode,evidence):
    row=base(source,mode);evidence.mkdir()
    write(evidence/'scope-receipt.json',{**row,'status':'selected-not-yet-proven','unsigned_package_verified':False,
                                       'synthetic_static_splits_verified':False,'synthetic_installed_runtime_verified':False})


def package(source,mode,evidence,artifact,manifest,stage,locale,product):
    row=base(source,mode);code=990022 if mode=='play' else 992022
    expected_package='org.ocfproject.ocf' if mode=='play' else 'org.ocfproject.ocf.preview'
    channel='play' if mode=='play' else 'preview'
    format='aab' if mode=='play' else 'apk'
    prefix='base/' if mode=='play' else ''
    initial=json.loads(read(evidence/'scope-receipt.json'))
    require(initial['source']==source and initial['mode']==mode and initial['status']=='selected-not-yet-proven','Scope source or mode mismatch')
    archive_hash=digest(artifact)
    m=ET.fromstring(read(manifest));manifest_check._check_root(m,channel)
    a=manifest_check.ANDROID
    require(m.get('package')==expected_package and m.get(a+'versionName')==VERSION and m.get(a+'versionCode')==str(code)
            and m.find('uses-sdk') is not None and m.find('uses-sdk').get(a+'minSdkVersion')=='24'
            and m.find('uses-sdk').get(a+'targetSdkVersion')=='36','Actual manifest identity or SDK mismatch')
    ASSETS.verify(ROOT,artifact,format,True)
    configs=list(product.glob('build/app/**/BuildConfig.java'))
    configs=[p for p in configs if b'package org.ocfproject.ocf.preview;' in read(p)]
    require(len(configs)==1,'Expected exact generated app BuildConfig')
    config=read(configs[0])
    for token in (b'OCF_MAIN_GUIDED_VISUALS = true;',b'OCF_MAIN_GUIDED_RELEASE_CANDIDATE = false;',b'OCF_GUIDED_RELEASE_POLICY_SHA256 = "";'):
        require(token in config,'Missing exact synthetic compiled configuration mark')
    expected={f'{prefix}lib/{abi}/{lib}' for abi in ABIS[mode] for lib in NATIVE}
    receipt_name=prefix+'assets/flutter_assets/assets/locale-package/receipt.json'
    libraries={}
    locale_sha=None
    with ZipFile(artifact) as z:
        names=z.namelist()
        require(len(names)==len(set(names)) and not any(re.fullmatch(r'META-INF/[^/]+\.(SF|RSA|DSA|EC)',n,re.I) for n in names),'Expected unsigned unique package members')
        actual={n for n in names if re.fullmatch(re.escape(prefix)+r'lib/[^/]+/[^/]+\.so',n)}
        require(actual==expected,'Unexpected or partial native ABI inventory')
        for name in sorted(actual):
            with z.open(name) as f:libraries[name]=stream_digest(f)
        changelog=z.read(prefix+'assets/flutter_assets/CHANGELOG.md')
        require(changelog==read(ROOT/'CHANGELOG.md',1<<20),'Exact archived changelog differs')
        if mode=='play':
            locale_raw=read(locale/'assets/locale-package/receipt.json')
            require(z.read(receipt_name)==locale_raw,'Actual Play locale receipt differs')
            locale_sha=hashlib.sha256(locale_raw).hexdigest()
            require(f'OCF_REGULAR_LOCALE_RECEIPT_SHA256 = "{locale_sha}";'.encode() in config
                    and b'OCF_REGULAR_LOCALE_CHANNEL = "play";' in config,'Exact compiled Play locale receipt missing')
        else:
            require(receipt_name not in names and b'OCF_REGULAR_LOCALE_CHANNEL = "";' in config,'Standalone guided QA cannot claim ordinary direct locale')
    require(digest(artifact)==archive_hash,'Unsigned artifact changed during receipt')
    result={**row,'status':'actual-unsigned-package-static-verified','unsigned_package_sha256':archive_hash,'unsigned_package_verified':True,
            'package':expected_package,'version_name':VERSION,'version_code':code,'min_sdk':24,'target_sdk':36,'direct_installer':False,
            'actual_manifest_sha256':digest(manifest),'native_libraries':libraries,'renderer_stage_manifest_sha256':digest(stage/'SHA256SUMS.txt'),
            'compiled_config_sha256':digest(configs[0]),'source_changelog_sha256':hashlib.sha256(changelog).hexdigest(),
            'play_locale_receipt_sha256':locale_sha,'standalone_preview_direct_locale_verified':False,'synthetic_installed_runtime_verified':False}
    write(evidence/'package-receipt.json',result)


def splits(source,mode,evidence,artifact,log):
    require(mode=='play','Only Play-shaped AAB has this split matrix')
    p=json.loads(read(evidence/'package-receipt.json'));actual=digest(artifact)
    require(p['source']==source and p['mode']==mode and p['unsigned_package_sha256']==actual,'Split matrix source or artifact mismatch')
    raw=read(log,1<<20).decode()
    cases=[f'api{sdk}-{abi}' for sdk in (24,36) for abi in ABIS[mode]]
    require(re.findall(r'^Checking (api\d+-[\w-]+)$',raw,re.M)==cases,'Incomplete actual split matrix cases')
    for line in ('Expected rejection: API 23 with ABI arm64-v8a.','Expected rejection: API 23 with ABI armeabi-v7a.',
                 'Synthetic API 24 and 36 split sets passed for all three ABIs; API 23 correctly rejected. No install, Play delivery, or release key tested.'):
        require(line in raw.splitlines(),'Expected actual static split completion or rejection absent')
    write(evidence/'static-split-receipt.json',{**base(source,mode),'unsigned_package_sha256':actual,'synthetic_static_splits_verified':True,
          'checked_cases':cases,'rejected_cases':['api23-arm64-v8a','api23-armeabi-v7a'],
          'split_verifier_log_sha256':hashlib.sha256(raw.encode()).hexdigest()})


def collect(source,mode,evidence,status,out):
    require(status in ('success','failure','cancelled','skipped'),'Unexpected job status')
    row=base(source,mode);out.mkdir()
    result={**row,'status':status,'unsigned_package_verified':False,'synthetic_static_splits_verified':False,
            'synthetic_installed_runtime_verified':False,'retained':{},'collection_errors':[]}
    total=0
    for name in sorted(ALLOWED|{s+'.png' for s in SCREENSHOTS}):
        p=evidence/name
        if not p.exists() and not p.is_symlink():continue
        try:
            raw=read(p,MAX_PNG if p.suffix=='.png' else MAX_TEXT)
            require(total+len(raw)<=TOTAL_LIMIT,'Synthetic evidence exceeds total bound')
            if p.suffix=='.png':require(raw.startswith(b'\x89PNG\r\n\x1a\n'),'Expected synthetic PNG')
            (out/name).write_bytes(raw);total+=len(raw)
            result['retained'][name]=hashlib.sha256(raw).hexdigest()
        except (ValueError,OSError):result['collection_errors'].append(name)
    try:
        p=json.loads(read(out/'package-receipt.json'))
        require(p['source']==source and p['mode']==mode and p['unsigned_package_verified'] is True,'Package witness scope mismatch')
        result['unsigned_package_verified']=True
        if mode=='play':
            s=json.loads(read(out/'static-split-receipt.json'))
            require(s['source']==source and s['unsigned_package_sha256']==p['unsigned_package_sha256'] and s['synthetic_static_splits_verified'] is True,'Static witness mismatch')
            result['synthetic_static_splits_verified']=True
            i=json.loads(read(out/'play-split-install-receipt.json'))
            v=json.loads(read(out/'play-split-version-receipt.json'))
            require(v['unsigned_aab_sha256']==p['unsigned_package_sha256'] and v['signer_sha256']==i['signer_sha256']
                    and v['verified_before_install'] is True and v['split_count']==len(v['rows'])==len(i['installed_split_sha256'])
                    and all(r['verified'] is True for r in v['rows'])
                    and sorted(r['apk_sha256'] for r in v['rows'])==sorted(i['installed_split_sha256']),
                    'Selected split version witness differs from installed signer-verified bytes')
            runtime=read(out/'play-runtime-receipt.txt')
            require(i['unsigned_aab_sha256']==p['unsigned_package_sha256'] and i['installed_split_bytes_verified'] is True
                    and i['package']=='org.ocfproject.ocf' and i['abi']=='x86_64'
                    and runtime.startswith(b'Actual installed disposable API35 x64 Android Play-shaped synthetic split set. Native WebView phase pixel delta ')
                    and b'Self-paced visual phase binding and synthetic three-lane shared audio clock tested;' in runtime,'Installed synthetic witness mismatch')
            result['synthetic_installed_runtime_verified']=status=='success'
    except (ValueError,OSError,KeyError):
        if status=='success':result['collection_errors'].append('missing-or-mismatched-success-witness')
    if result['collection_errors']:
        result['status']='failure'
        result['synthetic_installed_runtime_verified']=False
    write(out/'qualification-summary.json',result)
    require(not result['collection_errors'],'Bounded synthetic observation collection incomplete')


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('action',choices=('scope','package','splits','collect'));p.add_argument('source');p.add_argument('mode',choices=ABIS);p.add_argument('evidence',type=Path)
    p.add_argument('inputs',nargs='*');a=p.parse_args()
    try:
        if a.action=='scope' and not a.inputs:scope(a.source,a.mode,a.evidence)
        elif a.action=='package' and len(a.inputs)==5:package(a.source,a.mode,a.evidence,*map(Path,a.inputs))
        elif a.action=='splits' and len(a.inputs)==2:splits(a.source,a.mode,a.evidence,*map(Path,a.inputs))
        elif a.action=='collect' and len(a.inputs)==2:collect(a.source,a.mode,a.evidence,a.inputs[0],Path(a.inputs[1]))
        else:raise ValueError('Unexpected held receipt input shape')
    except (ValueError,OSError,KeyError,ET.ParseError) as exc:p.error(str(exc))


if __name__=='__main__':main()
