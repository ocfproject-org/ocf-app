# SPDX-License-Identifier: Apache-2.0
import importlib, pathlib, subprocess, sys, unittest
ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
C=importlib.import_module('sync-repository-changelog')
G=importlib.import_module('guided_android_release_policy')
BASE='39d6de4baa53fe3c12165abef56c6398417be077'
NEW='1'*40

class QueueRecoveryControl(unittest.TestCase):
    def fixture(self):
        def read(*a):
            if a[0]=='diff':return ('\n'.join(sorted(C.APPLE389_QUEUE_RECOVERY_PATHS))+'\n').encode()
            if a[0]=='ls-tree':return ('100644 blob '+'2'*40+'\t'+a[-1]+'\0').encode()
            if a[0]=='show':return subprocess.check_output(['git','-C',str(ROOT),'show','a74e19de6951aae24cb2612a64c147866d818bd0:'+a[1].split(':',1)[1]])
            raise AssertionError(a)
        return read
    def test_exact_no_release_and_tamper(self):
        read=self.fixture()
        self.assertTrue(C.is_exact_apple389_queue_recovery(read,BASE,NEW))
        self.assertTrue(C.is_no_release(read,BASE,NEW))
        self.assertFalse(C.is_exact_apple389_queue_recovery(read,'a'*40,NEW))
        for path in C.APPLE389_QUEUE_RECOVERY_PATHS:
            def bad(*a):return read(*a)+b'\n' if a[0]=='show' and a[1]==NEW+':'+path else read(*a)
            self.assertFalse(C.is_exact_apple389_queue_recovery(bad,BASE,NEW),path)
    def test_actual_floor_anchor_is_non_product_and_keeps_prior_native(self):
        mode,marker,records=G.selected(ROOT,BASE)
        self.assertEqual(records['rolling_native'],'38c19c15390b97b52b27412696a0c6d36ebc7969')
        self.assertEqual(records['metadata_only_source'],BASE)
        with self.assertRaises(ValueError):G.require_product_candidate(BASE,records)
