# SPDX-License-Identifier: Apache-2.0
import importlib, json, pathlib, subprocess, sys, unittest
ROOT=pathlib.Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'packaging/apple'),str(ROOT/'packaging')]
C=importlib.import_module('sync-repository-changelog')
P=importlib.import_module('public-store-delivery-plan')
O=importlib.import_module('ordinary-guided-store-candidate')
A=importlib.import_module('public-store-source-admission')
BASE='38c19c15390b97b52b27412696a0c6d36ebc7969'
NEW='9'*40

class ExactParityFloor(unittest.TestCase):
    def fixture(self):
        paths=C.APPLE389_PARITY_FLOOR_PATHS
        def read(*a):
            if a[0]=='diff':return ('\n'.join(sorted(paths))+'\n').encode()
            if a[0]=='ls-tree':return ('100644 blob '+'1'*40+'\t'+a[-1]+'\0').encode()
            if a[0]=='show':
                ref,path=a[1].split(':',1)
                if ref==NEW:return subprocess.check_output(['git','-C',str(ROOT),'show','39d6de4baa53fe3c12165abef56c6398417be077:'+path])
                return subprocess.check_output(['git','-C',str(ROOT),'show',a[1]])
            raise AssertionError(a)
        return read
    def test_exact_control_and_tamper(self):
        read=self.fixture()
        self.assertTrue(C.is_exact_apple389_parity_floor(read,BASE,NEW))
        self.assertTrue(C.is_no_release(read,BASE,NEW))
        self.assertFalse(C.is_exact_apple389_parity_floor(read,'a'*40,NEW))
        self.assertFalse(C.is_exact_apple389_parity_floor(lambda *a:read(*a)+b'lib/main.dart\n' if a[0]=='diff' else read(*a),BASE,NEW))
        for path in C.APPLE389_PARITY_FLOOR_PATHS:
            def tampered(*a):return read(*a)+b'\n' if a[0]=='show' and a[1]==NEW+':'+path else read(*a)
            self.assertFalse(C.is_exact_apple389_parity_floor(tampered,BASE,NEW),path)
    def test_reviewed_floor_plans_only_two_platforms_and_real_product_unchanged(self):
        policy=json.loads((ROOT/O.STANDING).read_bytes())['platforms']
        c={'origin_run':53264697251,'source':BASE,'tag':'v0.1.0-alpha.389','build':389,'release_id':507362893}
        def git(*a):return subprocess.check_output(['git','-C',str(ROOT),*a],text=True).strip()
        flags={p:True for p in P.PLATFORMS}
        self.assertEqual([x['platform'] for x in P.queued(c,policy,flags,git)],['IOS','MAC_OS'])
        self.assertEqual(P.queued({**c,'build':388},policy,flags,git),[])
        self.assertEqual([x['platform'] for x in P.queued(c,policy,{**flags,'IOS':False},git)],['MAC_OS'])
        self.assertFalse(P.standing_eligible('TV_OS',c,policy,flags,git))
        for route, platform in O.ROUTES.items():
            raw=(ROOT/O.POLICY).read_bytes(); row=O.policy(raw,route)
            self.assertEqual(O.projection(BASE,platform),row['product_projection_sha256'])
            self.assertEqual(subprocess.check_output(['git','-C',str(ROOT),'show',BASE+':'+O.POLICY]),raw)
            key={'ios':'IOS','macos':'MAC_OS'}[platform]
            rec_path=ROOT/('packaging/evidence/ordinary-apple-guided/alpha389-'+key.lower()+'-parity-floor.json')
            rec=json.loads(rec_path.read_bytes()); self.assertEqual(O.digest(rec_path.read_bytes()),policy[key]['product_parity']['receipt_sha256'])
            self.assertEqual(rec['verified_source_state']['macos_signed_bookmark_test_required'],platform=='macos')
            self.assertFalse(rec['signed_runtime_verified']);self.assertFalse(rec['app_review_authorized']);self.assertFalse(rec['distribution_authorized'])
        # Actual source admission still requires the queue-bound context (not an arbitrary caller).
        with self.assertRaises(ValueError):A.context({})
        self.assertEqual(P.dispatch_inputs('IOS',{**c,'platform':'IOS','marketing':'1.0','audience':'APP_STORE_ELIGIBLE'},NEW)['inputs']['origin_release_run_id'],'53264697251')
