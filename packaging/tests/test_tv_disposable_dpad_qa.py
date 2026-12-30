# SPDX-License-Identifier: Apache-2.0
import copy
import sys
import unittest
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from tv_disposable_dpad_qa import REQUIRED, ime_shown, observed_labels, validate


def fixture():
    # Synthetic labels only; no real runtime claim.
    steps=[dict(name=n,keys=['CENTER'],focused='A',visible=['A'],absent=['B'],ime=False)
           for n in sorted(REQUIRED)]
    by_name={s['name']:s for s in steps}
    for name,key,ime in [('select-search','CENTER',True),('back-editor','BACK',False),
                         ('search-key-exit','SEARCH',False),('enter-editor-exit','ENTER',False),
                         ('seek','RIGHT',False)]:
        by_name[name].update(keys=[key],ime=ime)
    by_name['screen-awake-active']['awake']=True
    by_name['screen-awake-release']['awake']=False
    for name,case in zip(('fullscreen-focus','fullscreen-select','result-focus'),('bright','dark','edge')):
        by_name[name]['pair']=dict(case=case,target='A',direction='DOWN',return_direction='UP')
    return dict(source='a'*40,apk_sha256='b'*64,package='test.ocf',band_px=8,steps=steps)


class DriverTest(unittest.TestCase):
    def test_plan_fail_closed(self):
        plan=fixture()
        validate(plan)
        for change in ('steps','keys','pair','awake','labels'):
            bad=copy.deepcopy(plan)
            if change=='steps': bad['steps'].pop()
            if change=='keys': bad['steps'][0]['keys']=['TAP']
            if change=='pair': next(s for s in bad['steps'] if 'pair' in s).pop('pair')
            if change=='awake': next(s for s in bad['steps'] if 'awake' in s).pop('awake')
            if change=='labels': next(s for s in bad['steps'] if s['name']=='seek')['absent']=[]
            with self.subTest(change=change), self.assertRaises(ValueError):
                validate(bad)

    def test_ime_explicit(self):
        self.assertTrue(ime_shown('  mInputShown=true\n'))
        self.assertFalse(ime_shown('  mInputShown=false\n'))
        for dump in ('unknown','mInputShown=true\nmInputShown=false\n'):
            with self.assertRaises(ValueError): ime_shown(dump)

    def test_label_exact_package(self):
        self.assertEqual(observed_labels(b'<hierarchy><node package="test.ocf" text="A"/><node package="other" text="Fake"/></hierarchy>','test.ocf'),{'A'})

if __name__=='__main__': unittest.main()
