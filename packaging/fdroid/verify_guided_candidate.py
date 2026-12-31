#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Held F-Droid source/package/reproducibility proof. No signing or publication."""
import argparse
import hashlib
import importlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
from zipfile import ZipFile, BadZipFile

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
locale=importlib.import_module('regular-locale-payload')
notes=importlib.import_module('stage-localized-release-notes')
assets=importlib.import_module('check-guided-android-assets')
content=importlib.import_module('check-guided-release-content')
guided=importlib.import_module('guided_android_release_policy')
manifest=importlib.import_module('check-android-installer-manifest')
POLICY='packaging/fdroid/guided-reproducibility-policy.json'
DRAFT='packaging/fdroid/org.ocfproject.ocf.draft.yml'
PACKAGE='org.ocfproject.ocf'
ABIS=('armeabi-v7a','arm64-v8a','x86_64')
NATIVE=('libapp.so','libflutter.so','libocf_engine.so','libocf_labs_projectm.so','libprojectM-4.so','libc++_shared.so')
RENDERER_NATIVE=NATIVE[2:]
NOTICE_NAMES=('README.txt','hlslparser-license.txt','ndk-notices.txt','ndk-toolchain-notices.txt','projectm-eval-mit.txt','projectm-lgpl-2.1.txt','projectm-notice.txt')
STAGE='android/app/src/fdroidGuided/assets'
RECEIPT='ocf-fdroid-guided/qualification-receipt.json'
NOTICE='ocf-fdroid-guided/notices/'
SHA=re.compile(r'[a-f0-9]{40}\Z'); HEX=re.compile(r'[a-f0-9]{64}\Z')
MAX_MEMBER=12<<20


def require(ok,message):
    if not ok:raise ValueError(message)


def sha(raw):return hashlib.sha256(raw).hexdigest()


def unique(pairs):
    d={}
    for k,v in pairs:require(k not in d,'Duplicate F-Droid receipt field');d[k]=v
    return d


def decode(raw):
    require(0<len(raw)<=64<<10,'Unexpected F-Droid receipt size')
    return json.loads(raw,object_pairs_hook=unique)


def canonical(value):return (json.dumps(value,sort_keys=True,separators=(',',':'))+'\n').encode()


def digest_file(path):
    require(path.is_file() and not path.is_symlink(),'Expected existing regular local proof file')
    h=hashlib.sha256()
    with path.open('rb') as f:
        for b in iter(lambda:f.read(1<<20),b''):h.update(b)
    return h.hexdigest()


def clean_source(source):
    require(SHA.fullmatch(source) is not None,'Expected exact product source SHA')
    git=['git','--no-replace-objects','-C',str(ROOT)]
    require(subprocess.check_output([*git,'rev-parse','HEAD'],text=True).strip()==source,'F-Droid verifier requires exact reviewed source checkout')
    require(not subprocess.check_output([*git,'status','--porcelain','--untracked-files=no']),'Tracked source differs from exact reviewed source')


def policy(root):
    raw=locale.read_regular(root,POLICY,64<<10);p=decode(raw)
    require(set(p)=={'schema','activation','admitted','publication_authorized','draft_developer_signer_sha256','qualification_abis','apksigcopier_tool','production_recipe','metadata_submission'} and type(p['schema']) is int and p['schema']==1 and p['activation']=='held' and p['admitted'] is False and p['publication_authorized'] is False and p['production_recipe'] is None and p['metadata_submission'] is None,'F-Droid production/submission is separately held; no activation in this contract')
    require(isinstance(p['draft_developer_signer_sha256'],str) and HEX.fullmatch(p['draft_developer_signer_sha256']) and p['draft_developer_signer_sha256']!='0'*64 and p['qualification_abis']==list(ABIS),'Unexpected F-Droid draft signer or ABI scope')
    tool=p['apksigcopier_tool']
    require(tool is None or (isinstance(tool,dict) and set(tool)=={'executable_sha256','reviewed_distribution_sha256','version'} and all(isinstance(tool[k],str) and HEX.fullmatch(tool[k]) and tool[k]!='0'*64 for k in ('executable_sha256','reviewed_distribution_sha256')) and isinstance(tool['version'],str) and re.fullmatch(r'[0-9]+(?:\.[0-9]+){1,3}',tool['version'])), 'Unexpected F-Droid verifier tool pin')
    draft=locale.read_regular(root,DRAFT,64<<10).decode()
    require(re.findall(r'^AllowedAPKSigningKeys:\s*([a-f0-9]{64})\s*$',draft,re.M)==[p['draft_developer_signer_sha256']],'F-Droid draft pin differs')
    require(not re.search(r'^(?:Binaries|Builds|CurrentVersion|CurrentVersionCode):',draft,re.M),'Do not turn the held metadata draft into submission metadata')
    return raw,p


