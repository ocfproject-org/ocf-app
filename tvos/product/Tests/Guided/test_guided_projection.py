# SPDX-License-Identifier: Apache-2.0
"""Held exact-data projection tests; no native runtime or audio claims."""
import contextlib
import importlib.util
import io
import json
import plistlib
from pathlib import Path
import tempfile
import unittest

ROOT=Path(__file__).resolve().parents[4]
MODULE=ROOT/'tvos/product/project_guided_native.py'
spec=importlib.util.spec_from_file_location('projection',MODULE)
p=importlib.util.module_from_spec(spec);spec.loader.exec_module(p)

class Projection(unittest.TestCase):
    def test_exact_projection_is_deterministic_and_complete(self):
        with tempfile.TemporaryDirectory() as directory:
            out=Path(directory)/'payload'; other=Path(directory)/'repeat'
            with contextlib.redirect_stdout(io.StringIO()):
                p.project(ROOT,out);p.project(ROOT,other)
            expected={'Manifest.json','seated.bin','standing.bin','supine.bin','box.bin','tokens.bin'}
            self.assertEqual({f.name for f in out.iterdir()},expected)
            self.assertEqual({f.name:p.sha(f.read_bytes()) for f in out.iterdir()}, {f.name:p.sha(f.read_bytes()) for f in other.iterdir()})
            self.assertEqual(p.sha((out/'Manifest.json').read_bytes()),'ea6643001bbd755a04a543096feab6efe95d20d79c663a111e9d50a7556e95de')
            m=json.loads((out/'Manifest.json').read_bytes())
            self.assertEqual(len(m['cueRecords']),60)
            self.assertEqual(len(m['box']['box']['groups']),12)
            self.assertEqual(len(m['box']['tokens']['groups']),13)
            self.assertEqual(set(m['box']['labels']),{'en-US','es','pt-BR','fr','zh-Hans'})
            for key in ['box','tokens']: self.assertEqual(p.sha((out/(key+'.bin')).read_bytes()),m['box'][key]['bufferSha'])
            self.assertEqual(sum(len(r['cues']) for r in m['cueRecords']),1161)
            for pose,n in m['poses'].items():
                self.assertEqual(p.sha((out/(pose+'.bin')).read_bytes()),n['bufferSha'])
                self.assertEqual(len(n['meshes']),4)
                self.assertEqual(len(n['points']),63)
                self.assertEqual(n['frame']['loopSeconds'],12)
            self.assertEqual([sum(v['indices']['count']//3 for v in m['poses'][pose]['meshes']) for pose in ('seated','standing','supine')],[92112,93864,93936])
    def test_wrong_identity_never_projects(self):
        raw=p.read_pin(ROOT,'lib/reviewed_preparation_cues.dart')
        catalog=json.loads((ROOT/'tvos/product/Resources/Recordings.json').read_bytes())
        for field,bad in [('sha256','0'*64),('id','asset-'+'0'*64),('manifestSHA256','f'*64),('duration',1.0)]:
            with self.subTest(field=field):
                changed=json.loads(json.dumps(catalog));changed['recordings'][0][field]=bad
                with self.assertRaises(ValueError): p.cues(raw,changed)
    def test_stages_only_unsigned_development_identity(self):
        path=ROOT/'tvos/product/stage_guided_development_payload.py'
        spec=importlib.util.spec_from_file_location('stage_payload',path)
        m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
        with tempfile.TemporaryDirectory() as directory:
            out=Path(directory)/'payload'; app=Path(directory)/'OCFTVProduct.app'
            with contextlib.redirect_stdout(io.StringIO()): p.project(ROOT,out)
            app.mkdir(); (app/'Info.plist').write_bytes(plistlib.dumps({'CFBundleIdentifier':'org.ocfproject.ocf'}))
            with self.assertRaisesRegex(ValueError,'identity'): m.stage(out,app)
            (app/'Info.plist').write_bytes(plistlib.dumps({'CFBundleIdentifier':'org.ocfproject.ocf.tvos.development'})); (app/'_CodeSignature').mkdir()
            with self.assertRaisesRegex(ValueError,'unsigned'): m.stage(out,app)
            (app/'_CodeSignature').rmdir()
            with contextlib.redirect_stdout(io.StringIO()): m.stage(out,app)
            self.assertEqual({f.name:p.sha(f.read_bytes()) for f in out.iterdir()}, {f.name:p.sha(f.read_bytes()) for f in (app/'GuidedNative').iterdir()})
            with self.assertRaisesRegex(ValueError,'refuse replacing'): m.stage(out,app)

    def test_mutated_pose_rejected_before_decoding(self):
        with self.assertRaisesRegex(ValueError,'pose hash'): p.project_mesh(b'fake','seated',[0,0,0])

if __name__=='__main__': unittest.main()
