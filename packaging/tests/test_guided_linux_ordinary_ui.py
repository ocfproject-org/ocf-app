# SPDX-License-Identifier: Apache-2.0
import importlib.util
import io
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path
import tempfile
import unittest
from unittest import mock
from types import SimpleNamespace

spec=importlib.util.spec_from_file_location('ordinary',Path(__file__).resolve().parents[1]/'test/linux-guided-ordinary-ui.py')
M=importlib.util.module_from_spec(spec);spec.loader.exec_module(M)
SOURCE='a'*40

def complete():
    v=M.empty_receipt(SOURCE)
    v.update(phase='complete',terminal=True,passed=True,networkIsolated=True,
             appearanceSaved=True,pathsOptionsSaved=True,coldAppearanceSaved=True,coldPathsOptionObserved=True,
             privateSyntheticSinkReady=True,silentVisualMonitor={'samples':4800,'peak':0})
    for route in ('initial','cold'):
        d,_,_,_=home_fixture()
        d.home()
        v['homeEntries'].append({**d.r['homeEntries'][0],'route':route})
    for scene in M.SCENES:
        v['scenes'].append({'scene':scene,'actions':list(M.ACTIONS[scene]),
             'pixels':{'samples':2304,'lit':100,'varied':200,'distinct':10,'changed':30}})
    return v

class FakeAccessible:
    """Pure synthetic tree, never a real AT-SPI/desktop session."""
    def __init__(self,name='',pid=100,children=(),states=('showing','visible','sensitive','enabled'),
                 role='button',box=(10,10,40,20),action=True):
        self.name,self.pid,self.children=name,pid,list(children)
        self.states,self.role,self.box=states,role,box
        self.action=action;self.action_calls=0;self.name_reads=0
    @property
    def childCount(self):return len(self.children)
    def getChildAtIndex(self,i):return self.children[i]
    def get_process_id(self):return self.pid
    def getState(self):
        self.name_reads+=1
        return SimpleNamespace(contains=lambda value:value in self.states)
    def getRole(self):return self.role
    def queryComponent(self):
        x,y,w,h=self.box
        return SimpleNamespace(getExtents=lambda _:SimpleNamespace(x=x,y=y,width=w,height=h))
    def queryAction(self):
        return SimpleNamespace(nActions=1,getName=lambda _:'click',doAction=self.do_action)
    def do_action(self,_):
        self.action_calls+=1;return self.action

def fixture_driver(*roots):
    d=M.Driver.__new__(M.Driver)
    a=SimpleNamespace(Registry=SimpleNamespace(getDesktop=lambda _:FakeAccessible(children=roots)),
                      STATE_SHOWING='showing',STATE_VISIBLE='visible',STATE_SENSITIVE='sensitive',STATE_ENABLED='enabled',STATE_SELECTED='selected',
                      ROLE_PUSH_BUTTON='button',DESKTOP_COORDS=0)
    d.a,d.g=a,SimpleNamespace(Error=type('FakeGLibError',(Exception,),{}))
    d.r=M.empty_receipt(SOURCE);d.r['phase']='home'
    d.proc=SimpleNamespace(pid=100,poll=lambda:None)
    d.checkpoint=mock.Mock()
    d.window='synthetic-window';d.x=mock.Mock(return_value=d.window)
    def until(f,seconds=25):
        value=f();M.require(value);return value
    d.until=until
    return d

def home_fixture(selected=True):
    play=FakeAccessible('Play',states=('showing','selected') if selected else ('showing','sensitive','enabled'),
                        box=(0,0,0,0) if selected else (10,10,40,20))
    listen=FakeAccessible('Listen',role='label')
    practice=FakeAccessible('Visual practice',box=(100,100,200,40))
    app=FakeAccessible('OCF Preview',children=[play,listen,practice] if selected else [play])
    def navigate_play(i):
        result=FakeAccessible.do_action(play,i)
        play.states=('showing','selected');play.box=(0,0,0,0)
        app.children=[play,listen,practice]
        return result
    def navigate_practice(i):
        result=FakeAccessible.do_action(practice,i)
        app.children=[FakeAccessible(title,box=(100,100+n*45,200,40))
                      for n,title in enumerate(M.PRACTICE_MARKERS)]
        return result
    play.do_action=navigate_play;practice.do_action=navigate_practice
    return fixture_driver(app),app,play,practice

