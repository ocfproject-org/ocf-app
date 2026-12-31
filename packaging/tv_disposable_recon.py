#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Held exact hosted TV Home and direction-only reconnaissance, not qualification."""
import argparse
from contextlib import contextmanager, nullcontext
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time
import xml.etree.ElementTree as ET

from tv_disposable_dpad_qa import Driver,PORT,SERIAL,AVD

IMAGE='system-images;android-36;android-tv;x86_64'
PROFILE='tv_1080p'
PACKAGE='org.ocfproject.ocf.preview'
VERSION='0.1.0-alpha.990022'
CODE=992022
DIRECTIONS=('DOWN','UP','RIGHT','LEFT')
HEX=re.compile(r'[0-9a-f]{64}\Z')
SOURCE=re.compile(r'[0-9a-f]{40}\Z')
MAX_XML=1_000_000
SCOPE='held-disposable-android-tv-home-direction-reconnaissance'
STAGES=frozenset({'owned-device-list','owned-avd-name','owned-boot-completed','owned-leanback-feature',
    'owned-tv-characteristics','owned-sdk-abi','apk-sha256','apk-signer','apk-badging','fresh-package-state',
    'guest-airplane-mode','guest-wifi-disable','install-deadline','synthetic-install','installed-single-base-path',
    'installed-base-sha256','installed-version-abi','install-receipt-write','launch-home','home-observed','direction-home-observed'})


def failure_kind(exc):
    # Never serialize exceptions, subprocess output, file names, or guest data.
    if isinstance(exc,(subprocess.TimeoutExpired,TimeoutError)):return 'timeout'
    if isinstance(exc,subprocess.SubprocessError):return 'subprocess-failed'
    if isinstance(exc,OSError):return 'io-failed'
    if isinstance(exc,(UnicodeError,ET.ParseError,IndexError,KeyError,TypeError)):return 'unexpected-format'
    return 'strict-check-failed'



def require(ok,message):
    if not ok:raise ValueError(message)


def host_scope(source):
    expect={'GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted','GITHUB_REPOSITORY':'ocfproject-org/ocf-app',
            'GITHUB_RUN_ATTEMPT':'1','GITHUB_EVENT_NAME':'pull_request','SOURCE':source}
    require(SOURCE.fullmatch(source) and all(os.environ.get(k)==v for k,v in expect.items()),'Exact held hosted TV source scope required')
    actual=subprocess.check_output(['git','--no-replace-objects','rev-parse','HEAD'],text=True).strip()
    require(actual==source and not subprocess.check_output(['git','--no-replace-objects','status','--porcelain','--untracked-files=no']),
            'Hosted TV source differs or is dirty')


def small(path):
    require(path.is_file() and not path.is_symlink() and 0<path.stat().st_size<=128<<10,'Expected bounded SDK/profile metadata')
    return path.read_bytes()


def props(raw):
    rows={}
    for line in raw.decode().splitlines():
        if not line.strip() or line.lstrip().startswith(('#','!')):continue
        require('=' in line,'Unexpected SDK/profile properties')
        k,v=line.split('=',1);k=k.strip()
        require(k not in rows,'Duplicate SDK/profile property');rows[k]=v.strip()
    return rows


def local(tag):return tag.rsplit('}',1)[-1]