def renderer_members(raw):
    require(0<len(raw)<=64<<10,'Renderer manifest size')
    expected={f'libs/{abi}/{lib}' for abi in ABIS for lib in RENDERER_NATIVE}|{'assets/ocf-eyes-open-notices/'+n for n in NOTICE_NAMES}
    rows={}
    for line in raw.decode().splitlines():
        match=re.fullmatch(r'([a-f0-9]{64})  ([A-Za-z0-9_./+\-]+)',line)
        require(match is not None and match[2] not in rows and match[2] in expected,'Unexpected renderer manifest member')
        rows[match[2]]=match[1]
    require(set(rows)==expected,'Incomplete triple-ABI renderer and license inventory')
    return rows


def expected_receipt(root,source,version,build,renderer,frozen,frozen_sha):
    p,_=policy(root);renderer_members(renderer)
    require(SHA.fullmatch(source) and HEX.fullmatch(frozen_sha) and sha(frozen)==frozen_sha,'Exact source/frozen note digest required')
    expected_locale=locale.receipt(locale.load_pins(),'fdroid',source,version,build)
    notes.expected_packs(root,frozen,version,frozen_sha)
    return {'schema':1,'channel':'fdroid','package':PACKAGE,'source':source,'version_name':version,'version_code':build,'abis':list(ABIS),'policy_sha256':sha(p),'renderer_manifest_sha256':sha(renderer),'locale_receipt_sha256':sha(locale.encode(expected_locale)),'frozen_notes_sha256':frozen_sha,'scope':'fdroid-guided-unsigned-qualification','admitted':False,'publication_authorized':False}


def license_files(root):
    result={}
    for path,raw in guided.notice_files(root).items():
        require(path.startswith(guided.NOTICE_ROOT),'Unexpected guided notice path')
        result[NOTICE+path.removeprefix(guided.NOTICE_ROOT)]=raw
    return result


def prepare(product,source,version,build,renderer,frozen,frozen_sha):
    require(not (product/'.git').exists(),'Use a disposable exact source archive')
    expected=expected_receipt(product,source,version,build,renderer,frozen,frozen_sha)
    require((product/POLICY).read_bytes()==(ROOT/POLICY).read_bytes(),'Exact control and archive F-Droid policy differ')
    dest=product/STAGE;cursor=product
    for part in STAGE.split('/'):
        cursor=cursor/part;require(not cursor.is_symlink(),'Redirected F-Droid stage path')
    require(not dest.exists(),'Refusing previous F-Droid stage')
    for name,raw in {RECEIPT:canonical(expected),**license_files(product)}.items():
        target=dest/name;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(raw)
    return expected


def declared_app_assets(root):
    # Existing explicit Flutter app asset list is the entire allowed app data
    # scope. Refuse broad directory inputs rather than accidentally including
    # new private libraries/media. Flutter's generated own assets/packages are
    # outside these explicit application-data prefixes.
    pubspec=locale.read_regular(root,'pubspec.yaml',256<<10).decode()
    names=re.findall(r'(?m)^    - ((?:assets/|docs/screenshots/|native/third_party/)[^\n]+)$',pubspec)
    require(names and len(names)==len(set(names)) and all(not p.endswith('/') and all(x not in ('','.','..') for x in p.split('/')) for p in names),'Unsafe or nonexplicit Flutter app data declaration')
    return names