class OrdinaryUIProof(unittest.TestCase):
    def test_only_closed_bounded_native_readiness_diagnostics_leave_scratch(self):
        valid=b'flutter: OCF_GUIDED_READY stillwater awaiting-ready '+b','.join([b'1']*17)+b'\n'
        unavailable=b'OCF_GUIDED_READY stillwater ready unavailable\n'
        raw=(b'private example path\n'+valid+b'OCF_GUIDED_READY stillwater ready /private/path\n'
             +b'OCF_GUIDED_READY stillwater ready '+b','.join([b'0']*16)+b'\n'+unavailable)
        self.assertEqual(M.ready_diagnostics(io.BytesIO(raw)),[
            valid.decode().strip().removeprefix('flutter: '),unavailable.decode().strip()])
        self.assertEqual(len(M.ready_diagnostics(io.BytesIO(valid*40))),8)
        native=b'OCF_GUIDED_HOST_LIFECYCLE native-fail '+b','.join([b'1']*17)+b'\n'
        viewport=b'flutter: OCF_GUIDED_VIEWPORT_STAGE create-start\n'
        host=b'OCF_GUIDED_HOST_CREATE opened\n'
        private=b'OCF_GUIDED_VIEWPORT_STAGE /private/path\n'
        self.assertEqual(M.ready_diagnostics(io.BytesIO(valid+native+viewport+host+private)),[
            valid.decode().strip().removeprefix('flutter: '),native.decode().strip(),
            viewport.decode().strip().removeprefix('flutter: '),host.decode().strip()])
        self.assertEqual(len(M.ready_diagnostics(io.BytesIO(valid*40+host*40))),24)
        dims=b'OCF_GUIDED_HOST_DIMENSIONS 1200,900,480,360,0\n'
        invalid=b'OCF_GUIDED_HOST_DIMENSIONS 1200,900,/private/path,360,0\n'
        self.assertEqual(M.ready_diagnostics(io.BytesIO(dims+invalid)),[dims.decode().strip()])


        self.assertEqual(M.ready_diagnostics(io.BytesIO(b'x'*1048576+b'\n'+valid)),[])

    def test_viewport_presence_without_bounds_never_samples_pixels(self):
        viewport=FakeAccessible(M.DETAIL,states=('visible','showing'),box=(0,0,0,0))
        d=fixture_driver(FakeAccessible(children=[viewport,FakeAccessible('Save appearance')]))
        d.grab=mock.Mock()
        extent=viewport.queryComponent;viewport.queryComponent=mock.Mock(wraps=extent)
        d.discover_visible(M.DETAIL)
        viewport.queryComponent.assert_not_called()
        self.assertTrue(d.r['controlDiagnostic']['semanticOnly'])
        self.assertEqual(d.r['controlDiagnostic']['stage'],'visible')
        self.assertEqual(d.r['controlDiagnostic']['uniqueBounds'],0)
        self.assertTrue(d.r['controlDiagnostic']['screen']['Save appearance'])
        with self.assertRaises(M.Held):d.sample()
        self.assertEqual(d.r['lastControl'],M.DETAIL)
        self.assertEqual(d.r['controlDiagnostic']['stage'],'viewport-geometry')
        self.assertEqual(d.r['controlDiagnostic']['shownExact'],1)
        self.assertEqual(d.r['controlDiagnostic']['zeroExtent'],1)
        d.grab.grab.assert_not_called()
        self.assertIsNotNone(M.validate(json.dumps(d.r).encode(),SOURCE,1)['observation'])

    def test_missing_duplicate_foreign_and_fallback_viewport_hold(self):
        for example in ('missing','duplicate','foreign','fallback','not-visible'):
            with self.subTest(example=example):
                viewport=FakeAccessible(M.DETAIL,states=('visible','showing'),box=(10,20,500,300))
                children=[viewport]
                if example=='missing':children=[]
                elif example=='duplicate':children.append(FakeAccessible(M.DETAIL,box=viewport.box))
                elif example=='foreign':viewport.pid=200
                elif example=='fallback':children.append(FakeAccessible(M.NATIVE_FALLBACK_MARKERS[0]))
                elif example=='not-visible':viewport.states=('showing',)
                d=fixture_driver(FakeAccessible(children=children))
                d.grab=mock.Mock()
                if example!='not-visible':
                    with self.assertRaises(M.Held):d.discover_visible(M.DETAIL)
                    self.assertEqual(d.r['controlDiagnostic']['stage'],'await-visible')
                with self.assertRaises(M.Held):d.sample()
                d.grab.grab.assert_not_called()
                if example=='fallback':self.assertTrue(d.r['controlDiagnostic']['screen'][M.NATIVE_FALLBACK_MARKERS[0]])

    def test_measured_texture_layout_matches_actual_client_and_rejects_invalid(self):
        marker=b'OCF_GUIDED_VIEWPORT_RECT stillwater 7 20,40,500,300,1280,1500 8,7\n'
        self.assertEqual(M.texture_layout(marker,'stillwater'),(7,(20,40,500,300),(1280,1500),8,7))
        self.assertIsNone(M.texture_layout(b'not a marker','stillwater'))
        self.assertIsNone(M.texture_layout(marker[:-1],'stillwater'))
        for raw in (marker.replace(b'stillwater',b'box'),marker.replace(b'500',b'/private'),marker+b'OCF_GUIDED_VIEWPORT_RECT invalid\n'):
            with self.assertRaises(M.Held):M.texture_layout(raw,'stillwater')
        self.assertEqual(M.owned_client('  Absolute upper-left X:  10\n  Absolute upper-left Y:  20\n Width: 1280\n Height: 1500\n'),(10,20,1280,1500))
        good=dict(mode='stillwater',nativeId=7,rect=[20,40,500,300],client=[10,20,1280,1500],ownerVerified=True,frames=8,presented=7)
        self.assertEqual(M.layout_bounds(good),(30,60,500,300))
        for change in ({'ownerVerified':False},{'presented':0},{'rect':[1200,40,500,300]},{'client':[0,0,1441,1500]}, {'mode':'fake'}):
            with self.assertRaises(M.Held):M.layout_bounds({**good,**change})

    def test_texture_marker_requires_exact_real_semantics_window_and_matching_size(self):
        import tempfile
        marker=b'OCF_GUIDED_VIEWPORT_RECT stillwater 7 20,40,500,300,1280,1500 8,7\n'
        for case in ('good','cold','stale','wrong-size','foreign','not-visible','fallback','wrong-focus'):
            with self.subTest(case=case),tempfile.TemporaryFile() as f:
                viewport=FakeAccessible(M.DETAIL,states=('visible','showing'))
                if case=='foreign':viewport.pid=200
                if case=='not-visible':viewport.states=('showing',)
                children=[viewport]
                if case=='fallback':children.append(FakeAccessible(M.NATIVE_FALLBACK_MARKERS[0]))
                d=fixture_driver(FakeAccessible(children=children));d.r['phase']='cold-appearance' if case=='cold' else 'stillwater';d.app_log=f
                f.write(marker);f.flush();d.scene_log_floor=len(marker) if case=='stale' else 0
                d.x.side_effect=lambda *args:('wrong' if case=='wrong-focus' else d.window) if args[0]=='getwindowfocus' else str(d.proc.pid)
                window='Absolute upper-left X:  10\nAbsolute upper-left Y:  20\nWidth: '+('1279' if case=='wrong-size' else '1280')+'\nHeight: 1500\n'
                img=SimpleNamespace(width=300,height=180,getpixel=lambda _:(12,30,45))
                d.grab=mock.Mock();d.grab.grab.return_value.convert.return_value=img
                with mock.patch.object(M.subprocess,'run',return_value=SimpleNamespace(stdout=window)),mock.patch.dict(M.os.environ,{'DISPLAY':':99'}):
                    if case in ('good','cold'):self.assertEqual(len(d.sample()),2304)
                    else:
                        with self.assertRaises(M.Held):d.sample()
                if case in ('good','cold'):
                    d.grab.grab.assert_called_once_with(bbox=(130,120,430,300),xdisplay=':99')
                    self.assertEqual(d.r['controlDiagnostic']['stage'],'viewport-sampled')
                    self.assertEqual(d.r['controlDiagnostic']['layoutWitness']['mode'],'stillwater')
                    M.validate_diagnostic(d.r['controlDiagnostic'],M.DETAIL)
                else:d.grab.grab.assert_not_called()

    def test_actual_positive_viewport_crop_preserves_pid_focus_and_center_only(self):
        viewport=FakeAccessible(M.DETAIL,states=('visible','showing'),box=(50,100,500,300))
        d=fixture_driver(FakeAccessible(children=[viewport]))
        d.x.side_effect=lambda *args:d.window if args[0]=='getwindowfocus' else str(d.proc.pid)
        img=SimpleNamespace(width=300,height=180,getpixel=lambda _: (12,30,45))
        d.grab=mock.Mock();d.grab.grab.return_value.convert.return_value=img
        with mock.patch.dict(M.os.environ,{'DISPLAY':':99'}):
            self.assertEqual(len(d.sample()),2304)
        d.grab.grab.assert_called_once_with(bbox=(150,160,450,340),xdisplay=':99')
        self.assertEqual(d.r['controlDiagnostic']['stage'],'viewport-sampled')
        self.assertEqual(d.r['controlDiagnostic']['uniqueBounds'],1)
        self.assertEqual(len(d.x.call_args_list),4)
        M.validate(json.dumps(d.r).encode(),SOURCE,0)
        for fields in ({'uniqueBounds':0},{'targetPidMatched':False},{'visibleExact':0}):
            bad=json.loads(json.dumps(d.r));bad['controlDiagnostic'].update(fields)
            with self.assertRaises(ValueError):M.validate(json.dumps(bad).encode(),SOURCE,0)
        d.grab.reset_mock();d.x.side_effect=lambda *args:d.window if args[0]=='getwindowfocus' else '999'
        with mock.patch.dict(M.os.environ,{'DISPLAY':':99'}),self.assertRaises(M.Held):d.sample()
        d.grab.grab.assert_not_called()

    def test_actual_observed_selected_play_nonactionable_then_real_practice(self):
        d,app,play,practice=home_fixture()
        d.home()
        self.assertEqual(play.action_calls,0)
        self.assertEqual(practice.action_calls,1)
        self.assertEqual(len(d.r['homeEntries']),1)
        entry=d.r['homeEntries'][0]
        self.assertEqual(entry['mode'],'already-selected')
        self.assertIsNone(entry['playAction'])
        selected=entry['selectedPlay'];target=entry['practiceAction']
        self.assertEqual((selected['exact'],selected['shownExact'],selected['selectedExact'],
                          selected['sensitiveExact'],selected['boundedExact']),(1,1,1,0,0))
        self.assertEqual((target['uniqueBounds'],target['playSelected'],target['stage']),(1,1,'accessible-complete'))
        self.assertTrue(all(target['screen'][k] for k in M.HOME_REQUIRED))
        self.assertEqual(d.r['controlDiagnostic']['stage'],'visible')
        self.assertEqual(M.validate(json.dumps(d.r).encode(),SOURCE,0)['observation']['homeEntries'],[entry])

    def test_observed_unique_visual_practice_zero_extent_invokes_actual_tap(self):
        d,app,play,practice=home_fixture()
        practice.box=(0,0,0,0)
        practice.queryAction=lambda:SimpleNamespace(nActions=1,getName=lambda _:'Tap',doAction=practice.do_action)
        d.home()
        self.assertEqual(play.action_calls,0);self.assertEqual(practice.action_calls,1)
        witness=d.r['homeEntries'][0]['practiceAction']
        self.assertEqual((witness['exact'],witness['shownExact'],witness['sensitiveExact'],
                          witness['enabledExact'],witness['actionableExact']),(1,1,1,1,1))
        self.assertEqual((witness['boundedExact'],witness['uniqueBounds'],witness['zeroExtent']),(0,0,1))
        self.assertEqual((witness['targetRole'],witness['actionOffer'],witness['actionName'],
                          witness['actionMatches'],witness['stage']),
                         ('push-button','available','tap',1,'accessible-complete'))
        self.assertTrue(witness['targetPidMatched']);self.assertTrue(witness['actionRechecked'])
        self.assertEqual(d.r['controlDiagnostic']['stage'],'visible')
        d.x.assert_not_called()
        M.validate(json.dumps(d.r).encode(),SOURCE,0)

    def test_actual_practice_presence_without_extent_is_not_pointer_action(self):
        d,app,play,practice=home_fixture()
        original=practice.do_action
        def navigate(i):
            result=original(i)
            app.children[0].queryComponent=mock.Mock(side_effect=NotImplementedError('no geometry'))
            return result
        practice.do_action=navigate
        d.home()
        self.assertEqual(practice.action_calls,1)
        self.assertEqual(app.children[0].action_calls,0)
        d.x.assert_not_called()
        self.assertEqual(d.r['controlDiagnostic']['stage'],'visible')
        M.validate(json.dumps(d.r).encode(),SOURCE,0)

    def test_presence_requires_unique_showing_same_pid_and_does_not_fake_geometry(self):
        for scenario in ('ok','duplicate','hidden','foreign-child','partial'):
            with self.subTest(scenario=scenario):
                tile=FakeAccessible('Detailed 3D',box=(0,0,0,0))
                app=FakeAccessible('Visual practice',children=[tile])
                if scenario=='duplicate':app.children.append(FakeAccessible('Detailed 3D',box=(0,0,0,0)))
                elif scenario=='hidden':tile.states=('enabled','sensitive')
                elif scenario=='foreign-child':tile.pid=999
                elif scenario=='partial':tile.name='Detailed 3D style'
                d=fixture_driver(app);d.mark_control('Detailed 3D')
                result=d.control_target('Detailed 3D',False,False,'await-visible',presence=True)
                if scenario=='ok':
                    self.assertIsNotNone(result);self.assertIsNone(result[1]);d.control_stage('visible')
                    self.assertEqual(d.r['controlDiagnostic']['uniqueBounds'],0)
                    M.validate_diagnostic(d.r['controlDiagnostic'],'Detailed 3D')
                    for change in ({'targetPidMatched':False},{'shownExact':0},{'exact':2},{'actionOffer':'available'}):
                        with self.assertRaises(ValueError):M.validate_diagnostic({**d.r['controlDiagnostic'],**change},'Detailed 3D')
                    self.assertIsNone(d.match(lambda n:'Detailed 3D' in n))
                else:self.assertIsNone(result)
                self.assertEqual(tile.action_calls,0);d.x.assert_not_called()

    def test_zero_extent_disabled_duplicate_foreign_and_unsupported_action_reject(self):
        for scenario in ('disabled','duplicate','duplicate-bounded','foreign-child','hidden','wrong-screen','no-action',
                         'ambiguous-action','lookup-error','action-false'):
            with self.subTest(scenario=scenario):
                d,app,play,practice=home_fixture();practice.box=(0,0,0,0)
                if scenario=='disabled':practice.states=('showing','sensitive')
                elif scenario=='duplicate':
                    app.children.append(FakeAccessible('Visual practice',box=(0,0,0,0)))
                elif scenario=='duplicate-bounded':
                    practice.box=(100,100,200,40)
                    app.children.append(FakeAccessible('Visual practice',box=practice.box))
                elif scenario=='foreign-child':practice.pid=999
                elif scenario=='hidden':practice.states=('sensitive','enabled')
                elif scenario=='wrong-screen':app.children=[play,practice]
                elif scenario=='no-action':
                    practice.queryAction=lambda:SimpleNamespace(nActions=1,getName=lambda _:'LongPress',doAction=practice.do_action)
                elif scenario=='ambiguous-action':
                    practice.queryAction=lambda:SimpleNamespace(nActions=2,getName=lambda i:('Tap','click')[i],doAction=practice.do_action)
                elif scenario=='lookup-error':
                    practice.queryAction=mock.Mock(side_effect=RuntimeError('private detail'))
                elif scenario=='action-false':practice.action=False
                with self.assertRaises(M.Held):d.home()
                self.assertEqual(play.action_calls,0)
                self.assertEqual(practice.action_calls,1 if scenario=='action-false' else 0)
                d.x.assert_not_called()
                diag=d.r['controlDiagnostic']
                if scenario=='disabled':
                    self.assertEqual((diag['sensitiveExact'],diag['enabledExact']), (1,0))
                if scenario=='no-action':self.assertEqual(diag['actionOffer'],'unavailable')
                if scenario=='ambiguous-action':self.assertEqual(diag['actionOffer'],'ambiguous')
                if scenario=='lookup-error':self.assertEqual(diag['actionOffer'],'lookup-error')
                if scenario=='action-false':
                    self.assertEqual((diag['actionOffer'],diag['stage']),('available','accessible-action'))
                if scenario=='foreign-child':self.assertFalse(diag['targetPidMatched'])
                self.assertNotIn('private detail',json.dumps(diag))

    def test_missing_extent_interface_and_changed_pid_before_action(self):
        d,app,play,practice=home_fixture()
        practice.queryComponent=mock.Mock(side_effect=NotImplementedError('private'))
        d.home()
        witness=d.r['homeEntries'][0]['practiceAction']
        self.assertEqual((witness['extentErrors'],witness['uniqueBounds']),(1,0))
        self.assertEqual(practice.action_calls,1)
        d,app,play,practice=home_fixture();practice.box=(0,0,0,0)
        def change(*args):
            diag=d.r['controlDiagnostic']
            if diag and diag['caption']=='Visual practice' and diag['stage']=='action-lookup':
                practice.pid=200
        d.checkpoint.side_effect=change
        with self.assertRaises(M.Held):d.home()
        self.assertEqual(practice.action_calls,0);d.x.assert_not_called()
        self.assertEqual(d.r['controlDiagnostic']['actionOffer'],'lookup-error')
        self.assertFalse(d.r['controlDiagnostic']['actionRechecked'])

    def test_unknown_role_or_proxy_failure_never_admits_geometry_free_control(self):
        for role,probe in ((None,'none'),('unknown','unknown'),(RuntimeError('private detail'),'lookup-error')):
            with self.subTest(probe=probe):
                target=FakeAccessible('Detailed 3D',box=(0,0,0,0))
                d=fixture_driver(FakeAccessible(children=[target]))
                d.a.ROLE_UNKNOWN='unknown'
                if isinstance(role,Exception):target.getRole=mock.Mock(side_effect=role)
                else:target.role=role
                with self.assertRaises(M.Held):d.click('Detailed 3D')
                observed=d.r['controlDiagnostic']
                self.assertEqual((observed['preExtentRoleProbe'],observed['roleProbe']),(probe,probe))
                self.assertEqual(observed['targetRole'],'unknown')
                self.assertEqual(target.action_calls,0)
                self.assertNotIn('private detail',json.dumps(observed))
                M.validate_diagnostic(observed,'Detailed 3D')

    def test_fresh_role_after_component_proxy_failure_requires_real_action(self):
        for fresh in ('good','role-error','action-error','missing-action'):
            with self.subTest(fresh=fresh):
                button=FakeAccessible('Detailed 3D')
                d=fixture_driver(FakeAccessible(children=[button]))
                button.queryComponent=mock.Mock(side_effect=NotImplementedError('private'))
                # Actual sequence: a concrete role, then a broken role proxy
                # after component lookup; fresh full observation must prove
                # the real role both before selecting and before action.
                failure=RuntimeError('private role')
                button.getRole=mock.Mock(side_effect=['button',failure,'button',
                    failure if fresh=='role-error' else 'button','button'])
                if fresh=='action-error':button.queryAction=mock.Mock(side_effect=failure)
                elif fresh=='missing-action':button.queryAction=mock.Mock(side_effect=NotImplementedError())
                if fresh=='good':d.click('Detailed 3D')
                else:
                    with self.assertRaises(M.Held):d.click('Detailed 3D')
                self.assertEqual(button.queryComponent.call_count,1)
                self.assertEqual(button.action_calls,1 if fresh=='good' else 0)
                self.assertTrue(d.r['controlDiagnostic']['semanticOnly'])
                self.assertEqual(d.r['controlDiagnostic']['uniqueBounds'],0)
                self.assertNotIn('private',json.dumps(d.r['controlDiagnostic']))
                d.x.assert_not_called()
                M.validate_diagnostic(d.r['controlDiagnostic'],'Detailed 3D')

    def test_header_action_does_not_probe_unneeded_geometry(self):
        for caption in ('Save appearance','Hide imagery','Show imagery'):
            for case in ('good','wrong-role','action-unavailable','action-failed','duplicate'):
                with self.subTest(caption=caption,case=case):
                    button=FakeAccessible(caption,role=None if case=='wrong-role' else 'button',action=case!='action-failed')
                    button.queryComponent=mock.Mock(side_effect=RuntimeError('would destabilize provider'))
                    children=[button]
                    if case=='duplicate':children.append(FakeAccessible(caption))
                    if case=='action-unavailable':button.queryAction=mock.Mock(side_effect=NotImplementedError())
                    d=fixture_driver(FakeAccessible(children=children))
                    if case=='good':d.click(caption)
                    else:
                        with self.assertRaises(M.Held):d.click(caption)
                    button.queryComponent.assert_not_called()
                    d.x.assert_not_called()
                    self.assertEqual(button.action_calls,1 if case in ('good','action-failed') else 0)
                    self.assertTrue(d.r['controlDiagnostic']['semanticOnly'])
                    self.assertEqual(d.r['controlDiagnostic']['uniqueBounds'],0)
                    M.validate_diagnostic(d.r['controlDiagnostic'],caption)

    def test_actual_scene_play_next_and_back_use_semantics_before_geometry(self):
        for caption in ('Play','Pause','Next','Restart','Next step','Reset','Back','Settings','5 Minutes','Done','Play visuals','Pause visuals','Restart visuals','Reset camera','Detailed 3D style','Detailed 3D','Learn Energy Bar Tool · Focus 10','Focus 15 → 21','Energy Conversion Box','Paths · Guided backgrounds'):
            for case in ('good','unavailable','wrong-role','foreign','duplicate'):
                with self.subTest(caption=caption,case=case):
                    button=FakeAccessible(caption,pid=200 if case=='foreign' else 100,role=None if case=='wrong-role' else 'button')
                    button.queryComponent=mock.Mock(side_effect=RuntimeError('broken optional geometry'))
                    children=[button]
                    if case=='duplicate':children.append(FakeAccessible(caption))
                    if case=='unavailable':button.queryAction=mock.Mock(side_effect=NotImplementedError())
                    d=fixture_driver(FakeAccessible(children=children));d.r['phase']='energy-bar'
                    if case=='good':d.click(caption)
                    else:
                        with self.assertRaises(M.Held):d.click(caption)
                    button.queryComponent.assert_not_called();d.x.assert_not_called()
                    self.assertEqual(button.action_calls,1 if case=='good' else 0)
                    self.assertTrue(d.r['controlDiagnostic']['semanticOnly'])
                    M.validate_diagnostic(d.r['controlDiagnostic'],caption)

    def test_box_back_only_uses_actual_current_rendered_rectangle_when_action_unavailable(self):
        for case in ('good','missing','stale','malformed','foreign','duplicate','outside','wrong-focus','action-failed','wrong-size'):
            with self.subTest(case=case):
                button=FakeAccessible('Back',pid=200 if case=='foreign' else 100,action=case!='action-failed')
                button.queryComponent=mock.Mock(side_effect=NotImplementedError())
                if case!='action-failed':button.queryAction=lambda:SimpleNamespace(nActions=0)
                children=[button,FakeAccessible('Back')] if case=='duplicate' else [button]
                d=fixture_driver(FakeAccessible(children=children));d.r['phase']='box';d.box_back_route='box-3d'
                d.x.side_effect=lambda *args: ('foreign-window' if case=='wrong-focus' else d.window) if args[0]=='getwindowfocus' else str(d.proc.pid)
                with tempfile.TemporaryFile() as log:
                    d.app_log=log;d.box_back_log_floor=0
                    record={'missing':b'', 'stale':b'OCF_GUIDED_BOX_BACK_RECT box 10,10,40,20,1280,1500\n',
                        'malformed':b'OCF_GUIDED_BOX_BACK_RECT box-3d bad\n',
                        'outside':b'OCF_GUIDED_BOX_BACK_RECT box-3d 1300,10,40,20,1280,1500\n'}.get(case,b'OCF_GUIDED_BOX_BACK_RECT box-3d 10,10,40,20,1280,1500\n')
                    log.write(record);log.flush()
                    if case=='stale':d.box_back_log_floor=len(record)
                    actual=(0,0,1024,1500) if case=='wrong-size' else (0,0,1280,1500)
                    with mock.patch.object(M.subprocess,'run',return_value=SimpleNamespace(stdout='fixture')),mock.patch.object(M,'owned_client',return_value=actual):
                        if case=='good':
                            d.click('Back')
                            self.assertEqual(d.r['controlDiagnostic']['stage'],'box-pointer-complete')
                            M.validate_diagnostic(d.r['controlDiagnostic'],'Back')
                            self.assertEqual(d.r['boxBackWitnesses'][0]['route'],'box-3d')
                            self.assertEqual(M.box_back_bounds(d.r['boxBackWitnesses'][0]),(10,10,40,20))
                            self.assertIn(mock.call('mousemove',30,20,'click','1'),d.x.call_args_list)
                        else:
                            with self.assertRaises(M.Held):d.click('Back')
                            self.assertFalse(any(call.args[0]=='mousemove' for call in d.x.call_args_list))
                self.assertEqual(button.action_calls,1 if case=='action-failed' else 0)
                button.queryComponent.assert_not_called()

    def test_seek_uses_one_actual_owned_slider_action_without_geometry(self):
        for case in ('good','foreign','disabled','duplicate','unsupported','action-false'):
            with self.subTest(case=case):
                node=FakeAccessible('Position',role='slider',pid=200 if case=='foreign' else 100,action=case!='action-false')
                if case=='disabled':node.states=('showing','visible','enabled')
                node.queryComponent=mock.Mock(side_effect=RuntimeError('broken optional geometry'))
                node.queryAction=lambda:SimpleNamespace(nActions=1,getName=lambda _:'Decrease' if case=='unsupported' else 'Increase',doAction=node.do_action)
                children=[node]
                if case=='duplicate':children.append(FakeAccessible('Other',role='slider'))
                d=fixture_driver(FakeAccessible(children=children));d.a.ROLE_SLIDER='slider'
                d.x.side_effect=lambda *args:d.window if args[0]=='getwindowfocus' else str(d.proc.pid)
                if case=='good':d.seek_slider()
                else:
                    with self.assertRaises(M.Held):d.seek_slider()
                self.assertEqual(node.action_calls,1 if case in ('good','action-false') else 0)
                node.queryComponent.assert_not_called()

    def test_clock_read_requires_real_owned_label_and_reports_only_bounded_counts(self):
        owned=FakeAccessible('0:04 / 1:20 · Settle',role='label')
        foreign=FakeAccessible('0:05 / 1:20 · Foreign',pid=200)
        partial=FakeAccessible('Clock 0:06 / 1:20 · private caption')
        d=fixture_driver(FakeAccessible(children=[owned,foreign,partial]))
        self.assertEqual(d.clock(),'0:04 / 1:20 · Settle')
        self.assertEqual(d.r['clockDiagnostic'],dict(ownedExact=1,distinct=1,partial=1,pidErrors=0))
        self.assertNotIn('private caption',json.dumps(d.r))
        d=fixture_driver(FakeAccessible(children=[foreign,partial]))
        with self.assertRaises(M.Held):d.clock()
        self.assertEqual(d.r['clockDiagnostic']['ownedExact'],0)

    def test_pending_visual_witness_never_counts_as_completed_route(self):
        v=M.empty_receipt(SOURCE)
        pixels={'samples':2304,'lit':100,'varied':200,'distinct':10,'changed':0}
        v.update(phase='stillwater',terminal=True,error='observed-gate-failed',pendingVisualWitness={'scene':'stillwater','pixels':pixels,'layout':None})
        result=M.validate(json.dumps(v).encode(),SOURCE,1)
        self.assertFalse(result['passed']);self.assertEqual(result['observation']['scenes'],[])
        v['pendingVisualWitness']['pixels']['lit']=0
        with self.assertRaises(M.Held):M.validate(json.dumps(v).encode(),SOURCE,1)

    def test_geometry_free_action_witness_rejects_fabricated_receipt(self):
        d,app,play,practice=home_fixture();practice.box=(0,0,0,0);d.home()
        for update in ({'enabledExact':0},{'targetPidMatched':False},{'targetRole':'unknown'},
                       {'actionName':'LongPress'},{'actionMatches':0},{'actionOffer':'unavailable'},{'actionRechecked':False},
                       {'exact':2},{'stage':'pointer-complete'}):
            v=json.loads(json.dumps(d.r));v['homeEntries'][0]['practiceAction'].update(update)
            with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)

    def test_genuine_unselected_play_click_then_observed_selected_home_and_practice(self):
        d,app,play,practice=home_fixture(selected=False)
        d.home()
        self.assertEqual(play.action_calls,1);self.assertEqual(practice.action_calls,1)
        entry=d.r['homeEntries'][0]
        self.assertEqual(entry['mode'],'clicked')
        self.assertEqual(entry['playAction']['stage'],'accessible-complete')
        self.assertEqual(entry['playAction']['selectedExact'],0)
        self.assertEqual(entry['selectedPlay']['selectedExact'],1)
        self.assertEqual(entry['practiceAction']['playSelected'],1)
        M.validate(json.dumps(d.r).encode(),SOURCE,0)

    def test_selected_play_wrong_hidden_foreign_or_duplicate_never_skips(self):
        for scenario in ('wrong-screen','hidden-play','foreign-root','duplicate-play','not-selected',
                         'already-practice-screen','hidden-practice','disabled-practice','duplicate-practice'):
            with self.subTest(scenario=scenario):
                d,app,play,practice=home_fixture()
                if scenario=='wrong-screen':app.children=[play,practice]
                elif scenario=='hidden-play':play.states=('selected',)
                elif scenario=='foreign-root':
                    app.pid=200
                elif scenario=='duplicate-play':
                    app.children.append(FakeAccessible('Play',states=('showing','selected'),box=(0,0,0,0)))
                elif scenario=='not-selected':play.states=('showing',)
                elif scenario=='already-practice-screen':
                    app.children.append(FakeAccessible(M.PRACTICE_MARKERS[0]))
                elif scenario=='hidden-practice':practice.states=('sensitive',)
                elif scenario=='disabled-practice':practice.states=('showing',)
                elif scenario=='duplicate-practice':
                    app.children.append(FakeAccessible('Visual practice',box=(400,100,100,40)))
                with self.assertRaises(M.Held):d.home()
                self.assertEqual(play.action_calls,0);self.assertEqual(practice.action_calls,0)

    def test_practice_fresh_scan_must_still_observe_selected_play(self):
        d,app,play,practice=home_fixture()
        def after_entry(*args):
            if d.r['homeEntries']:play.states=('showing',)
        d.checkpoint.side_effect=after_entry
        with self.assertRaises(M.Held):d.home()
        self.assertEqual(practice.action_calls,0)
        self.assertEqual(d.r['controlDiagnostic']['playSelected'],0)
        self.assertIsNone(d.r['homeEntries'][0]['practiceAction'])

    def test_receipt_requires_real_initial_and_cold_home_navigation_witnesses(self):
        v=complete();self.assertTrue(M.validate(json.dumps(v).encode(),SOURCE,0)['passed'])
        for update in ('missing','cold-missing','selected-missing','wrong-screen','unselected-practice',
                       'practice-missing','fake-click','duplicate-practice','wrong-root'):
            with self.subTest(update=update):
                v=complete()
                if update=='missing':v['homeEntries']=[]
                elif update=='cold-missing':v['homeEntries'].pop()
                elif update=='selected-missing':v['homeEntries'][0]['selectedPlay']['selectedExact']=0
                elif update=='wrong-screen':v['homeEntries'][0]['selectedPlay']['screen']['Listen']=False
                elif update=='unselected-practice':v['homeEntries'][0]['practiceAction']['playSelected']=0
                elif update=='practice-missing':v['homeEntries'][1]['practiceAction']=None
                elif update=='fake-click':v['homeEntries'][0]['mode']='clicked'
                elif update=='duplicate-practice':v['homeEntries'][0]['practiceAction']['uniqueBounds']=2
                elif update=='wrong-root':v['homeEntries'][0]['practiceAction']['appRoots']=0
                with self.assertRaises((ValueError,TypeError)):M.validate(json.dumps(v).encode(),SOURCE,0)

    def test_actual_pid_root_excludes_foreign_portal_and_requires_click(self):
        # Old global scan cannot uniquely pick two identical sensitive Play
        # buttons exposed by distinct applications.
        play=FakeAccessible('Play\nTab 1 of 4',states=('showing','sensitive','enabled','selected'))
        foreign=FakeAccessible('Play',pid=200,box=(100,10,40,20))
        app=FakeAccessible('OCF Preview',children=[play,FakeAccessible('Listen',role='label')])
        portal=FakeAccessible('private portal name',pid=200,children=[foreign])
        d=fixture_driver(portal,app)
        d.click('Play')
        self.assertEqual(play.action_calls,1)
        self.assertEqual(foreign.action_calls,0)
        self.assertEqual(portal.name_reads,0)
        self.assertEqual(foreign.name_reads,0)
        diag=d.r['controlDiagnostic']
        self.assertEqual(diag['stage'],'accessible-complete')
        self.assertEqual((diag['desktopRoots'],diag['appRoots']),(2,1))
        self.assertEqual((diag['exact'],diag['selectedExact'],diag['uniqueBounds']),(1,1,1))
        self.assertTrue(diag['screen']['Listen'])
        self.assertNotIn('private portal name',json.dumps(diag))
        d.x.assert_not_called()
        self.assertEqual(M.validate(json.dumps(d.r).encode(),SOURCE,1)['observation']['controlDiagnostic'],diag)

    def test_missing_duplicate_hidden_and_partial_controls_never_guess(self):
        play=FakeAccessible('Play')
        portal=FakeAccessible('private',pid=200,children=[play])
        for roots,expected_count in (([portal],0),([FakeAccessible(children=[play]),FakeAccessible(children=[play])],2)):
            d=fixture_driver(*roots)
            with self.assertRaises(M.Held):d.click('Play')
            diag=d.r['controlDiagnostic'];self.assertEqual(diag['appRoots'],expected_count)
            self.assertEqual(diag['visited'],0);self.assertEqual(diag['stage'],'locate')
            self.assertEqual(play.action_calls,0);d.x.assert_not_called()
        hidden=FakeAccessible('Play',states=('sensitive',))
        insensitive=FakeAccessible('Play',states=('showing',))
        partial=FakeAccessible('Quick Play')
        d=fixture_driver(FakeAccessible(children=[hidden,insensitive,partial]))
        with self.assertRaises(M.Held):d.click('Play')
        diag=d.r['controlDiagnostic']
        self.assertEqual((diag['exact'],diag['partial'],diag['shownExact'],diag['sensitiveExact']),(2,1,1,0))
        self.assertEqual(diag['uniqueBounds'],0)
        # Missing/unknown PID API is distinguishable from no matching app
        # registration, and still cannot select a foreign control.
        broken=FakeAccessible(children=[play]);broken.get_process_id=mock.Mock(side_effect=RuntimeError('private detail'))
        unknown=FakeAccessible(pid=0,children=[play])
        d=fixture_driver(broken,unknown)
        with self.assertRaises(M.Held):d.click('Play')
        diag=d.r['controlDiagnostic']
        self.assertEqual((diag['desktopRoots'],diag['appRoots'],diag['pidErrors'],diag['pidUnknown']),(2,0,1,1))
        self.assertNotIn('private detail',json.dumps(diag))
        a,b=FakeAccessible('Play'),FakeAccessible('Play',box=(90,10,40,20))
        d=fixture_driver(FakeAccessible(children=[a,b]))
        with self.assertRaises(M.Held):d.click('Play')
        self.assertEqual(d.r['controlDiagnostic']['uniqueBounds'],2)
        self.assertEqual(a.action_calls+b.action_calls,0)

    def test_accessible_action_failure_not_retried_as_pointer(self):
        play=FakeAccessible('Play',action=False)
        d=fixture_driver(FakeAccessible(children=[play]))
        with self.assertRaises(M.Held):d.click('Play')
        self.assertEqual(play.action_calls,1)
        self.assertEqual(d.r['controlDiagnostic']['stage'],'accessible-action')
        d.x.assert_not_called()
        v=d.r;v.update(terminal=True,error='observed-gate-failed')
        self.assertFalse(M.validate(json.dumps(v).encode(),SOURCE,1)['passed'])

    def test_geometry_fallback_requires_fresh_exact_control_and_own_window_focus(self):
        play=FakeAccessible('Play')
        play.queryAction=lambda:SimpleNamespace(nActions=0)
        d=fixture_driver(FakeAccessible(children=[play]))
        d.click('Play')
        self.assertEqual(d.r['controlDiagnostic']['stage'],'pointer-complete')
        self.assertEqual(d.x.call_args_list,[mock.call('getwindowfocus'),mock.call('mousemove',30,20,'click','1')])
        d=fixture_driver(FakeAccessible(children=[play]));d.x.return_value='foreign-window'
        with self.assertRaises(M.Held):d.click('Play')
        self.assertEqual(d.r['controlDiagnostic']['stage'],'pointer-action')
        d.x.assert_called_once_with('getwindowfocus')

    def test_bounded_diagnostics_reject_foreign_schema_and_inconsistent_counts(self):
        d=fixture_driver(FakeAccessible(children=[FakeAccessible('Play')]))
        d.click('Play')
        for changes in ({'stage':'private text'}, {'caption':'private text'}, {'visited':1201},
                        {'appRoots':0}, {'preferredBounds':999},
                        {'screen':{'raw private text':True}}, {'path':'private path'}):
            v={**d.r,'controlDiagnostic':{**d.r['controlDiagnostic'],**changes}}
            with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)
        d.mark_control('pixel-sample');self.assertIsNone(d.r['controlDiagnostic'])

    def test_real_pixel_threshold_rejects_black_flat_and_static(self):
        black=[(0,0,0)]*2304
        self.assertFalse(M.valid_pixels(M.pixel_summary(black,black),False))
        flat=[(100,100,100)]*2304
        self.assertFalse(M.valid_pixels(M.pixel_summary(flat,flat),False))
        varied=[(i%256,(i*7)%256,(i*19)%256) for i in range(2304)]
        self.assertFalse(M.valid_pixels(M.pixel_summary(varied,varied),True))
        self.assertTrue(M.valid_pixels(M.pixel_summary(black,varied),True))

    def test_receipt_requires_every_actual_ui_result_and_cold_readback(self):
        v=complete()
        self.assertTrue(M.validate(json.dumps(v).encode(),SOURCE,0)['passed'])
        self.assertFalse(M.validate(json.dumps(v).encode(),SOURCE,1)['passed'])
        for bad in ('appearanceSaved','pathsOptionsSaved','coldAppearanceSaved','coldPathsOptionObserved','networkIsolated','privateSyntheticSinkReady'):
            v=complete();v[bad]=False
            with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)
        for bad in ('packageBuilt','productionAdmission','distributionAuthorized','independentAudioPlaybackVerified'):
            v=complete();v[bad]=True
            with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)
        v=complete();v['scenes'].pop()
        with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)
        v=complete();v['scenes'][4]['actions'].pop()
        with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)
        v=complete();v['scenes'][4]['pixels']['changed']=0
        with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)

    def test_failure_observations_bounded_and_no_arbitrary_data(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'receipt.json'
            self.assertFalse(M.checked_result(p,SOURCE,'1')['passed'])
            v=M.empty_receipt(SOURCE);v.update(phase='paths',lastControl='Settings')
            p.write_text(json.dumps(v))
            self.assertEqual(M.checked_result(p,SOURCE,'124')['observation']['lastControl'],'Settings')
            for bad in ({**v,'raw_error':'untrusted text'}, {**v,'lastControl':'private text'}, {**v,'source':'b'*40}):
                p.write_text(json.dumps(bad));self.assertIsNone(M.checked_result(p,SOURCE,'1')['observation'])
            p.write_bytes(b'x'*(M.MAX_RECEIPT+1));self.assertIsNone(M.checked_result(p,SOURCE,'1')['observation'])
            p.write_bytes(json.dumps(v).encode()[:-1]+b',"phase":"paths"}')
            self.assertIsNone(M.checked_result(p,SOURCE,'1')['observation'])

    def test_synthetic_monitor_is_bounded_and_not_audio_playback_claim(self):
        self.assertEqual(M.silent_monitor(b'\0'*9600),{'samples':4800,'peak':0})
        with self.assertRaises(ValueError):M.silent_monitor(b'\x10\0'*4800)
        with self.assertRaises(ValueError):M.silent_monitor(b'\0'*20)
        v=complete();v['silentVisualMonitor']=None
        with self.assertRaises(ValueError):M.validate(json.dumps(v).encode(),SOURCE,0)

    def test_namespace_rejects_interfaces_except_loopback(self):
        self.assertTrue(M.isolated_network('Inter-| Receive\n lo: 0 0 0'))
        self.assertFalse(M.isolated_network('lo: 0\n eth0: 0'))
        self.assertFalse(M.isolated_network(''))

    def make_profile(self,work):
        profile=work/'profile';profile.mkdir(mode=0o700);profile.chmod(0o700)
        result={}
        for key,leaf in M.PROFILE_COMPONENTS.items():
            path=profile/leaf;path.mkdir(mode=0o700);path.chmod(0o700)
            result[key]=str(path)
        return result

    def test_exact_fresh_profile_rejects_reset_env_alias_owner_and_state(self):
        with tempfile.TemporaryDirectory() as d:
            work=Path(d).resolve()
            env=self.make_profile(work);uid=os.geteuid()
            M.profile_scope(work,env,uid)
            for key,leaf in M.PROFILE_COMPONENTS.items():
                with self.subTest(key=key):
                    # Simulated sudo reset: the actual runner did not reveal
                    # the failing component. Never accept a foreign HOME/XDG.
                    changed={**env,key:str(work/'foreign')}
                    with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,changed,uid)
                    self.assertEqual((error.exception.component,error.exception.reason),(leaf,'env-mismatch'))
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid+1)
            self.assertEqual((error.exception.component,error.exception.reason),('profile','owner-mismatch'))
            home=work/'profile/home';home.chmod(0o755)
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid)
            self.assertEqual((error.exception.component,error.exception.reason),('home','mode-mismatch'))
            home.chmod(0o700)
            (home/'stale').write_text('synthetic old state')
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid)
            self.assertEqual((error.exception.component,error.exception.reason),('home','not-empty'))
            (home/'stale').unlink()
            alias=work/'alias';alias.symlink_to(home,target_is_directory=True)
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,{**env,'HOME':str(alias)},uid)
            self.assertEqual((error.exception.component,error.exception.reason),('home','env-mismatch'))
            home.rmdir();home.symlink_to(work/'profile/data',target_is_directory=True)
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid)
            self.assertEqual((error.exception.component,error.exception.reason),('home','symlink'))

    def test_private_dbus_scaffolding_is_exact_empty_and_owned(self):
        with tempfile.TemporaryDirectory() as d:
            work=Path(d).resolve();env=self.make_profile(work);uid=os.geteuid()
            dbus=work/'profile/runtime/dbus-1';dbus.mkdir(mode=0o700);dbus.chmod(0o700)
            services=dbus/'services';services.mkdir(mode=0o700);services.chmod(0o700)
            M.profile_scope(work,env,uid)
            (services/'stale.service').write_text('synthetic stale service')
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid)
            self.assertEqual((error.exception.component,error.exception.reason),('runtime','not-empty'))
            (services/'stale.service').unlink();services.rmdir()
            services.symlink_to(work/'profile/data',target_is_directory=True)
            with self.assertRaises(M.ScopeHeld) as error:M.profile_scope(work,env,uid)
            self.assertEqual((error.exception.component,error.exception.reason),('runtime','symlink'))

    def test_explicit_profile_environment_survives_private_dbus_session(self):
        # No sudo, GUI, namespace changes, real audio or user's session.
        # Simulate a privilege boundary resetting every profile env variable,
        # then model the exact after-drop /usr/bin/env assignment followed by
        # a real isolated temporary dbus-run-session (no app execution).
        bus=shutil.which('dbus-run-session')
        if bus is None:self.skipTest('Private D-Bus executable unavailable')
        with tempfile.TemporaryDirectory() as d:
            work=Path(d).resolve();env=self.make_profile(work)
            simulated={'PATH':os.defpath,'PYTHONDONTWRITEBYTECODE':'1',**{k:str(work/'foreign') for k in env}}
            script=('import importlib.util,os,pathlib,sys;'
                    's=importlib.util.spec_from_file_location("fixture",sys.argv[1]);'
                    'm=importlib.util.module_from_spec(s);s.loader.exec_module(m);'
                    'assert os.environ["DBUS_SESSION_BUS_ADDRESS"].startswith("unix:");'
                    'm.profile_scope(pathlib.Path(sys.argv[2]),os.environ,os.geteuid())')
            args=['/usr/bin/env',*[f'{k}={v}' for k,v in env.items()],bus,'--',
                  sys.executable,'-c',script,str(Path(M.__file__).resolve()),str(work)]
            proc=subprocess.run(args,env=simulated,capture_output=True,timeout=15)
            self.assertEqual(proc.returncode,0,'Isolated post-boundary private D-Bus profile guard failed')

    def test_checkpoint_scope_preserves_exact_host_first_attempt_and_no_production(self):
        with tempfile.TemporaryDirectory() as d:
            temp=Path(d).resolve()
            out=temp/'guided-linux-ordinary-ui-checkpoint.json'
            env={'RUNNER_TEMP':str(temp),'GITHUB_ACTIONS':'true','RUNNER_ENVIRONMENT':'github-hosted',
                 'GITHUB_REPOSITORY':'ocfproject-org/ocf-app','GITHUB_RUN_ATTEMPT':'1',
                 'OCF_DESKTOP_GUIDED_HOST_PROOF':'1','OCF_GUIDED_ORDINARY_UI_PROOF':'1',
                 'REVIEWED_SOURCE':SOURCE}
            with mock.patch.dict(M.os.environ,env,clear=True),mock.patch.object(M.os,'geteuid',return_value=1000),mock.patch.object(M.sys,'platform','linux'):
                self.assertEqual(M.authorized_checkpoint(SOURCE,out),out)
                for changed in ({'GITHUB_RUN_ATTEMPT':'2'},{'REVIEWED_SOURCE':'b'*40},
                                {'GITHUB_REPOSITORY':'foreign/repo'},{'OCF_DESKTOP_GUIDED_PRODUCTION':'1'},
                                {'OCF_DESKTOP_GUIDED_HOST_PRODUCTION':'1'}):
                    with mock.patch.dict(M.os.environ,changed):
                        with self.assertRaises(M.Held):M.authorized_checkpoint(SOURCE,out)
                with self.assertRaises(M.Held):M.authorized_checkpoint(SOURCE,temp/'foreign.json')
                out.write_text('synthetic preexisting')
                with self.assertRaises(M.Held):M.authorized_checkpoint(SOURCE,out)
                self.assertEqual(out.read_text(),'synthetic preexisting')

    def test_named_scope_failure_writes_only_after_authorized_checkpoint(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);out=root/'guided-linux-ordinary-ui-checkpoint.json'
            argv=['driver','run',str(root),str(root),str(out),SOURCE]
            with mock.patch.object(M.sys,'argv',argv),mock.patch.object(M,'authorized_checkpoint',return_value=out),mock.patch.object(M,'scope',side_effect=M.ScopeHeld('home','env-mismatch')),mock.patch.object(M,'Driver') as driver:
                self.assertEqual(M.main(),1)
                driver.assert_not_called()
            v=M.checked_result(out,SOURCE,'1')
            self.assertFalse(v['passed']);self.assertEqual(v['observation']['scopeComponent'],'home')
            self.assertEqual(v['observation']['scopeReason'],'env-mismatch')
            bad={**v['observation'],'scopeReason':'/private/path'}
            out.write_text(json.dumps(bad));self.assertIsNone(M.checked_result(out,SOURCE,'1')['observation'])
            out.unlink()
            with mock.patch.object(M.sys,'argv',argv),mock.patch.object(M,'authorized_checkpoint',side_effect=M.Held()),mock.patch.object(M,'scope') as scope:
                self.assertEqual(M.main(),1);scope.assert_not_called()
            self.assertFalse(out.exists())

    def test_renderer_start_defers_only_observation_not_app_gate(self):
        root=Path(__file__).resolve().parents[2]
        source=(root/'packaging/test/linux-guided-ordinary-ui.py').read_text()
        method=source.split('    def renderer_start(self):',1)[1].split('    def restore_renderer',1)[0]
        self.assertLess(method.index('time.sleep(10)'),method.index('self.discover_visible(DETAIL)'))
        self.assertEqual(method.count('self.proc.poll()'),2)
        self.assertNotIn('self.click(',method)
        run=source.split('    def run(self):',1)[1]
        self.assertEqual(run.count('self.renderer_start()'),7)
        self.assertIn('self.witness(True)',run)

    def test_restore_uses_same_quiet_start_before_observing_actual_controls(self):
        driver=mock.Mock()
        M.Driver.restore_renderer(driver)
        self.assertEqual(driver.method_calls,[mock.call.click('Hide imagery'),
            mock.call.discover_visible('Show imagery'),mock.call.click('Show imagery'),
            mock.call.renderer_start(),mock.call.discover_visible('Hide imagery')])
        root=Path(__file__).resolve().parents[2]
        for name in ('linux-guided-ordinary-ui.py','linux-guided-held-package-ui.py'):
            source=(root/'packaging/test'/name).read_text().split('    def run(self):',1)[1]
            self.assertIn("self.restore_renderer()\n        self.add('stillwater',self.witness(False));self.back()",source)

    def test_native_differential_preserves_real_rendering_and_private_accessibility(self):
        root=Path(__file__).resolve().parents[2]
        raw=(root/'.github/workflows/guided-desktop-native-proof.yml').read_text()
        job=raw.split('  linux:\n',1)[1].split('  linux-app:\n',1)[0]
        for marker in ('--target tool/guided_desktop_native_proof.dart',
                       'unshare --net --setuid','dbus-run-session',
                       'NO_AT_BRIDGE=0','GTK_A11Y=always','GTK_MODULES=atk-bridge',
                       'org.a11y.Bus.GetAddress >/dev/null',
                       'OCF_GUIDED_DIFFERENTIAL_ACCESSIBILITY active',
                       'verify-guided-desktop-proof-receipt.py'):
            self.assertIn(marker,job)
        self.assertNotIn('WEBKIT_DISABLE_SANDBOX',job)
        self.assertNotIn('continue-on-error:',job)

    def test_document_end_signal_is_fixed_origin_and_not_readiness_bypass(self):
        root=Path(__file__).resolve().parents[2]
        host=(root/'linux/runner/ocf_linux_guided_host.cc').read_text()
        self.assertIn('WEBKIT_USER_SCRIPT_INJECT_AT_DOCUMENT_END',host)
        self.assertIn('WEBKIT_USER_CONTENT_INJECT_TOP_FRAME',host)
        self.assertIn('std::string_view(uri)!=ocf::guided::kLocalUri',host)
        self.assertIn('(!document_ready&&load_event!=WEBKIT_LOAD_FINISHED)',host)
        self.assertIn('webkit_user_content_manager_unregister_script_message_handler',host)
        self.assertIn('!initialized||!seen_frame',host)
        self.assertEqual(M.ready_diagnostics(io.BytesIO(b'OCF_GUIDED_HOST_DOCUMENT ready\n')),['OCF_GUIDED_HOST_DOCUMENT ready'])
        self.assertEqual(M.ready_diagnostics(io.BytesIO(b'OCF_GUIDED_HOST_DOCUMENT arbitrary payload\n')),[])

    def test_workflow_real_main_app_no_installer_or_release_activation(self):
        root=Path(__file__).resolve().parents[2]
        raw=(root/'.github/workflows/guided-desktop-native-proof.yml').read_text()
        job=raw.split('  linux-app:\n',1)[1].split('  windows:\n',1)[0]
        for required in ("needs.route.outputs.platform == 'linux-app'",'--expect-platform linux-app',
                         '--target lib/main.dart','OCF_DESKTOP_GUIDED_HOST_PROOF=true','unshare --net --setuid',
                         'dbus-run-session','guided-linux-ordinary-ui-result.json'):
            self.assertIn(required,job)
        for forbidden in ('--target tool/guided_desktop_native_proof.dart','--guided-production',
                          'OCF_DESKTOP_GUIDED_HOST_PRODUCTION=true','build-deb.sh','dpkg-deb --build',
                          'OCF_OFFICIAL_GITHUB_LINUX_DEB','continue-on-error:'):
            self.assertNotIn(forbidden,job)
        self.assertIn("steps.native_linux_app.outcome == 'failure'",job)
        boundary=job.split('unshare --net --setuid',1)[1]
        after=boundary.split('-- /usr/bin/env',1)[1]
        for key in M.PROFILE_COMPONENTS:
            self.assertIn(key+'="$work/profile/',after)
        self.assertLess(after.index('HOME='),after.index('dbus-run-session'))
        preserve=job.split('sudo -n --preserve-env=',1)[1].split(' unshare ',1)[0]
        for key in M.PROFILE_COMPONENTS:
            self.assertNotIn(key,preserve)
        # Use the same default WebKit transport as the verified standalone
        # native proof, preserving synthetic Mesa rendering and isolation.
        self.assertIn('LIBGL_ALWAYS_SOFTWARE=1',job)
        self.assertNotIn('WEBKIT_DMABUF_RENDERER_FORCE_SHM',raw)
        self.assertNotIn('WEBKIT_DISABLE_DMABUF_RENDERER',raw)
        self.assertNotIn('WEBKIT_DISABLE_SANDBOX',raw)