def verify_image(sdk):
    root=sdk/'system-images/android-36/android-tv/x86_64'
    src=small(root/'source.properties');xml=small(root/'package.xml')
    p=props(src)
    require(all(p.get(k)==v for k,v in {
        'Pkg.Revision':'4','AndroidVersion.ApiLevel':'36','SystemImage.Abi':'x86_64','SystemImage.TagId':'android-tv'
    }.items()),'Expected actual reviewed Android TV API36 x64 image revision 4')
    require(b'<!DOCTYPE' not in xml.upper() and b'<!ENTITY' not in xml.upper(),'Unexpected SDK XML entity')
    tree=ET.fromstring(xml);rows=[n for n in tree.iter() if local(n.tag)=='localPackage']
    require(len(rows)==1 and rows[0].get('path')==IMAGE,'Actual SDK package identity differs')
    n=rows[0];revs=[x for x in n if local(x.tag)=='revision'];licenses=[x for x in n if local(x.tag)=='uses-license']
    revision={local(x.tag):(x.text or '').strip() for x in revs[0]} if len(revs)==1 else {}
    require(revision.get('major')=='4' and set(revision)<={'major','minor','micro'} and all(revision.get(k,'0')=='0' for k in ('minor','micro'))
            and len(licenses)==1 and licenses[0].get('ref')=='android-sdk-license','Actual SDK image revision or license differs')
    return {'sdk_image':IMAGE,'revision':4,'license':'android-sdk-license',
            'source_properties_sha256':hashlib.sha256(src).hexdigest(),'package_xml_sha256':hashlib.sha256(xml).hexdigest()}


def verify_profile(avd_home):
    data=small(avd_home/(AVD+'.avd')/'config.ini');p=props(data)
    require(p.get('hw.device.name')==PROFILE and p.get('image.sysdir.1','').replace('\\','/').rstrip('/')=='system-images/android-36/android-tv/x86_64',
            'Actual AVD profile/image differs from reviewed TV profile')
    return {'avd':AVD,'profile':PROFILE,'config_sha256':hashlib.sha256(data).hexdigest()}


def digest_file(path):
    require(path.is_file() and not path.is_symlink() and 0<path.stat().st_size<=256<<20,'Expected bounded local synthetic APK')
    h=hashlib.sha256()
    with path.open('rb') as f:
        for b in iter(lambda:f.read(1<<20),b''):h.update(b)
    return h.hexdigest()


def verify_apk(path,sha,cert,sdk,gate=lambda _:nullcontext()):
    with gate('apk-sha256'):
        require(HEX.fullmatch(sha) and HEX.fullmatch(cert) and digest_file(path)==sha,'Exact synthetic signed APK digest differs')
    tools=sdk/'build-tools/36.0.0'
    with gate('apk-signer'):
        result=subprocess.check_output([str(tools/'apksigner'),'verify','--print-certs',str(path)],timeout=35).decode()
        require(re.findall(r'^Signer #\d+ certificate SHA-256 digest: ([a-f0-9]+)$',result,re.M)==[cert],'Synthetic APK signer differs')
    with gate('apk-badging'):
        badging=subprocess.check_output([str(tools/'aapt2'),'dump','badging',str(path)],timeout=35).decode()
        rows=[r for r in badging.splitlines() if r.startswith('package: ')]
        require(len(rows)==1 and f"name='{PACKAGE}' versionCode='{CODE}' versionName='{VERSION}'" in rows[0]
                and "android.permission.REQUEST_INSTALL_PACKAGES" not in badging,'Exact ordinary non-direct synthetic APK identity differs')


def visible_rows(raw):
    require(0<len(raw)<=MAX_XML,'Actual TV hierarchy exceeded bound')
    tree=ET.fromstring(raw);result=[]
    for n in tree.iter('node'):
        if n.get('package')!=PACKAGE:continue
        bounds=n.get('bounds','');m=re.fullmatch(r'\[(\d+),(\d+)\]\[(\d+),(\d+)\]',bounds)
        if not m:continue
        x,y,r,b=map(int,m.groups())
        if r<=x or b<=y:continue
        labels=[s for k in ('text','content-desc') for s in (n.get(k,'').splitlines()) if s]
        require(all(len(s)<=1024 for s in labels) and len(result)<512,'Actual TV labels exceeded bound')
        result.append({'labels':labels,'bounds':bounds,'class':n.get('class','')[:128],
                       'focused':n.get('focused')=='true','enabled':n.get('enabled')=='true'})
    return result