def verify_payload(root,apk,source,version,build,renderer,frozen,frozen_sha,*,signed=False):
    expected=expected_receipt(root,source,version,build,renderer,frozen,frozen_sha)
    renderer_map=renderer_members(renderer);required_locale=locale.receipt(locale.load_pins(),'fdroid',source,version,build)
    base='assets/';prefix=base+'flutter_assets/'
    exact={base+RECEIPT:canonical(expected),**{base+path:raw for path,raw in license_files(root).items()},**{base+path:raw for path,raw in assets.expected_assets(root).items()},**{prefix+path:raw for path,raw in content.common_assets(root).items()},**{prefix+path:raw for path,raw in notes.expected_packs(root,frozen,version,frozen_sha).items()},prefix+'CHANGELOG.md':frozen}
    declared=set(declared_app_assets(root)); dynamic=set(required_locale['localized'])|{locale.RECEIPT}
    for path in declared:
        member=prefix+path
        if member not in exact and path not in required_locale['english']:
            exact[member]=locale.read_regular(root,path,MAX_MEMBER)
    with ZipFile(apk) as z:
        locale.verify_archive(z,'apk',required_locale);rows={i.filename:i for i in z.infolist()}
        require(len(rows)==len(z.infolist()) and z.testzip() is None,'Duplicate or corrupted F-Droid APK entry')
        app_data={name.removeprefix(prefix) for name,item in rows.items() if not item.is_dir() and name.startswith(tuple(prefix+x for x in ('assets/','docs/screenshots/','native/third_party/')))}
        require(app_data==declared|dynamic,'Unexpected or missing declared Flutter application data')
        if not signed:
            with apk.open('rb') as f:
                f.seek(max(0,z.start_dir-16));require(f.read(16)!=b'APK Sig Block 42','Qualification APK unexpectedly signed')
            require(not any(re.fullmatch(r'META-INF/[^/]+\.(SF|RSA|DSA|EC)',n,re.I) for n in rows),'Qualification APK unexpectedly carries v1 signatures')
        gated={n for n in rows if n.startswith(base+'ocf-fdroid-guided/') and not rows[n].is_dir()}
        require(gated=={n for n in exact if n.startswith(base+'ocf-fdroid-guided/')},'Incomplete or extra F-Droid qualification notice assets')
        require(not any(n.startswith(base+'ocf-guided-release-policy.json') or n.startswith(base+'ocf-guided-source-notices/') for n in rows),'Play/direct guided release mark cannot masquerade as F-Droid')
        for name,raw in exact.items():require(locale.archive_file(z,rows,name,MAX_MEMBER)==raw,'Exact F-Droid payload differs: '+name)
        renderer_notices={n for n in rows if n.startswith('assets/ocf-eyes-open-notices/') and not rows[n].is_dir()}
        require(renderer_notices=={n for n in renderer_map if n.startswith('assets/')},'Incomplete or extra renderer legal notice inventory')
        for name,digest in renderer_map.items():
            if name.startswith('assets/'):require(sha(locale.archive_file(z,rows,name,MAX_MEMBER))==digest,'Renderer legal notice differs: '+name)
        all_libs={n for n in rows if re.fullmatch(r'lib/[^/]+/[^/]+\.so',n)}
        require(all_libs=={f'lib/{abi}/{lib}' for abi in ABIS for lib in NATIVE},'F-Droid qualification must contain the exact six libraries for all three ABIs')
        require(not any(n.lower().endswith(('.milk','.blend','.zip','.p12','.jks','.keystore','.pem','.ocfbackup','.mp4')) for n in rows),'Unexpected private/editable/demo/preset archive')
    # Existing closed guided runtime and illustration verifier also rejects
    # extras; the independent channel-specific full content check above
    # deliberately does NOT invoke the Play/Preview admission gate.
    assets.verify(root,apk,'apk',True)
    return expected


def output(argv,*,env=None):return subprocess.check_output([str(x) for x in argv],text=True,stderr=subprocess.DEVNULL,env=env)


def signer_environment(sdk):
    # The reviewed comparator invokes apksigner by name. Do not inherit a
    # caller-controlled PATH, Python/Java injection or comparator overrides.
    require(not any(k.startswith('APKSIGCOPIER_') for k in os.environ),'Unexpected APKSIGCOPIER override environment')
    tools=(sdk/'build-tools/36.0.0').resolve(strict=True)
    signer=tools/'apksigner'
    require(signer.is_file() and not signer.is_symlink() and os.access(signer,os.X_OK),'Expected selected SDK 36.0.0 apksigner executable')
    require(os.pathsep not in str(tools) and '\n' not in str(tools),'Invalid selected SDK tool path')
    # System Python/Java and shell helpers take precedence over SDK sibling
    # filenames. If a system apksigner exists, refuse instead of silently
    # selecting it in the comparator child.
    env={'PATH':os.pathsep.join(('/usr/bin','/bin',str(tools))),'LANG':'C.UTF-8','LC_ALL':'C.UTF-8'}
    require(shutil.which('apksigner',path=env['PATH'])==str(signer),'Comparator apksigner lookup differs from selected SDK')
    return signer,env


