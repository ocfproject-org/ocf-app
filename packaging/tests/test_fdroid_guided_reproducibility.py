# SPDX-License-Identifier: Apache-2.0
"""Held F-Droid candidate content and reproducibility boundary fixtures."""
import hashlib
import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile, ZIP_DEFLATED

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging/fdroid'))
import verify_guided_candidate as gate
SOURCE='a'*40
VERSION='0.1.0-alpha.355'
BUILD=355


class FdroidHeldTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.notes=(ROOT/'CHANGELOG.md').read_bytes();cls.notes_sha=gate.sha(cls.notes)
        cls.pins=gate.locale.load_pins();cls.locale_data={p:('synthetic:'+p).encode() for p in (*cls.pins['english'],*cls.pins['localized'])}
        cls.pins={**cls.pins,**{k:{p:gate.sha(cls.locale_data[p]) for p in cls.pins[k]} for k in ('english','localized')}}
        cls.common={p:('synthetic content '+p).encode() for p in gate.content.COMMON}
        cls.renderer_notices={'assets/ocf-eyes-open-notices/'+p:('synthetic notice '+p).encode() for p in gate.NOTICE_NAMES}
        manifest={**{f'libs/{abi}/{lib}':('synthetic library '+abi+lib).encode() for abi in gate.ABIS for lib in gate.RENDERER_NATIVE},**cls.renderer_notices}
        cls.renderer=''.join(f'{gate.sha(v)}  {k}\n' for k,v in sorted(manifest.items())).encode()
        cls.art=gate.assets.expected_assets(ROOT);cls.licenses=gate.license_files(ROOT)
        cls.fixture_declared=set(cls.locale_data)|set(cls.common)|{n.removeprefix('flutter_assets/') for n in cls.art if n.startswith('flutter_assets/')}|set(gate.notes.expected_packs(ROOT,cls.notes,VERSION,cls.notes_sha))
        cls.fixture_declared-=set(cls.pins['localized'])

    def fixture(self,path,changes=None):
        with patch.object(gate.locale,'load_pins',return_value=self.pins):
            receipt=gate.expected_receipt(ROOT,SOURCE,VERSION,BUILD,self.renderer,self.notes,self.notes_sha)
            locale_receipt=gate.locale.receipt(self.pins,'fdroid',SOURCE,VERSION,BUILD)
        base='assets/';prefix=base+'flutter_assets/'
        entries={base+gate.RECEIPT:gate.canonical(receipt),**{base+k:v for k,v in self.art.items()},**{base+k:v for k,v in self.licenses.items()},**self.renderer_notices,**{prefix+k:v for k,v in self.locale_data.items()},**{prefix+k:v for k,v in self.common.items()},prefix+gate.locale.RECEIPT:gate.locale.encode(locale_receipt),prefix+'CHANGELOG.md':self.notes,**{prefix+k:v for k,v in gate.notes.expected_packs(ROOT,self.notes,VERSION,self.notes_sha).items()},**{f'lib/{abi}/{lib}':b'synthetic native fixture' for abi in gate.ABIS for lib in gate.NATIVE}}
        for k,v in (changes or {}).items():
            if v is None:entries.pop(k,None)
            else:entries[k]=v
        with ZipFile(path,'w',compression=ZIP_DEFLATED) as z:
            for k,v in entries.items():z.writestr(k,v)
        return path

    def check(self,path):
        with patch.object(gate.locale,'load_pins',return_value=self.pins),patch.object(gate.content,'common_assets',return_value=self.common),patch.object(gate,'declared_app_assets',return_value=self.fixture_declared):
            return gate.verify_payload(ROOT,path,SOURCE,VERSION,BUILD,self.renderer,self.notes,self.notes_sha)

    def test_policy_is_held_no_real_metadata_or_tool_pin(self):
        _,p=gate.policy(ROOT);self.assertFalse(p['admitted']);self.assertFalse(p['publication_authorized']);self.assertIsNone(p['production_recipe']);self.assertIsNone(p['metadata_submission']);self.assertIsNone(p['apksigcopier_tool'])
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            for rel,raw in [(gate.POLICY,gate.canonical({**p,'admitted':True})),(gate.DRAFT,(ROOT/gate.DRAFT).read_bytes())]:
                target=root/rel;target.parent.mkdir(parents=True,exist_ok=True);target.write_bytes(raw)
            with self.assertRaisesRegex(ValueError,'held'):gate.policy(root)
        with self.assertRaisesRegex(ValueError,'source-pin actual apksigcopier'):
            gate.compare_reproduced(Path('anything'),Path('never-read'),Path('never-read'),SOURCE,VERSION,BUILD,self.renderer,self.notes,self.notes_sha,Path('/no-sdk'),Path('/no-tool'))

    def test_complete_qualification_payload_and_channel_not_play(self):
        with tempfile.TemporaryDirectory() as tmp:
            path=Path(tmp)/'synthetic.apk';self.fixture(path);r=self.check(path)
            self.assertEqual(r['channel'],'fdroid');self.assertEqual(r['package'],'org.ocfproject.ocf');self.assertEqual(r['abis'],list(gate.ABIS));self.assertFalse(r['admitted']);self.assertFalse(r['publication_authorized'])
            with patch.object(gate.locale,'load_pins',return_value=self.pins):
                play=gate.locale.receipt(self.pins,'play',SOURCE,VERSION,BUILD)
            for name,raw in [('assets/flutter_assets/'+gate.locale.RECEIPT,gate.locale.encode(play)),('assets/stillwater-paths/index.html',None),('lib/armeabi-v7a/libocf_engine.so',None),('assets/'+next(iter(self.licenses)),None),('assets/flutter_assets/CHANGELOG.md',b'wrong'),('assets/ocf-guided-release-policy.json',b'other source marker'),('assets/private-design.blend',b'private'),('assets/flutter_assets/assets/ambience/unreviewed.flac',b'private fixture'),('assets/ocf-eyes-open-notices/unexpected.txt',b'extra notice')]:
                with self.subTest(name=name):
                    self.fixture(path,{name:raw})
                    with self.assertRaises((ValueError,KeyError)):self.check(path)

    def test_renderer_manifest_never_partial_or_repeat(self):
        self.assertEqual(len(gate.renderer_members(self.renderer)),19)
        for raw in (b'\n'.join(self.renderer.splitlines()[:-1])+b'\n',self.renderer+self.renderer.splitlines()[0]+b'\n'):
            with self.assertRaises(ValueError):gate.renderer_members(raw)

    def test_reproducibility_tool_pin_and_actual_independent_bytes_mocked(self):
        _,p=gate.policy(ROOT)
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp);tool=root/'tool';tool.write_bytes(b'synthetic test-only tool');tool.chmod(0o700)
            sdk=root/'sdk';signer=sdk/'build-tools/36.0.0/apksigner';signer.parent.mkdir(parents=True);signer.write_bytes(b'synthetic SDK signer');signer.chmod(0o700)
            p={**p,'apksigcopier_tool':{'version':'1.2.3','executable_sha256':gate.digest_file(tool),'reviewed_distribution_sha256':'c'*64}}
            upstream=root/'upstream.apk';rebuilt=root/'rebuilt.apk';signed=root/'signed.apk'
            upstream.write_bytes(b'unsigned exact');rebuilt.write_bytes(b'unsigned exact');signed.write_bytes(b'signed fixture')
            def inspect(path,*args,**kwargs):return {'apk_sha256':gate.digest_file(path),'admitted':False,'publication_authorized':False}
            with patch.object(gate.shutil,'which',return_value=str(signer)),patch.object(gate,'policy',return_value=(b'fixture',p)),patch.object(gate,'output',return_value='1.2.3'),patch.object(gate,'inspect',side_effect=inspect),patch.object(gate.subprocess,'run') as run:
                result=gate.compare_reproduced(upstream,rebuilt,signed,SOURCE,VERSION,BUILD,self.renderer,self.notes,self.notes_sha,sdk,tool)
                self.assertTrue(result['reproducibility_verified']);self.assertFalse(result['independent_build_verified']);self.assertFalse(result['admitted']);self.assertFalse(result['publication_authorized'])
                run.assert_called_once();self.assertEqual(run.call_args.args[0],[str(tool),'compare',str(signed),'--unsigned',str(rebuilt)])
                self.assertEqual(run.call_args.kwargs['env'],{'PATH':f'/usr/bin:/bin:{signer.parent}','LANG':'C.UTF-8','LC_ALL':'C.UTF-8'})
                run.reset_mock();rebuilt.write_bytes(b'different')
                with self.assertRaisesRegex(ValueError,'bytes differ'):gate.compare_reproduced(upstream,rebuilt,signed,SOURCE,VERSION,BUILD,self.renderer,self.notes,self.notes_sha,sdk,tool)
                run.assert_not_called()
                with self.assertRaisesRegex(ValueError,'same file'):gate.compare_reproduced(upstream,upstream,signed,SOURCE,VERSION,BUILD,self.renderer,self.notes,self.notes_sha,sdk,tool)

    def test_selected_sdk_signer_binding_and_override_rejection(self):
        with tempfile.TemporaryDirectory() as tmp:
            sdk=Path(tmp)/'sdk';signer=sdk/'build-tools/36.0.0/apksigner'
            signer.parent.mkdir(parents=True);signer.write_bytes(b'fixture');signer.chmod(0o700)
            inherited={'PATH':'/unreviewed/bin','JAVA_TOOL_OPTIONS':'bad','PYTHONPATH':'/unreviewed/python'}
            with patch.dict(os.environ,inherited,clear=True),patch.object(gate.shutil,'which',return_value=str(signer)) as lookup:
                pinned,env=gate.signer_environment(sdk)
                self.assertEqual(pinned,signer)
                self.assertEqual(env,{'PATH':f'/usr/bin:/bin:{signer.parent}','LANG':'C.UTF-8','LC_ALL':'C.UTF-8'})
                lookup.assert_called_once_with('apksigner',path=env['PATH'])
                for key in ('APKSIGCOPIER_EXCLUDE_ALL_META','APKSIGCOPIER_COPY_EXTRA_BYTES','APKSIGCOPIER_SKIP_REALIGNMENT','APKSIGCOPIER_FUTURE_OVERRIDE'):
                    with patch.dict(os.environ,{key:''}),self.assertRaisesRegex(ValueError,'override'):
                        gate.signer_environment(sdk)
            with patch.object(gate.shutil,'which',return_value='/usr/bin/apksigner'),self.assertRaisesRegex(ValueError,'lookup differs'):
                gate.signer_environment(sdk)
            signer.unlink();signer.symlink_to('/usr/bin/true')
            with self.assertRaisesRegex(ValueError,'selected SDK'):
                gate.signer_environment(sdk)

    def test_distinct_recipe_native_mark_and_no_default_workflow(self):
        old=(ROOT/'packaging/fdroid/build-unsigned.sh').read_text();new=(ROOT/'packaging/fdroid/build-guided-qualification.sh').read_text();workflow=(ROOT/'.github/workflows/app-release-candidates.yml').read_text();gradle=(ROOT/'android/app/build.gradle.kts').read_text()
        self.assertGreater(len(gate.declared_app_assets(ROOT)),40);self.assertIn('assets/starter/stereo-reference.wav',gate.declared_app_assets(ROOT));self.assertNotIn('ocf-fdroid-guided-unsigned',old);self.assertNotIn('build-guided-qualification.sh',workflow)
        self.assertIn('--held-qualification',new);self.assertIn('armv7-arm64-x64 "$pm" --measured-regular',new);self.assertIn('--offline --enforce-lockfile',new)
        self.assertNotIn('-Pocf-store-unsigned',new);self.assertNotIn('-Pocf-github-preview-installer',new);self.assertNotIn('-Pocf-play-armv7-rehearsal',new)
        self.assertIn('fdroidGuidedUnsigned == fdroidGuidedDart',gradle);self.assertIn('!storeUnsigned && !previewUnsigned && !fdroidGuidedUnsigned',gradle)
        native=(ROOT/'android/app/src/main/kotlin/org/ocfproject/ocf/preview/AndroidRegularLocaleAdmission.kt').read_text();self.assertIn('(channel == "fdroid") != BuildConfig.OCF_FDROID_GUIDED_QUALIFICATION',native);self.assertIn('BuildConfig.OCF_FDROID_EXPECTED_SIGNER_SHA256',native)

if __name__=='__main__':unittest.main()
