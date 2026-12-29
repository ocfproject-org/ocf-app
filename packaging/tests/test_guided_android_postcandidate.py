# SPDX-License-Identifier: Apache-2.0
"""Synthetic local consistency fixtures, no actual package or remote access."""
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile
ROOT=Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'packaging'))
import guided_android_postcandidate as M
SOURCE='a'*40
TAG='v0.1.0-alpha.355'
VERSION=TAG[1:]
RUN=1234
BUNDLED=b'frozen synthetic notes'
PUBLIC=b'public synthetic notes'
PREVIEW_LOCALE=b'fixture Preview locale'
PLAY_LOCALE=b'fixture Play locale'

class PostCandidateHeld(unittest.TestCase):
    def fixture(self,root):
        dirs=[root/x for x in ('pair','arm','play')]
        for d in dirs:
            d.mkdir();(d/'bundled-changelog.md').write_bytes(BUNDLED);(d/'release-notes.md').write_bytes(PUBLIC)
        common={'source':SOURCE,'tag':TAG,'run_id':RUN,'run_attempt':1,'release_id':88,
                'public_notes_sha256':M.digest(PUBLIC),'bundled_notes_sha256':M.digest(BUNDLED)}
        def fake_zip(path,format,abis,locale):
            prefix='base/' if format=='aab' else ''
            with ZipFile(path,'w') as z:
                z.writestr(prefix+'assets/flutter_assets/CHANGELOG.md',BUNDLED)
                z.writestr(prefix+'assets/flutter_assets/assets/locale-package/receipt.json',locale)
                for a in abis:z.writestr(prefix+'lib/'+a+'/fixture.so','synthetic '+a)
        def preview(d,arches):
            jobs={'plan':1,'tag':2,'Freeze the release notes before building':3};art={};u={}
            for arch in arches:
                num={'arm64':10,'x64':11,'armv7':12}[arch];jobs['Android unsigned preview-'+arch+' signing input']=num
                path=d/f'ocf-preview_{VERSION}_android_{arch}_unsigned.apk';fake_zip(path,'apk',[M.ARCHES[arch]],PREVIEW_LOCALE)
                art[arch]={'id':num+100,'name':f'ocf-github-preview-{arch}-unsigned-{SOURCE}-{RUN}-1','size_in_bytes':100,'digest':'sha256:'+'b'*64}
                u[arch]={'unsigned_sha256':M.file_sha(path),'locale_receipt_sha256':M.digest(PREVIEW_LOCALE)}
            r={**common,'schema':1,'previous':'c'*40,'jobs':jobs,'artifacts':art,'unsigned':u,
               'signed':None,'runtime_verified':False,'publication_authorized':False}
            name='preview-armv7-preparation.json' if arches==('armv7',) else 'preview-preparation.json'
            (d/name).write_text(json.dumps(r))
        preview(dirs[0],('arm64','x64'));preview(dirs[1],('armv7',))
        play=dirs[2];name=f'ocf_{VERSION}_android_{M.PROFILE}_unsigned.aab'
        aab=play/name;fake_zip(aab,'aab',M.ARCHES.values(),PLAY_LOCALE)
        (play/'locale-package-receipt.json').write_bytes(PLAY_LOCALE)
        (play/'SHA256SUMS.txt').write_text(M.file_sha(aab)+'  '+name+'\n')
        archive=play/'artifact.zip'
        with ZipFile(archive,'w') as z:
            z.write(aab,name)
            for n in ('SHA256SUMS.txt','eyes-open-native-SHA256SUMS.txt','eyes-open-source-notices.txt','locale-package-receipt.json','bundled-changelog.md','release-notes.md'):
                z.writestr(n,(play/n).read_bytes() if (play/n).exists() else b'fixture')
        c={**common,'version':VERSION,'build':355,'android_abi_profile':M.PROFILE,'artifact_id':200,'artifact_sha256':M.file_sha(archive)}
        M.observe_play(c,play,aab,M.PROFILE)
        return dirs

    def test_actual_local_bytes_and_channel_scope_no_admission(self):
        with tempfile.TemporaryDirectory() as tmp:
            pair,arm,play=self.fixture(Path(tmp))
            r=M.local_consistency(pair,arm,play,SOURCE)
            self.assertTrue(r['local_unsigned_bytes_consistency_observed'])
            self.assertEqual(set(r['preview_unsigned']),set(M.ARCHES))
            for k in ('source_policy_shape_verified','authoritative_original_metadata_reverified','private_signing_authorized',
                      'independent_actual_package_verification','production_signer_verified','installed_runtime_verified',
                      'physical_upgrade_rollback_verified','store_delivery_verified','admitted','publication_authorized'):
                self.assertFalse(r[k])
            self.assertFalse((play/'candidate.json').exists())
            self.assertFalse((play/'no-release.json').exists())

    def test_wrong_source_run_freeze_artifact_signer_or_duplicate_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            pair,arm,play=self.fixture(Path(tmp))
            path=arm/'preview-armv7-preparation.json';old=path.read_bytes();r=json.loads(old)
            for field,value in (('source','d'*40),('run_id',888),('run_attempt',2),('release_id',99),('signed',{'fixture':True}),
                                ('publication_authorized',True),('public_notes_sha256','d'*64)):
                changed={**r,field:value};path.write_text(json.dumps(changed))
                with self.subTest(field=field),self.assertRaises(ValueError):M.local_consistency(pair,arm,play,SOURCE)
            path.write_bytes(old)
            duplicate=json.loads(old);duplicate['jobs']['Android unsigned preview-armv7 signing input']=10
            path.write_text(json.dumps(duplicate))
            with self.assertRaisesRegex(ValueError,'Repeated original Preview job'):M.local_consistency(pair,arm,play,SOURCE)
            path.write_bytes(old)
            with self.assertRaises(ValueError):M.local_consistency(pair,pair,play,SOURCE)
            apk=next(arm.glob('*.apk'));apk.write_bytes(b'tampered')
            with self.assertRaisesRegex(ValueError,'APK bytes differ'):M.local_consistency(pair,arm,play,SOURCE)

    def test_play_observation_archive_and_signed_input_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            pair,arm,play=self.fixture(Path(tmp))
            r=play/'held-guided-play-unsigned-observation.json';old=r.read_bytes()
            for field,value in (('scope','candidate'),('abi_profile','arm64-x64'),('unsigned_sha256','d'*64),('signed',True)):
                updated=json.loads(old);updated[field]=value;r.write_text(json.dumps(updated))
                with self.subTest(field=field),self.assertRaises(ValueError):M.local_consistency(pair,arm,play,SOURCE)
            r.write_bytes(old)
            (play/'artifact.zip').write_bytes(b'changed')
            with self.assertRaisesRegex(ValueError,'original archive bytes differ'):M.local_consistency(pair,arm,play,SOURCE)

    def test_even_recomputed_local_hash_cannot_hide_signed_or_mismatched_archive(self):
        with tempfile.TemporaryDirectory() as tmp:
            pair,arm,play=self.fixture(Path(tmp))
            apk=next(arm.glob('*.apk'));r=arm/'preview-armv7-preparation.json'
            with ZipFile(apk,'a') as z:z.writestr('META-INF/QA.SF',b'fixture')
            row=json.loads(r.read_bytes());row['unsigned']['armv7']['unsigned_sha256']=M.file_sha(apk)
            r.write_text(json.dumps(row))
            with self.assertRaisesRegex(ValueError,'signed or duplicate'):M.local_consistency(pair,arm,play,SOURCE)
        with tempfile.TemporaryDirectory() as tmp:
            pair,arm,play=self.fixture(Path(tmp))
            aab=next(play.glob('*.aab'));r=play/'held-guided-play-unsigned-observation.json'
            with ZipFile(aab,'a') as z:z.writestr('fixture-different',b'changed')
            row=json.loads(r.read_bytes());row['unsigned_sha256']=M.file_sha(aab)
            r.write_text(json.dumps(row))
            with self.assertRaisesRegex(ValueError,'Original Play archive entry size differs'):M.local_consistency(pair,arm,play,SOURCE)

    def test_source_held_and_default_play_hold_unchanged(self):
        with patch.object(M.subprocess,'check_output',side_effect=[SOURCE+'\n',b'']),patch.object(M.guided,'selected',return_value=(M.guided.ORDINARY,None,{})):
            with self.assertRaisesRegex(ValueError,'remain held'):M.source_scope(SOURCE)
        with patch.object(M.subprocess,'check_output',side_effect=[SOURCE+'\n',b'']),patch.object(M.guided,'selected',return_value=(M.guided.GUIDED,None,{})),patch.object(M.abi_policy,'from_git',return_value=M.abi_policy.LEGACY_PROFILE):
            with self.assertRaisesRegex(ValueError,'remain held'):M.source_scope(SOURCE)
        script=(ROOT/'packaging/play/admission.py').read_text()
        self.assertIn('held_observation=False',script)
        self.assertIn("if held_observation is True:",script)
        self.assertIn('held.observe_play(c,stage,unsigned,selected)',script)
        self.assertIn("raise Hold('Guided Play production candidate content verified; exact post-candidate delivery admission held')",script)
        self.assertNotIn('held_observation=True',script)

if __name__=='__main__':unittest.main()
