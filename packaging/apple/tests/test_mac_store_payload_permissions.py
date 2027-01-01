import importlib.util
import os
from pathlib import Path
import plistlib
import stat
import tempfile
import unittest
from unittest import mock

P=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('payload',P/'mac-store-payload-permissions.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)

class Modes(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root=Path(self.temp.name).resolve()
    def test_permission_normalization_is_local_and_preserves_executable(self):
        private=self.root/'ocf-mac-app-store';private.mkdir(mode=0o700)
        work=private/'public-product';work.mkdir(mode=0o700)
        file=work/'data';file.write_bytes(b'x');file.chmod(0o600)
        exe=work/'exe';exe.write_bytes(b'x');exe.chmod(0o700)
        outside=self.root/'private';outside.write_bytes(b'secret');outside.chmod(0o600)
        (work/'link').symlink_to(outside)
        with mock.patch.dict(os.environ,{'RUNNER_TEMP':str(self.root)}):
            self.assertEqual(m.normalize_source(work,private),3)
            self.assertEqual(stat.S_IMODE(file.stat().st_mode),0o644)
            self.assertEqual(stat.S_IMODE(exe.stat().st_mode),0o755)
            self.assertEqual(stat.S_IMODE(private.stat().st_mode),0o700)
            self.assertEqual(stat.S_IMODE(outside.stat().st_mode),0o600)
            with self.assertRaises(ValueError):m.normalize_source(self.root,private)
            os.link(outside,work/'hardlink')
            with self.assertRaises(ValueError):m.normalize_source(work,private)
            self.assertEqual(stat.S_IMODE(outside.stat().st_mode),0o600)
    def app(self):
        expanded=self.root/'expanded';component=expanded/'component.pkg';payload=component/'Payload'
        app=payload/'OCF.app';contents=app/'Contents';contents.mkdir(parents=True)
        for p in [expanded,component,payload,app,contents]:p.chmod(0o755)
        info=contents/'Info.plist';info.write_bytes(plistlib.dumps({'LSApplicationCategoryType':m.CATEGORY}));info.chmod(0o644)
        sig=contents/'_CodeSignature';sig.mkdir(mode=0o755)
        cr=sig/'CodeResources';cr.write_bytes(b'synthetic fixture, not a signature');cr.chmod(0o644)
        (component/'Bom').write_bytes(b'fixture')
        return app,expanded,cr
    def test_category_signature_file_and_traversal(self):
        app,expanded,cr=self.app()
        self.assertIn('Contents/_CodeSignature/CodeResources',m.verify_app(app))
        cr.chmod(0o600)
        with self.assertRaises(ValueError):m.verify_app(app)
        cr.chmod(0o644);cr.parent.chmod(0o700)
        with self.assertRaises(ValueError):m.verify_app(app)
        cr.parent.chmod(0o755)
        (app/'Contents/Info.plist').write_bytes(plistlib.dumps({'LSApplicationCategoryType':'public.app-category.medical'}))
        with self.assertRaises(ValueError):m.verify_app(app)
    def test_external_symlink_fails(self):
        app,expanded,cr=self.app()
        outside=self.root/'external';outside.write_bytes(b'x')
        (app/'Contents/external').symlink_to(outside)
        with self.assertRaises(ValueError):m.verify_app(app)
    def test_bom_checks_each_mode_and_numeric_ownership(self):
        app,expanded,cr=self.app()
        manifest=m.verify_app(app)
        rows=['.\t0\t0\t0']
        for rel,(kind,bits) in manifest.items():
            name='./OCF.app' if rel=='.' else './OCF.app/'+rel
            rows.append(f'{name}\t{kind|bits:o}\t0\t0')
        raw='\n'.join(rows).encode()
        def run(args,**kw):
            self.assertEqual(args[:3],['/usr/bin/lsbom','-p','fmug'])
            return mock.Mock(stdout=raw)
        receipt=m.verify_bom(app,expanded,run)
        self.assertEqual(receipt['root_owned_entries'],len(manifest))
        self.assertTrue(receipt['ordinary_user_readable'])
        for bad in (raw.replace(b'100644',b'100600'),raw.replace(b'100644',b'0'),raw.replace(b'\t0\t0',b'\troot\t0'),raw+b'\n./elsewhere\t100644\t0\t0',raw+b'\n.\t0\t0\t0',b'\n'.join(raw.splitlines()[:-1]),b'\n'.join(raw.splitlines()[1:])):
            with self.assertRaises(ValueError):m.verify_bom(app,expanded,lambda *_args,**_kw:mock.Mock(stdout=bad))
    def test_fresh_source_category_and_before_signing_masks(self):
        info=plistlib.loads((P.parents[1]/'macos/Runner/Info.plist').read_bytes())
        self.assertEqual(info['LSApplicationCategoryType'],m.CATEGORY)
        old=(P/'mac-app-store-signing-core.sh').read_text()
        new=(P/'mac-app-store-signing-core-v2.sh').read_text()
        self.assertIn('source packaging/apple/mac-app-store-signing-core.sh',new)
        self.assertIn('umask 077',old)
        self.assertIn('umask 022\n    git archive',new)
        self.assertLess(new.rindex('normalize-source'),new.index('xcodebuild -workspace'))
        self.assertLess(new.index('verify-app'),new.index('productbuild --component'))
        self.assertLess(new.index('verify-bom'),new.index('codesign --verify --deep --strict "$packaged"'))
        self.assertIn('stage-localized-release-notes.py',new)
        rehearsal=(P/'mac-app-store-native-rehearsal-v2.sh').read_text()
        workflow=(P.parents[1]/'.github/workflows/apple-mac-app-store-native-rehearsal-v2.yml').read_text()
        self.assertIn('--build-name "$marketing"', rehearsal)
        self.assertIn('OCF_APP_VERSION=0.1.0-alpha.$number', rehearsal)
        self.assertIn("options: ['0.1.0', '1.0']", workflow)
        self.assertIn('MAC_STORE_NATIVE_UNSIGNED_PACKAGE_V2_PASS $SOURCE $BUILD $RUNNER_LABEL 1.0', workflow)

if __name__=='__main__':unittest.main()
