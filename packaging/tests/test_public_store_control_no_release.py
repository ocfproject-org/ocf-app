# SPDX-License-Identifier: Apache-2.0
import importlib.util,json,pathlib,subprocess,sys,unittest
ROOT=pathlib.Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/'packaging'))
spec=importlib.util.spec_from_file_location('control',ROOT/'packaging/sync-repository-changelog.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class PublicStoreControl(unittest.TestCase):
    def test_exact_dormant_control_and_reject_active_or_product_change(self):
        old='c6cc3e0135b320c51fc517aa805368953fdb840c';new='a'*40
        def read(*args):
            if args[0]=='diff':return ('\n'.join(sorted(m.PUBLIC_STORE_CONTROL_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            return (ROOT/path).read_bytes() if ref==new else subprocess.check_output(['git','-C',str(ROOT),'show',args[1]])
        self.assertTrue(m.is_exact_public_store_source_control(read,old,new))
        self.assertFalse(m.is_exact_public_store_source_control(lambda *a:read(*a)+b'lib/main.dart\n' if a[0]=='diff' else read(*a),old,new))
        def active(*a):
            if a[0]=='show' and a[1]==new+':packaging/apple/public-store-upload-policy.json':
                data=json.loads(read(*a));data['platforms']['IOS']['admitted']=True;return json.dumps(data).encode()
            return read(*a)
        self.assertFalse(m.is_exact_public_store_source_control(active,old,new))
if __name__=='__main__':unittest.main()
