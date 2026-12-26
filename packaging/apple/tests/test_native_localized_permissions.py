import importlib.util
from pathlib import Path
import plistlib
import tempfile
import unittest
P=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('native_permission',P/'verify-native-localized-permissions.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class NativePermissionTests(unittest.TestCase):
    def fixture(self,root,platform):
        (root/'packaging').mkdir();(root/'packaging/regular-locale-payload.py').write_text('LOCALES=("es", "pt-BR", "fr", "zh-Hans")\n')
        app=root/'app';resources=app if platform=='ios' else app/'Contents/Resources';source=root/platform/'Runner'
        for lang in ('en','es','pt-BR','fr','zh-Hans'):
            for directory in (source,resources):
                p=directory/(lang+'.lproj')/'InfoPlist.strings';p.parent.mkdir(parents=True);p.write_bytes(plistlib.dumps({'NSMicrophoneUsageDescription':lang}))
        return app,resources
    @staticmethod
    def read(p):
        if not p.is_file():raise ValueError('Missing file')
        return plistlib.loads(p.read_bytes())
    def test_actual_current_five_locales_source_pins(self):
        self.assertEqual(m.source_locales(P.parents[1])[0],'en'); self.assertTrue({'en','es','pt-BR','fr','zh-Hans'}<=set(m.source_locales(P.parents[1])))
    def test_ios_and_mac_semantic_exact_fifth_language(self):
        for platform in ('ios','macos'):
            with tempfile.TemporaryDirectory() as d:
                root=Path(d);app,resource=self.fixture(root,platform);m.verify(root,app,platform,self.read)
                p=resource/'zh-Hans.lproj/InfoPlist.strings';p.write_bytes(plistlib.dumps({'NSMicrophoneUsageDescription':'wrong'}))
                with self.assertRaises(ValueError):m.verify(root,app,platform,self.read)
                p.unlink()
                with self.assertRaises(ValueError):m.verify(root,app,platform,self.read)
    def test_source_admission_changes_dynamic_not_hardcode(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);app,res=self.fixture(root,'ios');(root/'packaging/regular-locale-payload.py').write_text('LOCALES=("es", "de")\n')
            self.assertEqual(m.source_locales(root),('en','es','de'))
            with self.assertRaises(ValueError):m.verify(root,app,'ios',self.read)
if __name__=='__main__':unittest.main()
