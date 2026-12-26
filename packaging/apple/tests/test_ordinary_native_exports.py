import importlib.util
from pathlib import Path
import tempfile
import shutil
import unittest
ROOT=Path(__file__).resolve().parents[3]
spec=importlib.util.spec_from_file_location('exports',ROOT/'packaging/apple/verify-ordinary-native-exports.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class OrdinaryExportsTests(unittest.TestCase):
    def setUp(self):self.required=m.ordinary_contract(ROOT)
    def nm(self,symbols):return '\n'.join('0000000000000000 T _'+n for n in symbols)+'\n'
    def test_all_exact_ordinary_source_ffi_required_and_labs_absent(self):
        self.assertGreater(len(self.required),14);self.assertEqual(m.verify(ROOT,self.nm(self.required)),len(self.required))
        self.assertFalse(self.required & m.LABS);self.assertFalse(self.required & m.ANDROID)
    def test_wrong_missing_ordinary_still_fails(self):
        for name in ('ocf_record_finish','ocf_export_cancel_request','ocf_engine_free'):
            self.assertIn(name,self.required)
            with self.assertRaisesRegex(ValueError,name):m.verify(ROOT,self.nm(self.required-{name}))
    def test_wrong_labs_or_android_link_fails(self):
        for name in ('ocf_labs_visual_enable','ocf_labs_visual_read','ocf_labs_analysis_enable','ocf_android_shared_engine'):
            with self.assertRaisesRegex(ValueError,name):m.verify(ROOT,self.nm(self.required|{name}))
    def test_changed_source_requires_review(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)
            for name in ('native','lib','packaging'):(p/name).mkdir()
            files=['native/CMakeLists.txt','packaging/build-apple-audio.sh','lib/engine.dart','lib/main.dart','lib/labs_projectm_session.dart','lib/labs_measured_stereo.dart']
            for name in files:shutil.copyfile(ROOT/name,p/name)
            for header in (ROOT/'native').glob('*.h'):shutil.copyfile(header,p/'native'/header.name)
            f=p/'packaging/build-apple-audio.sh';f.write_text(f.read_text()+'\n-DOCF_LABS_VISUAL_AUDIO=ON\n')
            with self.assertRaisesRegex(ValueError,'Labs native build contract changed'):m.ordinary_contract(p)
if __name__=='__main__':unittest.main()
