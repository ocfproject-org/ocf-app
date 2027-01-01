# SPDX-License-Identifier: Apache-2.0
"""Local synthetic package/tree fixtures only; no signer or release calls."""
from hashlib import sha256
from importlib import import_module
from pathlib import Path
import io
import tarfile
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile, ZIP_DEFLATED

ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
gate=import_module('check-guided-release-content')
SOURCE='2'*40
VERSION='0.1.0-alpha.355'


class GuidedContentTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.frozen=(ROOT/'CHANGELOG.md').read_bytes()
        cls.frozen_sha=sha256(cls.frozen).hexdigest()
        cls.note_files=gate.notes.expected_packs(ROOT,cls.frozen,VERSION,cls.frozen_sha)
        cls.pins=gate.locale.load_pins()
        # Independent synthetic locale bytes keep test fixtures small and avoid
        # treating a not-yet-staged real locale payload as publication proof.
        cls.locale_data={name: ('Synthetic fixture '+name).encode() for name in
                         (*cls.pins['localized'],*cls.pins['english'])}
        cls.pins={**cls.pins, **{kind:{name:sha256(cls.locale_data[name]).hexdigest() for name in
                                    cls.pins[kind]} for kind in ('localized','english')}}
        cls.common={name: ('Synthetic fixture '+name).encode() for name in gate.COMMON}
        cls.art=gate.art_assets(ROOT)
        cls.android_assets=gate.android.expected_assets(ROOT)

    def build(self,channel):
        return 2355 if channel=='github-preview' else 355

    def payload(self,channel):
        receipt=gate.locale.receipt(self.pins,channel,SOURCE,VERSION,self.build(channel))
        return {**self.locale_data, **self.common, **self.note_files, **self.art,
                'CHANGELOG.md':self.frozen,gate.locale.RECEIPT:gate.locale.encode(receipt)}

    def check(self,channel,**paths):
        with patch.object(gate.locale,'load_pins',return_value=self.pins), patch.object(gate,'common_assets',return_value=self.common):
            return gate.check(ROOT,SOURCE,channel,VERSION,self.build(channel),self.frozen,self.frozen_sha,**paths)

    def make_android(self,root,channel,changes=None):
        prefix='base/assets/' if channel=='play' else 'assets/'
        entries={prefix+name: raw for name,raw in self.android_assets.items()}
        entries.update({prefix+'flutter_assets/'+name:raw for name,raw in self.payload(channel).items()})
        for name,raw in (changes or {}).items():
            key=prefix+name
            if raw is None: entries.pop(key,None)
            else: entries[key]=raw
        package=root/'candidate.zip'
        with ZipFile(package,'w',compression=ZIP_DEFLATED) as zipf:
            for name,raw in entries.items(): zipf.writestr(name,raw)
        return package

    def assert_held(self,result):
        self.assertTrue(result['exact_content_bytes_verified'])
        self.assertFalse(result['publication_authorized'])
        self.assertFalse(result['installed_runtime_verified'])
        self.assertFalse(result['native_feature_mark_verified'])
        self.assertFalse(result['native_engine_exports_verified'])
        self.assertFalse(result['physical_qualification_verified'])
        self.assertFalse(result['release_admission_verified'])
        self.assertEqual(result['art_files'],6)
        self.assertEqual(result['localized_note_files'],4)

    def test_android_exact_apk_aab_and_reject_missing_or_wrong_payload(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary)
            for ch in gate.ANDROID:
                package=self.make_android(root,ch)
                result=self.check(ch,package=package)
                self.assert_held(result)
                self.assertEqual(result['runtime_files'],3)
                self.assertEqual(result['package_sha256'],gate.digest_file(package))
                for path in ('stillwater-paths/index.html', 'flutter_assets/assets/labs/poses/seated.webp',
                             'flutter_assets/CHANGELOG.md','flutter_assets/'+next(iter(self.note_files)),
                             'flutter_assets/'+gate.locale.RECEIPT,
                             'flutter_assets/'+next(iter(self.locale_data)),
                             'flutter_assets/assets/catalog/catalog.json'):
                    with self.subTest(ch=ch,path=path):
                        broken=self.make_android(root,ch,{path:None})
                        with self.assertRaises(ValueError): self.check(ch,package=broken)
            # A Play locale receipt cannot attest a direct Preview APK.
            play=self.payload('play')[gate.locale.RECEIPT]
            broken=self.make_android(root,'github-preview',{'flutter_assets/'+gate.locale.RECEIPT:play})
            with self.assertRaises(ValueError): self.check('github-preview',package=broken)

    def tree(self,root,channel):
        data=root/'data'; flutter=data/'flutter_assets'; flutter.mkdir(parents=True)
        def write_into(folder,items):
            for name,raw in items.items():
                target=folder/name; target.parent.mkdir(parents=True,exist_ok=True); target.write_bytes(raw)
        write_into(flutter,self.payload(channel))
        native=data/'ocf_guided' if channel in gate.locale.DESKTOP_CHANNELS else None
        write_into(native or flutter/'assets/guided-apple',gate.native_assets(ROOT,channel))
        return {'flutter':flutter,'native':native}

    def test_desktop_apple_require_full_runtime_and_locale_not_only_illustrations(self):
        for channel in sorted(gate.locale.DESKTOP_CHANNELS | gate.locale.APPLE_CHANNELS):
            with tempfile.TemporaryDirectory() as temporary:
                args=self.tree(Path(temporary),channel)
                result=self.check(channel,**args)
                self.assert_held(result)
                self.assertFalse(result['archive_to_tree_binding_verified'])
                self.assertEqual(result['runtime_files'],14 if args['native'] else 13)
                runtime=args['native'] or args['flutter']/'assets/guided-apple'
                path=runtime/next(iter(gate.native_assets(ROOT,channel)))
                raw=path.read_bytes(); path.write_bytes(b'tampered')
                with self.assertRaisesRegex(ValueError,'bytes differ'): self.check(channel,**args)
                path.write_bytes(raw); extra=runtime/'extra.zip'; extra.write_bytes(b'not allowed')
                with self.assertRaisesRegex(ValueError,'Unexpected or missing'): self.check(channel,**args)
                extra.unlink(); path.unlink(); path.symlink_to('/dev/null')
                with self.assertRaisesRegex(ValueError,'Unsafe'): self.check(channel,**args)

    def native_entries(self,channel,prefix):
        expected={prefix+name:raw for name,raw in self.payload(channel).items()}
        native=(prefix+'assets/guided-apple/' if channel in gate.locale.APPLE_CHANNELS else
                prefix.removesuffix('flutter_assets/')+'ocf_guided/')
        expected.update({native+name:raw for name,raw in gate.native_assets(ROOT,channel).items()})
        return expected

    def test_actual_native_zip_and_ipa_content_no_extraction(self):
        cases=(('github-windows-preview','app.zip','OCF/data/flutter_assets/'),
               ('apple-ios-production','app.ipa','Payload/OCF.app/Frameworks/App.framework/flutter_assets/'),
               ('apple-macos-preview','app.zip','OCF.app/Contents/Frameworks/App.framework/Resources/flutter_assets/'))
        for channel,name,prefix in cases:
            with tempfile.TemporaryDirectory() as temporary:
                package=Path(temporary)/name; entries=self.native_entries(channel,prefix)
                def write():
                    with ZipFile(package,'w',compression=ZIP_DEFLATED) as zipf:
                        for key,raw in entries.items():zipf.writestr(key,raw)
                write(); result=self.check(channel,package=package)
                self.assert_held(result)
                self.assertEqual(result['content_scope'],'actual-native-archive-asset-bytes')
                self.assertEqual(result['package_sha256'],gate.digest_file(package))
                entries[prefix+'assets/labs/unreviewed.webp']=b'not admitted';write()
                with self.assertRaisesRegex(ValueError,'Unexpected guided'):self.check(channel,package=package)
                del entries[prefix+'assets/labs/unreviewed.webp']
                entries[prefix+'CHANGELOG.md']=b'wrong';write()
                with self.assertRaisesRegex(ValueError,'bytes differ'):self.check(channel,package=package)

    def test_linux_data_tar_member_stream_closed_and_exact(self):
        channel='github-linux-deb'; prefix=gate.archive_prefix(channel,())
        entries=self.native_entries(channel,prefix)
        expected=gate.locale.receipt(self.pins,channel,SOURCE,VERSION,self.build(channel))
        # This is a synthetic data-tar stream, not an installed or signed DEB.
        def run():
            stream=io.BytesIO()
            with tarfile.open(fileobj=stream,mode='w') as archive:
                for name,raw in entries.items():
                    member=tarfile.TarInfo('./'+name);member.size=len(raw)
                    archive.addfile(member,io.BytesIO(raw))
            stream.seek(0)
            with tarfile.open(fileobj=stream,mode='r|*') as archive:
                def rows():
                    for item in archive:
                        def read(limit):
                            with archive.extractfile(item) as handle:return handle.read(limit)
                        yield item.name,item.isdir(),item.isfile(),item.size,read
                with patch.object(gate,'common_assets',return_value=self.common):
                    return gate.verify_native_members(ROOT,channel,prefix,rows(),expected,self.frozen,self.note_files)
        self.assertEqual(run(),14)
        del entries[prefix.removesuffix('flutter_assets/')+'ocf_guided/paths.html']
        with self.assertRaisesRegex(ValueError,'Missing exact'):run()

    def test_no_unsupported_channel_equivalence_or_frozen_notes_override(self):
        for ch in gate.UNSUPPORTED:
            with self.assertRaisesRegex(ValueError,'never substitute'):
                self.check(ch)
        with self.assertRaisesRegex(ValueError,'SHA-256 mismatch'):
            gate.check(ROOT,SOURCE,'play',VERSION,355,self.frozen,'0'*64)

if __name__=='__main__': unittest.main()
