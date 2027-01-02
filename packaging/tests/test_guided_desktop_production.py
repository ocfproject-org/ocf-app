# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
import os
import runpy
import sys
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SPEC=importlib.util.spec_from_file_location('guided_desktop_production',
    Path(__file__).resolve().parents[1]/'guided-desktop-production.py')
M=importlib.util.module_from_spec(SPEC);SPEC.loader.exec_module(M)
ROOT=Path(__file__).resolve().parents[2]
SOURCE='a'*40
H='b'*64

def record(channel):
    platform,roles=M.CHANNELS[channel]
    r={'schema':1,'kind':'ocf-desktop-guided-protected-production','distribution_authorized':True,
       'source':SOURCE,'channel':channel,'platform':platform,'version':'0.1.0-alpha.355','build':'355',
       'locale_receipt_sha256':H,'frozen_changelog_sha256':H,'staged_source_manifest_sha256':H,
       'evidence':{k:H for k in M.EVIDENCE},'runtime_files':M.base_files(ROOT),
       'artifacts':{k:H for k in roles},'sdk':None}
    if platform=='windows':
        r['sdk']={'package':'Microsoft.Web.WebView2','version':M.WEBVIEW2_VERSION,
                  'archive_sha256':M.WEBVIEW2_SHA256,'signature_receipt_sha256':H}
        for k in ('notices/webview2/LICENSE.webview2.txt','notices/webview2/source-receipt.json'):
            r['runtime_files'][k]=H
    return r

