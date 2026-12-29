#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Held hosted TV-only driver. Does not create an AVD, install or sign an APK."""
import argparse
from contextlib import nullcontext
import hashlib
import io
import json
import os
import re
import subprocess
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from PIL import Image
from tv_focus_contrast_witness import locate, luminance, screen

PORT, SERIAL, AVD = '5051', 'emulator-5570', 'ocf_tv_disposable_qa'
KEY = {'UP','DOWN','LEFT','RIGHT','CENTER','BACK','SEARCH','ENTER','DEL','SPACE'}
REQUIRED = {'browse-search','pass-search','select-search','back-editor',
            'search-key-exit','enter-editor-exit','result-focus','result-select',
            'fullscreen-reveal','fullscreen-focus','fullscreen-select',
            'pause','resume','seek','screen-awake-active','screen-awake-release'}
PAIRS = {'bright','dark','edge'}
SHA = re.compile(r'[0-9a-f]{64}')


def validate(plan):
    if set(plan) != {'source','package','apk_sha256','band_px','steps'}:
        raise ValueError('Invalid plan schema')
    if (not re.fullmatch(r'[0-9a-f]{40}',plan['source']) or
            not SHA.fullmatch(plan['apk_sha256']) or
            not re.fullmatch(r'[a-zA-Z][a-zA-Z0-9_.]+',plan['package']) or
            not isinstance(plan['band_px'],int) or not 2 <= plan['band_px'] <= 32):
        raise ValueError('Invalid provenance or band')
    steps = plan['steps']
    if not isinstance(steps,list) or not 1 <= len(steps) <= 120:
        raise ValueError('Bounded single-case step plan required')
    names = set()
    pairs = set()
    for step in steps:
        if set(step)-{'name','keys','focused','visible','absent','ime','pair','awake'}:
            raise ValueError('Unknown step field')
        name = step['name']
        if name in names or not re.fullmatch(r'[a-z0-9-]{1,48}',name):
            raise ValueError('Duplicate or invalid name')
        names.add(name)
        keys = step['keys']
        if (not isinstance(keys,list) or len(keys)>12 or
                any(k not in KEY and not re.fullmatch('[A-Z0-9]',k) for k in keys)):
            raise ValueError('Only bounded D-pad/keyboard keys allowed')
        for field in ('visible','absent'):
            if not isinstance(step[field],list) or not all(isinstance(x,str) and x for x in step[field]):
                raise ValueError('Exact labels required')
        if not isinstance(step.get('focused'),str) or not step['focused'] or not step['visible'] or not isinstance(step['ime'],bool):
            raise ValueError('Actual focused label and explicit IME state required')
        if 'awake' in step and not isinstance(step['awake'],bool):
            raise ValueError('Explicit awake flag boolean required')
        if 'pair' in step:
            pair=step['pair']
            if set(pair)!={'case','target','direction','return_direction'} or pair['case'] not in PAIRS or pair['case'] in pairs:
                raise ValueError('Invalid/duplicate stationary case')
            if pair['target'] != step['focused'] or any(pair[k] not in {'UP','DOWN','LEFT','RIGHT'} for k in ('direction','return_direction')):
                raise ValueError('Stationary target focus and explicit remote return required')
            pairs.add(pair['case'])
    if not REQUIRED <= names or pairs != PAIRS:
        raise ValueError('Incomplete required cases')
    by_name={s['name']:s for s in steps}
    for name, key, ime in [('select-search','CENTER',True),('back-editor','BACK',False),
                           ('search-key-exit','SEARCH',False),('enter-editor-exit','ENTER',False),
                           ('result-select','CENTER',False),('fullscreen-select','CENTER',False)]:
        if by_name[name]['keys'][-1:] != [key] or by_name[name]['ime'] != ime:
            raise ValueError('Required explicit key transition missing: '+name)
    for name in ('result-select','fullscreen-select','pause','resume','seek'):
        if not by_name[name]['absent'] or set(by_name[name]['visible']) & set(by_name[name]['absent']):
            raise ValueError('Selection/state transition requires exact positive and negative labels')
    for name in ('pause','resume'):
        if by_name[name]['keys'][-1:] != ['CENTER']:
            raise ValueError('Actual remote transport activation required')
    if by_name['seek']['keys'][-1:] not in (['LEFT'],['RIGHT']):
        raise ValueError('Actual remote seek direction required')
    for name in ('browse-search','pass-search','result-focus'):
        if by_name[name]['ime']:
            raise ValueError('Traversal must not enter IME')
    if by_name['screen-awake-active'].get('awake') is not True or by_name['screen-awake-release'].get('awake') is not False:
        raise ValueError('Active/release awake witness missing')


