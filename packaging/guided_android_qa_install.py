# SPDX-License-Identifier: Apache-2.0
"""Optional hosted-only Play-shaped synthetic split installation, not admission."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import subprocess
import sys
import tempfile
from zipfile import ZipFile

PREVIEW='org.ocfproject.ocf.preview'
PLAY='org.ocfproject.ocf'
PLAY_ACTIVITY=PLAY+'/org.ocfproject.ocf.preview.MainActivity'
VERSION='0.1.0-alpha.990022'
ABI='x86_64'
NATIVE={'libapp.so','libflutter.so','libocf_engine.so','libocf_labs_projectm.so','libprojectM-4.so','libc++_shared.so'}
BUNDLETOOL_SHA256='a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29'
HEX=re.compile(r'[0-9a-f]{64}\Z')
ROOT=Path(__file__).resolve().parents[1]


def require(condition,message):
    if not condition:raise ValueError(message)


def arguments(argv):
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('artifact',type=Path)
    parser.add_argument('evidence',type=Path)
    parser.add_argument('--play-splits',action='store_true')
    parser.add_argument('--aab-sha256')
    parser.add_argument('--bundletool',type=Path)
    a=parser.parse_args(argv)
    a.play=a.play_splits
    if a.play:
        if not (a.artifact.suffix=='.aab' and a.aab_sha256 and HEX.fullmatch(a.aab_sha256)
                and a.aab_sha256!='0'*64 and a.bundletool):
            parser.error('Play split QA needs exact unsigned AAB digest and pinned bundletool')
    elif a.artifact.suffix!='.apk' or a.aab_sha256 is not None or a.bundletool is not None:
        parser.error('Default Preview uses just its exact standalone QA APK')
    a.package=PLAY if a.play else PREVIEW
    a.code=990022 if a.play else 992022
    a.activity=PLAY_ACTIVITY if a.play else PREVIEW+'/.MainActivity'
    return a


def digest_file(path):
    require(path.is_file() and not path.is_symlink(),'Expected regular QA artifact file')
    h=hashlib.sha256()
    with path.open('rb') as f:
        for chunk in iter(lambda:f.read(1<<20),b''):h.update(chunk)
    return h.hexdigest()


def contains_guided_base(path):
    with ZipFile(path) as z:return 'assets/stillwater/index.html' in z.namelist()


def split_inventory(directory):
    rows=sorted(directory.rglob('*'))
    require(all(not p.is_symlink() and (p.is_dir() or (p.is_file() and p.suffix=='.apk')) for p in rows),'Unexpected extracted split member')
    apks=[p for p in rows if p.is_file()]
    require(2<=len(apks)<=32,'Expected complete base and ABI split set')
    libs=set();bases=0
    for apk in apks:
        with ZipFile(apk) as z:
            names=z.namelist()
            require(len(names)==len(set(names)),'Duplicate APK member')
            if 'assets/stillwater/index.html' in names:bases+=1
            for name in names:
                if name.startswith('lib/') and name.endswith('.so'):
                    match=re.fullmatch(r'lib/([^/]+)/([^/]+\.so)',name)
                    require(match and match[1]==ABI,'Wrong split native ABI')
                    require(match[2] not in libs,'Duplicate split native library')
                    libs.add(match[2])
    require(bases==1,'Expected one detailed guided base split')
    require(libs==NATIVE,'Incomplete or unexpected guided native inventory')
    return apks


def installed_play(shell,expected,cert):
    require(len(expected)>=2 and all(HEX.fullmatch(x) for x in expected) and HEX.fullmatch(cert),'Expected exact verified split and signer digests')
    pkg=shell('dumpsys','package',PLAY).decode()
    for pattern in (r'^\s*versionCode=990022(?:\s|$)',r'^\s*versionName=0\.1\.0-alpha\.990022\s*$',r'^\s*primaryCpuAbi=x86_64\s*$'):
        require(re.search(pattern,pkg,re.M),'Installed Play package version or ABI mismatch')
    rows=shell('pm','path',PLAY).decode().splitlines()
    paths=[r.removeprefix('package:') for r in rows]
    require(len(paths)==len(expected) and len(set(paths))==len(paths)
            and all(r.startswith('package:') and re.fullmatch(r'/data/app/(?:[A-Za-z0-9_~=+-]+/)*org\.ocfproject\.ocf-[A-Za-z0-9_~=+-]+/[A-Za-z0-9_.-]+\.apk',p)
                    for r,p in zip(rows,paths)),'Installed complete Play split paths differ')
    resolved=shell('cmd','package','resolve-activity','--brief','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-p',PLAY).decode().strip().splitlines()
    require(resolved and resolved[-1] in (PLAY_ACTIVITY,PLAY+'/.preview.MainActivity'),'Installed Play launcher activity differs from approved native namespace')
    actual=set()
    for path in paths:
        raw=shell('sha256sum',path,timeout=90).decode().strip()
        match=re.fullmatch(r'([a-f0-9]{64})\s+('+re.escape(path)+r')',raw)
        require(match and match[1] not in actual,'Installed split digest unavailable or duplicate')
        actual.add(match[1])
    require(actual==expected,'Installed split bytes differ from the exact signer-verified set')
    return {'package':PLAY,'version_name':VERSION,'version_code':990022,'abi':ABI,
            'signer_sha256':cert,'activity':PLAY_ACTIVITY,'installed_split_sha256':sorted(actual),'installed_split_bytes_verified':True,
            'production_signer_verified':False,'store_delivery_verified':False,'publication_authorized':False}


def host_command(args,timeout=180):
    # Do not echo test key/password arguments or host paths to observations.
    try:
        result=subprocess.run([str(a) for a in args],stdout=subprocess.PIPE,stderr=subprocess.PIPE,timeout=timeout)
    except subprocess.TimeoutExpired:
        raise ValueError('Held synthetic Play tooling exceeded its fixed deadline') from None
    require(result.returncode==0,'Held synthetic Play tooling failed')
    return result.stdout


def install_play(a,adb,shell,own):
    """Generate, verify and install one complete split set on the owned API35 AVD.

    No provided key/cert or external .apks is accepted. Only the exact unsigned
    AAB and pinned bundletool are supplied; generated artifacts and key die
    with this private scratch directory. No Play service or account is used.
    """
    own()
    require(os.environ.get('GITHUB_ACTIONS')=='true','Hosted disposable runner only')
    temp=Path(os.environ['RUNNER_TEMP']).resolve()
    for path in (a.artifact,a.bundletool):
        require(path.resolve(strict=True).is_relative_to(temp),'Expected runner-local QA input')
    require(digest_file(a.artifact)==a.aab_sha256,'Exact unsigned AAB digest mismatch')
    require(digest_file(a.bundletool)==BUNDLETOOL_SHA256,'Pinned bundletool bytes differ')
    require(shell('getprop','ro.build.version.sdk').strip()==b'35'
            and shell('getprop','ro.product.cpu.abi').strip()==ABI.encode(),'Expected owned API35 x64 emulator')
    require('package:'+PLAY not in shell('pm','list','packages',PLAY).decode().splitlines(),'Play package already installed in disposable guest')
    with ZipFile(a.artifact) as z:
        require(not any(re.fullmatch(r'META-INF/[^/]+\.(SF|RSA|DSA|EC)',n,re.I) for n in z.namelist()),'Expected unsigned AAB')
    sdk=Path(os.environ['ANDROID_HOME']);tools=sdk/'build-tools/36.0.0'
    java=Path(os.environ['JAVA_HOME'])/'bin/java';keytool=java.with_name('keytool')
    bt=[java,'-jar',a.bundletool]
    require(host_command([*bt,'version']).strip()==b'1.18.3','Unexpected bundletool version')
    host_command([sys.executable,ROOT/'packaging/check-guided-android-assets.py',a.artifact,'--channel','aab','--marked'])
    with tempfile.TemporaryDirectory(prefix='held-guided-play-',dir=temp) as directory:
        scratch=Path(directory);key=scratch/'disposable.p12';apks=scratch/'selected.apks'
        spec=scratch/'device.json';selected=scratch/'selected';selected.mkdir()
        spec.write_text(json.dumps({'supportedAbis':[ABI],'supportedLocales':['en-US'],'screenDensity':320,'sdkVersion':35}))
        manifest=scratch/'unsigned-manifest.xml'
        manifest.write_bytes(host_command([*bt,'dump','manifest',f'--bundle={a.artifact}']))
        host_command([sys.executable,ROOT/'packaging/check-android-installer-manifest.py','--channel','play',manifest])
        password=secrets.token_hex(16)
        host_command([keytool,'-genkeypair','-storetype','PKCS12','-keystore',key,'-storepass',password,'-keypass',password,
                      '-alias','qa','-keyalg','RSA','-keysize','2048','-validity','2','-dname','CN=OCF Disposable Guided Play Split QA'])
        cert=hashlib.sha256(host_command([keytool,'-exportcert','-keystore',key,'-storepass',password,'-alias','qa'])).hexdigest()
        host_command([*bt,'build-apks',f'--bundle={a.artifact}',f'--output={apks}',f'--device-spec={spec}',f'--ks={key}',
                      '--ks-key-alias=qa',f'--ks-pass=pass:{password}',f'--key-pass=pass:{password}',f'--aapt2={tools/"aapt2"}'],timeout=240)
        key.unlink()
        host_command([*bt,'extract-apks',f'--apks={apks}',f'--output-dir={selected}',f'--device-spec={spec}'])
        files=split_inventory(selected)
        base=[p for p in files if contains_guided_base(p)]
        require(len(base)==1,'Expected exactly one detailed base APK')
        host_command([sys.executable,ROOT/'packaging/check-guided-android-assets.py',base[0],'--channel','apk','--marked'])
        manifest=scratch/'selected-base-manifest.xml'
        manifest.write_bytes(host_command([sdk/'cmdline-tools/latest/bin/apkanalyzer','manifest','print',base[0]]))
        host_command([sys.executable,ROOT/'packaging/check-android-installer-manifest.py','--channel','play',manifest])
        host_command([sys.executable,ROOT/'packaging/check-android-delivery.py','--build-tools',tools,'--package',PLAY,
                      '--version-code','990022','--cert-sha256',cert,'--abi',ABI,*files])
        # The exact synthetic archive may retain the original Changelog;
        # check version separately, never manufacture a published heading.
        for path in files:
            badging=host_command([tools/'aapt2','dump','badging',path]).decode()
            rows=[r for r in badging.splitlines() if r.startswith('package: ')]
            require(len(rows)==1 and re.search(r"\bversionName='0\.1\.0-alpha\.990022'",rows[0]),'Split version name mismatch')
        expected={digest_file(p) for p in files}
        require(len(expected)==len(files) and digest_file(a.artifact)==a.aab_sha256,'Split/AAB bytes changed')
        own()
        require(b'Success' in adb('install-multiple',*[str(p) for p in files],timeout=180),'Synthetic Play split install failed')
        own()
        r=installed_play(shell,expected,cert)
        r.update({'schema':1,'scope':'owned-disposable-API35-x64-synthetic-Play-splits','unsigned_aab_sha256':a.aab_sha256,
                  'signed_selected_apks_sha256':digest_file(apks),'bundletool_sha256':BUNDLETOOL_SHA256,
                  'installed_runtime_verified':False,'physical_abi_runtime_verified':False,'upgrade_rollback_verified':False})
        (a.evidence/'play-split-install-receipt.json').write_text(json.dumps(r,sort_keys=True,indent=2)+'\n')
