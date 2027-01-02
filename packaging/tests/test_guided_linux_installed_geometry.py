# SPDX-License-Identifier: Apache-2.0
"""Synthetic validation of the installed candidate's strict actual geometry route."""
import runpy
from pathlib import Path
from types import SimpleNamespace as NS
import unittest
from unittest import mock
M=runpy.run_path(str(Path(__file__).resolve().parents[1]/'test/linux-guided-held-package-ui.py'))
class Node:
    state={'visible','showing'}
    pid=123
    name=M['P']['DETAIL']
    def get_state_set(self):return NS(contains=self.state.__contains__)
    def get_process_id(self):return self.pid
    def get_name(self):return self.name
    def get_component_iface(self):return self
def point(x,y):return NS(x=x,y=y)
def api():
    return NS(Accessible=Node,StateType=NS(VISIBLE='visible',SHOWING='showing'),
              CoordType=NS(SCREEN='screen'),
              Component=NS(get_extents=mock.Mock(return_value=NS(x=20,y=30,width=600,height=400)),
                           get_position=mock.Mock(return_value=point(20,30)),
                           get_size=mock.Mock(return_value=point(600,400))))
class Geometry(unittest.TestCase):
    def bounds(self,node,a):
        seen=[]
        result=M['native_component_bounds'](node,a,123,seen.append,(RuntimeError,))
        return result,seen
    def test_direct_and_same_component_split(self):
        a=api();node=Node()
        self.assertEqual(self.bounds(node,a),((20,30,600,400),['component-interface','component-extents','native-extents']))
        a.Component.get_extents.side_effect=RuntimeError()
        self.assertEqual(self.bounds(node,a),((20,30,600,400),['component-interface','component-extents','component-position','component-size','component-position-recheck','component-size-recheck','native-position-size']))
        a.Component.get_position.assert_called_with(node,'screen');a.Component.get_size.assert_called_with(node)
    def test_foreign_hidden_no_interface_invalid_or_unstable(self):
        for key,value in [('pid',456),('name','foreign'),('state',{'showing'})]:
            n=Node();setattr(n,key,value);a=api()
            with self.assertRaises(LookupError):self.bounds(n,a)
            a.Component.get_extents.assert_not_called()
        with mock.patch.object(Node,'get_component_iface',return_value=None):
            with self.assertRaises(LookupError):self.bounds(Node(),api())
        a=api();a.Component.get_extents.return_value=NS(x=20,y=30,width=0,height=400)
        with self.assertRaises(LookupError):self.bounds(Node(),a)
        a=api();a.Component.get_extents.side_effect=RuntimeError()
        a.Component.get_position.side_effect=[point(20,30),point(21,30)]
        with self.assertRaises(LookupError):self.bounds(Node(),a)
    def test_failed_split_records_exact_stage(self):
        a=api();a.Component.get_extents.side_effect=RuntimeError()
        a.Component.get_size.side_effect=RuntimeError()
        seen=[]
        with self.assertRaises(RuntimeError):
            M['native_component_bounds'](Node(),a,123,seen.append,(RuntimeError,))
        self.assertEqual(seen,['component-interface','component-extents','component-position','component-size'])
        self.assertNotIn('native-position-size',seen)

    def test_immutable_native_proof_validates_under_successor_schema(self):
        root=Path(__file__).resolve().parents[2]
        review=runpy.run_path(str(root/'packaging/prepare-held-guided-desktop-review.py'))
        self.assertEqual(review['proof'](root,'linux'),review['PINS']['linux'][1])
        self.assertNotIn('Exit full screen', M['P']['SCREEN_MARKERS'])
        self.assertIn('Exit full screen',M['Candidate'].screen_markers)

    def test_root_cover_and_mapped_geometry_fail_closed(self):
        self.assertEqual(M['root_children']('  2 children:\n    0xabc title\n    0xdef other\n'),[0xabc,0xdef])
        self.assertTrue(M['window_viewable']('  Map State: IsViewable\n  Class: InputOutput\n'))
        self.assertFalse(M['window_viewable']('  Map State: IsUnMapped\n  Class: InputOutput\n'))
        self.assertTrue(M['overlaps']((0,0,1280,1500),(100,100,200,200)))
        self.assertFalse(M['overlaps']((0,0,1280,1500),(-2000,0,100,100)))
        with self.assertRaises(M['P']['Held']):M['root_children']('  1 child:\n  0xabc title\n  0xdef other')

    def test_owned_client_rejects_other_pid_or_cover(self):
        d=object.__new__(M['Candidate']);d.window='2748';d.proc=NS(pid=123)
        d.x=mock.Mock(side_effect=lambda name,*args:'2748' if name=='getwindowfocus' else '456')
        with self.assertRaises(M['P']['Held']):d.full_client()
        d.x.side_effect=lambda name,*args:'2748' if name=='getwindowfocus' else '123'
        def geom(x,y,w,h):return f'  Map State: IsViewable\n  Class: InputOutput\n  Absolute upper-left X: {x}\n  Absolute upper-left Y: {y}\n  Width: {w}\n  Height: {h}\n'
        root='  2 children:\n    0xabc title\n    0xdef other\n'
        replies=[NS(stdout=geom(0,0,1280,1500)),NS(stdout=root),NS(stdout=geom(100,100,200,200))]
        with mock.patch('subprocess.run',side_effect=replies):
            with self.assertRaises(M['P']['Held']):d.full_client()
        replies[-1]=NS(stdout=geom(-2000,0,100,100))
        with mock.patch('subprocess.run',side_effect=replies):self.assertEqual(d.full_client(),(0,0,1280,1500))

    def test_fullscreen_requires_live_native_image_and_no_visible_chrome(self):
        d=object.__new__(M['Candidate']);d.mark_control=mock.Mock();d.r={'controlDiagnostic':{}}
        screen={name:False for name in M['Candidate'].screen_markers}
        scan={'visibleExact':1,'visited':8,'screen':screen}
        d.r['controlDiagnostic']=scan;d.control_target=mock.Mock(return_value=(object(),None))
        self.assertTrue(d.full_chrome_hidden())
        for label in ('Exit full screen','Hide imagery','Pause visuals',M['P']['NATIVE_FALLBACK_MARKERS'][0]):
            screen[label]=True;self.assertFalse(d.full_chrome_hidden());screen[label]=False
        scan['visited']=1;self.assertFalse(d.full_chrome_hidden());scan['visited']=8
        d.control_target.return_value=None;self.assertFalse(d.full_chrome_hidden())

    def test_failed_fullscreen_exit_does_not_record_witness(self):
        d=object.__new__(M['Candidate']);d.r={'phase':'stillwater'}
        d.discover_visible=mock.Mock(side_effect=[None,None,M['P']['Held']('no reveal')]);d.click=mock.Mock();d.until=mock.Mock()
        d.full_client=mock.Mock(return_value=(0,0,1280,1500));d.x=mock.Mock();d.pointer_at=mock.Mock(return_value=True);d.full_chrome_hidden=mock.Mock(return_value=True)
        def sample(*args):d.sample_bounds=(0,0,1280,1500);return {'samples':2304,'lit':100,'varied':100,'distinct':10,'changed':0}
        with mock.patch.object(M['P']['Driver'],'witness',side_effect=sample):
            with self.assertRaises(M['P']['Held']):d.witness(False)
        d.x.assert_any_call('click',1)
        self.assertFalse(hasattr(d,'fullscreenWitnesses'))
        self.assertEqual(d.pendingFullscreenPixels['phase'],'stillwater')

    def test_pointer_readback_rejects_moved_or_ambiguous_location(self):
        d=object.__new__(M['Candidate']);d.x=mock.Mock(return_value='X=640\nY=750\nSCREEN=0\nWINDOW=123')
        self.assertTrue(d.pointer_at(640,750))
        d.x.assert_called_once_with('getmouselocation','--shell')
        self.assertFalse(d.pointer_at(641,750))
        d.x.return_value='X=640\nY=750\nX=100';self.assertFalse(d.pointer_at(640,750))

    def test_owned_client_containment(self):
        self.assertTrue(M['in_client']((20,30,600,400),(10,20,700,500)))
        for box in [(0,30,600,400),(20,0,600,400),(20,30,701,400),(20,30,600,501),(20,30,159,400)]:
            self.assertFalse(M['in_client'](box,(10,20,700,500)))
if __name__=='__main__':unittest.main()
