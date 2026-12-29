# SPDX-License-Identifier: Apache-2.0
import importlib.util
import json
import shutil
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location('guided_cue_sync', ROOT/'packaging/verify-guided-cue-sync.py')
SYNC = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(SYNC)


class GuidedCueSyncTest(unittest.TestCase):
    def test_actual_checked_in_receipts(self):
        sessions, originals, _ = SYNC.verify_source(ROOT)
        self.assertGreaterEqual(len(sessions), 178)
        self.assertEqual(len(originals), 2)

    def test_compiled_record_drift_fails(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            for name in ('docs/visual-recording-preparation-receipt.json', 'docs/visual-recording-energy-ball-receipt.json',
                         'lib/reviewed_preparation_cues.dart', 'lib/visual_recording_cues.dart'):
                target = root/name
                target.parent.mkdir(exist_ok=True)
                shutil.copy2(ROOT/name, target)
            path = root/'lib/reviewed_preparation_cues.dart'
            first = SYNC.embedded(path.read_bytes())[0]['cues'][0]['startMs']
            path.write_text(path.read_text().replace(f'"startMs":{first}', f'"startMs":{first+1}', 1))
            with self.assertRaisesRegex(ValueError, 'compiled preparation cue rows drift'):
                SYNC.verify_source(root)

    def test_bounds_and_gap(self):
        cue = {'scene':'settle', 'phase':'settle', 'startMs':20, 'endMs':50}
        SYNC.validate_cues([cue, dict(cue, startMs=80, endMs=90)], 100)
        for other in (dict(cue, startMs=49, endMs=70), dict(cue, startMs=80, endMs=101)):
            with self.assertRaises(ValueError):
                SYNC.validate_cues([cue, other], 100)

    def test_publication_exact_hash_and_per_encoding_duration(self):
        ids = ['asset-'+c*64 for c in 'abc']; hashes = [c*64 for c in 'def']; tech = '1'*64
        base = {'kind':'function', 'function_id':'OCF-TEST-001', 'locale':'en-US', 'voice_id':'synthetic', 'edition':'0.0.1'}
        assets = [{'asset_id':ids[i], 'sha256':hashes[i], 'format':fmt,
                   'provenance':{'technical_receipt_sha256':tech}, 'session':dict(base, duration_seconds=sec)}
                  for i, (fmt, sec) in enumerate([('mp3', 1.002), ('flac', 1)])]
        assets.append({'asset_id':ids[2], 'sha256':hashes[2], 'format':'vtt'})
        manifest = {'schema_version':1,'repository':'ocfproject-org/open-consciousness-functions-audio','tag':'synthetic','assets':assets}
        row = {'publicationManifestSha256':SYNC.canonical_manifest_sha(manifest), 'tag':'synthetic', 'functionId':'OCF-TEST-001',
               'assets':[[ids[0],hashes[0],1002],[ids[1],hashes[1],1000]],'technicalReceiptSha256':tech,'captionAssetId':ids[2],'captionSha256':hashes[2]}
        self.assertEqual(SYNC.verify_manifest(manifest,[row],[],{'manifestSha256':'0'*64}),1)
        row['assets'].reverse()  # Historical generator sorts FLAC before MP3.
        self.assertEqual(SYNC.verify_manifest(manifest,[row],[],{'manifestSha256':'0'*64}),1)
        for change in ('duration', 'locale', 'caption'):
            mutated=json.loads(json.dumps(manifest)); case=json.loads(json.dumps(row))
            if change == 'duration': mutated['assets'][1]['session']['duration_seconds']=1.003
            elif change == 'locale': mutated['assets'][1]['session']['locale']='fr'
            else: mutated['assets'][2]['sha256']='9'*64
            with self.assertRaisesRegex(ValueError, 'not bound'):
                SYNC.verify_manifest(mutated,[case],[],{'manifestSha256':'0'*64})
            case['publicationManifestSha256']=SYNC.canonical_manifest_sha(mutated)
            with self.assertRaises(ValueError):
                SYNC.verify_manifest(mutated,[case],[],{'manifestSha256':'0'*64})


if __name__ == '__main__': unittest.main()