def verify_native(root,apk,sdk,version,build,renderer,*,signed=False):
    tools=sdk/'build-tools/36.0.0';analyzer=sdk/'cmdline-tools/latest/bin/apkanalyzer'
    raw=output([analyzer,'manifest','print',apk]);import xml.etree.ElementTree as ET
    parsed=ET.fromstring(raw);manifest._check_root(parsed,'fdroid');a=manifest.ANDROID
    require(parsed.get(a+'versionName')==version and parsed.get(a+'versionCode')==str(build) and parsed.find('uses-sdk').get(a+'minSdkVersion')=='24' and parsed.find('uses-sdk').get(a+'targetSdkVersion')=='36','Wrong F-Droid Android identity/version/SDK')
    subprocess.run([str(tools/'zipalign'),'-c','-P','16','4',str(apk)],check=True,stdout=subprocess.DEVNULL)
    signer,signer_env=signer_environment(sdk)
    verify=subprocess.run([str(signer),'verify','--verbose','--print-certs',str(apk)],capture_output=True,text=True,env=signer_env)
    if signed:
        _,p=policy(root);certs=re.findall(r'^Signer #\d+ certificate SHA-256 digest: ([a-f0-9]+)$',verify.stdout,re.M)
        require(verify.returncode==0 and certs==[p['draft_developer_signer_sha256']] and re.search(r'^Verified using v(?:2|3) scheme .+: true$',verify.stdout,re.M),'Signed reference must match the single draft-pinned developer certificate and APK v2/v3 signature')
    else:require(verify.returncode!=0,'Expected unsigned independent build')
    notification=importlib.import_module('check-android-notification-resources')
    notification.verify(root,'apk',output([tools/'aapt2','dump','resources',apk]))
    readelf=sdk/'ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf'
    nm=readelf.with_name('llvm-nm')
    with ZipFile(apk) as z,tempfile.TemporaryDirectory(prefix='fdroid-static-') as tmp:
        for abi in ABIS:
            machine={'armeabi-v7a':'ARM','arm64-v8a':'AArch64','x86_64':'Advanced Micro Devices X86-64'}[abi]
            for lib in NATIVE:
                path=Path(tmp)/(abi+'-'+lib);member=z.getinfo(f'lib/{abi}/{lib}')
                require(0<member.file_size<=128<<20,'Unexpected native library size');path.write_bytes(z.read(member))
                require(re.search(r'Machine:\s+'+re.escape(machine)+r'$',output([readelf,'-hW',path]),re.M),'Wrong native ELF ABI')
                loads=[line.split()[-1] for line in output([readelf,'-lW',path]).splitlines() if line.strip().startswith('LOAD ')]
                allowed={0x4000,0x8000,0x10000,0x20000,0x40000,0x80000,0x100000,0x200000}
                if abi=='armeabi-v7a':allowed|={0x1000,0x2000}
                require(loads and all(int(v,16) in allowed for v in loads),'Native ELF alignment differs')
                if lib=='libocf_engine.so':
                    symbols=output([nm,'--dynamic','--defined-only',path])
                    for symbol in ('ocf_play_guided_visual_mix_v1','ocf_guided_visual_mix_gain_v1','ocf_labs_analysis_enable','ocf_labs_analysis_spectrum','ocf_play_timeline_effects_v8','ocf_render_timeline_flac_v8','ocf_play_mix_ambience'):
                        require(re.search(r'\sT\s'+symbol+r'$',symbols,re.M),'Missing native guided/renderer/locale export: '+symbol)
    return True


def inspect(apk,source,version,build,renderer,frozen,frozen_sha,sdk,*,signed=False):
    digest=digest_file(apk);expected=verify_payload(ROOT,apk,source,version,build,renderer,frozen,frozen_sha,signed=signed)
    verify_native(ROOT,apk,sdk,version,build,renderer,signed=signed)
    require(digest_file(apk)==digest,'APK changed while being inspected')
    return {**expected,'apk_sha256':digest,'static_verified':True,'developer_signature_verified':signed,'independent_build_verified':False,'installed_runtime_verified':False,'reproducibility_verified':False,'publication_authorized':False}


