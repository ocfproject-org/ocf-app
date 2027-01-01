# SPDX-License-Identifier: Apache-2.0
import importlib.util,json,pathlib,plistlib,subprocess,sys,tempfile,unittest
ROOT=pathlib.Path(__file__).resolve().parents[2];sys.path.insert(0,str(ROOT/'packaging'))
spec=importlib.util.spec_from_file_location('control',ROOT/'packaging/sync-repository-changelog.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class PublicStoreControl(unittest.TestCase):
    def test_exact_dormant_control_and_reject_active_or_product_change(self):
        old='c6cc3e0135b320c51fc517aa805368953fdb840c';new='a'*40
        def read(*args):
            if args[0]=='diff':return ('\n'.join(sorted(m.PUBLIC_STORE_CONTROL_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            return subprocess.check_output(['git','-C',str(ROOT),'show','3396537b73d29ed5ca316f9b4a8455abf7d85d9a:'+path if ref==new else args[1]])
        self.assertTrue(m.is_exact_public_store_source_control(read,old,new))
        self.assertFalse(m.is_exact_public_store_source_control(lambda *a:read(*a)+b'lib/main.dart\n' if a[0]=='diff' else read(*a),old,new))
        def active(*a):
            if a[0]=='show' and a[1]==new+':packaging/apple/public-store-upload-policy.json':
                data=json.loads(read(*a));data['platforms']['IOS']['admitted']=True;return json.dumps(data).encode()
            return read(*a)
        self.assertFalse(m.is_exact_public_store_source_control(active,old,new))
    def test_exact_frozen_prepare_fix(self):
        old='3396537b73d29ed5ca316f9b4a8455abf7d85d9a';new='b'*40
        def read(*args):
            if args[0]=='diff':return ('\n'.join(sorted(m.PUBLIC_STORE_FROZEN_PREPARE_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            return subprocess.check_output(['git','-C',str(ROOT),'show','f5b74a47d9136634ce37573781a494f11aa7258d:'+path if ref==new else args[1]])
        self.assertTrue(m.is_exact_public_store_frozen_prepare_fix(read,old,new))
        self.assertFalse(m.is_exact_public_store_frozen_prepare_fix(lambda *a:read(*a)+b'lib/main.dart\n' if a[0]=='diff' else read(*a),old,new))
        def altered(*a):
            data=read(*a)
            return data+b'\n# bypass\n' if a[0]=='show' and a[1]==new+':.github/workflows/apple-testflight.yml' else data
        self.assertFalse(m.is_exact_public_store_frozen_prepare_fix(altered,old,new))
        for path in m.PUBLIC_STORE_FROZEN_PREPARE_PATHS:
            if path.endswith(('.sh','.yml')):
                self.assertNotIn('--native-marketing-version 1.0',(ROOT/path).read_text())
        self.assertIn('--build-name "$MARKETING_VERSION"',(ROOT/'.github/workflows/apple-autonomous-unsigned-rehearsal.yml').read_text())
        self.assertIn('--build-name "$OCF_APPLE_VERSION"',(ROOT/'packaging/apple/signing.sh').read_text())
        self.assertIn('--build-name "$marketing"',(ROOT/'packaging/apple/mac-app-store-native-rehearsal-v2.sh').read_text())
        self.assertIn('--build-name "$OCF_APPLE_VERSION"',(ROOT/'packaging/apple/mac-app-store-signing-core-v2.sh').read_text())
    def test_exact_marketing_control_no_release(self):
        old='f5b74a47d9136634ce37573781a494f11aa7258d';new='c'*40
        def read(*args):
            if args[0]=='diff':return ('\n'.join(sorted(m.PUBLIC_STORE_EXACT_MARKETING_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            return subprocess.check_output(['git','-C',str(ROOT),'show','140181ea92646c68be09ae7e5a1db38ce5c944f8:'+path if ref==new else args[1]])
        self.assertTrue(m.is_exact_public_store_marketing_fix(read,old,new))
        self.assertFalse(m.is_exact_public_store_marketing_fix(lambda *a:read(*a)+b'lib/main.dart\n' if a[0]=='diff' else read(*a),old,new))
        for path in m.PUBLIC_STORE_EXACT_MARKETING_PATHS:
            if path.endswith(('.sh','.yml')):self.assertEqual((ROOT/path).read_text().count('public-store-native-marketing.py'),1)
    def test_exact_direct_store_control_no_release(self):
        old='140181ea92646c68be09ae7e5a1db38ce5c944f8';new='d'*40
        def read(*args):
            if args[0]=='diff':return ('\n'.join(sorted(m.PUBLIC_STORE_DIRECT_DELIVERY_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            return subprocess.check_output(['git','-C',str(ROOT),'show','cd79adfe0053270583c212a7db2b1e010875e512:'+path if ref==new else args[1]])
        self.assertTrue(m.is_exact_public_store_direct_delivery(read,old,new))
        self.assertFalse(m.is_exact_public_store_direct_delivery(lambda *a:read(*a)+b'lib/main.dart\n' if a[0]=='diff' else read(*a),old,new))
        def tamper(*a):
            raw=read(*a)
            return raw+b'\n' if a[0]=='show' and a[1]==new+':packaging/apple/public-store-upload-policy.json' else raw
        self.assertFalse(m.is_exact_public_store_direct_delivery(tamper,old,new))
    def test_exact_standing_store_control_no_product_release(self):
        old='cd79adfe0053270583c212a7db2b1e010875e512';new='e'*40
        def read(*args):
            if args[0]=='diff':return ('\n'.join(sorted(m.PUBLIC_STORE_STANDING_DELIVERY_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            return subprocess.check_output(['git','-C',str(ROOT),'show','e407d7eba1915b2fa2e20938e79f6a53516218b5:'+path if ref==new else args[1]])
        self.assertTrue(m.is_exact_public_store_standing_delivery(read,old,new))
        self.assertFalse(m.is_exact_public_store_standing_delivery(lambda *a:read(*a)+b'lib/main.dart\n' if a[0]=='diff' else read(*a),old,new))
        def tamper(*a):
            v=read(*a)
            return v+b'\n' if a[0]=='show' and a[1]==new+':.github/workflows/apple-store-delivery-queue.yml' else v
        self.assertFalse(m.is_exact_public_store_standing_delivery(tamper,old,new))
    def test_exact_queue_origin_control_no_product_release(self):
        old='3bf1f0387c89dd0f5d0566d0ca9d144892f4a95c';new='f'*40
        note='release-notes/fragments/fix-apple-queue-publication-parity.txt'
        history=subprocess.check_output(['git','-C',str(ROOT),'log','--ancestry-path','--reverse','--format=%H',old+'..HEAD'],text=True).splitlines()
        introduction=next((ref for ref in history if subprocess.run(['git','-C',str(ROOT),'cat-file','-e',ref+':'+note],stderr=subprocess.DEVNULL).returncode==0),None)
        def read(*args):
            if args[0]=='diff':return ('\n'.join(sorted(m.PUBLIC_STORE_QUEUE_ORIGIN_FIX_PATHS))+'\n').encode()
            ref,path=args[1].split(':',1)
            if ref!=new:return subprocess.check_output(['git','-C',str(ROOT),'show',args[1]])
            if introduction:return subprocess.check_output(['git','-C',str(ROOT),'show',introduction+':'+path])
            return (ROOT/path).read_bytes()
        self.assertTrue(m.is_exact_public_store_queue_origin_fix(read,old,new))
        self.assertTrue(m.is_no_release(read,old,new))
        self.assertFalse(m.is_exact_public_store_queue_origin_fix(read,'a'*40,new))
        self.assertFalse(m.is_exact_public_store_queue_origin_fix(lambda *a:read(*a)+b'lib/main.dart\n' if a[0]=='diff' else read(*a),old,new))
        def tamper(*a):
            raw=read(*a)
            if a[0]=='show' and a[1]==new+':packaging/apple/public-store-delivery-standing-policy.json':return raw+b'\n'
            return raw
        self.assertFalse(m.is_exact_public_store_queue_origin_fix(tamper,old,new))
    def test_actual_frozen_apple_plists_only_marketing_changes(self):
        h='548f10a2c9c5435357e1c8f3b89cc8282fb9c1e2';spec=importlib.util.spec_from_file_location('stamp',ROOT/'packaging/apple/public-store-native-marketing.py'); q=importlib.util.module_from_spec(spec);spec.loader.exec_module(q)
        with tempfile.TemporaryDirectory() as td:
            root=pathlib.Path(td)
            for platform in ('ios','macos'):
                rel=platform+'/Runner/Info.plist';p=root/rel;p.parent.mkdir(parents=True)
                data=subprocess.check_output(['git','-C',str(ROOT),'show',h+':'+rel]);p.write_bytes(data)
                before=plistlib.loads(data);q.stamp(root,platform);after=plistlib.loads(p.read_bytes())
                self.assertEqual(after,{**before,'CFBundleShortVersionString':'1.0'})
                self.assertEqual(after['CFBundleVersion'],before['CFBundleVersion'])
                with self.assertRaises(ValueError):q.stamp(root,platform)
            (root/'.git').mkdir()
            with self.assertRaises(ValueError):q.stamp(root,'ios')
if __name__=='__main__':unittest.main()