def snapshot(raw):
    rows=visible_rows(raw);focus=[r for r in rows if r['focused']]
    labels=sorted({s for r in rows if r['enabled'] for s in r['labels']})
    return {'actual_home_observed':'Visual practice' in labels,'visible_labels':labels,
            'input_focus_count':len(focus),'input_focused_nodes':focus,'actual_package_node_count':len(rows),
            'hierarchy_sha256':hashlib.sha256(raw).hexdigest()}


def write(path,row):
    data=(json.dumps(row,sort_keys=True,indent=2)+'\n').encode()
    require(len(data)<=MAX_XML,'TV observation exceeded bound')
    path.write_bytes(data)


class Recon(Driver):
    def __init__(self,source,apk_sha,evidence):
        require(SOURCE.fullmatch(source) and HEX.fullmatch(apk_sha),'Exact diagnostic source and APK digests required')
        super().__init__({'source':source,'package':PACKAGE,'apk_sha256':apk_sha},evidence)
        self.deadline=time.monotonic()+300
        self.last_completed=None

    @contextmanager
    def gate(self,stage):
        require(stage in STAGES,'Unexpected diagnostic stage')
        row={'schema':1,'scope':SCOPE,'source':self.plan['source'],'apk_sha256':self.plan['apk_sha256'],
             'stage':stage,'last_completed':self.last_completed,'state':'started','failure_kind':None,
             'production_signer_verified':False,'physical_tv_verified':False,'publication_authorized':False,'admitted':False}
        path=self.evidence/'tv-recon-checkpoint.json'
        write(path,row)
        try:yield
        except (ValueError,OSError,KeyError,IndexError,TypeError,ET.ParseError,subprocess.SubprocessError) as exc:
            row.update(state='failed',failure_kind=failure_kind(exc));write(path,row);raise
        else:
            self.last_completed=stage
            row.update(state='passed',last_completed=stage);write(path,row)

    def own_tv36(self):
        self.own()
        with self.gate('owned-sdk-abi'):
            require(self.call('shell','getprop','ro.build.version.sdk').strip()==b'36'
                    and self.call('shell','getprop','ro.product.cpu.abi').strip()==b'x86_64','Expected actual TV API36 x64 guest')

    def hierarchy(self):
        self.own_tv36();path='/sdcard/ocf-tv-recon.xml'
        self.call('shell','rm','-f',path)
        self.call('shell','uiautomator','dump',path)
        return self.call('exec-out','cat',path)

    def run_recon(self,apk,sha,cert,source):
        self.own_tv36()
        verify_apk(apk,sha,cert,Path(os.environ['ANDROID_HOME']),self.gate)
        with self.gate('fresh-package-state'):
            packages=self.call('shell','pm','list','packages',PACKAGE).decode().splitlines()
            require('package:'+PACKAGE not in packages,'Expected fresh disposable TV app state')
        with self.gate('guest-airplane-mode'):
            self.call('shell','cmd','connectivity','airplane-mode','enable')
        with self.gate('guest-wifi-disable'):
            self.call('shell','svc','wifi','disable')
        self.own_tv36()
        with self.gate('install-deadline'):
            left=self.deadline-time.monotonic();require(left>0,'TV reconnaissance deadline')
        with self.gate('synthetic-install'):
            installed=subprocess.check_output(self.adb+['-s',SERIAL,'install',str(apk)],timeout=min(120,left))
            require(b'Success' in installed,'Synthetic TV install failed')
        self.attest()
        with self.gate('installed-version-abi'):
            pkg=self.call('shell','dumpsys','package',PACKAGE).decode()
            require(re.search(r'(?m)^\s*versionCode=992022(?:\s|$)',pkg)
                    and re.search(r'(?m)^\s*versionName=0\.1\.0-alpha\.990022\s*$',pkg)
                    and re.search(r'(?m)^\s*primaryCpuAbi=x86_64\s*$',pkg),'Actual installed TV package version or ABI differs')
        with self.gate('install-receipt-write'):
            write(self.evidence/'tv-install-receipt.json',{'source':source,'package':PACKAGE,'version_name':VERSION,'version_code':CODE,
                  'abi':'x86_64','sdk':36,'synthetic_signer_sha256':cert,'installed_apk_sha256':sha,'installed_bytes_verified':True,
                  'physical_tv_verified':False,'production_signer_verified':False,'publication_authorized':False})
        self.own_tv36()
        # Launch exact app only; do not activate any controls, tap, type,
        # dismiss a dialog, jump to a screen or use a phone fallback.
        with self.gate('launch-home'):
            self.call('shell','am','start','-W','-n',PACKAGE+'/.MainActivity')
        until=time.monotonic()+90;last=None
        while time.monotonic()<until:
            try:last=snapshot(self.hierarchy())
            except subprocess.SubprocessError:time.sleep(.5);continue
            write(self.evidence/'last-home-observation.json',last)
            if last['actual_home_observed']:break
            time.sleep(.5)
        with self.gate('home-observed'):
            require(last is not None and last['actual_home_observed'],'Actual ordinary TV Home not observed; no guessed navigation')
        write(self.evidence/'home-observation.json',last)
        for i,key in enumerate(DIRECTIONS):
            self.own_tv36()
            self.key(key)
            observed=snapshot(self.hierarchy());observed['direction']=key
            write(self.evidence/f'direction-{i+1}.json',observed)
            with self.gate('direction-home-observed'):
                require(observed['actual_home_observed'],'Direction left actual Home; stop without activation or fallback')
        self.attest()