class ProductionHeld(unittest.TestCase):
    def test_complete_synthetic_receipt_cannot_admit_any_product(self):
        self.assertIsNone(M.PROTECTED_RELEASE_PUBLIC_KEY_PEM)
        self.assertEqual(M.PROTECTED_OPENSSL_SHA256,{})
        self.assertIsNone(M.REVIEWED_WINDOWS_SDK_SIGNATURE_RECEIPT_SHA256)
        with tempfile.TemporaryDirectory() as tmp:
            d=Path(tmp);p=d/'receipt';sig=d/'sig';sig.write_bytes(b'not a real signature')
            for channel in M.CHANNELS:
                r=record(channel);p.write_bytes(M.canonical(r))
                self.assertEqual(M.validate_schema(r,channel,SOURCE,'0.1.0-alpha.355','355'),M.CHANNELS[channel][0])
                with self.assertRaisesRegex(ValueError,'no protected release controller'):
                    M.authorize(ROOT,channel,SOURCE,'0.1.0-alpha.355','355',p,sig,None)

    def test_two_stage_contract_has_no_circular_final_hash_and_never_admits_on_its_own(self):
        for channel in M.CHANNELS:
            r=record(channel);r['kind']='ocf-desktop-guided-build-review';r['distribution_authorized']=False;r.pop('artifacts');r['evidence']={k:H for k in M.BUILD_EVIDENCE}
            self.assertEqual(M.validate_build_review(r,channel,SOURCE,'0.1.0-alpha.355','355'),M.CHANNELS[channel][0])
            with self.assertRaises(ValueError):M.validate_schema(r,channel,SOURCE,'0.1.0-alpha.355','355')
            with tempfile.TemporaryDirectory() as tmp:
                files={role:Path(tmp)/role for role in M.CHANNELS[channel][1]}
                for role,path in files.items():path.write_bytes(role.encode())
                final={'schema':1,'kind':'ocf-desktop-guided-delivery-review','distribution_authorized':True,'build_review_sha256':M.digest(M.canonical(r)),'evidence':{k:H for k in M.FINAL_EVIDENCE},'artifacts':{role:M.hash_file(path) for role,path in files.items()}}
                self.assertEqual(M.validate_delivery_review(final,r,files),M.digest(M.canonical(final)))
                for key in M.FINAL_EVIDENCE:
                    bad=json.loads(json.dumps(final));bad['evidence'].pop(key)
                    with self.assertRaises(ValueError):M.validate_delivery_review(bad,r,files)
                bad=json.loads(json.dumps(final));bad['build_review_sha256']='c'*64
                with self.assertRaises(ValueError):M.validate_delivery_review(bad,r,files)
                next(iter(files.values())).write_bytes(b'changed after testing')
                with self.assertRaises(ValueError):M.validate_delivery_review(final,r,files)
            bad=json.loads(json.dumps(r));bad['distribution_authorized']=True
            with self.assertRaises(ValueError):M.validate_build_review(bad,channel,SOURCE,'0.1.0-alpha.355','355')

    def test_candidate_stage_has_exact_real_assets_but_no_production_authority(self):
        r=record('github-linux-deb');r['kind']='ocf-desktop-guided-build-review';r['distribution_authorized']=False;r.pop('artifacts');r['evidence']={k:H for k in M.BUILD_EVIDENCE}
        with tempfile.TemporaryDirectory() as tmp:
            stage=Path(tmp)/'candidate';h=M.stage_reviewed_candidate(ROOT,r,stage)
            raw=(stage/'admission-summary.json').read_bytes();summary=json.loads(raw)
            self.assertEqual(h,M.digest(raw));self.assertFalse(summary['distribution_authorized']);self.assertEqual(summary['kind'],'ocf-guided-candidate-bundle')
            self.assertEqual((stage/'protocol.js').read_bytes(),M.production_bridge((ROOT/'native/guided_desktop/protocol.js').read_bytes()))
            self.assertEqual(M.stage_reviewed_candidate(ROOT,r,stage),h)
            bundle=Path(tmp)/'bundle';folder=bundle/'data/ocf_guided';folder.mkdir(parents=True)
            for scene,name in M.SCENES.items():
                (folder/name).write_bytes((ROOT/'android/app/src/stillwater/assets'/scene/'index.html').read_bytes())
            for name in r['runtime_files']:
                if name.startswith('notices/'):
                    out=folder/name;out.parent.mkdir(parents=True,exist_ok=True);out.write_bytes((ROOT/'docs/third-party'/name.removeprefix('notices/')).read_bytes())
            for name in ('protocol.js','admission-summary.json'):(folder/name).write_bytes((stage/name).read_bytes())
            (bundle/'ocf_preview').write_bytes(b'org.ocfproject.ocf/desktop-guided-native')
            M.verify_candidate_bundle(bundle,r)
            with self.assertRaises(ValueError):M.verify_bundle(bundle,record('github-linux-deb'),H)
            (folder/'protocol.js').write_bytes(b'changed')
            with self.assertRaises(ValueError):M.verify_candidate_bundle(bundle,r)
            with self.assertRaises(ValueError):M.validate_schema(r,'github-linux-deb',SOURCE,'0.1.0-alpha.355','355')
            bad=json.loads(json.dumps(r));bad['runtime_files']['protocol.js']='c'*64
            with self.assertRaises(ValueError):M.stage_reviewed_candidate(ROOT,bad,Path(tmp)/'wrong')
            (stage/'protocol.js').write_bytes(b'changed')
            with self.assertRaises(ValueError):M.stage_reviewed_candidate(ROOT,r,stage)

    def test_candidate_prebuild_binds_exact_staged_source_and_never_authorizes_delivery(self):
        r=record('github-linux-deb');r['kind']='ocf-desktop-guided-build-review';r['distribution_authorized']=False;r.pop('artifacts');r['evidence']={k:H for k in M.BUILD_EVIDENCE}
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)/'source';root.mkdir();(root/'assets/locale-package').mkdir(parents=True)
            (root/'CHANGELOG.md').write_bytes(b'reviewed frozen history')
            (root/'assets/locale-package/receipt.json').write_bytes(b'locale evidence')
            r['locale_receipt_sha256']=M.hash_file(root/'assets/locale-package/receipt.json');r['frozen_changelog_sha256']=M.hash_file(root/'CHANGELOG.md');r['staged_source_manifest_sha256']=M.digest(M.source_manifest(root))
            path=Path(tmp)/'build-review.json';path.write_bytes(M.canonical(r))
            with patch.dict(os.environ,{'OCF_DESKTOP_LOCALE_PAYLOAD':'1','OCF_FROZEN_CHANGELOG_SHA256':r['frozen_changelog_sha256']}):
                self.assertEqual(M.read_candidate_review(root,r['channel'],SOURCE,r['version'],r['build'],path,prebuild=True),r)
                self.assertEqual(M.read_candidate_review(root,r['channel'],SOURCE,r['version'],r['build'],path,prebuild=False),r)
                (root/'CHANGELOG.md').write_bytes(b'changed')
                with self.assertRaises(ValueError):M.read_candidate_review(root,r['channel'],SOURCE,r['version'],r['build'],path,prebuild=False)

    def test_exact_scope_and_complete_independent_evidence(self):
        r=record('github-windows-preview')
        for key in M.EVIDENCE:
            copy=json.loads(json.dumps(r));copy['evidence'].pop(key)
            with self.assertRaises(ValueError):
                M.validate_schema(copy,'github-windows-preview',SOURCE,'0.1.0-alpha.355','355')
        for source,version,build in [('c'*40,'0.1.0-alpha.355','355'),(SOURCE,'0.1.0-alpha.356','355'),(SOURCE,'0.1.0-alpha.355','356')]:
            with self.assertRaises(ValueError):
                M.validate_schema(r,'github-windows-preview',source,version,build)
        with self.assertRaises(ValueError):
            M.validate_schema(r,'github-linux-deb',SOURCE,'0.1.0-alpha.355','355')
        r['sdk']['archive_sha256']='c'*64
        with self.assertRaises(ValueError):
            M.validate_schema(r,'github-windows-preview',SOURCE,'0.1.0-alpha.355','355')

    def test_proof_bridge_removed_without_changing_original_assets(self):
        proof=(ROOT/'native/guided_desktop/protocol.js').read_bytes()
        production=M.production_bridge(proof)
        self.assertIn(b'proofOfflineStart',proof)
        self.assertNotIn(b'proofOffline',production)
        self.assertNotIn(b'offlineProof',production)
        self.assertNotIn(b'proof-denied',production)
        self.assertIn(b'function ready()',production)
        with self.assertRaises(ValueError):
            M.production_bridge(proof.replace(M.PROOF_DECL,b''))
        self.assertEqual(M.base_files(ROOT)['protocol.js'],M.digest(production))

    def test_fresh_signed_inventory_exact_and_post_prebuild_drift(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);(root/'a').write_bytes(b'source')
            expected=M.digest(M.source_manifest(root))
            M.verify_source_manifest(root,expected,True)
            (root/'build').mkdir();(root/'build'/'generated').write_bytes(b'generated')
            M.verify_source_manifest(root,expected,False)
            (root/'a').write_bytes(b'tampered')
            with self.assertRaises(ValueError):M.verify_source_manifest(root,expected,False)
            with self.assertRaises(ValueError):M.verify_source_manifest(root,expected,True)

    def test_ordinary_artifact_verifier_rejects_held_candidate_payload(self):
        with patch.object(sys,'path',[str(ROOT/'packaging'),*sys.path]):
            verifier=runpy.run_path(str(ROOT/'packaging/verify-release-candidate.py'))
        reject=verifier['reject_held_guided_members']
        reject(['data/flutter_assets/CHANGELOG.md','ocf_preview.exe'])
        for member in ('data/ocf_guided/admission-summary.json','./usr/lib/ocf-preview/data/ocf_guided/stillwater.html','data/ocf_guided'):
            with self.assertRaises(ValueError):reject([member])

    def test_ordinary_rejects_stale_assets_and_native_host_proof(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);exe=root/'ocf_preview';exe.write_bytes(b'ordinary runner')
            M.ordinary_bundle(root,'linux')
            exe.write_bytes(b'proof org.ocfproject.ocf/desktop-guided-native')
            with self.assertRaises(ValueError):M.ordinary_bundle(root,'linux')
            exe.write_bytes(b'ordinary runner');(root/'data/ocf_guided').mkdir(parents=True)
            with self.assertRaises(ValueError):M.ordinary_bundle(root,'linux')

    def test_no_production_activation_in_workflows_and_existing_installer_hooks(self):
        for path in (ROOT/'.github/workflows').glob('*.yml'):
            text=path.read_text()
            self.assertNotIn('--guided-production',text)
            self.assertNotIn('-GuidedProduction',text)
        linux=(ROOT/'packaging/build-deb.sh').read_text()
        self.assertIn('libwebkit2gtk-4.1-0 (>= 2.40)',linux)
        self.assertIn('--role deb',linux)
        windows=(ROOT/'packaging/build-windows-preview.ps1').read_text()
        setup=(ROOT/'packaging/build-windows-setup.ps1').read_text()
        self.assertIn('--role zip',windows)
        self.assertIn('--role zip',setup)
        self.assertIn('--role setup',setup)
        self.assertIn('ordinary-windows-guided-bundle.ps1',windows)
        self.assertIn('ordinary-windows-guided-bundle.ps1',setup)

if __name__=='__main__':unittest.main()
