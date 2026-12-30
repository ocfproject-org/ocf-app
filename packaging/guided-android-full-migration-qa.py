#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Held actual 22-slot/five-scene preference witness, no Box/photo substitute.
Only actual synthetic app UI, public SAF exports and disposable native engine.
Unknown/ambiguous controls fail closed; no runtime qualification claim until run.
"""
import argparse,hashlib,importlib.util,json,os,re,time,sys,io
from pathlib import Path
from PIL import Image,ImageStat
from guided_android_migration_fixture import SLOTS,audit_preferences
from guided_android_qa_storage import CommandFailure
from guided_android_full_migration_plan import PACE,AUDIO,ROUTE,GAINS,MISSING,NEW,EXISTING,expected_review,audit_source,audit_destination_pre
here=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('staged_migration_qa',here/'guided-android-migration-qa.py');M=importlib.util.module_from_spec(spec);spec.loader.exec_module(M)
LABS_PACKAGE,RECEIVER_PACKAGE=M.LABS_PACKAGE,M.RECEIVER_PACKAGE
ERRORS=('Could not start lesson audio.','Could not play the selected audio.','Audio unavailable.','Audio could not start.','Audio levels could not be saved.','Could not adjust the active audio mix.')
PLAY={'energyBar':('Play lesson with audio','Pause','Resume / replay'),'stillwater':('Play optional audio','Pause audio and visuals','Resume audio and visuals'),'focusFlight':('Play optional audio','Pause audio','Resume / replay audio'),'conversionBox3D':('Play optional audio','Pause audio','Resume / replay audio'),'paths':('Start audio','Pause audio','Resume audio')}

def actual_app(rows,pkg):return [n for n in rows if n.get('package')==pkg and not n.get('_web') and M.bounds(n)]
def review_node(rows,pkg,expected):
    hits=[n for n in actual_app(rows,pkg) if n.get('class')=='android.widget.CheckBox' and expected['label'] in M.label(n).splitlines() and expected['state'] in M.label(n).splitlines() and n.get('enabled')==str(expected['enabled']).lower() and n.get('checked')==str(expected['checked']).lower()]
    return M.one(hits,'actual exact review row '+expected['label'])
def pacing_nodes(rows,pkg):
    return [n for n in actual_app(rows,pkg) if n.get('enabled')=='true' and n.get('clickable')=='true' and any(re.fullmatch(r'Practice pacing · \d+:\d{2}',line) for line in M.label(n).splitlines())]
def pacing_node(rows,pkg):
    return M.one(pacing_nodes(rows,pkg),'actual pacing control')
def custom_pacing_field(rows,pkg):
    # Flutter exposes the visible InputDecoration label but native automation
    # sometimes sees only the numeric value of this EditText. Bind it to the
    # unique real pacing dialog by exact title, five preset controls, repeat
    # switch, and Cancel/OK boundaries; never select an arbitrary text input.
    app=actual_app(rows,pkg)
    title=M.one(M.exact_nodes(app,'Practice pacing',{pkg}),'exact pacing dialog')
    buttons=[M.one(M.exact_nodes(app,f'{v} min',{pkg},True,'android.widget.Button'),'actual pacing preset') for v in (5,10,15,20,30)]
    repeat=M.one(M.exact_nodes(app,'Repeat visual cycle',{pkg},True,'android.widget.Switch'),'actual repeat switch')
    cancel=M.one(M.exact_nodes(app,'Cancel',{pkg},True,'android.widget.Button'),'actual pacing cancel')
    ok=M.one(M.exact_nodes(app,'OK',{pkg},True,'android.widget.Button'),'actual pacing OK')
    left,top,right,bottom=M.bounds(title)
    presets_bottom=max(M.bounds(x)[3] for x in buttons)
    repeat_top=M.bounds(repeat)[1]
    assert bottom<=presets_bottom<repeat_top<=min(M.bounds(cancel)[1],M.bounds(ok)[1]),'Actual pacing dialog geometry changed'
    hits=[]
    for n in app:
        if n.get('class')!='android.widget.EditText' or n.get('enabled')!='true' or n.get('clickable')!='true' or n.get('focusable')!='true':continue
        value=n.get('text','');desc=n.get('content-desc','')
        if not re.fullmatch(r'\d{1,2}',value) or not 1<=int(value)<=60:continue
        if desc and not any('Custom minutes (' in line for line in desc.splitlines()):continue
        x1,y1,x2,y2=M.bounds(n)
        if left<=x1<x2<=right and presets_bottom<=y1<y2<=repeat_top:hits.append(n)
    return M.one(hits,'unique bounded actual custom pacing input')
def custom_pacing_value(rows,pkg,minutes,require_focus=False):
    # IME resizing can clip the presets/OK while editing. Require the same
    # native dialog title and unique focused numeric input for this transient
    # observation; after closing the observed IME, recheck the entire dialog.
    app=actual_app(rows,pkg)
    M.one(M.exact_nodes(app,'Practice pacing',{pkg}),'exact pacing dialog during edit')
    inputs=[n for n in app if n.get('class')=='android.widget.EditText' and n.get('enabled')=='true' and n.get('focusable')=='true']
    n=M.one(inputs,'unique actual pacing edit')
    if n.get('text')!=str(minutes):return False
    if n.get('focused')=='true':return True
    if require_focus or str(minutes)=='':return False
    return custom_pacing_field(rows,pkg).get('text')==str(minutes)
def level_pattern(name):return M.level_pattern(name)
def level_value(rows,pkg,name):
    result=[]
    for n in actual_app(rows,pkg):
        if n.get('class')!='android.widget.SeekBar' or n.get('enabled')!='true':continue
        m=re.fullmatch(level_pattern(name),(n.get('content-desc') or n.get('text','')).strip())
        if m:result.append(int(m[1]))
    return M.one(result,'actual enabled level '+name)
def duration_value(rows,pkg):
    result=[]
    for n in actual_app(rows,pkg):
        if n.get('class')!='android.widget.SeekBar' or n.get('enabled')!='true':continue
        m=re.fullmatch(r'(\d+)%,\s*(\d+) min',(n.get('content-desc') or n.get('text','')).strip())
        if m:result.append(int(m[2]))
    return M.one(result,'actual enabled audio duration slider')
def no_audio_error(rows,pkg):
    assert not any(any(e in M.label(n) for e in ERRORS) for n in actual_app(rows,pkg)),'Product reported audio failure'

def native_audio_clock(rows,pkg,scene,duration):
    app=actual_app(rows,pkg);no_audio_error(rows,pkg)
    # Paths has only an independent visual timeline; never substitute it for
    # audio. Its actual native engine-owned controls are exercised separately.
    assert scene!='paths','Paths independent visual clock is NOT audio elapsed'
    if scene=='stillwater':return M.actual_audio_seconds(rows,pkg),duration
    clocks=[]
    for n in app:
        for line in M.label(n).splitlines():
            if scene=='energyBar':
                m=re.fullmatch(r'(\d+(?:\.\d+)?) / (\d+(?:\.\d+)?) s · .+',line)
                if m:clocks.append((float(m[1]),float(m[2])))
            else:
                m=re.fullmatch(r'(\d+):(\d{2}) / (\d+):(\d{2})',line)
                if m and int(m[3])*60+int(m[4])==duration:clocks.append((int(m[1])*60+int(m[2]),duration))
    q=M.one(clocks,'actual scene-specific audio elapsed/duration');assert 0<=q[0]<=q[1] and q[1]>0;return q

def audio_seek(rows,pkg,scene,elapsed,duration,target=.55):
    assert scene!='paths'
    patterns=[r'(\d+)%,\s*\d+(?:\.\d+)?\s*s'] if scene in ('stillwater','energyBar') else [r'(\d+)%']
    hits=[]
    for n in actual_app(rows,pkg):
        if n.get('class')!='android.widget.SeekBar' or n.get('enabled')!='true':continue
        for pattern in patterns:
            m=re.fullmatch(pattern,(n.get('content-desc') or n.get('text','')).strip())
            if m and abs(int(m[1])/100-elapsed/duration)<=.025:hits.append((n,pattern))
    n,pattern=M.one(hits,'actual audio seek role matching real elapsed (never visual position)')
    return M.slider_geometry([n],pkg,pattern,target)

def native_scroll_viewports(rows,pkg):
    viewports=[M.bounds(n) for n in actual_app(rows,pkg)
               if n.get('class')=='android.widget.ScrollView'
               and n.get('scrollable')=='true' and n.get('enabled')=='true']
    return [b for b in viewports if b[2]-b[0]>=60 and b[3]-b[1]>=120]

def viewport_swipe(rows,pkg,down=True):
    # The real REBAL body ends at y=1292, above the fixed transport area.
    # Derive gestures from the fresh visible, enabled native ScrollView, not
    # the screen height or a hardcoded point outside the actual list.
    viewports=native_scroll_viewports(rows,pkg)
    assert viewports,'No actual enabled native scroll viewport'
    area=lambda b:(b[2]-b[0])*(b[3]-b[1])
    biggest=max(map(area,viewports));b=M.one([v for v in viewports if area(v)==biggest],'actual largest native scroll viewport')
    x=(b[0]+b[2])//2;height=b[3]-b[1];top=b[1]+round(height*.25);bottom=b[1]+round(height*.80)
    assert b[0]<x<b[2] and b[1]<top<bottom<b[3]
    return (x,bottom,x,top) if down else (x,top,x,bottom)

def compact_audio_settings(rows,pkg):
    # Before role selection, the real Energy Bar settings fit on one screen.
    # A missing scroll viewport is valid only with the complete exact native
    # settings context: title, Back, all three role-specific Library controls,
    # overall level and Save. Never silently accept a partial/foreign page.
    if native_scroll_viewports(rows,pkg):return False
    app=actual_app(rows,pkg)
    titles=[n for title in ('Lesson audio settings','Visual practice audio settings')
            for n in M.exact_nodes(app,title,{pkg},True,'android.view.View')]
    if len(titles)!=1:return False
    if len(M.exact_nodes(app,'Back',{pkg},True,'android.widget.Button'))!=1:return False
    saves=M.exact_nodes(app,'Save audio choices',{pkg},True,'android.widget.Button')
    volumes=[n for n in app if n.get('class')=='android.widget.SeekBar' and n.get('enabled')=='true' and re.fullmatch(level_pattern('Volume'),(n.get('content-desc') or n.get('text','')).strip())]
    if len(saves)!=1 or len(volumes)!=1:return False
    libraries=[M.role_library(rows,pkg,role) for role in M.HEADINGS]
    if any(n is None for n in libraries):return False
    top=M.bounds(titles[0])[3];bottom=M.bounds(saves[0])[1]
    return all(top<=M.bounds(n)[1]<M.bounds(n)[3]<=bottom for n in [volumes[0],*libraries])

class FullQA(M.QA):
    def reset_scroll(self):
        # Normal scrolling still uses a fresh actual viewport on every move.
        # No synthetic swipe is needed when the complete settings fit.
        for _ in range(5):
            rows=self.fresh_rows()
            if compact_audio_settings(rows,self.package):return
            self.swipe(False,rows)
    def shell(self,*args,timeout=45):
        # The actual cold launch failed during read-only resolution, before
        # starting an activity. Retry only this exact package-bound command
        # after fresh complete emulator ownership; never retry a mutation.
        resolve=('cmd','package','resolve-activity','--brief','-a','android.intent.action.MAIN','-c','android.intent.category.LAUNCHER','-p',self.package)
        if self.package not in (LABS_PACKAGE,RECEIVER_PACKAGE) or args!=resolve:
            return super().shell(*args,timeout=timeout)
        try:return super().shell(*args,timeout=timeout)
        except CommandFailure as exc:
            row=exc.row
            if (row.get('operation')!='shell-cmd' or row.get('category')!='timeout'
                or row.get('returncode') is not None or row.get('safe_phrases')!=[]
                or row.get('stdout_bytes')!=0 or row.get('stderr_bytes')!=0):raise
        self.own();return super().shell(*args,timeout=timeout)
    def own(self,timeout=15):
        # The only shell-fixed-probe in QA.own is the read-only Android
        # package/activity service check. Recover one exact no-output timeout
        # by repeating the ENTIRE ownership proof; never ignore an assertion,
        # changed guest identity, non-timeout, or persistent failure.
        for attempt in range(2):
            try:return super().own(timeout=timeout)
            except CommandFailure as exc:
                row=exc.row
                if (attempt or row.get('operation')!='shell-fixed-probe'
                    or row.get('category')!='timeout' or row.get('returncode') is not None
                    or row.get('safe_phrases')!=[] or row.get('stdout_bytes')!=0
                    or row.get('stderr_bytes')!=0):raise
                time.sleep(.4)
        raise AssertionError('Unreachable ownership retry')
    def fresh(self,ready,*,timeout=100,attempts=5):
        # The shared read-only hierarchy dump itself is allowed 35 seconds.
        # A 30-second outer budget stopped after the FIRST transient timeout,
        # never permitting the existing retry path. Keep the attempt cap and
        # strict guest/cleanup checks, but allow two full observations.
        return super().fresh(ready,timeout=timeout,attempts=attempts)
    def swipe(self,down=True,rows=None):
        if rows is None:rows=self.fresh_rows()
        gesture=viewport_swipe(rows,self.package,down)
        self.shell('input','swipe',*(str(v) for v in gesture),'380');time.sleep(.4)
    def mark(self,name,details=None):
        self.stage=name;(self.e/'full-progress.json').write_text(json.dumps({'scope':'actual full 22-slot/five-scene visual preference witness only; Box separate; no release admission','last_completed':name,'details':details or {}},indent=2)+'\n');print('FULL STAGE',name,flush=True)
    def scene(self,scene):
        self.visual(False);self.point(self.scroll_find(ROUTE[scene]))
        if scene=='conversionBox3D':self.point(self.scroll_find('Detailed 3D style'));self.find('Energy Conversion Box · 3D',timeout=120)
        if scene=='cueExample':self.point(self.scroll_find('Try timed visual cues'));self.find('Timed visual cues',timeout=90)
        if scene=='stillwater':self.find('Play visuals',timeout=120)
        if scene=='paths':self.find('Paths · Guided backgrounds',timeout=90)
    def save_appearance(self,manual=False):
        self.point(self.scroll_find('Save appearance'))
        if manual:
            self.find('Appearance saved',timeout=120)
        else:
            # Native scenes can publish the exact saved live-region at the end
            # of a long settings list (centers), not just the initial viewport.
            # Search the real scroll area without accepting a generic toast.
            self.reset_scroll()
            self.scroll_find('Appearance saved on this device.')
    def find_pacing(self):
        # Detailed guided practice puts pacing below the visible native transport
        # buttons. Inspect the actual enabled native viewport, never scroll the WebView.
        # Focus flight has a fixed header button and no vertical scroll list.
        # During route startup a fresh hierarchy may briefly contain neither.
        # Never make a gesture from a different hierarchy than the selection check.
        swipes=0
        for attempt in range(25):
            rows=self.fresh_rows();hits=pacing_nodes(rows,self.package)
            if hits:return M.one(hits,'actual pacing control')
            if native_scroll_viewports(rows,self.package) and swipes<12:
                self.swipe(rows=rows);swipes+=1
            elif attempt<24:
                time.sleep(.4)
        raise AssertionError('Actual pacing control unavailable in bounded native viewport')
    def open_pacing(self):
        # A tap during the animated route's initial layout can be lost. Retap
        # only from a fresh *same-app* native hierarchy proving the unchanged
        # control is still present and the exact dialog did not open. Never
        # retry blindly or double-tap an already opened dialog.
        def dialog(rows):
            hits=M.exact_nodes(actual_app(rows,self.package),'Practice pacing',{self.package})
            return M.one(hits,'exact pacing dialog title') if hits else None
        rows=self.fresh_rows()
        if dialog(rows):return
        current=self.find_pacing()
        for attempt in range(3):
            self.point(current)
            # Two separately obtained ready hierarchies must still show the
            # same pacing control before retrying a lost gesture.
            stable=[]
            for _ in range(3):
                rows=self.fresh_rows()
                if dialog(rows):return
                hits=pacing_nodes(rows,self.package)
                if hits:
                    n=M.one(hits,'exact unchanged native pacing control')
                    if M.label(n)==M.label(current) and M.bounds(n)==M.bounds(current):
                        stable.append(n)
                        if len(stable)==2:break
                    else:stable=[]
                else:stable=[]
                time.sleep(.4)
            if len(stable)!=2:raise AssertionError('Pacing dialog did not open and exact unchanged control not established')
            current=stable[-1]
        raise AssertionError('Pacing dialog did not open after three independently observed gestures')
    def replace_custom_pacing(self,minutes):
        item=self.wait(lambda rows:custom_pacing_field(rows,self.package))
        prior=item['text'];assert re.fullmatch(r'\d{1,2}',prior)
        self.point(item)
        # Android's Ctrl+A is not handled by this Flutter numeric text field:
        # actual native hierarchy showed 107 rather than replacement 7.
        # Verify focus and old content, explicitly move to end/delete exactly
        # its observed digits, then require an empty field before typing.
        self.wait(lambda rows:custom_pacing_value(rows,self.package,prior,True))
        self.shell('input','keyevent','KEYCODE_MOVE_END')
        self.shell('input','keyevent',*(['KEYCODE_DEL']*len(prior)))
        self.wait(lambda rows:custom_pacing_value(rows,self.package,'',True))
        self.shell('input','text',str(minutes))
        self.wait(lambda rows:custom_pacing_value(rows,self.package,minutes,True))

    def pick_pacing(self,scene):
        minutes,loop=PACE[scene];self.scene(scene);self.open_pacing();self.find('Practice pacing')
        if minutes in (5,10,15,20,30):self.tap(f'{minutes} min')
        else:
            self.replace_custom_pacing(minutes)
            # Dismiss only an actually visible system keyboard; never issue a
            # speculative Back that could cancel the edited pacing dialog.
            rows=self.fresh_rows()
            if any(n.get('package') in ('com.google.android.inputmethod.latin','com.android.inputmethod.latin') and M.bounds(n) for n in rows):
                self.back()
            self.wait(lambda rows:custom_pacing_field(rows,self.package).get('text')==str(minutes))
        toggle=self.find('Repeat visual cycle',cls='android.widget.Switch');assert toggle.get('checked') in ('true','false')
        if toggle.get('checked')!=str(loop).lower():self.point(toggle);self.wait(lambda rows:any(n.get('class')=='android.widget.Switch' and 'Repeat visual cycle' in M.label(n).splitlines() and n.get('checked')==str(loop).lower() for n in actual_app(rows,self.package)))
        self.tap('OK');self.wait(lambda rows:any(re.fullmatch(r'Practice pacing · '+str(minutes)+r':00',x) for n in actual_app(rows,self.package) for x in M.label(n).splitlines()));self.snap('source-pacing-'+scene);self.mark('source-pacing-'+scene)
    def appearances(self):
        self.scene('energyBall')
        for choice in ('Lilac','Open'):self.point(self.scroll_find(choice))
        self.save_appearance();self.reset_scroll();self.point(self.scroll_find('Background'));self.tap('Sunlit forest');self.mark('source-energy-ball-appearance-and-foreground')
        self.scene('conversionBox')
        for choice in ('Stone coffer','Metal'):self.point(self.scroll_find(choice))
        self.save_appearance();self.mark('source-lightweight-box-appearance')
        self.scene('rebal');self.point(self.scroll_find('Left to right'));self.save_appearance();self.mark('source-rebal-appearance')
        self.scene('centers');self.point(self.scroll_find('All seven (timed or manual)'));self.save_appearance();self.mark('source-centers-appearance')
        self.visual(False);self.tap('Detailed 3D')
        standing=self.wait(lambda rows:M.one([n for n in rows if n.get('package')==self.package and n.get('_web') and M.bounds(n) and n.get('enabled')=='true' and n.get('clickable')=='true' and 'Standing' in M.label(n).splitlines()],'actual detailed manual posture control'))
        self.point(standing);self.save_appearance(True);self.snap('source-detailed-standing');self.mark('source-stillwater-appearance')
        self.scene('paths');self.tap('Settings');self.point(self.scroll_find('5 Minutes'));self.point(self.scroll_find('Background assignments'));self.point(self.scroll_find('Sunlit forest'));self.point(self.scroll_find('Pin one view across all six preparation steps'))
        self.point(self.scroll_find('Open practice',cls='android.widget.Button'));self.tap('Focus 10');self.point(self.scroll_find('Off'));self.tap('Done');self.find('Paths · Guided backgrounds');self.mark('source-paths-map-pin-off')
        for scene in ('focusFlight','conversionBox3D'):
            self.scene(scene);self.point(self.scroll_find('Reduce motion'));time.sleep(1);self.mark('source-motion-'+scene)
    def audio_settings(self,scene):
        self.scene(scene);self.point(self.scroll_find('Choose audio' if scene=='paths' else 'Audio settings'));self.find('Lesson audio settings' if scene=='energyBar' else 'Visual practice audio settings')
    def set_audio_duration(self,minutes):
        self.reset_scroll();pattern=r'(\d+)%,\s*\d+ min'
        for _ in range(12):
            rows=self.fresh_rows()
            if M.level_visible(rows,self.package,pattern):break
            self.swipe()
        else:raise AssertionError('Actual audio duration control not found')
        x,y,tx,_=M.level_slider_geometry(rows,self.package,pattern,(minutes-1)/59);self.shell('input','swipe',str(x),str(y),str(tx),str(y),'550');self.wait(lambda rows:duration_value(rows,self.package)==minutes)
    def source_audio(self,scene):
        self.audio_settings(scene)
        for role,title in zip(M.HEADINGS,M.TITLES):self.choose_role(role,title)
        targets=AUDIO[scene]
        for name,value in zip((*M.LEVELS,'Volume'),targets):self.adjust(name,value)
        if scene!='energyBar':self.set_audio_duration(targets[4])
        self.point(self.scroll_find('Save audio choices'));self.find(PLAY[scene][0],timeout=120);self.snap('source-audio-'+scene);self.mark('source-audio-'+scene)
    def export_capture(self,name):
        data=self.export_prefs(name);raw=(self.inputs/name).read_bytes();assert 0<len(raw)<=128*1024;(self.e/name).write_bytes(raw);return data
    def collect_review(self,expected,stage):
        self.reset_scroll();seen={};labels={r['label']:key for key,r in expected.items()}
        for attempt in range(16):
            rows=self.nodes();current=actual_app(rows,self.package)
            for n in current:
                if n.get('class')!='android.widget.CheckBox':continue
                for line in M.label(n).splitlines():
                    if line in labels:
                        key=labels[line];review_node(rows,self.package,expected[key]);seen[key]=expected[key]
                    elif re.search(r' · (Appearance / scene|Pacing|Motion|Audio choices)$',line):raise AssertionError('Unexpected actual review row')
            (self.e/(stage+'-viewport-'+str(attempt)+'.xml')).write_bytes((self.e/'last-ui.xml').read_bytes())
            if seen.keys()==expected.keys():break
            self.swipe()
        assert seen.keys()==expected.keys(),'Not all 22 actual review rows observed'
        (self.e/(stage+'-review.json')).write_text(json.dumps(seen,indent=2)+'\n');return sum(x['state']==NEW for x in seen.values())
    def full_review(self,src,pre,restored):
        expected=expected_review(src,pre,restored);self.transfer();self.tap('Review a transfer file');self.open_doc('labs-guided.json');self.find('Only selected new preferences will be added.',contains=True,timeout=120)
        stage='actual-re-review' if restored else 'actual-missing-media-first';new=self.collect_review(expected,stage);self.mark(stage,{'actual_rows':22,'missing':0 if restored else 5,'new':new,'collision':EXISTING})
        if not restored:self.back();return
        self.point(self.scroll_find('Add selected new preferences'));self.find(f'New preferences imported: {new}',timeout=120);self.snap('actual-full-merge-success');self.mark('actual-full-merge-applied',{'actual_count':new})
    def level(self,name):
        self.reset_scroll()
        for _ in range(12):
            rows=self.nodes()
            try:return level_value(rows,self.package,name)
            except AssertionError:self.swipe()
        raise AssertionError('Actual saved level not visible: '+name)
    def inspect_audio(self,scene,item,exclusions):
        self.audio_settings(scene)
        for heading,title in zip(M.HEADINGS,M.TITLES):
            self.reset_scroll()
            for _ in range(12):
                if M.selected_role(self.nodes(),self.package,heading,title):break
                self.swipe()
            else:raise AssertionError('Restored actual role selection absent: '+heading)
        for label,field in zip((*M.LEVELS,'Volume'),GAINS):assert abs(self.level(label)-round(item[field]*100))<=1,('Actual saved level differs',scene,field)
        if scene!='energyBar':
            self.reset_scroll()
            for _ in range(12):
                try:assert duration_value(self.nodes(),self.package)==item['durationSeconds']//60;break
                except AssertionError:self.swipe()
            else:raise AssertionError('Restored audio duration not visible')
        if exclusions:
            self.reset_scroll();self.mark('inspect-'+scene+'-narration-role')
            for _ in range(12):
                button=M.role_library(self.nodes(),self.package,'Optional narration')
                if button:break
                self.swipe()
            else:raise AssertionError('Actual narration Library control unavailable')
            self.point(button);self.find('Library');names=set()
            for _ in range(4):
                names|={line for n in actual_app(self.nodes(),self.package) for line in M.label(n).splitlines() if line.startswith('OCF QA migration ')};self.swipe()
            assert names=={'OCF QA migration narration'},'Actual narration chooser offered a template/legacy/conflicting accepted take or wrong role'
            self.tap('Cancel')
        self.snap('actual-saved-settings-'+scene+('-role-review' if exclusions else '-cold'));self.back();self.find(PLAY[scene][0])
    def native_pixels(self,scene):
        rows,im=self.snap('native-restored-'+scene);web=[M.bounds(n) for n in rows if n.get('package')==self.package and n.get('class')=='android.webkit.WebView' and M.bounds(n)];assert web,'Missing actual native detailed renderer'
        b=max(web,key=lambda x:(x[2]-x[0])*(x[3]-x[1]));crop=im.crop(b);assert crop.width>=100 and crop.height>=100 and max(ImageStat.Stat(crop).stddev)>5,'Actual native visual surface blank'
    def live_mix(self,scene,item):
        self.point(self.scroll_find('Live audio mix'));self.point(self.scroll_find('Individual audio levels'))
        names=(*M.LEVELS,'Volume');original={n:self.level(n) for n in names}
        for n,f in zip(names,GAINS):assert abs(original[n]-round(item[f]*100))<=1,'Restored live level mismatch'
        for n,f in zip(names[:3],GAINS[:3]):
            target=.14 if original[n]>50 else .86;self.adjust(n,target)
            changed={q:self.level(q) for q in names};assert abs(changed[n]-original[n])>=12 and all(changed[q]==original[q] for q in names if q!=n),'Live lane adjustment changed another lane'
            self.adjust(n,item[f]);assert all(abs(self.level(q)-original[q])<=1 for q in names),'Live mix not restored'
        no_audio_error(self.nodes(),self.package);self.snap('actual-live-mix-restored-'+scene);self.tap('Close')
    def play_scene(self,scene,item):
        self.native_pixels(scene);start,pause,resume=PLAY[scene];duration=item['durationSeconds']
        if scene=='stillwater':
            follow=self.scroll_find('Follow optional audio playback clock');assert follow.get('checked') in ('true','false')
            if follow.get('checked')=='false':self.point(follow)
        self.point(self.scroll_find(start));self.find(pause,timeout=120);no_audio_error(self.nodes(),self.package)
        self.live_mix(scene,item);self.find(pause,timeout=60)
        if scene=='paths':
            # Source exposes independent visual seek only. Native owned audio
            # state transition is real, but no audio elapsed/seek claim.
            self.tap(pause);self.find(resume);self.tap(resume);self.find(pause);self.tap(pause);self.tap('Stop audio');self.find(start);no_audio_error(self.nodes(),self.package);self.mark('actual-playback-'+scene,{'engine_owned_state_controls':True,'audio_elapsed_seek':'NOT EXPOSED; visual clock not substituted'});return
        def clock(rows):return native_audio_clock(rows,self.package,scene,duration)
        first,total=self.wait(clock)
        def progressed(rows):
            q=clock(rows);return q if q[0]>first+1 else None
        second,_=self.wait(progressed);assert second>first+1
        self.tap(pause);self.find(resume);before,total=self.wait(clock);time.sleep(1);after,_=self.wait(clock);assert abs(after-before)<=1,'Actual native audio position did not pause'
        rows=self.nodes();x,y,tx,_=audio_seek(rows,self.package,scene,after,total);self.shell('input','swipe',str(x),str(y),str(tx),str(y),'550')
        def sought(rows):
            q=clock(rows);return q if abs(q[0]/q[1]-.55)<=.05 else None
        observed=self.wait(sought);self.snap('actual-paused-audio-seek-'+scene);self.tap(resume);self.find(pause);self.tap(pause);self.tap('Stop audio');self.find(start);no_audio_error(self.nodes(),self.package);self.mark('actual-playback-'+scene,{'elapsed_advanced':True,'pause_held':True,'seek_acknowledged_seconds':observed[0]})
    def runall(self):
        self.install();self.mark('side-by-side-installed');self.package=LABS_PACKAGE;self.restore('labs-seed.ocfbackup',3)
        self.appearances()
        for scene in PACE:self.pick_pacing(scene)
        for scene in AUDIO:self.source_audio(scene)
        src=self.export_capture('labs-guided.json');result=audit_source(src,self.r);(self.e/'actual-all22-source-audit.json').write_text(json.dumps(result,indent=2)+'\n');self.export_backup('labs-export.ocfbackup','labs-export');self.mark('actual-source-all22-and-native-backup')
        self.package=RECEIVER_PACKAGE;self.restore('ordinary-collision-seed.ocfbackup',1);self.scene('energyBall');self.point(self.scroll_find('White'));self.point(self.scroll_find('Close'));self.save_appearance();pre=self.export_capture('ordinary-before-guided.json');audit_destination_pre(src,pre);self.export_backup('ordinary-before.ocfbackup','ordinary-before')
        self.full_review(src,pre,False);cancelled=self.export_capture('ordinary-cancelled.json');assert cancelled==pre,'Cancelled missing-media review changed destination';self.mark('actual-cancelled-review-destination-preserved')
        self.restore('labs-export.ocfbackup',2,True);self.export_backup('ordinary-post.ocfbackup','ordinary-post');self.mark('actual-native-media-and-take-collision-union');self.full_review(src,pre,True)
        expected=src|pre;after=self.export_capture('ordinary-after-guided.json');assert after==expected,'Actual imported logical union mismatch';self.mark('actual-full22-import-union')
        for scene in AUDIO:self.inspect_audio(scene,src['audio.'+scene],True);self.play_scene(scene,src['audio.'+scene])
        for scene in AUDIO:self.inspect_audio(scene,src['audio.'+scene],False);self.mark('actual-cold-restored-'+scene)
        cold=self.export_capture('ordinary-cold-guided.json');assert cold==expected,'Cold saved/selection or live mix restoration mismatch'
        self.package=LABS_PACKAGE;old=self.export_capture('labs-post-guided.json');assert old==src,'Old Labs choices changed';self.export_backup('labs-post.ocfbackup','labs-post');self.package_receipt('both-packages-preserved')
        result=audit_preferences(self.r,*[self.inputs/f for f in ('labs-guided.json','ordinary-before-guided.json','ordinary-after-guided.json','ordinary-cold-guided.json','labs-post-guided.json')]);(self.e/'actual-full22-final-audit.json').write_text(json.dumps(result,indent=2)+'\n');self.mark('actual-full22-five-scene-preference-witness-pass',{'actual_all22':True,'actual_all5_roles_levels_and_cold':True,'paths_audio_elapsed_seek':'not exposed; engine state only','box_picture_witness':'separate','release_admission':False})

def full_receipt(inputs,evidence,source):
    # Mandatory independent readback before the guest's owned inputs are removed.
    evidence_file=M.evidence_file; evidence_json=M.evidence_json; require_evidence=M.require_evidence
    read_json=M.read_json; receipt=M.receipt; audit_backup=M.audit_backup
    MAX_JSON_BYTES=M.MAX_JSON_BYTES; MAX_QA_APK_BYTES=M.MAX_QA_APK_BYTES
    LABS_SOURCE=M.LABS_SOURCE
    require_evidence(re.fullmatch(r'[a-f0-9]{40}',source) is not None,'wrong exact source')
    progress=evidence_json(evidence/'full-progress.json')
    require_evidence(progress.get('last_completed')=='actual-full22-five-scene-preference-witness-pass','terminal full witness absent')
    details=progress.get('details',{})
    require_evidence(details=={'actual_all22':True,'actual_all5_roles_levels_and_cold':True,'paths_audio_elapsed_seek':'not exposed; engine state only','box_picture_witness':'separate','release_admission':False},'wrong terminal full proof scope')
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
    for phase,name in [('labs-export','labs-export.ocfbackup'),('ordinary-before','ordinary-before.ocfbackup'),('ordinary-post','ordinary-post.ocfbackup'),('labs-post','labs-post.ocfbackup')]:
        evidence_file(inputs/name,16*1024*1024,False)
        actual=audit_backup(inputs/name,r,phase)
        emitted=evidence_json(evidence/(phase+'-audit.json'))
        require_evidence(emitted==actual and emitted['verified'] is True and type(emitted['media_count']) is int and type(emitted['take_count']) is int,'actual backup audit mismatch')
        audits[phase]=actual
    names=('labs-guided.json','ordinary-before-guided.json','ordinary-after-guided.json','ordinary-cold-guided.json','labs-post-guided.json','ordinary-cancelled.json')
    exports={}; hashes={}
    for name in names:
        raw=evidence_file(inputs/name,128*1024)
        require_evidence(raw==evidence_file(evidence/name,128*1024),'duplicated actual exported preference witness mismatches')
        exports[name]=M.prefs(inputs/name);hashes[name]=hashlib.sha256(raw).hexdigest()
    raw_src,pre,after,cold,old,cancelled=[exports[name] for name in names]
    require_evidence(cancelled==pre and after==raw_src|pre and cold==after and old==raw_src,'actual before/after/cold/Labs/cancelled union mismatch')
    audited=audit_preferences(r,*[inputs/name for name in names[:5]])
    require_evidence(audited==evidence_json(evidence/'actual-full22-final-audit.json') and audited.get('source_records')==22 and audited.get('required_audio_records')==5,'actual full preference audit mismatch')
    require_evidence(audit_source(raw_src,r)==evidence_json(evidence/'actual-all22-source-audit.json'),'actual source 22 audit mismatch')
    for stage_name,restored in [('actual-missing-media-first',False),('actual-re-review',True)]:
        expected=expected_review(raw_src,pre,restored)
        require_evidence(evidence_json(evidence/(stage_name+'-review.json'))==expected,'actual 22 review rows mismatch')
    ui={}
    names_ui={name:LABS_PACKAGE for name in ['labs-seed-review','labs-seed-restore','labs-export-saved','labs-post-saved','source-detailed-standing']}
    names_ui.update({f'source-pacing-{scene}':LABS_PACKAGE for scene in PACE})
    names_ui.update({f'source-audio-{scene}':LABS_PACKAGE for scene in AUDIO})
    names_ui.update({name:RECEIVER_PACKAGE for name in ['ordinary-collision-seed-review','ordinary-collision-seed-restore','ordinary-before-saved','ordinary-post-saved','actual-full-merge-success']})
    for scene in AUDIO:
        for name in (f'native-restored-{scene}',f'actual-live-mix-restored-{scene}',f'actual-saved-settings-{scene}-role-review',f'actual-saved-settings-{scene}-cold'):
            names_ui[name]=RECEIVER_PACKAGE
        if scene!='paths':names_ui[f'actual-paused-audio-seek-{scene}']=RECEIVER_PACKAGE
    for name,pkg in names_ui.items():
        xml=evidence_file(evidence/(name+'.xml'),M.MAX_XML_BYTES)
        require_evidence(xml.startswith(b'<?xml') and b'<!DOCTYPE' not in xml.upper() and b'<!ENTITY' not in xml.upper(),'invalid actual hierarchy')
        rows=M.hierarchy(xml,pkg);require_evidence(any(n.get('package')==pkg and M.bounds(n) for n in rows),'wrong actual UI package')
        png=evidence_file(evidence/(name+'.png'),M.MAX_PNG_BYTES)
        with Image.open(io.BytesIO(png)) as image:
            require_evidence(image.format=='PNG' and 0<image.width<=4096 and 0<image.height<=4096 and max(ImageStat.Stat(image.convert('RGB')).stddev)>3,'blank or invalid actual screenshot')
        ui[name]={'xml_sha256':hashlib.sha256(xml).hexdigest(),'png_sha256':hashlib.sha256(png).hexdigest()}
    return {'schema':1,'scope':'actual full22 five-scene migration; Box picture separate; no release admission','source_revision':LABS_SOURCE,'receiver_revision':source,'completed':progress['last_completed'],'details':details,'installed_readbacks':readbacks,'backup_audits':audits,'preference_sha256':hashes,'audit':audited,'ui_witnesses':ui,'release_admission':False}

def verify_full(inputs,evidence,source):
    try:
        result=full_receipt(inputs,evidence,source)
        raw=(json.dumps(result,indent=2)+'\n').encode()
        M.require_evidence(len(raw)<=64*1024,'full witness receipt too large')
        with (evidence/'full-runtime-witness.json').open('xb') as dst:dst.write(raw)
    except Exception:
        raise SystemExit('Held: mandatory full 22-slot actual runtime witness absent or invalid') from None
    print('Mandatory full 22-slot/five-scene witness verified; Box and release remain separate')

def main():
    if len(sys.argv)>1 and sys.argv[1]=='--verify-evidence':
        p=argparse.ArgumentParser();p.add_argument('--verify-evidence',action='store_true');p.add_argument('inputs',type=Path);p.add_argument('evidence',type=Path);p.add_argument('source');a=p.parse_args();verify_full(a.inputs,a.evidence,a.source);return
    p=argparse.ArgumentParser();p.add_argument('inputs',type=Path);p.add_argument('evidence',type=Path);p.add_argument('namespace');q=FullQA(p.parse_args())
    try:q.runall()
    except Exception as exc:
        (q.e/'full-failure.json').write_text(json.dumps({'last_completed_stage':q.stage,'error_type':type(exc).__name__,'scope':'full preference witness not completed; no release admission'},indent=2)+'\n');raise
if __name__=='__main__':main()
