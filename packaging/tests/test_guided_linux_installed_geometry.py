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

    def test_owned_client_containment(self):
        self.assertTrue(M['in_client']((20,30,600,400),(10,20,700,500)))
        for box in [(0,30,600,400),(20,0,600,400),(20,30,701,400),(20,30,600,501),(20,30,159,400)]:
            self.assertFalse(M['in_client'](box,(10,20,700,500)))
if __name__=='__main__':unittest.main()
