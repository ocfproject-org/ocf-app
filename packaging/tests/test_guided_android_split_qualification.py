# SPDX-License-Identifier: Apache-2.0
import importlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
R=importlib.import_module('guided-android-split-qa-receipt')
S='a'*40

class SplitQualification(unittest.TestCase):
    def test_workflow_and_script_are_separately_held(self):
        wf=(ROOT/'.github/workflows/guided-android-split-qualification.yml').read_text()
        prior=(ROOT/'.github/workflows/guided-android-runtime-qualification.yml').read_text()
        sh=(ROOT/'packaging/guided-android-split-qa.sh').read_text()
        self.assertIn('ocf-guided-native-proof: android-splits:',wf)
        self.assertIn('ocf-guided-native-proof: android:',prior)
        self.assertNotIn('android-splits:',prior)
        self.assertIn('types: [edited]',wf)
        self.assertIn("needs.route.outputs.platform == 'android-splits'",wf)
        self.assertIn('max-parallel: 1',wf)
        self.assertIn("platform == 'android-splits' && '[\"play\",\"armv7\",\"arm64\",\"x64\"]'",wf)
        self.assertIn("platform == 'android-splits-play-arm64' && '[\"play\",\"arm64\"]'",wf)
        self.assertIn("platform == 'android-splits-play-only' && '[\"play\"]' || '[]'",wf)
        self.assertIn('QA_SPLIT_SELECTION: ${{ needs.route.outputs.platform }}',wf)
        self.assertIn('--expect-platform "$QA_SPLIT_SELECTION" --expect-split-mode "$MODE"',wf)
        self.assertIn('persist-credentials: false',wf);self.assertIn('contents: read',wf)
        self.assertIn('path: ${{ runner.temp }}/guided-observations',wf)
        self.assertIn('--play-splits --aab-sha256',wf)
        self.assertIn('if: always()',wf);self.assertIn('QA_JOB_STATUS: ${{ job.status }}',wf)
        for disallowed in ('workflow_dispatch:', 'pull_request_target:', 'secrets.', 'contents: write','id-token: write','gh release','--guided-release-control','--github-direct-signing-input'):
            self.assertNotIn(disallowed,wf+sh)
        self.assertIn('git archive "$source"',sh)
        self.assertIn('--expect-platform "$QA_SPLIT_SELECTION" --expect-split-mode "$mode"',sh)
        self.assertIn('android-splits-play-arm64:play|android-splits-play-arm64:arm64',sh)
        self.assertNotIn('android-splits-play-arm64:armv7',sh)
        self.assertNotIn('android-splits-play-arm64:x64',sh)
        self.assertIn('android-splits-play-only:play',sh)
        for extra in ('arm64','armv7','x64'):self.assertNotIn('android-splits-play-only:'+extra,sh)
        self.assertIn("'activation':'held'",sh)
        self.assertIn('--guided-qualification --include-armv7',sh)
        self.assertIn('--regular-locale-payload "$locale"',sh)
        self.assertIn('armv7-arm64-x64 --fetch --measured-regular',sh)
        self.assertIn('--guided-qualification --experimental-visual-sources',sh)
        self.assertIn('check-play-bundle-splits.sh',sh)

    def test_exact_package_receipts_and_negative_inventory(self):
        with tempfile.TemporaryDirectory() as temp:
            d=Path(temp);e=d/'e';p=d/'product';stage=d/'renderer';stage.mkdir();(stage/'SHA256SUMS.txt').write_text('fixture')
            config=p/'build/app/generated/BuildConfig.java';config.parent.mkdir(parents=True)
            locale=d/'locale/assets/locale-package';locale.mkdir(parents=True);raw=b'{"fixture":"only"}';(locale/'receipt.json').write_bytes(raw)
            import hashlib
            locale_sha=hashlib.sha256(raw).hexdigest()
            config.write_text('package org.ocfproject.ocf.preview;\nOCF_MAIN_GUIDED_VISUALS = true;\nOCF_MAIN_GUIDED_RELEASE_CANDIDATE = false;\nOCF_GUIDED_RELEASE_POLICY_SHA256 = "";\nOCF_REGULAR_LOCALE_RECEIPT_SHA256 = "'+locale_sha+'";\nOCF_REGULAR_LOCALE_CHANNEL = "play";\n')
            manifest=d/'manifest.xml'
            def m(extra='',code='990022'):
                manifest.write_text(f'<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="org.ocfproject.ocf" android:versionName="{R.VERSION}" android:versionCode="{code}"><uses-sdk android:minSdkVersion="24" android:targetSdkVersion="36"/>{extra}<application/></manifest>')
            bundle=d/'qa.aab'
            def make(change=''):
                with ZipFile(bundle,'w') as z:
                    for abi in R.ABIS['play']:
                        for lib in R.NATIVE:
                            if change=='missing' and abi=='armeabi-v7a' and lib=='libapp.so':continue
                            z.writestr('base/lib/'+abi+'/'+lib,b'fixture')
                    z.writestr('base/assets/flutter_assets/CHANGELOG.md',(ROOT/'CHANGELOG.md').read_bytes())
                    z.writestr('base/assets/flutter_assets/assets/locale-package/receipt.json',b'wrong' if change=='locale' else raw)
                    if change=='signed':z.writestr('META-INF/QA.SF',b'fixture')
            R.scope(S,'play',e);m();make()
            with patch.object(R.ASSETS,'verify'):
                R.package(S,'play',e,bundle,manifest,stage,d/'locale',p)
                receipt=json.loads((e/'package-receipt.json').read_bytes())
                self.assertEqual(len(receipt['native_libraries']),18)
                self.assertEqual(receipt['play_locale_receipt_sha256'],locale_sha)
                self.assertFalse(receipt['admitted']);self.assertFalse(receipt['direct_installer'])
                for change in ('missing','locale','signed'):
                    make(change)
                    with self.subTest(change=change),self.assertRaises(ValueError):R.package(S,'play',e,bundle,manifest,stage,d/'locale',p)
                make();m('<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>')
                with self.assertRaises(ValueError):R.package(S,'play',e,bundle,manifest,stage,d/'locale',p)
                m(code='990023')
                with self.assertRaises(ValueError):R.package(S,'play',e,bundle,manifest,stage,d/'locale',p)

    def test_split_matrix_and_bounded_synthetic_observations(self):
        with tempfile.TemporaryDirectory() as temp:
            d=Path(temp);e=d/'e';R.scope(S,'play',e);bundle=d/'qa.aab';bundle.write_bytes(b'fixture')
            h=R.digest(bundle);R.write(e/'package-receipt.json',{**R.base(S,'play'),'unsigned_package_verified':True,'unsigned_package_sha256':h})
            log=d/'log';cases=[f'Checking api{sdk}-{abi}' for sdk in (24,36) for abi in R.ABIS['play']]
            tail=['Expected rejection: API 23 with ABI arm64-v8a.','Expected rejection: API 23 with ABI armeabi-v7a.','Synthetic API 24 and 36 split sets passed for all three ABIs; API 23 correctly rejected. No install, Play delivery, or release key tested.']
            log.write_text('\n'.join(cases+tail)+'\n');R.splits(S,'play',e,bundle,log)
            log.write_text('\n'.join(cases[:-1]+tail)+'\n')
            with self.assertRaises(ValueError):R.splits(S,'play',e,bundle,log)
            R.write(e/'play-split-install-receipt.json',{'unsigned_aab_sha256':h,'installed_split_bytes_verified':True,'package':'org.ocfproject.ocf','abi':'x86_64','signer_sha256':'c'*64,'installed_split_sha256':['a'*64,'b'*64]})
            R.write(e/'play-split-version-receipt.json',{'unsigned_aab_sha256':h,'signer_sha256':'c'*64,'verified_before_install':True,'split_count':2,'rows':[{'apk_sha256':'a'*64,'verified':True},{'apk_sha256':'b'*64,'verified':True}]})
            (e/'play-runtime-receipt.txt').write_text('Actual installed disposable API35 x64 Android Play-shaped synthetic split set. Native WebView phase pixel delta 2.0. Self-paced visual phase binding and synthetic three-lane shared audio clock tested; fixture only.')
            (e/'never-upload.aab').write_bytes(b'fixture');(e/'never-upload.p12').write_bytes(b'fixture')
            out=d/'out';R.collect(S,'play',e,'success',out)
            r=json.loads((out/'qualification-summary.json').read_bytes())
            self.assertTrue(r['synthetic_installed_runtime_verified']);self.assertFalse(r['publication_authorized'])
            self.assertTrue((out/'play-split-version-receipt.json').is_file())
            v=json.loads((e/'play-split-version-receipt.json').read_bytes());v['rows'][1]['apk_sha256']='d'*64
            R.write(e/'play-split-version-receipt.json',v)
            with self.assertRaises(ValueError):R.collect(S,'play',e,'success',d/'mismatch')
            v['rows'][1]['apk_sha256']='b'*64;R.write(e/'play-split-version-receipt.json',v)
            self.assertFalse((out/'never-upload.aab').exists());self.assertFalse((out/'never-upload.p12').exists())
            (e/'play-runtime-receipt.txt').unlink()
            failure=d/'failure';R.collect(S,'play',e,'failure',failure)
            r=json.loads((failure/'qualification-summary.json').read_bytes())
            self.assertFalse(r['synthetic_installed_runtime_verified']);self.assertTrue(r['synthetic_static_splits_verified'])
            with self.assertRaises(ValueError):R.collect(S,'play',e,'success',d/'invalid-success')
            (e/'failure-screen.png').write_bytes(b'wrong')
            with self.assertRaises(ValueError):R.collect(S,'play',e,'failure',d/'oversize')
            self.assertTrue((d/'oversize/qualification-summary.json').exists())

if __name__=='__main__':unittest.main()
