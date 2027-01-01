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


class Candidate(P['Driver']):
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

    def witness(self,moving):
        self.sample_bounds=None
        return super().witness(moving)

    def sample(self):
        # Existing strict owned native bounds, never proof-only geometry.
        _,(x,y,w,h)=self.viewport_geometry()
        self.control_stage('viewport-crop-check')
        P['require'](self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid))
        def client():
            result=subprocess.run(['xwininfo','-id',self.window],check=True,capture_output=True,text=True,timeout=5)
            return P['owned_client'](result.stdout)
        bounds=(x,y,w,h);client_before=client()
        P['require'](in_client(bounds,client_before))
        P['require'](self.sample_bounds is None or self.sample_bounds==(bounds,client_before))
        self.sample_bounds=(bounds,client_before)
        l,t=x+w//5,y+h//5;r,b=x+w*4//5,y+h*4//5
        image=self.grab.grab(bbox=(l,t,r,b),xdisplay=os.environ['DISPLAY']).convert('RGB')
        P['require'](self.x('getwindowfocus')==self.window and self.x('getwindowpid',self.window)==str(self.proc.pid)
                     and client()==client_before)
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
        self.add('stillwater',self.witness(False));self.back()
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
    P['require'](all(os.environ.get(k)==v for k,v in {'GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted','GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_EVENT_NAME':'pull_request','GITHUB_RUN_ATTEMPT':'1','GITHUB_JOB':'linux-package'}.items())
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
            P['validate_diagnostic'](r['controlDiagnostic'],r['lastControl'])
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
             'runnerAliveBeforeTeardown':getattr(driver,'runnerAlive',False),
             'coldAppearanceSaved':r['coldAppearanceSaved'],
             'coldPathsOptionObserved':r['coldPathsOptionObserved'],'silentVisualMonitor':r['silentVisualMonitor'],
             'passed':r['passed'],'productionAdmission':False,'distributionAuthorized':False}
    # Copy only bounded fixed schema and pixel counters from actual witnessed scenes.
    for row in receipt['scenes']:P['require'](row['scene'] in ('stillwater','paths') and P['valid_pixels'](row['pixels'],row['scene']=='paths'))
    raw=json.dumps(receipt,sort_keys=True).encode();P['require'](len(raw)<8192)
    with (out/'package-runtime-result.json').open('xb') as f:f.write(raw)
    return 0 if receipt['passed'] else 1
if __name__=='__main__':raise SystemExit(main())
