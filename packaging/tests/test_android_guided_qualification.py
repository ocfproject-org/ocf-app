# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import tempfile
import unittest
from zipfile import ZipFile

ROOT=Path(__file__).resolve().parents[2]
SPEC=importlib.util.spec_from_file_location('guided_assets',ROOT/'packaging/check-guided-android-assets.py')
MOD=importlib.util.module_from_spec(SPEC);SPEC.loader.exec_module(MOD)

class GuidedPackageTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.assets=MOD.expected_assets(ROOT)

    def build(self,d,channel,marked,modified=None):
        path=Path(d)/'package.zip'
        prefix='base/assets/' if channel=='aab' else 'assets/'
        with ZipFile(path,'w') as z:
            for name,data in self.assets.items():
                if marked or name.startswith('flutter_assets/'):
                    z.writestr(prefix+name,b'wrong' if name==modified else data)
        return path

    def test_marked_apk_and_aab_require_exact_nine_assets(self):
        with tempfile.TemporaryDirectory() as d:
            for channel in ('apk','aab'):
                path=self.build(d,channel,True)
                self.assertEqual(MOD.verify(ROOT,path,channel,True),9)
                with self.assertRaisesRegex(ValueError,'Unexpected or missing'):
                    MOD.verify(ROOT,path,channel,False)

    def test_unmarked_has_only_six_illustrations_and_cannot_admit_detailed(self):
        with tempfile.TemporaryDirectory() as d:
            path=self.build(d,'apk',False)
            self.assertEqual(MOD.verify(ROOT,path,'apk',False),6)
            with self.assertRaisesRegex(ValueError,'Unexpected or missing'):
                MOD.verify(ROOT,path,'apk',True)

    def test_tampered_runtime_and_private_material_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            path=self.build(d,'apk',True,'stillwater-paths/index.html')
            with self.assertRaisesRegex(ValueError,'byte mismatch'):
                MOD.verify(ROOT,path,'apk',True)
            path=self.build(d,'apk',True)
            with ZipFile(path,'a') as z:z.writestr('assets/private.blend',b'not allowed')
            with self.assertRaisesRegex(ValueError,'Unexpected editable'):
                MOD.verify(ROOT,path,'apk',True)

    def test_marked_native_and_dart_agree_without_installer_permission(self):
        gradle=(ROOT/'android/app/build.gradle.kts').read_text()
        self.assertIn('check(mainGuidedVisuals == mainGuidedVisualsDart)',gradle)
        self.assertIn('!privateLabs && (storeUnsigned || previewUnsigned)',gradle)
        self.assertIn('check(!githubPreviewInstaller || (previewUnsigned && !storeUnsigned && !privateLabs))',gradle)
        preview=(ROOT/'packaging/build-android-eyes-open-preview.sh').read_text()
        self.assertIn('$manifest_channel != preview',preview)
        play=(ROOT/'packaging/rehearse-play-aab.sh').read_text()
        self.assertIn('--channel aab --marked',play)
        self.assertNotIn('-Pocf-github-preview-installer',play)

if __name__=='__main__':unittest.main()
