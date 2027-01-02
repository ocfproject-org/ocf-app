#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Representative production-mode guided UI of the installed held DEB.

Uses the existing owned-window/native accessibility and real pixel driver.
No proof-only compositor markers, screenshots, or installer uploads. If
production accessibility cannot identify the exact viewport, report failure.
"""
import json
import os
from pathlib import Path
import re
import runpy
import subprocess
import sys
import time

sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
P=runpy.run_path(str(HERE/'linux-guided-ordinary-ui.py'))
M=runpy.run_path(str(HERE.parent/'guided-desktop-production.py'))

def native_component_bounds(node, atspi, pid, report, recoverable):
    # The old pyatspi wrapper failed on the actual sole showing image.
    # Query the same live AT-SPI Component through the documented GI API,
    # not another node, window estimate, screenshot or proof-only marker.
    report('component-interface')
    if not isinstance(node,atspi.Accessible):
        raise LookupError('native-accessible-type')
    def exact_live():
        state=node.get_state_set()
        return (node.get_process_id()==pid and node.get_name()==P['DETAIL'] and
                state.contains(atspi.StateType.VISIBLE) and state.contains(atspi.StateType.SHOWING))
    if not exact_live():raise LookupError('native-image-identity')
    component=atspi.Accessible.get_component_iface(node)
    if component is None:raise LookupError('native-component-interface')
    report('component-extents')
    try:
        r=atspi.Component.get_extents(component,atspi.CoordType.SCREEN)
        values=(r.x,r.y,r.width,r.height)
        method='native-extents'
    except recoverable:
        # Separate documented geometry methods on exactly the same live
        # Component can succeed even when the combined method is unsupported.
        # Never infer one half from the client or return partial geometry.
        report('component-position')
        a=atspi.Component.get_position(component,atspi.CoordType.SCREEN)
        report('component-size')
        b=atspi.Component.get_size(component)
        report('component-position-recheck')
        c=atspi.Component.get_position(component,atspi.CoordType.SCREEN)
        report('component-size-recheck')
        d=atspi.Component.get_size(component)
        values=(a.x,a.y,b.x,b.y)
        if values!=(c.x,c.y,d.x,d.y):
            report('unstable-native-component')
            raise LookupError('unstable-native-component')
        method='native-position-size'
    if (not all(type(v) is int for v in values) or min(values[2:])<=0):
        report('invalid-native-component')
        raise LookupError('invalid-native-component')
    if not exact_live():
        report('native-image-identity-lost')
        raise LookupError('native-image-identity-lost')
    report(method)
    return values


def in_client(box,client):
    x,y,w,h=box;left,top,width,height=client
    return (0<=left<=x and 0<=top<=y and w>=160 and h>=90 and
            x+w<=left+width<=1440 and y+h<=top+height<=1700)


def root_children(raw):
    # XQueryTree direct root children from xwininfo, bounded before inspection.
    P['require'](len(raw)<=65536)
    count=re.findall(r'^\s*([0-9]{1,3}) child(?:ren|)[:.]?\s*$',raw,re.M)
    ids=[int(v,16) for v in re.findall(r'^\s+(0x[0-9a-fA-F]{1,16})\s',raw,re.M)]
    P['require'](len(count)==1 and int(count[0])==len(ids) and len(ids)<=128 and len(ids)==len(set(ids)))
    return ids


def window_viewable(raw):
    P['require'](len(raw)<=65536)
    mode=re.findall(r'^\s*Map State: (IsViewable|IsUnMapped|IsUnViewable)\s*$',raw,re.M)
    kind=re.findall(r'^\s*Class: (InputOutput|InputOnly)\s*$',raw,re.M)
    P['require'](len(mode)==len(kind)==1)
    return mode[0]=='IsViewable' and kind[0]=='InputOutput'


def overlaps(a,b):
    x,y,w,h=a;u,v,p,q=b
    return w>0 and h>0 and p>0 and q>0 and max(x,u)<min(x+w,u+p) and max(y,v)<min(y+h,v+q)


class Candidate(P['Driver']):
    # Strict held successor schema, separate from the independent historical
    # ordinary-app proof receipt validated before packaging.
    control_names=P['CONTROL_NAMES']|{'Fullscreen / controls','Full screen','Exit full screen'}
    screen_markers=(*P['SCREEN_MARKERS'],'Fullscreen / controls','Full screen','Exit full screen',
                    'Play visuals','Pause visuals','Restart visuals','Reset camera')
    geometryMethod='not-queried'

    def record_geometry(self,method):
        # Retain only closed labels, never accessibility strings or coordinates.
        self.geometryMethod=method
        counts=getattr(self,'geometryCounts',{})
        counts[method]=min(10000,counts.get(method,0)+1)
        self.geometryCounts=counts

    def extent(self,node):
        if self.r['lastControl']!=P['DETAIL']:
            return super().extent(node)
        from gi.repository import Atspi
        return native_component_bounds(node,Atspi,self.proc.pid,self.record_geometry,
            (LookupError,AttributeError,RuntimeError,self.g.Error,NotImplementedError))

    def viewport_geometry(self):
        try:
            return super().viewport_geometry()
        finally:
            d=self.r['controlDiagnostic'] or {}
            history=getattr(self,'geometryObservations',[])
            history.append({k:d.get(k) for k in ('appRoots','visited','exact','shownExact','extentErrors')})
            self.geometryObservations=history[-8:]

    def restore_renderer(self):
        self.lifecycleStage='hide-request'
        self.click('Hide imagery');self.discover_visible('Show imagery')
        self.lifecycleStage='hide-observed'
        self.click('Show imagery')
        self.lifecycleStage='show-request'
        self.renderer_start()
        self.lifecycleStage='viewport-presence'
        self.discover_visible('Hide imagery')
        self.lifecycleStage='show-observed'

    def full_client(self):
        # The normal real fullscreen routes make the canvas fill the whole
        # Flutter view. Their actual layout is tested separately, not inferred
        # from the ordinary window. Independent X11 client measurement is valid
        # only after the observed fullscreen/chrome state transition.
        P['require'](self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid))
        def info(*args):
            return subprocess.run(['xwininfo',*args],check=True,capture_output=True,text=True,timeout=5).stdout
        raw=info('-id',self.window);bounds=P['owned_client'](raw)
        P['require'](window_viewable(raw) and in_client(bounds,bounds))
        owned=int(self.window);siblings=root_children(info('-root','-children'))
        P['require'](owned in siblings)
        # Private Xvfb has no window manager. Reject even a potentially
        # overlapping visible root sibling; never sample pixels through a cover.
        for ident in siblings:
            if ident==owned:continue
            raw=info('-id',hex(ident))
            P['require'](not window_viewable(raw) or not overlaps(bounds,P['owned_client'](raw)))
        P['require'](self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid))
        return bounds

    def pointer_at(self,x,y):
        # Read actual native pointer location without generating hover events.
        raw=self.x('getmouselocation','--shell')
        coords=re.findall(r'^([XY])=(-?[0-9]+)$',raw,re.M)
        return (len(coords)==2 and len(dict(coords))==2 and
                dict(coords)=={'X':str(x),'Y':str(y)})

    def full_chrome_hidden(self):
        # Do NOT query the AT-SPI Component geometry: the actual installed
        # Flutter renderer lost its entire accessible subtree after that query.
        # Observe the exact live owned native image AND vanished chrome. The
        # ordinary surface remains visible and the app tree must still exist.
        self.mark_control(P['DETAIL'])
        target=self.control_target(P['DETAIL'],False,False,'await-visible',presence=True,semantic_only=True)
        scan=self.r['controlDiagnostic']
        hidden=target is not None and scan['visibleExact']==1 and scan['visited']>1 and not any(
            scan['screen'][k] for k in (*P['NATIVE_FALLBACK_MARKERS'],'Fullscreen / controls','Full screen','Exit full screen',
                'Hide imagery','Show imagery','Save appearance','Play visuals','Pause visuals','Restart visuals','Reset camera'))
        return hidden

    def witness(self,moving):
        phase=self.r['phase']
        stillwater=phase in ('stillwater','cold-appearance')
        P['require'](stillwater or phase in ('paths','cold-paths'))
        # Both actual routes expose different accessible names for their
        # true fullscreen state. No inference from idle control visibility.
        enter='Full screen'
        leave='Exit full screen'
        # Normal user-visible controls, real accessible activation + observed
        # chrome state. In ordinary mode the idle timer cannot hide controls.
        self.discover_visible(enter)
        # Position while normal chrome is already visible: actual Flutter
        # pointer hover intentionally reveals fullscreen chrome. Moving after
        # the hidden-pixel witness would invalidate that very state.
        before=self.full_client();x,y,w,h=before
        center=(x+w//2,y+h//2)
        self.x('mousemove',*center)
        P['require'](self.pointer_at(*center))
        self.click(enter);self.discover_visible(leave)
        self.fullscreenStage='fullscreen-entered'
        hidden_since=None
        def settled_hidden():
            nonlocal hidden_since
            if not self.full_chrome_hidden():hidden_since=None;return None
            if hidden_since is None:hidden_since=time.monotonic()
            # Semantics are excluded at the start of the normal 180 ms fade.
            # Require continuously observed hidden chrome through the fade.
            return time.monotonic()-hidden_since>=.25
        self.until(settled_hidden)
        self.fullscreenStage='fullscreen-chrome-hidden'
        self.sample_bounds=None
        result=super().witness(moving)
        P['require'](P['valid_pixels'](result,moving))
        self.pendingFullscreenPixels={'phase':phase,'moving':moving,'pixels':result}
        self.fullscreenStage='fullscreen-pixels-observed'
        bounds=self.full_client();P['require'](bounds==self.sample_bounds)
        # Use the ordinary documented tap-to-reveal interaction, rather than
        # a hover roundtrip that may coalesce in the actual X11 event stream.
        # Reobserve hidden chrome and unchanged pointer so this tap cannot activate
        # an already visible overlay control. The exact owned canvas is full
        # window geometry; the pointer cannot land outside the measured view.
        x,y,w,h=bounds
        P['require'](bounds==before and self.pointer_at(*center) and
                     self.full_client()==bounds and self.full_chrome_hidden())
        self.fullscreenStage='fullscreen-tap-reveal-request'
        self.x('click',1);self.discover_visible(leave);self.click(leave);self.discover_visible(enter)
        P['require'](self.r['controlDiagnostic']['screen']['Full screen'] and
                     not self.r['controlDiagnostic']['screen']['Exit full screen'])
        witnesses=getattr(self,'fullscreenWitnesses',[])
        witnesses.append({'phase':phase,'clientWidth':w,'clientHeight':h,'chromeHidden':True,'restoredControls':True})
        self.fullscreenWitnesses=witnesses
        self.pendingFullscreenPixels=None
        self.fullscreenStage='fullscreen-exited'
        return result

    def sample(self):
        # Crop only after fresh exact live fullscreen state; all full-canvas
        # bounds derive from the actual X client and tested route layout, not
        # estimated offsets or merely a window with controls still showing.
        P['require'](self.full_chrome_hidden())
        self.control_stage('viewport-crop-check')
        bounds=self.full_client();x,y,w,h=bounds
        P['require'](self.sample_bounds is None or self.sample_bounds==bounds)
        self.sample_bounds=bounds
        self.record_geometry('owned-fullscreen-client')
        l,t=x+w//5,y+h//5;r,b=x+w*4//5,y+h*4//5
        image=self.grab.grab(bbox=(l,t,r,b),xdisplay=os.environ['DISPLAY']).convert('RGB')
        P['require'](self.full_client()==bounds and self.full_chrome_hidden())
        pixels=[image.getpixel((i*(image.width-1)//63,j*(image.height-1)//35)) for j in range(36) for i in range(64)]
        self.control_stage('viewport-sampled')
        return pixels

    def run(self):
        self.library.mkdir(parents=True,exist_ok=False)
        appearance=self.library/'stillwater-appearance-v1.json'
        appearance.write_text(json.dumps(P['SEED'])+'\n')
        self.checkpoint('start');self.start_sink();self.app_start()
        self.checkpoint('home');self.home()
        self.checkpoint('stillwater');self.click('Detailed 3D');self.renderer_start()
        first=self.save_appearance(appearance.stat().st_mtime_ns);self.r['appearanceSaved']=True
        self.restore_renderer()
        self.add('stillwater',self.witness(False));self.back();self.discover_visible('Paths · Guided backgrounds')
        self.checkpoint('paths');self.click('Paths · Guided backgrounds');self.renderer_start()
        self.click('Settings');self.click('5 Minutes',False);self.click('Done')
        path=self.library/'labs-paths-v1.json'
        def saved():
            if not path.is_file():return None
            value,digest=P['saved_json'](path)
            return digest if value.get('schema')=='ocf-paths-private-v1' and value.get('map',{}).get('duration')==300 else None
        paths_digest=self.until(saved);self.r['pathsOptionsSaved']=True
        self.click('Play visuals');p=self.witness(True);self.observe_silent_visuals();self.click('Pause visuals')
        before=self.clock();self.seek_slider();self.until(lambda:self.clock()!=before)
        self.click('Restart visuals');self.until(lambda:self.clock()=='0:00 / 5:00')
        self.click('Reset camera');self.add('paths',p);self.back()
        self.stop();self.checkpoint('cold-start');self.app_start();self.home()
        self.checkpoint('cold-appearance');self.click('Detailed 3D');self.renderer_start()
        P['require'](self.save_appearance(appearance.stat().st_mtime_ns)==first and P['valid_pixels'](self.witness(False),False))
        self.r['coldAppearanceSaved']=True;self.back()
        self.checkpoint('cold-paths');self.click('Paths · Guided backgrounds');self.renderer_start()
        self.until(lambda:self.clock()=='0:00 / 5:00')
        P['require'](saved()==paths_digest and P['valid_pixels'](self.witness(False),False))
        self.r['coldPathsOptionObserved']=True;self.stop();self.r['passed']=True;self.checkpoint('complete')

def main():
    temp=Path(os.environ['RUNNER_TEMP']).resolve(strict=True)
    out=temp/'ocf-held-guided-package-linux';work=temp/'ocf-held-guided-installed-linux'
    source=os.environ['REVIEWED_SOURCE']
    ordinary=runpy.run_path(str(HERE.parent/'guided-desktop-ordinary-review.py'))['protected_build_scope'](HERE.parent.parent,source,'linux',os.environ)
    P['require']((ordinary or all(os.environ.get(k)==v for k,v in {'GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'pull_request','GITHUB_RUN_ATTEMPT':'1','GITHUB_JOB':'linux-package'}.items()))
                 and os.geteuid()!=0 and not os.environ.get('OCF_DESKTOP_GUIDED_HOST_PROOF') and re.fullmatch('[0-9a-f]{40}',source)
                 and P['isolated_network'](Path('/proc/net/dev').read_text()))
    P['profile_scope'](work,os.environ,os.geteuid())
    build=json.loads((out/'package-build-result.json').read_text());review=json.loads((out/'build-review.json').read_text())
    P['require'](build['source']==review['source']==source and build['distributionAuthorized'] is False and build['packageBuilt'] is True)
    package=out/f"ocf-held-guided_{build['version']}_linux_amd64.deb"
    P['require'](M['hash_file'](package)==build['artifacts']['deb']['sha256'] and M['hash_file'](out/'build-review.json')==build['build_review_sha256'])
    installed=Path('/usr/lib/ocf-preview')
    P['require'](subprocess.check_output(['dpkg-query','-W','-f=${Version}','ocf-preview'],text=True).strip()==build['version'].replace('-','~')+'-1')
    M['verify_candidate_bundle'](installed,review)
    extracted=out/'extracted/usr/lib/ocf-preview'
    def inventory(root):
        files={}
        for p in root.rglob('*'):
            P['require'](not p.is_symlink())
            if p.is_file():files[p.relative_to(root).as_posix()]=M['hash_file'](p)
        return files
    P['require'](inventory(installed)==inventory(extracted))
    r=P['empty_receipt'](source);driver=None
    try:
        driver=Candidate(work,installed/'ocf_preview',work/'runtime-local-checkpoint.json',r);driver.run()
    except Exception:
        r['passed']=False
    finally:
        if driver:
            # Capture liveness before teardown, not afterward.
            driver.runnerAlive=driver.proc is not None and driver.proc.poll() is None
            driver.stop();driver.stop_sink()
    # Retain the closed-schema observed control witness on failure. The
    # underlying proof driver's diagnostic contains only enumerated control
    # names, bounded counts and booleans, never raw accessibility text.
    diagnostic=None
    if not r['passed'] and r['controlDiagnostic'] is not None:
        try:
            P['validate_diagnostic'](r['controlDiagnostic'],r['lastControl'],Candidate.control_names,Candidate.screen_markers)
            diagnostic=r['controlDiagnostic']
        except Exception:
            pass
    receipt={'schema':1,'kind':'held-linux-installed-guided-representative','source':source,
             'package_sha256':build['artifacts']['deb']['sha256'],'actualInstalledBytesVerified':True,
             'scenes':r['scenes'],'phase':r['phase'],'appearanceSaved':r['appearanceSaved'],
             'pathsOptionsSaved':r['pathsOptionsSaved'],'failureControlDiagnostic':diagnostic,
             'viewportGeometryMethod':getattr(driver,'geometryMethod','not-queried'),
             'viewportGeometryCounts':getattr(driver,'geometryCounts',{}),
             'viewportGeometryObservations':getattr(driver,'geometryObservations',[]),
             'visibilityLifecycleStage':getattr(driver,'lifecycleStage','not-requested'),
             'fullscreenWitnesses':getattr(driver,'fullscreenWitnesses',[]),
             'fullscreenStage':getattr(driver,'fullscreenStage','not-entered'),
             'pendingFullscreenPixels':getattr(driver,'pendingFullscreenPixels',None),
             'runnerAliveBeforeTeardown':getattr(driver,'runnerAlive',False),
             'coldAppearanceSaved':r['coldAppearanceSaved'],
             'coldPathsOptionObserved':r['coldPathsOptionObserved'],'silentVisualMonitor':r['silentVisualMonitor'],
             'passed':r['passed'],'productionAdmission':False,'distributionAuthorized':False}
    # Copy only bounded fixed schema and pixel counters from actual witnessed scenes.
    for row in receipt['scenes']:P['require'](row['scene'] in ('stillwater','paths') and P['valid_pixels'](row['pixels'],row['scene']=='paths'))
    raw=json.dumps(receipt,sort_keys=True).encode();P['require'](len(raw)<8192)
    with (out/'package-runtime-result.json').open('xb') as f:f.write(raw)
    if not receipt['passed']:
        # The stored receipt contains only closed synthetic observation labels,
        # numeric pixel counters and booleans; make the exact failed stage
        # available even if the separate diagnostic upload cannot run.
        print(raw.decode(),flush=True)
    return 0 if receipt['passed'] else 1
if __name__=='__main__':raise SystemExit(main())