def compare_reproduced(upstream_unsigned,rebuilt_unsigned,developer_signed,source,version,build,renderer,frozen,frozen_sha,sdk,apksigcopier):
    _,p=policy(ROOT); tool=p['apksigcopier_tool']
    require(tool is not None,'Held: independently review and source-pin actual apksigcopier distribution/executable before reproducibility verification')
    require(apksigcopier.is_file() and not apksigcopier.is_symlink() and os.access(apksigcopier,os.X_OK) and digest_file(apksigcopier)==tool['executable_sha256'],'F-Droid comparison executable differs from exact reviewed source pin')
    apksigcopier=apksigcopier.resolve(strict=True)
    signer,env=signer_environment(sdk)
    version_output=output([apksigcopier,'--version'],env=env).strip()
    require(re.fullmatch(r'(?:apksigcopier(?:, version)?\s+)?'+re.escape(tool['version']),version_output),'F-Droid comparison tool version differs')
    require(not os.path.samefile(upstream_unsigned,rebuilt_unsigned),'Two independent build outputs required; cannot reuse same file')
    first=inspect(upstream_unsigned,source,version,build,renderer,frozen,frozen_sha,sdk)
    other=inspect(rebuilt_unsigned,source,version,build,renderer,frozen,frozen_sha,sdk)
    signed=inspect(developer_signed,source,version,build,renderer,frozen,frozen_sha,sdk,signed=True)
    require(first['apk_sha256']==other['apk_sha256'],'Independent unsigned APK bytes differ; solve reproducibility, do not copy signature yet')
    # compare verifies developer signatures against an unsigned rebuild; it
    # does not access a key, produce a distribution artifact, or publish.
    require(signer_environment(sdk)==(signer,env),'Comparator tool binding changed during inspection')
    subprocess.run([str(apksigcopier),'compare',str(developer_signed),'--unsigned',str(rebuilt_unsigned)],check=True,stdout=subprocess.DEVNULL,env=env)
    require(digest_file(upstream_unsigned)==first['apk_sha256'] and digest_file(rebuilt_unsigned)==other['apk_sha256'] and digest_file(developer_signed)==signed['apk_sha256'],'Reproducibility input changed during verification')
    return {**first,'reference_signed_apk_sha256':signed['apk_sha256'],'developer_signature_verified':True,'reproducibility_verified':True,'independent_build_verified':False,'qualification_note':'Exact APK byte and signature comparison only; actual independent builder provenance, signer/channel approval, installed runtime and source licensing/metadata review remain separately held.','publication_authorized':False,'admitted':False}


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',required=True);p.add_argument('--version',required=True);p.add_argument('--build',required=True,type=int);p.add_argument('--renderer-manifest',required=True,type=Path);p.add_argument('--frozen-notes',required=True,type=Path);p.add_argument('--frozen-notes-sha256',required=True);sub=p.add_subparsers(dest='mode',required=True)
    prep=sub.add_parser('prepare');prep.add_argument('--product',required=True,type=Path)
    check=sub.add_parser('inspect');check.add_argument('--apk',required=True,type=Path);check.add_argument('--android-sdk',required=True,type=Path)
    compare=sub.add_parser('compare');compare.add_argument('--upstream-unsigned',required=True,type=Path);compare.add_argument('--rebuilt-unsigned',required=True,type=Path);compare.add_argument('--developer-signed',required=True,type=Path);compare.add_argument('--android-sdk',required=True,type=Path);compare.add_argument('--apksigcopier',required=True,type=Path)
    a=p.parse_args()
    try:
        clean_source(a.source);policy(ROOT)
        require(a.renderer_manifest.is_file() and not a.renderer_manifest.is_symlink() and 0<a.renderer_manifest.stat().st_size<=64<<10 and a.frozen_notes.is_file() and not a.frozen_notes.is_symlink() and 0<a.frozen_notes.stat().st_size<=notes.LIMIT,'Expected bounded immutable source receipts')
        args=(a.source,a.version,a.build,a.renderer_manifest.read_bytes(),a.frozen_notes.read_bytes(),a.frozen_notes_sha256)
        if a.mode=='prepare': result=prepare(a.product,*args)
        elif a.mode=='inspect':result=inspect(a.apk,*args,a.android_sdk)
        else:result=compare_reproduced(a.upstream_unsigned,a.rebuilt_unsigned,a.developer_signed,*args,a.android_sdk,a.apksigcopier)
    except (ValueError,OSError,KeyError,subprocess.CalledProcessError,BadZipFile) as exc:p.error(str(exc))
    print(json.dumps(result,sort_keys=True))

if __name__=='__main__':main()
