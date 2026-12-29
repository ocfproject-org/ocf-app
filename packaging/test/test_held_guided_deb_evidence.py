#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Portable evidence boundary tests, not real app/installer qualification."""
import hashlib
import importlib.util
import io
from pathlib import Path, PurePosixPath
import tarfile
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('evidence', Path(__file__).with_name('held-guided-deb-evidence.py'))
e = importlib.util.module_from_spec(spec)
spec.loader.exec_module(e)

BASE = {k: b'synthetic' for k in e.STATIC | {
    e.PREFIX + 'ocf_preview', e.PREFIX + 'lib/libocf_engine.so'}}
GUIDED = {**BASE, e.GUIDED_PREFIX+'protocol.js': b'synthetic bridge'}

def mode(name):
    return 0o755 if name.endswith(('ocf_preview','/ocf-preview')) else 0o644

def stream(files, extra=None):
    """Tiny tar member fixture only; not a Debian package or app binary."""
    b = io.BytesIO()
    with tarfile.open(fileobj=b, mode='w') as t:
        dirs = {str(p) for k in files for p in PurePosixPath(k).parents if str(p) != '.'}
        for d in sorted(dirs):
            x = tarfile.TarInfo('./'+d); x.type=tarfile.DIRTYPE; x.mode=0o755
            t.addfile(x)
        for name, data in sorted(files.items()):
            x=tarfile.TarInfo('./'+name);x.size=len(data);x.mode=mode(name)
            t.addfile(x,io.BytesIO(data))
        if extra is not None: t.addfile(extra)
    b.seek(0)
    return b

def materialize(root, files):
    for name, raw in files.items():
        p=root/name;p.parent.mkdir(parents=True,exist_ok=True)
        p.write_bytes(raw);p.chmod(mode(name))

class EvidenceTests(unittest.TestCase):
    def test_inventory_and_exact_payload(self):
        observed=e.payload_inventory(stream(GUIDED))
        self.assertEqual(observed[e.GUIDED_PREFIX+'protocol.js'],
            (16,0o644,hashlib.sha256(b'synthetic bridge').hexdigest()))
        with tempfile.TemporaryDirectory() as d:
            root=Path(d); materialize(root,GUIDED)
            e.exact_bundle_payload(observed,root/e.PREFIX)
            (root/e.GUIDED_PREFIX/'protocol.js').write_bytes(b'tamper')
            with self.assertRaises(ValueError):e.exact_bundle_payload(observed,root/e.PREFIX)

    def test_reject_foreign_path_duplicate_link_and_nonroot(self):
        for name, kind, uid in [('../escape',tarfile.REGTYPE,0),
            ('etc/something',tarfile.REGTYPE,0),('./usr/bin/ocf-preview',tarfile.REGTYPE,0),
            ('./usr/lib/ocf-preview/link',tarfile.SYMTYPE,0),
            ('./usr/lib/ocf-preview/extra',tarfile.REGTYPE,1000)]:
            with self.subTest(name=name,kind=kind,uid=uid):
                x=tarfile.TarInfo(name);x.type=kind;x.uid=uid;x.linkname='../../x'
                with self.assertRaises(ValueError):e.payload_inventory(stream(BASE,x))

    def test_wrong_role_source_and_production_dependency_reject_before_tar(self):
        with tempfile.TemporaryDirectory() as d:
            p=Path(d)/'ocf-held-guided-qualification-baseline.deb';p.write_bytes(b'not a deb')
            values={'Package':'ocf-preview','Version':e.BASELINE_VERSION,'Architecture':'amd64',
                    'X-OCF-Held-Guided-Qualification':'baseline','X-OCF-Held-Guided-Source':'a'*40,
                    'Depends':'libwebkit2gtk-4.1-0 (>= 2.40), libjavascriptcoregtk-4.1-0 (>= 2.40)'}
            with patch.object(e,'field',side_effect=lambda p,k:values[k]),patch.object(e.subprocess,'Popen') as run:
                with self.assertRaises(ValueError):e.held_package(p,'b'*40,'baseline')
                with self.assertRaises(ValueError):e.held_package(p,'a'*40,'guided')
                with self.assertRaises(ValueError):e.held_package(p,'a'*40,'baseline')
                run.assert_not_called()

    def test_static_differences_rejected(self):
        baseline=e.payload_inventory(stream(BASE))
        guided=e.payload_inventory(stream({**GUIDED,e.PREFIX+'ocf_preview':b'new synthetic runner'}))
        e.compare_static_layout(baseline,guided)
        guided['usr/bin/ocf-preview']=(0,0o755,'0'*64)
        with self.assertRaises(ValueError):e.compare_static_layout(baseline,guided)
        e.reviewed_guided_payload(baseline,Path('.'),'baseline')
        with self.assertRaises(ValueError):e.reviewed_guided_payload(guided,Path('.'),'baseline')

    def test_actual_files_roll_back_and_remove(self):
        baseline=e.payload_inventory(stream(BASE));guided=e.payload_inventory(stream(GUIDED))
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);materialize(root,GUIDED)
            e.verify_installed(root,guided,baseline)
            with self.assertRaises(ValueError):e.verify_installed(root,baseline,guided)
            (root/e.GUIDED_PREFIX/'protocol.js').unlink()
            (root/e.GUIDED_PREFIX).rmdir()
            e.verify_installed(root,baseline,guided)
            materialize(root,GUIDED)
            (root/e.PREFIX/'unknown').write_text('stale')
            with self.assertRaises(ValueError):e.verify_installed(root,guided,baseline)
            (root/e.PREFIX/'unknown').unlink()
            for name in GUIDED:(root/name).unlink()
            for p in sorted((root/e.PREFIX).rglob('*'),key=lambda p:len(p.parts),reverse=True):p.rmdir()
            (root/e.PREFIX).rmdir()
            e.verify_installed(root,{},guided|baseline)

    def test_profile_preservation_requires_actual_files(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);library=root/'data/ocf-preview';library.mkdir(parents=True)
            paths=[library/'stillwater-appearance-v1.json',library/'labs-paths-v1.json',
                   root/'data/held-package-sentinel.txt']
            for p in paths:p.write_text('synthetic fixture')
            before=e.saved_profile(root)
            self.assertEqual(before,e.saved_profile(root))
            paths[0].write_text('changed')
            self.assertNotEqual(before,e.saved_profile(root))
            paths[1].unlink();paths[1].symlink_to(paths[0])
            with self.assertRaises(ValueError):e.saved_profile(root)

if __name__=='__main__':unittest.main()
