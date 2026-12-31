#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Pure portable file/ZIP fixtures, not actual packages or Windows UI."""
import importlib.util
from pathlib import Path
import stat
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile,ZipInfo

spec=importlib.util.spec_from_file_location('e',Path(__file__).with_name('held-guided-windows-setup-evidence.py'))
e=importlib.util.module_from_spec(spec);spec.loader.exec_module(e)
BASE={k:b'synthetic' for k in e.REQUIRED}
GUIDED={**BASE,'ocf_preview.exe':e.HOST_MARK+b' '+e.PROOF_MARK,
        e.GUIDED+'stillwater.html':b'synthetic exact renderer'}
def manifest(files):return {k:e.identity_bytes(v) for k,v in files.items()}
def materialize(root,files):
    root.mkdir(parents=True,exist_ok=True)
    for k,v in files.items():
        p=root/k;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(v)
def zip_files(path,files,extra=None):
    with ZipFile(path,'w') as z:
        for k,v in files.items():z.writestr(k,v)
        if extra is not None:z.writestr(extra,b'x')

class HeldSetupEvidence(unittest.TestCase):
    def test_exact_bundle_held_zip_and_proof_mode(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);base=root/'baseline';guided=root/'guided'
            materialize(base,BASE);materialize(guided,GUIDED)
            p=root/'ocf-held-guided-qualification-baseline.zip';q=root/'ocf-held-guided-qualification-guided.zip'
            zip_files(p,BASE);zip_files(q,GUIDED)
            base_files,receipt=e.verify_zip(p,base,root,None,'baseline','a'*40)
            self.assertEqual(base_files,manifest(BASE));self.assertFalse(receipt['distributionAuthorized'])
            expected={k:v for k,v in manifest(GUIDED).items() if k.startswith(e.GUIDED)}
            with patch.object(e,'reviewed_guided_files',return_value=expected):
                actual,receipt=e.verify_zip(q,guided,root,None,'guided','a'*40)
                self.assertEqual(actual,manifest(GUIDED))
                self.assertEqual(receipt['syntheticVersion'],e.VERSIONS['guided'])
                with self.assertRaises(ValueError):e.verify_zip(p,base,root,None,'guided','a'*40)
                (guided/e.GUIDED/'stillwater.html').write_bytes(b'tampered')
                with self.assertRaises(ValueError):e.verify_zip(q,guided,root,None,'guided','a'*40)
            upper=base/'data/OCF_GUIDED';upper.mkdir()
            with self.assertRaises(ValueError):e.verify_zip(p,base,root,None,'baseline','a'*40)
            upper.rmdir()
            with ZipFile(p,'a') as z:z.writestr(e.GUIDED,b'')
            with self.assertRaises(ValueError):e.verify_zip(p,base,root,None,'baseline','a'*40)
            zip_files(p,GUIDED);materialize(base,GUIDED)
            with self.assertRaises(ValueError):e.verify_zip(p,base,root,None,'baseline','a'*40)

    def test_windows_path_aliases_reparse_and_installer_markers_reject(self):
        with tempfile.TemporaryDirectory() as d:
            path=Path(d)/'t.zip'
            for name in ('../escaped','/escaped','C:/x','data/COM1.txt','data/name.','data/name ',
                         'data/APP.SO','data/app.so/child','data/../x','data/file:alternate',
                         'data\\unsafe','OCF-INSTALL-CHANNEL.JSON','unins000.exe'):
                with self.subTest(name=name):
                    zip_files(path,BASE,name)
                    with self.assertRaises(ValueError):e.zip_inventory(path)
            for mode in (stat.S_IFLNK<<16,0x400):
                row=ZipInfo('foreign');row.external_attr=mode
                zip_files(path,BASE,row)
                with self.assertRaises(ValueError):e.zip_inventory(path)
            with ZipFile(path,'w') as z:
                for k,v in BASE.items():z.writestr(k,v)
                z.writestr('DATA/',b'')
            with self.assertRaises(ValueError):e.zip_inventory(path)
            with ZipFile(path,'w') as z:
                for k,v in BASE.items():z.writestr(k,v)
                z.writestr('data/app.so/empty/',b'')
            with self.assertRaises(ValueError):e.zip_inventory(path)

    def test_actual_setup_payload_rollback_and_removal_checks(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);crt=root/'crt';installed=root/'installed'
            crt_files={k:b'app-local fixture CRT' for k in e.CRT};materialize(crt,crt_files)
            unins={k:b'installer-owned fixture' for k in e.UNINSTALL}
            candidate={**GUIDED,**crt_files,e.MARKER:e.MARKER_BYTES,**unins}
            baseline={**BASE,**crt_files,e.MARKER:e.MARKER_BYTES,**unins}
            materialize(installed,candidate)
            expected=e.setup_expected(manifest(GUIDED),crt)
            e.verify_installed(installed,expected,True)
            # In-place baseline overwrite does not remove departed guided files.
            materialize(installed,baseline)
            old=e.setup_expected(manifest(BASE),crt)
            with self.assertRaises(ValueError):e.verify_installed(installed,old,False)
            (installed/e.GUIDED/'stillwater.html').unlink()
            with self.assertRaises(ValueError):e.verify_installed(installed,old,False)
            (installed/e.GUIDED).rmdir()
            e.verify_installed(installed,old,False)
            materialize(installed,candidate)
            e.verify_installed(installed,expected,True)
            (installed/'unexpected.dll').write_bytes(b'stale')
            with self.assertRaises(ValueError):e.verify_installed(installed,expected,True)
            (installed/'unexpected.dll').unlink()
            with self.assertRaises(ValueError):e.verify_removed(installed)
            for name in candidate:(installed/name).unlink()
            for child in sorted(installed.rglob('*'),key=lambda p:len(p.parts),reverse=True):child.rmdir()
            e.verify_removed(installed)
            installed.rmdir();e.verify_removed(installed)

    def test_actual_profile_fingerprints_and_alias_rejection(self):
        with tempfile.TemporaryDirectory() as d:
            profile=Path(d)/'OCF Preview'
            files={'stillwater-appearance-v1.json':b'actual-shaped fixture',
                   'labs-paths-v1.json':b'actual-shaped fixture','qa-synthetic.txt':b'sentinel'}
            materialize(profile,files);before=e.saved_profile(profile)
            self.assertEqual(before,e.saved_profile(profile))
            (profile/'labs-paths-v1.json').write_bytes(b'changed')
            self.assertNotEqual(before,e.saved_profile(profile))
            (profile/'labs-paths-v1.json').unlink()
            (profile/'labs-paths-v1.json').symlink_to(profile/'stillwater-appearance-v1.json')
            with self.assertRaises(ValueError):e.saved_profile(profile)

    def test_missing_sdk_and_stale_production_or_wrong_mark_reject(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'wrong.nupkg';p.write_bytes(b'not vendor SDK')
            with self.assertRaises(ValueError):e.sdk_notice_identities(p)
            root=Path(d)/'bundle';zip_path=Path(d)/'ocf-held-guided-qualification-guided.zip'
            for files in ({**GUIDED,e.GUIDED+'admission-summary.json':b'fake approval'},
                          {**GUIDED,'ocf_preview.exe':e.HOST_MARK}):
                materialize(root,files);zip_files(zip_path,files)
                expected={k:v for k,v in manifest(GUIDED).items() if k.startswith(e.GUIDED)}
                with patch.object(e,'reviewed_guided_files',return_value=expected):
                    with self.assertRaises(ValueError):e.verify_zip(zip_path,root,root,p,'guided','a'*40)
                if (root/e.GUIDED/'admission-summary.json').exists():
                    (root/e.GUIDED/'admission-summary.json').unlink()

if __name__=='__main__':unittest.main()
