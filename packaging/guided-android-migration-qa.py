#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Actual staged, one-scene synthetic two-package Android migration proof.

Never a full 22-slot/5-scene/Box admission. No app-private reads/writes, no
owner data, no media downloads. Only exact user-visible native controls.
"""
import argparse, hashlib, io, json, os, re, stat, subprocess, sys, time
from pathlib import Path
import xml.etree.ElementTree as ET
from PIL import Image, ImageStat
from guided_android_qa_storage import wait_external_storage, checked_run
from guided_android_migration_fixture import (fixture, receipt, audit_backup, prefs, read_json, LABS_SOURCE, RECEIVER_SOURCE, LABS_PACKAGE, RECEIVER_PACKAGE)

DOCS={'com.android.documentsui','com.google.android.documentsui'}
HEADINGS=('Focus sound bed','Optional narration','Optional background ambience')
TITLES=('OCF QA migration bed','OCF QA migration narration','OCF QA migration ambience')
LEVELS=('Focus bed level','Narration volume','Background volume')
ROW='Detailed 3D · Audio choices'
MISSING='Audio missing or has another role. Add eligible audio, then review again.'
SCENE='audio.stillwater'

def label(n):return '\n'.join(filter(None,(n.get('text'),n.get('content-desc'))))
def bounds(n):
    b=list(map(int,re.findall(r'\d+',n.get('bounds',''))))
    return b if len(b)==4 and b[2]>b[0] and b[3]>b[1] else None

def hierarchy(raw,pkg):
    out=[]
    def visit(node,web=False,parent='',role=None,role_bounds='',viewport=''):
        n=dict(node.attrib);web=web or n.get('class')=='android.webkit.WebView'
        if node.tag=='node':
            roles=[h for h in HEADINGS if h in label(n).splitlines()] if n.get('package')==pkg and not web else []
            assert len(roles)<=1
            if roles:role,role_bounds=roles[0],n.get('bounds','')
            if n.get('class')=='android.widget.ScrollView':viewport=n.get('bounds','')
            n.update(_web=web,_parent=parent,_role=role,_role_bounds=role_bounds,_viewport=viewport);out.append(n)
        for child in node:visit(child,web,n.get('bounds',parent),role,role_bounds,viewport)
    visit(ET.fromstring(raw));return out

def exact_nodes(rows,text,packages,enabled=True,cls=None,contains=False):
    return [n for n in rows if n.get('package') in packages and bounds(n) and (enabled is None or n.get('enabled')==str(enabled).lower()) and (not cls or n.get('class')==cls) and (text in label(n) if contains else text in label(n).splitlines())]

def one(rows,what):
    assert len(rows)==1,(what,len(rows));return rows[0]


def launcher_anr(rows):
    # Only the disposable Android system's exact Pixel Launcher ANR dialog.
    # Never dismiss an OCF/app crash, generic alert, ambiguous dialog or wait.
    titles=[n for n in exact_nodes(rows,"Pixel Launcher isn't responding",{'android'},True,'android.widget.TextView')
            if n.get('resource-id')=='android:id/alertTitle']
    if not titles:return None
    one(titles,'unique system Pixel Launcher ANR')
    return one([n for n in exact_nodes(rows,'Close app',{'android'},True,'android.widget.Button')
                if n.get('resource-id')=='android:id/aerr_close'],'exact system launcher ANR close')

def launcher_component(raw,pkg):
    assert pkg in {LABS_PACKAGE,RECEIVER_PACKAGE}
    lines=raw.decode('utf-8').strip().splitlines();assert lines
    component=lines[-1].strip();assert re.fullmatch(re.escape(pkg)+r'/[A-Za-z0-9_.$]+',component),'Unresolved or wrong package launcher activity'
    return component

def document(rows,name):
    return one([n for n in rows if n.get('package') in DOCS and n.get('class')=='android.widget.TextView' and n.get('text')==name and n.get('enabled')=='true' and bounds(n)],'exact document filename')

def role_library(rows,pkg,heading):
    app=[n for n in rows if n.get('package')==pkg and not n['_web'] and bounds(n)]
    sections=[n for n in app if heading in label(n).splitlines()]
    assert len(sections)<=1, 'Ambiguous actual role section'
    if not sections:return None
    section=sections[0];h=bounds(section)
    hits=[]
    for n in app:
        b=bounds(n)
        if n['_role']==heading and n['_role_bounds']==section['bounds'] and n.get('class')=='android.widget.Button' and n.get('enabled')=='true' and 'Library' in label(n).splitlines() and h[0]<=b[0]<b[2]<=h[2] and h[1]<=b[1]<b[3]<=h[3]:hits.append(n)
    assert len(hits)<=1,'Ambiguous exact role Library button'
    return hits[0] if hits else None

def selected_role(rows,pkg,heading,title):
    return any(n.get('package')==pkg and n['_role']==heading and title in label(n).splitlines() and bounds(n) for n in rows)

def review_row(rows,pkg,status,enabled):
    # Flutter CheckboxListTile merges the title and state; never accept a
    # generic status belonging to another row or on a separate page.
    hits=[n for n in rows if n.get('package')==pkg and bounds(n) and n.get('class')=='android.widget.CheckBox' and ROW in label(n).splitlines() and status in label(n).splitlines() and n.get('enabled')==str(enabled).lower() and n.get('checked')==str(enabled).lower()]
    return one(hits,'actual Stillwater audio review row')

def slider_geometry(rows,pkg,pattern,fraction):
    hits=[]
    for n in rows:
        if n.get('package')!=pkg or n['_web'] or n.get('class')!='android.widget.SeekBar' or n.get('enabled')!='true':continue
        m=re.fullmatch(pattern,(n.get('content-desc') or n.get('text','')).strip()); b=bounds(n);t=bounds({'bounds':n['_parent']})
        if m and b and t and t[0]<=b[0]<b[2]<=t[2] and t[1]<=b[1]<b[3]<=t[3] and t[2]-t[0]>2*(b[2]-b[0]):hits.append((m,b,t))
    m,b,t=one(hits,'actual Flutter slider role and track');inset=(b[2]-b[0])/2;left,right=t[0]+inset,t[2]-inset; x=round((b[0]+b[2])/2);y=round((b[1]+b[3])/2);before=int(m[1])/100
    assert abs((x-left)/(right-left)-before)<=.06,'Slider thumb does not match actual semantic value'
    return x,y,round(left+(right-left)*fraction),before

def level_pattern(name):
    assert name in ('Volume',*LEVELS)
    role=re.escape(name)
    # Flutter Android may expose either label-first or value-first semantics.
    return rf'(?=(?:{role}[,\n ]+\d+ percent|\d+ percent[,\n ]+{role})$)(?:{role}[,\n ]+)?(\d+) percent(?:[,\n ]+{role})?'

def level_visible(rows,pkg,pattern):
    hits=[n for n in rows if n.get('package')==pkg and not n['_web'] and n.get('class')=='android.widget.SeekBar' and n.get('enabled')=='true' and re.fullmatch(pattern,(n.get('content-desc') or n.get('text','')).strip()) and bounds(n)]
    assert len(hits)<=1,'Ambiguous native level control'
    if not hits:return False
    n=hits[0];b=bounds(n);v=bounds({'bounds':n.get('_viewport','')})
    # Android clips accessibility bounds at viewport edges. Never drag a
    # partially visible track at the bottom/top of the scrolling settings.
    return v is not None and (v[0]<=b[0]<b[2]<=v[2] and v[1]<b[1]<b[3]<v[3])

def level_slider_geometry(rows,pkg,pattern,fraction):
    assert level_visible(rows,pkg,pattern),'Native level track is clipped by the viewport'
    # Actual continuous sliders may report the whole track instead of the
    # thumb. The semantic role and post-input readback remain mandatory.
    hits=[]
    for n in rows:
        if n.get('package')!=pkg or n['_web'] or n.get('class')!='android.widget.SeekBar' or n.get('enabled')!='true':continue
        m=re.fullmatch(pattern,(n.get('content-desc') or n.get('text','')).strip());b=bounds(n);t=bounds({'bounds':n['_parent']})
        if m and b and t:hits.append((m,b,t))
    m,b,t=one(hits,'actual native level role and track')
    before=int(m[1])/100
    assert 0<=before<=1 and 0<=fraction<=1
    if b==t:
        height=b[3]-b[1];width=b[2]-b[0];assert width>2*height,'Invalid continuous slider track'
        left,right=b[0]+height/2,b[2]-height/2
        return round(left+(right-left)*before),round((b[1]+b[3])/2),round(left+(right-left)*fraction),before
    return slider_geometry(rows,pkg,pattern,fraction)

def actual_audio_seconds(rows,pkg):
    matches=[]
    for n in rows:
        if n.get('package')!=pkg or n['_web'] or n.get('class')!='android.widget.SeekBar' or n.get('enabled')!='true' or not bounds(n):continue
        m=re.fullmatch(r'(\d+)%,\s*(\d+(?:\.\d+)?)\s*s',(n.get('content-desc') or n.get('text','')).strip())
        if m:matches.append(float(m[2]))
    return one(matches,'actual enabled native audio clock')

def later_audio_seconds(rows,pkg,first):
    value=actual_audio_seconds(rows,pkg)
    return value if value>first+.5 else None

MAX_QA_APK_BYTES=128*1024*1024

def single_base_apk(raw,pkg):
    # API35 monolithic disposable QA input only, never read split or arbitrary
    # paths. Android generates randomized base paths with the package prefix.
    assert pkg in (LABS_PACKAGE,RECEIVER_PACKAGE)
    rows=raw.decode('ascii').splitlines();assert len(rows)==1,'Expected one installed monolithic base APK'
    pattern=r'package:(/data/app/(?:[A-Za-z0-9_~=-]+/)*'+re.escape(pkg)+r'-[A-Za-z0-9_~=-]+/base\.apk)'
    m=re.fullmatch(pattern,rows[0]);assert m,'Unexpected installed base APK path';return m[1]

def installed_package_identity(dump,uid_rows,pkg,version,code,guest_abi):
    assert pkg in (LABS_PACKAGE,RECEIVER_PACKAGE) and guest_abi=='x86_64'
    assert re.search(r'^\s*Package \['+re.escape(pkg)+r'\]\s*\(',dump,re.M),'Installed package identity mismatch'
    assert re.search(r'^\s*versionCode='+re.escape(code)+r'\b',dump,re.M) and re.search(r'^\s*versionName='+re.escape(version)+r'\s*$',dump,re.M),'Installed version mismatch'
    assert re.search(r'^\s*primaryCpuAbi=x86_64\s*$',dump,re.M),'Installed primary native ABI mismatch'
    secondary=re.findall(r'^\s*secondaryCpuAbi=(\S+)\s*$',dump,re.M);assert not secondary or all(x=='null' for x in secondary),'Unexpected secondary installed ABI'
    rows=[line.strip() for line in uid_rows.decode('ascii').splitlines() if line.strip()];assert len(rows)==1,'Unexpected package UID rows'
    m=re.fullmatch(r'package:'+re.escape(pkg)+r' uid:(\d+)',rows[0]);assert m,'Installed package UID unavailable'
    return {'package':pkg,'version':version,'version_code':int(code),'primary_abi':'x86_64','guest_abi':guest_abi,'uid':m[1]}

def verify_base_bytes(expected_size,expected_sha,raw):
    assert 0<expected_size<=MAX_QA_APK_BYTES and len(raw)==expected_size,'Installed base readback size mismatch'
    actual=hashlib.sha256(raw).hexdigest();assert actual==expected_sha,'Installed base SHA differs from signed QA input'
    return {'base_apk_count':1,'signed_input_sha256':expected_sha,'installed_base_sha256':actual,'readback_bytes':len(raw),'match':True}

def dropped_identity(uid,gid,euid,egid,groups,status,expected_uid,expected_gid):
    assert uid==euid==expected_uid and gid==egid==expected_gid and uid>0 and gid>0 and not groups,'Guest workload not exact nonroot runner identity'
    fields=dict(line.split(':',1) for line in status.splitlines() if ':' in line)
    for key in ('CapInh','CapPrm','CapEff','CapBnd','CapAmb'):
        assert re.fullmatch(r'0+',fields.get(key,'').strip()),'Guest workload retained capability'
    assert fields.get('NoNewPrivs','').strip()=='1','Guest workload can gain privileges'


class FreshUiUnavailable(AssertionError):
    """A capture-only failure; never an ownership or business-action failure."""


class QA:
    def __init__(self,args):
        assert os.environ.get('GITHUB_ACTIONS')=='true' and os.environ.get('OCF_MIGRATION_HOSTED_QA')=='yes'
        self.e=args.evidence; self.inputs=args.inputs; self.package=LABS_PACKAGE; self.stage='boot'; self.adb_base=[str(Path(os.environ['ANDROID_HOME'])/'platform-tools/adb'),'-P','5049'];self.ns=args.namespace
        assert self.e.is_dir() and self.inputs.is_dir() and self.e.parent==Path(os.environ['RUNNER_TEMP'])
        self.r=receipt(args.inputs/'fixtures/fixture-receipt.json');self.installed={}
    def run(self,cmd,timeout=45):return checked_run(cmd,timeout,self.e)
    def adb(self,*args,timeout=45):return self.run(self.adb_base+['-s','emulator-5568',*map(str,args)],timeout)
    def shell(self,*args,timeout=45):return self.adb('shell',*args,timeout=timeout)
    def own(self,timeout=15):
        dropped_identity(os.getuid(),os.getgid(),os.geteuid(),os.getegid(),os.getgroups(),Path('/proc/self/status').read_text(),int(os.environ['OCF_QA_RUNNER_UID']),int(os.environ['OCF_QA_RUNNER_GID']))
        assert os.readlink('/proc/self/ns/net')==self.ns==os.environ['OCF_QA_NETNS'] and self.ns!=os.environ['OCF_QA_HOST_NETNS'], 'Wrong private network namespace'
        assert not self.run(['ip','-4','route','show','default']).strip() and not self.run(['ip','-6','route','show','default']).strip(), 'Guest namespace has a default route'
        links=self.run(['ip','-o','link','show']).decode().splitlines();assert len(links)==1 and re.match(r'^\d+: lo:',links[0]),'Guest namespace has external link'
        rows=self.run(self.adb_base+['devices'],timeout).decode().splitlines()[1:];assert [r.split()[:2] for r in rows if r.strip()]==[['emulator-5568','device']]
        assert self.adb('emu','avd','name',timeout=timeout).decode().splitlines()[0]=='ocf_guided_migration_qa'
        assert self.shell('getprop','sys.boot_completed',timeout=timeout).strip()==b'1'
        for service in ('package','activity'):assert self.shell('service','check',service,timeout=timeout).strip()==f'Service {service}: found'.encode()
    def nodes(self):
        # Every capture independently verifies the disposable guest identity.
        # Do not classify an identity or cleanup failure as a transient dump.
        self.own();path='/sdcard/ocf-migration-qa.xml';self.shell('rm','-f',path)
        try:
            self.shell('uiautomator','dump',path,timeout=35);raw=self.adb('exec-out','cat',path)
        except subprocess.SubprocessError as exc:
            raise FreshUiUnavailable('Fresh actual UI hierarchy capture failed') from exc
        if not raw.startswith(b'<?xml') or len(raw)>MAX_XML_BYTES:
            raise FreshUiUnavailable('Fresh actual UI hierarchy unavailable')
        try:rows=hierarchy(raw,self.package)
        except ET.ParseError as exc:raise FreshUiUnavailable('Fresh actual UI hierarchy malformed') from exc
        if not rows:raise FreshUiUnavailable('Fresh actual UI hierarchy empty')
        # Only preserve a newly captured, parsed hierarchy, never reuse an
        # earlier dump after a picker or other asynchronous transition.
        (self.e/'last-ui.xml').write_bytes(raw);return rows
    def fresh(self,ready,*,timeout=30,attempts=5):
        # Retry only the read-only UI capture/observation, not any tap, swipe,
        # transfer or other business action. Existing global wait is unchanged.
        end=time.monotonic()+timeout;last='capture not attempted'
        for attempt in range(attempts):
            if time.monotonic()>=end:break
            try:rows=self.nodes()
            except FreshUiUnavailable:last='fresh hierarchy unavailable'
            else:
                result=ready(rows)
                if result is not None and result is not False and time.monotonic()<end:return result
                last='expected visible context unavailable'
            remaining=end-time.monotonic()
            if attempt+1<attempts and remaining>0:time.sleep(min(.4,remaining))
        raise AssertionError('Bounded fresh UI readiness failed: '+last)
    def fresh_rows(self,packages=None):
        expected={self.package} if packages is None else packages
        return self.fresh(lambda rows: rows if any(n.get('package') in expected and bounds(n) for n in rows) else None)
    def snap(self,name):
        rows=self.fresh_rows();(self.e/(name+'.xml')).write_bytes((self.e/'last-ui.xml').read_bytes());png=self.adb('exec-out','screencap','-p');im=Image.open(io.BytesIO(png)).convert('RGB');assert max(ImageStat.Stat(im).stddev)>3,'Blank synthetic screenshot';(self.e/(name+'.png')).write_bytes(png);return rows,im
    def mark(self,name,details=None):
        self.stage=name;(self.e/'progress.json').write_text(json.dumps({'scope':'staged single Stillwater audio scene, no full migration or release admission','completed':name,'details':details or {}},indent=2)+'\n');print('STAGE',name,flush=True)
    def wait(self,fn,timeout=90):
        end=time.monotonic()+timeout;last=None
        while time.monotonic()<end:
            try:
                result=fn(self.nodes())
                if result is not None and result is not False:return result
            except (AssertionError,subprocess.SubprocessError,ValueError,ET.ParseError) as ex:last=type(ex).__name__
            time.sleep(.4)
        raise AssertionError('Bounded actual UI condition not met: '+str(last))
    def find(self,text,pkgs=None,enabled=True,cls=None,contains=False,timeout=90):
        return self.wait(lambda rows: one(exact_nodes(rows,text,pkgs or {self.package},enabled,cls,contains),text),timeout)
    def point(self,n):
        b=bounds(n);assert b; self.shell('input','tap',str((b[0]+b[2])//2),str((b[1]+b[3])//2));time.sleep(.5)
    def tap(self,text,**kw):self.point(self.find(text,**kw));print('TAP',text,flush=True)
    def swipe(self,down=True):self.shell('input','swipe','440','1390' if down else '500','440','1000' if down else '1100','380');time.sleep(.4)
    def scroll_find(self,text,**kwargs):
        for _ in range(12):
            rows=self.fresh_rows(kwargs.get('pkgs',{self.package})); hits=exact_nodes(rows,text,kwargs.get('pkgs',{self.package}),kwargs.get('enabled',True),kwargs.get('cls'),kwargs.get('contains',False))
            if hits:return one(hits,text)
            self.swipe()
        raise AssertionError('Actual scroll target unavailable: '+text)
    def back(self):self.shell('input','keyevent','4');time.sleep(.5)
    def launch(self,pkg,cold=False):
        assert pkg in {LABS_PACKAGE,RECEIVER_PACKAGE};self.package=pkg;self.own()
        if cold:self.shell('am','force-stop',pkg)
        # Directly resolve and start the exact installed launcher activity. A
        # disposable Pixel Launcher ANR is not the product under test.
        component=launcher_component(self.shell('cmd','package','resolve-activity','--brief','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-p',pkg),pkg)
        title='OCF Labs' if pkg==LABS_PACKAGE else 'OCF Preview'
        def start():
            result=self.shell('am','start','-W','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-n',component,timeout=90).decode()
            assert 'Status: ok' in result,'Exact launcher activity start did not complete'
        def ready(rows):
            failure=launcher_anr(rows)
            if failure is not None:return ('system-launcher-anr',failure)
            hits=exact_nodes(rows,title,{pkg})
            return ('app',one(hits,title)) if hits else None
        start();kind,node=self.wait(ready,120)
        if kind=='system-launcher-anr':
            self.point(node);print('Recovered exact disposable Pixel Launcher ANR, not an OCF alert',flush=True);start()
            kind,node=self.wait(ready,120);assert kind=='app','System launcher ANR persisted after one bounded recovery'
        self.find('Play')
    def download_root(self):
        def at_download(rows):return exact_nodes(rows,'Downloads',DOCS,True,'android.widget.TextView')
        def picker_ready(rows):
            if at_download(rows):return ('downloads',None)
            roots=exact_nodes(rows,'Show roots',DOCS)
            return ('roots',one(roots,'actual DocumentsUI roots control')) if roots else None
        # The action launching DocumentsUI is already complete. Wait for a
        # fresh visible picker hierarchy, not the previous Labs/Preview page.
        mode,node=self.fresh(picker_ready)
        if mode=='roots':
            self.point(node);print('TAP Show roots',flush=True)
            target=self.fresh(lambda rows:one(at_download(rows),'actual DocumentsUI Downloads') if at_download(rows) else None)
            self.point(target);print('TAP Downloads',flush=True)
        self.fresh(lambda rows:bool(at_download(rows)))
    def open_doc(self,filename):
        self.download_root();node=self.wait(lambda rows:document(rows,filename));self.point(node)
    def save_doc(self,filename):
        assert re.fullmatch(r'[a-zA-Z0-9-]+\.(ocfbackup|json)',filename)
        self.download_root()
        item=self.wait(lambda rows:one([n for n in rows if n.get('package') in DOCS and n.get('class')=='android.widget.EditText' and n.get('enabled')=='true' and bounds(n)],'actual save name field'))
        self.point(item);self.shell('input','keycombination','KEYCODE_CTRL_LEFT','KEYCODE_A');self.shell('input','text',filename)
        self.find(filename,pkgs=DOCS,cls='android.widget.EditText');self.tap('SAVE',pkgs=DOCS,cls='android.widget.Button')
    def read_export(self,filename):
        assert re.fullmatch(r'[a-zA-Z0-9-]+\.(ocfbackup|json)',filename); target=self.inputs/filename
        assert not target.exists();self.adb('pull','/sdcard/Download/'+filename,target,timeout=90);assert 0<target.stat().st_size<16*1024*1024
        return target
    def backup_page(self):
        self.launch(self.package,cold=True);self.tap('Settings');self.point(self.scroll_find('App backup and restore'));self.find('Open an app backup')
    def restore(self,filename,expected_takes,conflicts=False):
        self.backup_page();self.tap('Open an app backup');self.open_doc(filename);self.find('Review: '+filename,timeout=150)
        self.find(f'{expected_takes} new reusable voice take',contains=True)
        self.find('1 conflicting file group' if conflicts else '0 conflicting file groups',contains=True)
        self.find('1 conflicting take' if conflicts else '0 conflicting takes',contains=True)
        self.snap(filename.replace('.ocfbackup','')+'-review');self.tap('Restore reviewed data');self.find('Restore finished.',contains=True,timeout=150);self.snap(filename.replace('.ocfbackup','')+'-restore')
    def export_backup(self,filename,phase):
        self.backup_page();self.tap('Prepare an app backup');n=self.find('All portable data',cls='android.widget.CheckBox');assert n.get('checked')=='true';self.tap('Choose save location');self.save_doc(filename)
        self.find('Saved and verified '+filename+'.',contains=True,timeout=180);self.snap(phase+'-saved');path=self.read_export(filename);q=audit_backup(path,self.r,phase);(self.e/(phase+'-audit.json')).write_text(json.dumps(q,indent=2)+'\n');return path
    def visual(self,scene=True):
        self.launch(self.package,cold=True);self.tap('Visual practice (Labs)' if self.package==LABS_PACKAGE else 'Visual practice');self.find('Detailed 3D')
        if scene:self.tap('Energy Ball / REBAL guided practice');self.find('Play visuals',timeout=120)
    def source_settings(self):
        self.visual();self.tap('Audio settings');self.find('Visual practice audio settings')
    def reset_scroll(self):
        for _ in range(5):self.swipe(False)
    def choose_role(self,heading,title):
        self.reset_scroll()
        for _ in range(12):
            n=role_library(self.fresh_rows(),self.package,heading)
            if n:break
            self.swipe()
        else:raise AssertionError('Actual role-specific Library control unavailable: '+heading)
        self.point(n);self.find('Library');self.tap(title);self.wait(lambda rows:selected_role(rows,self.package,heading,title))
    def adjust(self,name,target):
        self.reset_scroll();pattern=level_pattern(name)
        for _ in range(12):
            rows=self.fresh_rows()
            if level_visible(rows,self.package,pattern):break
            self.swipe()
        else:raise AssertionError('Actual level slider role unavailable: '+name)
        x,y,tx,_=level_slider_geometry(rows,self.package,pattern,target);self.shell('input','swipe',str(x),str(y),str(tx),str(y),'550');self.wait(lambda rows:abs(level_slider_geometry(rows,self.package,pattern,target)[3]-target)<=.06)
    def transfer(self):
        self.visual(False);self.point(self.scroll_find('Export visual preferences' if self.package==LABS_PACKAGE else 'Transfer visual preferences'));self.find('Transfer visual preferences')
    def export_prefs(self,filename):
        self.transfer();self.tap('Export visual preferences');self.save_doc(filename);self.find('Visual preferences exported.',timeout=90);self.snap(filename.replace('.json','')+'-saved');return prefs(self.read_export(filename))
    def review(self,filename,missing,source_count):
        self.transfer();self.tap('Review a transfer file');self.open_doc(filename);self.wait(lambda rows:review_row(rows,self.package,MISSING if missing else 'New preference',not missing));self.snap('missing-media-first' if missing else 're-review-eligible')
        if missing:
            if source_count==1:self.find('Add selected new preferences',enabled=False)
            # Do not apply any other row, even if eligible. Back discards review.
            self.back();return
        self.point(self.scroll_find('Add selected new preferences'));self.find('New preferences imported:',contains=True,timeout=90);self.snap('reviewed-preferences-applied')
    def install(self):
        self.own();self.shell('cmd','connectivity','airplane-mode','enable');self.shell('svc','wifi','disable');self.shell('wm','size','900x1600');self.shell('wm','density','320');self.shell('input','keyevent','82')
        wait_external_storage(self.shell,self.adb,self.own,self.e,seconds=90)
        guest_abi=self.shell('getprop','ro.product.cpu.abi').decode().strip();assert guest_abi=='x86_64'
        for pair,pkg,version,code in [('labs',LABS_PACKAGE,'0.1.0-labs.30','5030'),('ordinary',RECEIVER_PACKAGE,'0.1.0-alpha.990022','992022')]:
            local=self.inputs/(pair+'-qa.apk');expected_size=local.stat().st_size;assert 0<expected_size<=MAX_QA_APK_BYTES
            with local.open('rb') as stream:expected_sha=hashlib.file_digest(stream,'sha256').hexdigest()
            assert not self.shell('pm','list','packages',pkg).strip();assert b'Success' in self.adb('install','--no-incremental',local,timeout=180)
            self.own();dump=self.shell('dumpsys','package',pkg).decode()
            identity=installed_package_identity(dump,self.shell('cmd','package','list','packages','-U',pkg),pkg,version,code,guest_abi)
            base=single_base_apk(self.shell('pm','path',pkg),pkg)
            size_raw=self.shell('stat','-c','%s',base).decode().strip();assert size_raw.isdigit() and int(size_raw)==expected_size,'Installed base stat differs from signed input'
            # Read at most the known exact signed size plus one byte. Never
            # persist installed APK bytes or expose the random installed path.
            raw=self.adb('exec-out','head','-c',str(expected_size+1),base,timeout=180)
            readback=verify_base_bytes(expected_size,expected_sha,raw);del raw
            self.installed[pkg]=identity['uid'];(self.e/(pair+'-installed-base-readback.json')).write_text(json.dumps(identity|readback,indent=2)+'\n')
        self.package_receipt('installed-pair');
        for name in ('labs-seed.ocfbackup','ordinary-collision-seed.ocfbackup','qa-box-marker.png'):
            f=self.inputs/'fixtures'/name
            dest='/sdcard/Download/'+name;self.adb('push',f,dest,timeout=90);raw=self.adb('exec-out','cat',dest,timeout=90);assert hashlib.sha256(raw).hexdigest()==self.r['fixture_sha256'][name]
    def package_receipt(self,name):
        raw=self.shell('cmd','package','list','packages','-U','org.ocfproject.ocf').decode().splitlines();pairs={}
        for line in raw:
            m=re.fullmatch(r'package:(org\.ocfproject\.ocf\.(?:labs|preview)) uid:(\d+)',line.strip())
            if m:pairs[m[1]]=m[2]
        assert set(pairs)=={LABS_PACKAGE,RECEIVER_PACKAGE} and len(set(pairs.values()))==2 and pairs==self.installed,'Installed package UIDs changed or are not distinct';(self.e/(name+'.json')).write_text(json.dumps(pairs,indent=2)+'\n')
    def playback(self):
        self.visual();rows,im=self.snap('restored-detailed-native');web=[bounds(n) for n in rows if n.get('class')=='android.webkit.WebView' and n.get('package')==self.package and bounds(n)];assert web,'Missing actual native WebView';rect=max(web,key=lambda b:(b[2]-b[0])*(b[3]-b[1]));crop=im.crop(rect);assert crop.width>=100 and crop.height>=100 and max(ImageStat.Stat(crop).stddev)>5,'Native visual surface blank'
        follow=self.scroll_find('Follow optional audio playback clock');assert follow.get('checked') in ('true','false'),'Unknown actual clock toggle state'
        if follow.get('checked')=='false':self.point(follow)
        self.tap('Play optional audio');self.find('Pause audio and visuals',timeout=60)
        first=self.wait(lambda rows:actual_audio_seconds(rows,self.package));second=self.wait(lambda rows: later_audio_seconds(rows,self.package,first));assert second>first+.5
        self.snap('restored-audio-playing');self.tap('Pause audio and visuals');self.find('Resume audio and visuals')
        paused=self.wait(lambda rows:actual_audio_seconds(rows,self.package));time.sleep(1);assert abs(self.wait(lambda rows:actual_audio_seconds(rows,self.package))-paused)<=.4,'Actual audio did not pause'
        pattern=r'(\d+)%,\s*\d+(?:\.\d+)?\s*s';x,y,tx,_=slider_geometry(self.fresh_rows(),self.package,pattern,.55);self.shell('input','swipe',str(x),str(y),str(tx),str(y),'550');self.wait(lambda rows:abs(slider_geometry(rows,self.package,pattern,.55)[3]-.55)<=.05);self.snap('restored-audio-paused-seek');self.tap('Resume audio and visuals');self.find('Pause audio and visuals');self.tap('Pause audio and visuals');self.tap('Stop audio');self.find('Play optional audio')
    def runall(self):
        self.install();self.mark('side-by-side-installed')
        self.package=LABS_PACKAGE;self.restore('labs-seed.ocfbackup',3);self.export_backup('labs-export.ocfbackup','labs-export');self.mark('actual-labs-native-export-audit')
        self.source_settings()
        for heading,title in zip(HEADINGS,TITLES):self.choose_role(heading,title)
        for name,target in [('Volume',.72),(LEVELS[0],.42),(LEVELS[1],.81),(LEVELS[2],.34)]:self.adjust(name,target)
        self.point(self.scroll_find('Save audio choices'));self.find('Play optional audio');src=self.export_prefs('labs-guided.json');audit_scene(src,self.r);self.mark('actual-labs-saved-audio-preferences')
        self.package=RECEIVER_PACKAGE;self.restore('ordinary-collision-seed.ocfbackup',1);self.export_backup('ordinary-before.ocfbackup','ordinary-before');self.review('labs-guided.json',True,len(src));self.mark('actual-missing-media-first')
        self.restore('labs-export.ocfbackup',2,True);self.export_backup('ordinary-post.ocfbackup','ordinary-post');self.mark('actual-native-union-and-collisions')
        self.review('labs-guided.json',False,len(src));after=self.export_prefs('ordinary-guided.json');assert after==src,'Actual transferred preference equality failed';self.mark('actual-re-review-applied')
        self.playback();self.mark('actual-restored-playback-pause-seek')
        cold=self.export_prefs('ordinary-cold.json');assert cold==src;self.package=LABS_PACKAGE;old=self.export_prefs('labs-post.json');assert old==src;self.package_receipt('both-packages-preserved');self.mark('staged-one-scene-pass',{'audio_scene':SCENE,'full_22_slots_and_box':'NOT TESTED','actual_native_archive_union':True,'old_labs_guided_choices_unchanged':True})

def audit_scene(src,r):
    assert {k for k in src if k.startswith('audio.')}=={SCENE},'Staged run expects exactly one actual saved audio scene, not full admission'
    item=src[SCENE];assert item.get('schema')==2 and all(item.get(k)==v for k,v in r['selected_keys'].items()),'Wrong actual managed audio identity'
    for key,target in [('bedGain',.42),('narrationGain',.81),('ambienceGain',.34),('masterGain',.72)]:assert type(item.get(key)) in (float,int) and abs(item[key]-target)<=.07,('Actual saved gain mismatch',key,item.get(key))

# This parent-side gate is independent of the guest process exit status.
# All paths are fixed names in private disposable directories. Verification
# performs no ADB, runtime work, signing or network access.
STAGED_SCOPE='staged single Stillwater audio scene, no full migration or release admission'
WITNESS_NAME='staged-runtime-witness.json'
MAX_JSON_BYTES=2*1024*1024
MAX_XML_BYTES=4*1024*1024
MAX_PNG_BYTES=8*1024*1024


def require_evidence(condition,reason):
    if not condition:raise ValueError(reason)


def evidence_file(path,cap,read=True):
    # Open only an owned regular non-symlink file. Hash big APKs in place;
    # never copy them or the archive/preference contents to a receipt.
    with os.fdopen(os.open(path,os.O_RDONLY|os.O_NOFOLLOW|os.O_NONBLOCK),'rb') as stream:
        info=os.fstat(stream.fileno())
        require_evidence(stat.S_ISREG(info.st_mode) and info.st_uid==os.getuid() and 0<info.st_size<=cap,'bounded owned file required')
        if not read:
            digest=hashlib.file_digest(stream,'sha256').hexdigest()
            require_evidence(os.fstat(stream.fileno()).st_size==info.st_size,'file size changed')
            return info.st_size,digest
        raw=stream.read(cap+1)
        require_evidence(len(raw)==info.st_size,'file size mismatch')
        return raw


def evidence_json(path):return read_json(evidence_file(path,MAX_JSON_BYTES))


def staged_receipt(inputs,evidence,source):
    require_evidence(re.fullmatch(r'[a-f0-9]{40}',source) is not None and source==RECEIVER_SOURCE,'wrong exact receiver revision')
    for directory in (inputs,evidence,inputs/'fixtures'):
        meta=directory.lstat()
        require_evidence(stat.S_ISDIR(meta.st_mode) and meta.st_uid==os.getuid() and not stat.S_IMODE(meta.st_mode)&0o077,'private owned directory required')
    require_evidence(inputs.parent==evidence.parent and inputs!=evidence,'distinct disposable directories required')
    require_evidence(not os.path.lexists(evidence/'failure.json') and not os.path.lexists(evidence/WITNESS_NAME),'failed or previously verified runtime')
    progress=evidence_json(evidence/'progress.json')
    require_evidence(isinstance(progress,dict) and set(progress)=={'scope','completed','details'} and progress['scope']==STAGED_SCOPE and progress['completed']=='staged-one-scene-pass','terminal staged status absent')
    details=progress['details']
    require_evidence(isinstance(details,dict) and set(details)=={'audio_scene','full_22_slots_and_box','actual_native_archive_union','old_labs_guided_choices_unchanged'} and details['audio_scene']==SCENE and details['full_22_slots_and_box']=='NOT TESTED' and details['actual_native_archive_union'] is True and details['old_labs_guided_choices_unchanged'] is True,'wrong staged witness scope')

    raw_fixture=evidence_file(inputs/'fixtures'/'fixture-receipt.json',MAX_JSON_BYTES)
    r=receipt(inputs/'fixtures'/'fixture-receipt.json')
    require_evidence(r==read_json(raw_fixture)==evidence_json(evidence/'fixture-receipt.json') and r['source_revision']==LABS_SOURCE and r['receiver_revision']==source,'fixture/source receipt mismatch')
    require_evidence(set(r['fixture_sha256'])=={'labs-seed.ocfbackup','ordinary-collision-seed.ocfbackup','qa-box-marker.png'},'unexpected fixture set')
    for name,digest in r['fixture_sha256'].items():
        require_evidence(evidence_file(inputs/'fixtures'/name,16*1024*1024,False)[1]==digest,'fixture byte mismatch')
    # Re-audit the source and destination seed independently before trusting
    # the existing actual exported backup audits.
    audit_backup(inputs/'fixtures'/'labs-seed.ocfbackup',r,'labs-seed')
    audit_backup(inputs/'fixtures'/'ordinary-collision-seed.ocfbackup',r,'ordinary-before')

    manifest=evidence_file(inputs/'signed-pair.sha256',512).decode('ascii').splitlines()
    expected_hashes={}
    for line in manifest:
        matched=re.fullmatch(r'([a-f0-9]{64})  (labs|ordinary)-qa[.]apk',line)
        require_evidence(matched is not None and matched[2] not in expected_hashes,'wrong signed pair manifest')
        expected_hashes[matched[2]]=matched[1]
    require_evidence(len(manifest)==2 and set(expected_hashes)=={'labs','ordinary'},'signed pair incomplete')
    installed={};readbacks={}
    for pair,pkg,version,code in [('labs',LABS_PACKAGE,'0.1.0-labs.30',5030),('ordinary',RECEIVER_PACKAGE,'0.1.0-alpha.990022',992022)]:
        size,digest=evidence_file(inputs/(pair+'-qa.apk'),MAX_QA_APK_BYTES,False)
        require_evidence(digest==expected_hashes[pair],'signed APK changed after guest')
        got=evidence_json(evidence/(pair+'-installed-base-readback.json'))
        require_evidence(isinstance(got,dict) and isinstance(got.get('uid'),str) and re.fullmatch(r'[1-9][0-9]{0,9}',got['uid']) is not None,'installed UID missing')
        expected={'package':pkg,'version':version,'version_code':code,'primary_abi':'x86_64','guest_abi':'x86_64','uid':got['uid'],'base_apk_count':1,'signed_input_sha256':digest,'installed_base_sha256':digest,'readback_bytes':size,'match':True}
        require_evidence(got==expected and got['match'] is True and all(type(got[key]) is int for key in ('version_code','base_apk_count','readback_bytes')),'installed readback does not match signed input')
        installed[pkg]=got['uid'];readbacks[pair]=expected
    require_evidence(len(set(installed.values()))==2 and evidence_json(evidence/'installed-pair.json')==installed and evidence_json(evidence/'both-packages-preserved.json')==installed,'distinct installed packages not preserved')

    audits={}
    for phase,name in [('labs-export','labs-export.ocfbackup'),('ordinary-before','ordinary-before.ocfbackup'),('ordinary-post','ordinary-post.ocfbackup')]:
        evidence_file(inputs/name,16*1024*1024,False)
        actual=audit_backup(inputs/name,r,phase)
        emitted=evidence_json(evidence/(phase+'-audit.json'))
        require_evidence(emitted==actual and emitted['verified'] is True and type(emitted['media_count']) is int and type(emitted['take_count']) is int,'actual backup audit mismatch')
        audits[phase]=actual
    preference_hashes={};saved={}
    for name in ('labs-guided','ordinary-guided','ordinary-cold','labs-post'):
        raw=evidence_file(inputs/(name+'.json'),128*1024)
        saved[name]=prefs(inputs/(name+'.json'))
        preference_hashes[name]=hashlib.sha256(raw).hexdigest()
    audit_scene(saved['labs-guided'],r)
    require_evidence(all(value==saved['labs-guided'] for value in saved.values()),'actual preference transfer/cold/Labs readback mismatch')

    # All named actual UI screenshots/hierarchies must be present and bounded;
    # additionally recheck the critical real UI role/renderer/clock witnesses.
    names={'labs-seed-review':LABS_PACKAGE,'labs-seed-restore':LABS_PACKAGE,'labs-export-saved':LABS_PACKAGE,'labs-guided-saved':LABS_PACKAGE,
           'ordinary-collision-seed-review':RECEIVER_PACKAGE,'ordinary-collision-seed-restore':RECEIVER_PACKAGE,'ordinary-before-saved':RECEIVER_PACKAGE,
           'missing-media-first':RECEIVER_PACKAGE,'labs-export-review':RECEIVER_PACKAGE,'labs-export-restore':RECEIVER_PACKAGE,'ordinary-post-saved':RECEIVER_PACKAGE,
           're-review-eligible':RECEIVER_PACKAGE,'reviewed-preferences-applied':RECEIVER_PACKAGE,'ordinary-guided-saved':RECEIVER_PACKAGE,
           'restored-detailed-native':RECEIVER_PACKAGE,'restored-audio-playing':RECEIVER_PACKAGE,'restored-audio-paused-seek':RECEIVER_PACKAGE,
           'ordinary-cold-saved':RECEIVER_PACKAGE,'labs-post-saved':LABS_PACKAGE}
    ui={}
    for name,pkg in names.items():
        xml=evidence_file(evidence/(name+'.xml'),MAX_XML_BYTES)
        require_evidence(xml.startswith(b'<?xml') and b'<!DOCTYPE' not in xml.upper() and b'<!ENTITY' not in xml.upper(),'invalid UI hierarchy XML')
        rows=hierarchy(xml,pkg)
        require_evidence(any(n.get('package')==pkg and bounds(n) for n in rows),'wrong/empty visible package witness')
        png=evidence_file(evidence/(name+'.png'),MAX_PNG_BYTES)
        with Image.open(io.BytesIO(png)) as image:
            require_evidence(image.format=='PNG' and 0<image.width<=4096 and 0<image.height<=4096,'invalid screenshot dimensions/format')
            im=image.convert('RGB')
            require_evidence(max(ImageStat.Stat(im).stddev)>3,'blank actual screenshot')
        if name in ('missing-media-first','re-review-eligible'):
            review_row(rows,pkg,MISSING if name=='missing-media-first' else 'New preference',name=='re-review-eligible')
        if name=='restored-detailed-native':
            web=[bounds(n) for n in rows if n.get('class')=='android.webkit.WebView' and n.get('package')==pkg and bounds(n)]
            require_evidence(bool(web),'actual native WebView missing')
            rect=max(web,key=lambda b:(b[2]-b[0])*(b[3]-b[1]))
            require_evidence(0<=rect[0]<rect[2]<=im.width and 0<=rect[1]<rect[3]<=im.height,'WebView bounds outside actual screenshot')
            crop=im.crop(rect)
            require_evidence(crop.width>=100 and crop.height>=100 and crop.width<=4096 and crop.height<=4096 and max(ImageStat.Stat(crop).stddev)>5,'blank actual WebView')
        if name in ('restored-audio-playing','restored-audio-paused-seek'):
            actual_audio_seconds(rows,pkg)
            if name=='restored-audio-paused-seek':
                _,_,_,value=slider_geometry(rows,pkg,r'(\d+)%,\s*\d+(?:\.\d+)?\s*s',.55)
                require_evidence(abs(value-.55)<=.05,'actual paused seek witness mismatch')
        ui[name]={'xml_sha256':hashlib.sha256(xml).hexdigest(),'png_sha256':hashlib.sha256(png).hexdigest()}
    return {'schema':1,'scope':STAGED_SCOPE,'completed':'staged-one-scene-pass','details':details,'source_revision':LABS_SOURCE,'receiver_revision':source,'fixture_receipt_sha256':hashlib.sha256(raw_fixture).hexdigest(),'installed_readbacks':readbacks,'distinct_packages_preserved':True,'backup_audits':audits,'preference_sha256':preference_hashes,'ui_witnesses':ui,'full_migration_or_release_admission':False}


def verify_evidence_cli(inputs,evidence,source):
    try:
        result=staged_receipt(inputs,evidence,source)
        raw=(json.dumps(result,indent=2)+'\n').encode()
        require_evidence(len(raw)<=32*1024,'runtime witness receipt too large')
        with (evidence/WITNESS_NAME).open('xb') as out:out.write(raw)
    except Exception:
        # No raw paths, archive contents, package dumps or exception payloads.
        raise SystemExit('Held: mandatory staged runtime witness absent or invalid') from None
    print('Mandatory staged one-scene runtime witness verified; no full22/Box/release admission')


def main():
    if len(sys.argv)>1 and sys.argv[1]=='--verify-evidence':
        p=argparse.ArgumentParser();p.add_argument('--verify-evidence',action='store_true');p.add_argument('inputs',type=Path);p.add_argument('evidence',type=Path);p.add_argument('source');a=p.parse_args();verify_evidence_cli(a.inputs,a.evidence,a.source);return
    p=argparse.ArgumentParser();p.add_argument('inputs',type=Path);p.add_argument('evidence',type=Path);p.add_argument('namespace');a=p.parse_args();q=QA(a)
    try:q.runall()
    except Exception as exc:
        (q.e/'failure.json').write_text(json.dumps({'last_completed_stage':q.stage,'error_type':type(exc).__name__,'scope':'staged only; no release/full migration admission'},indent=2)+'\n');raise
if __name__=='__main__':main()