def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--source',required=True)
    m=p.add_mutually_exclusive_group(required=True);m.add_argument('--verify-image',action='store_true')
    m.add_argument('--verify-profile',action='store_true');m.add_argument('--recon',action='store_true')
    p.add_argument('--apk',type=Path);p.add_argument('--apk-sha256');p.add_argument('--signer-sha256');p.add_argument('--evidence',type=Path,required=True)
    a=p.parse_args()
    try:
        host_scope(a.source)
        runner=Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
        require(a.evidence.resolve().parent==runner and a.evidence.name=='tv-disposable-evidence','Expected dedicated TV evidence root')
        a.evidence.mkdir(mode=0o700,exist_ok=True)
        require(not a.evidence.is_symlink(),'Unexpected redirected TV evidence destination')
        if a.verify_image:
            write(a.evidence/'tv-scope.json',{'schema':1,'scope':SCOPE,'source':a.source,'actual_dpad_control_qualification':False,'physical_tv_verified':False,'publication_authorized':False,'admitted':False})
            write(a.evidence/'tv-sdk-image.json',verify_image(Path(os.environ['ANDROID_HOME'])));return
        if a.verify_profile:
            write(a.evidence/'tv-avd-profile.json',verify_profile(Path(os.environ['ANDROID_AVD_HOME'])));return
        require(os.environ.get('ANDROID_ADB_SERVER_PORT')==PORT and os.environ.get('ADB_SERVER_SOCKET')=='tcp:127.0.0.1:'+PORT
                and a.apk is not None and a.apk.resolve(strict=True).is_relative_to(runner)
                and HEX.fullmatch(a.apk_sha256 or '') and HEX.fullmatch(a.signer_sha256 or ''),
                'Expected exact owned TV ADB and local synthetic APK')
        result={'schema':1,'scope':SCOPE,'source':a.source,'apk_sha256':a.apk_sha256,
                'home_direction_observations_complete':False,'actual_dpad_control_qualification':False,
                'actual_accessibility_focus_qualification':False,'physical_tv_verified':False,'production_signer_verified':False,
                'publication_authorized':False,'admitted':False}
        try:
            Recon(a.source,a.apk_sha256,a.evidence).run_recon(a.apk,a.apk_sha256,a.signer_sha256,a.source)
            result['home_direction_observations_complete']=True
        finally:write(a.evidence/'tv-recon-summary.json',result)
    except (ValueError,OSError,KeyError,IndexError,TypeError,ET.ParseError,subprocess.SubprocessError):
        p.error('Held TV reconnaissance stopped; no qualification or publication.')


if __name__=='__main__':main()