def observed_labels(xml, package):
    root=ET.fromstring(xml)
    return {s for n in root.iter('node') if n.get('package') == package
            for s in (n.get('text'),n.get('content-desc')) if s}


def ime_shown(dump):
    values=re.findall(r'(?m)^\s*mInputShown=(true|false)\s*$',dump)
    if len(set(values)) != 1:
        raise ValueError('Actual IME visibility unavailable/ambiguous')
    return values[0]=='true'


class Driver:
    def __init__(self, plan, evidence):
        self.plan,self.evidence=plan,evidence
        self.adb=[str(Path(os.environ['ANDROID_HOME'])/'platform-tools/adb'),'-P',PORT]
        self.package=plan['package']
        self.deadline=time.monotonic()+900

    def call(self, *args, global_call=False):
        left=self.deadline-time.monotonic()
        if left<=0:
            raise TimeoutError('TV proof deadline')
        return subprocess.check_output(self.adb+([] if global_call else ['-s',SERIAL])+list(args),
                                       timeout=min(35,left))

    def gate(self,stage):
        # Standalone reviewed full-plan driver retains the exact original checks.
        return nullcontext()

    def own(self):
        with self.gate('owned-device-list'):
            rows=self.call('devices',global_call=True).decode().splitlines()[1:]
            if [r.split()[:2] for r in rows if r.strip()] != [[SERIAL,'device']]:
                raise ValueError('Expected only owned disposable emulator')
        with self.gate('owned-avd-name'):
            if self.call('emu','avd','name').decode().splitlines()[0]!=AVD:
                raise ValueError('Wrong AVD')
        with self.gate('owned-boot-completed'):
            if self.call('shell','getprop','sys.boot_completed').strip()!=b'1':
                raise ValueError('Boot incomplete')
        with self.gate('owned-leanback-feature'):
            features=self.call('shell','pm','list','features')
            if b'feature:android.software.leanback' not in features.splitlines():
                raise ValueError('Actual leanback system feature absent')
        with self.gate('owned-tv-characteristics'):
            chars=self.call('shell','getprop','ro.build.characteristics').decode().strip().split(',')
            if 'tv' not in chars:
                raise ValueError('Actual TV system image required')

    def attest(self):
        self.own()
        with self.gate('installed-single-base-path'):
            paths=self.call('shell','pm','path',self.package).decode().splitlines()
            if len(paths)!=1 or not paths[0].startswith('package:') or not paths[0].endswith('/base.apk'):
                raise ValueError('Expected exactly one installed disposable base APK')
        with self.gate('installed-base-sha256'):
            digest=self.call('shell','sha256sum',paths[0][8:]).decode().split()[0]
            if digest!=self.plan['apk_sha256']:
                raise ValueError('Installed APK differs from exact synthetic artifact')

    def key(self,k):
        code='DPAD_'+k if k in {'UP','DOWN','LEFT','RIGHT','CENTER'} else k
        self.call('shell','input','keyevent','KEYCODE_'+code)
        time.sleep(.35)

    def observe(self,step):
        path='/sdcard/ocf-tv-disposable-qa.xml'
        self.call('shell','rm','-f',path)
        self.call('shell','uiautomator','dump',path)
        xml=self.call('exec-out','cat',path)
        labels=observed_labels(xml,self.package)
        if not set(step['visible'])<=labels or set(step['absent'])&labels:
            raise ValueError('Missing or unexpected exact screen labels: '+step['name'])
        # Save only bounded synthetic XML and receipt; full frames stay in memory.
        if len(xml)>1_000_000:
            raise ValueError('Hierarchy exceeds bound')
        file=self.evidence/(step['name']+'.xml')
        file.write_bytes(xml)
        rect=locate(file,self.package,step['focused'],False,True)
        if ime_shown(self.call('shell','dumpsys','input_method').decode()) != step['ime']:
            raise ValueError('Wrong actual IME state: '+step['name'])
        if 'awake' in step:
            # mHoldScreenWindow is system WindowManager's actual selected
            # keep-awake owner; where unavailable the gate fails, no fallback.
            dump=self.call('shell','dumpsys','window').decode()
            matches=re.findall(r'(?m)^\s*mHoldScreenWindow=(.*)$',dump)
            if len(matches)!=1 or (self.package in matches[0])!=step['awake']:
                raise ValueError('Actual keep-screen owner absent/wrong')
        raw=self.call('exec-out','screencap','-p')
        if len(raw)>16_000_000:
            raise ValueError('Screenshot exceeds bound')
        im=Image.open(io.BytesIO(raw))
        if im.format!='PNG' or im.width>4096 or im.height>2160:
            raise ValueError('Unexpected screenshot geometry')
        im=im.convert('RGB')
        x1,y1,x2,y2=rect
        if not 0<=x1<x2<=im.width or not 0<=y1<y2<=im.height:
            raise ValueError('Focused control outside frame')
        return im,rect,hashlib.sha256(raw).hexdigest()

    def pair(self,step):
        pair=step['pair']; target=pair['target']; band=self.plan['band_px']
        # Actual first focused frame. Neighboring focus must remain actual and
        # target unchanged in each unfocused hierarchy; exact labels only.
        frames=[]; rects=[]; hashes=[]
        for i in range(2):
            im,rect,digest=self.observe(dict(step,name=step['name']+'-f'+str(i)))
            frames.append(im);rects.append(rect);hashes.append(digest)
        self.key(pair['direction'])
        for i in range(2):
            path='/sdcard/ocf-tv-disposable-qa.xml'
            self.call('shell','rm','-f',path)
            self.call('shell','uiautomator','dump',path)
            xml=self.call('exec-out','cat',path)
            if len(xml)>1_000_000: raise ValueError('Hierarchy exceeds bound')
            f=self.evidence/(step['name']+'-u'+str(i)+'.xml');f.write_bytes(xml)
            rects.append(locate(f,self.package,target,False,False))
            raw=self.call('exec-out','screencap','-p')
            if len(raw)>16_000_000: raise ValueError('Screenshot exceeds bound')
            im=Image.open(io.BytesIO(raw))
            if im.format!='PNG' or im.size!=frames[0].size: raise ValueError('Frame differs')
            frames.append(im.convert('RGB'));hashes.append(hashlib.sha256(raw).hexdigest())
        self.key(pair['return_direction'])
        self.observe(dict(step,name=step['name']+'-restored'))
        if len(set(rects))!=1:
            raise ValueError('Stationary target moved after D-pad')
        x1,y1,x2,y2=rects[0]; w,h=frames[0].size
        crop=(max(0,x1-2*band),max(0,y1-2*band),min(w,x2+2*band),min(h,y2+2*band))
        box=(x1-crop[0],y1-crop[1],x2-crop[0],y2-crop[1])
        crops=[im.crop(crop) for im in frames]
        if crops[0].width>1024 or crops[0].height>768:
            raise ValueError('Contrast crop exceeds evidence bound')
        for label, image in zip(('f0','f1','u0','u1'),crops):
            image.save(self.evidence/(step['name']+'-'+label+'.png'))
        # Sample outside review band in unfocused frame, not assumed scene.
        pixels=crops[2].load()
        surround=[luminance(pixels[x,y]) for y in range(crops[2].height)
                  for x in range(crops[2].width)
                  if x<box[0]-band or x>=box[2]+band or y<box[1]-band or y>=box[3]+band]
        if not surround: raise ValueError('No surrounding pixels')
        mean=sum(surround)/len(surround)
        if pair['case']=='bright' and mean<.6 or pair['case']=='dark' and mean>.2:
            raise ValueError('Actual bright/dark surroundings not demonstrated')
        result=screen(crops[2],crops[3],crops[0],crops[1],box,band)
        if not result['passed']: raise ValueError('Actual contrast witness failed: '+str(result))
        return {'contrast':result,'surround_luminance':mean,'frame_hashes':hashes}

    def run(self):
        self.attest()
        for step in self.plan['steps']:
            self.own()
            for key in step['keys']: self.key(key)
            _,rect,digest=self.observe(step)
            receipt={'step':step['name'],'bounds':rect,'frame_sha256':digest}
            if 'pair' in step: receipt.update(self.pair(step))
            with (self.evidence/'steps.jsonl').open('a') as f:
                f.write(json.dumps(receipt)+'\n')


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('plan',type=Path);p.add_argument('evidence',type=Path)
    a=p.parse_args()
    plan=json.loads(a.plan.read_text());validate(plan)
    if (os.environ.get('GITHUB_ACTIONS')!='true' or
            os.environ.get('ANDROID_ADB_SERVER_PORT')!=PORT or
            os.environ.get('ADB_SERVER_SOCKET')!='tcp:127.0.0.1:'+PORT or
            a.evidence.resolve().parent!=Path(os.environ['RUNNER_TEMP']).resolve() or
            a.evidence.name!='tv-disposable-evidence' or
            os.environ.get('SOURCE')!=plan['source']):
        raise ValueError('Only exact hosted isolated TV lane permitted')
    a.evidence.mkdir(mode=0o700)
    Driver(plan,a.evidence).run()


if __name__=='__main__':main()
