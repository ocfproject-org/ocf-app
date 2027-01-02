# SPDX-License-Identifier: Apache-2.0
"""Strict bridge stage receipt checks using a deliberately synthetic fixture."""
import importlib.util,json,subprocess,tempfile,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
S=importlib.util.spec_from_file_location('desktop_stage',ROOT/'packaging/audio-sources/stage-desktop-sources.py');m=importlib.util.module_from_spec(S);S.loader.exec_module(m)
class Stage(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.root=Path(self.tmp.name);self.prepared=self.root/'prepared';self.prepared.mkdir();self.bundle=self.root/'bundle';(self.bundle/'lib').mkdir(parents=True);(self.bundle/'data').mkdir()
        self.binary=self.prepared/m.LIB['linux-x64'];self.binary.write_bytes(b'synthetic binary not actual SDK');self.notice=self.prepared/'notices';(self.notice/'vcpkg').mkdir(parents=True);(self.notice/'mega-sdk-license.txt').write_text('synthetic notice');(self.notice/'vcpkg'/'dependency.txt').write_text('synthetic dependency notice')
        source=subprocess.check_output(['git','-C',str(ROOT),'rev-parse','HEAD'],text=True).strip();inputs={f.relative_to(ROOT).as_posix():m.digest(f) for f in sorted((ROOT/'native/audio_sources').iterdir()) if f.is_file() and f.suffix in ('.h','.cpp','.txt')};self.receipt={'schema':1,'provider':'mega','app_source':source,'source_files':inputs,**m.PINS,'target':'linux-x64','library':self.binary.name,'sha256':m.digest(self.binary),'notices':{f.relative_to(self.notice).as_posix():m.digest(f) for f in self.notice.rglob('*') if f.is_file()}};self.write()
    def tearDown(self):self.tmp.cleanup()
    def write(self):(self.prepared/'bridge-receipt.json').write_text(json.dumps(self.receipt))
    def test_exact_bytes_stage(self):m.stage(self.prepared,'linux-x64',self.bundle);self.assertEqual(m.digest(self.bundle/'lib'/self.binary.name),self.receipt['sha256']);self.assertTrue((self.bundle/'data/ocf_audio_sources_notices/bridge-receipt.json').is_file())
    def test_changed_library_fails(self):self.binary.write_bytes(b'changed');self.assertRaises(ValueError,m.verify,self.prepared,'linux-x64')
    def test_other_source_or_extra_file_fails(self):self.receipt['app_source']='0'*40;self.write();self.assertRaises(ValueError,m.verify,self.prepared,'linux-x64');self.receipt['app_source']=subprocess.check_output(['git','-C',str(ROOT),'rev-parse','HEAD'],text=True).strip();self.write();(self.prepared/'unexpected').write_text('x');self.assertRaises(ValueError,m.verify,self.prepared,'linux-x64')
if __name__=='__main__':unittest.main()
