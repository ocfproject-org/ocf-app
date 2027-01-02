# SPDX-License-Identifier: Apache-2.0
"""Source/metadata invariants only; native Swift/TV proof is a separate gate."""
import hashlib
import json
import pathlib
import runpy
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT=pathlib.Path(__file__).resolve().parents[3]
TV=ROOT/'tvos/product'
G=runpy.run_path(str(TV/'project_recordings.py'))


class RecordingCacheTests(unittest.TestCase):
    def test_exact_pinned_local_projection(self):
        raw=(ROOT/'assets/catalog/catalog.json').read_bytes()
        resource=(TV/'Resources/Recordings.json').read_bytes()
        self.assertEqual(json.loads(resource),G['projection'](raw))
        self.assertEqual(hashlib.sha256(resource).hexdigest(),'5d1d98dbce529f7767251f1c03d1731b3ec678f3b444cd4a88256879675ce8ef')
        rows=json.loads(resource)['recordings']
        self.assertEqual(len(rows),60)
        self.assertEqual(sum(r['kind']=='function' for r in rows),59)
        self.assertEqual({r['locale'] for r in rows},{'en-US'})
        self.assertEqual({r['format'] for r in rows},{'mp3'})
        self.assertEqual(len({r['id'] for r in rows}),60)
        self.assertNotIn(b'"download_url"',resource)
        self.assertNotIn(b'"transcript"',resource)
        self.assertNotIn(b'"provenance"',resource)
        with self.assertRaisesRegex(ValueError,'Unreviewed catalog'):
            G['projection'](raw+b' ')

    def test_actual_recording_bytes_not_bundled_or_fetched_by_proof(self):
        project=(TV/'OCFTVProduct.xcodeproj/project.pbxproj').read_text()
        self.assertIn('Resources/Recordings.json',project)
        self.assertIn('OCF_TV_RECORDING_DEV',project)
        for project in (ROOT/'tvos/distribution').glob('*.xcodeproj/project.pbxproj'):
            source=project.read_text()
            self.assertNotIn('OCF_TV_RECORDING_DEV',source)
            # Recordings.json is metadata only; actual recorded audio remains
            # absent from the ordinary signed payload and all proof operations.
            self.assertIn('Recordings.json',source)
            self.assertIn('TVRecordingCache.swift',source)
            self.assertNotIn('.mp3',source)
            self.assertNotIn('TVSyntheticRecording',source)
        self.assertFalse(any(TV.glob('Resources/*.mp3')))
        self.assertFalse(any(TV.glob('Resources/*silence*')))
        store=(TV/'TVRecordingStore.swift').read_text()
        self.assertIn('#if DEBUG && targetEnvironment(simulator)',store)
        self.assertIn('ocf-tv-recordings-synthetic-proof',store)
        self.assertIn('TVSyntheticRecording',store)
        proof=(ROOT/'packaging/apple/tvos-recording-cache-rehearsal.sh').read_text()
        self.assertNotIn('curl ',proof)
        self.assertNotIn('gh release',proof)
        self.assertIn('CODE_SIGNING_ALLOWED=NO',proof)
        self.assertIn('testVerifiedRecordingCacheAndRemotePlayback',proof)
        self.assertIn('tvos-product-rehearsal.sh',proof)

    def test_five_language_keys_and_no_false_synced_playback(self):
        copy=json.loads((TV/'Resources/Copy.json').read_text())
        self.assertEqual(set(copy),{'en-US','es','pt-BR','fr','zh-Hans'})
        keys=set(copy['en-US'])
        for locale,entries in copy.items():
            self.assertEqual(set(entries),keys)
            self.assertTrue(all(v.strip() for v in entries.values()))
        self.assertIn('No synchronized visual guide',copy['en-US']['recordingNoSync'])
        self.assertIn('Not an official recording',copy['en-US']['recordingFixtureScope'])
        ui=(TV/'OCFTVProduct.swift').read_text()
        for marker in ('browseRecordings','downloadedRecordings','recordingDetails','recordingPlayer',
                       'recordingRequest = UUID()','recordings.verified(item)','player.startRecording(verified'):
            self.assertIn(marker,ui)
        self.assertIn('guard player.recordingActive, !player.seeking',ui)
        player=(TV/'TVPlayback.swift').read_text()
        self.assertIn('ocf_play_recording(engine',player)
        self.assertIn('ocf_track_seek(engine, target)',player)
        self.assertEqual(player.count('ocf_engine_new()'),1)

    def test_recording_card_flexible_frame_argument_order(self):
        # Actual Xcode 26.5 tvOS type-check failure at the recording-card
        # SwiftUI flexible frame: maxWidth must precede minHeight. Preserve
        # exact existing card dimensions and leading alignment.
        ui=(TV/'OCFTVProduct.swift').read_text()
        listing=ui.split('private var recordingList: some View {',1)[1].split('private var recordingDetails:',1)[0]
        self.assertIn('ForEach(visibleRecordings)',listing)
        self.assertIn('.frame(maxWidth: .infinity, minHeight: 114, alignment: .leading)',listing)
        self.assertNotIn('.frame(minHeight: 114, maxWidth:',listing)

    def test_fresh_metadata_keeps_exact_digest_and_native_regression(self):
        cache=(TV/'TVRecordingCache.swift').read_text()
        transfer=(TV/'TVRecordingTransfer.swift').read_text()
        fixture=(TV/'Tests/RecordingCache/main.swift').read_text()
        helper=cache.split('func tvRecordingFreshResourceValues(',1)[1].split('enum TVRecordingCatalog',1)[0]
        self.assertLess(helper.index('fresh.removeAllCachedResourceValues()'),helper.index('fresh.resourceValues(forKeys: keys)'))
        self.assertIn('tvRecordingFreshResourceValues(url, forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])',cache)
        self.assertIn('tvRecordingFreshResourceValues(partial, forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])',transfer)
        self.assertIn('actual == offer.bytes && sha == offer.sha256 && endSize == actual',cache)
        self.assertIn('guard try fileMatches(part, offer) else',cache)
        self.assertIn('tvRecordingSHA(data) == manifestSHA256',cache)
        self.assertIn('encoding == nil || encoding?.lowercased() == "identity"',transfer)
        for marker in ('fresh grown checkpoint length','same-length tamper never playable',
                       'bad digest not promoted or retained','resumed retained prefix and manifest',
                       'no symlink traversal','independent synthetic byte digest'):
            self.assertIn(marker,fixture)
        self.assertIn(hashlib.sha256(bytes([0x5a])*240_000).hexdigest(),fixture)
        proof=(ROOT/'packaging/apple/tvos-recording-cache-rehearsal.sh').read_text()
        self.assertIn('> "$evidence/cache-model.txt" 2>&1 || {',proof)
        self.assertIn('cat "$evidence/cache-model.txt"; exit "$rc";',proof)

    def test_swift_model_when_native_compiler_is_available(self):
        if sys.platform != 'darwin':
            self.skipTest('Apple CryptoKit/URLSession native model requires Darwin; separate native proof mandatory')
        self.assertIsNotNone(shutil.which('swiftc'), 'Authorized Darwin native proof requires Swift compiler')
        with tempfile.TemporaryDirectory(prefix='ocf-tv-cache-test-') as directory:
            binary=pathlib.Path(directory)/'cache-proof'
            subprocess.run(['swiftc','-parse-as-library',str(TV/'TVRecordingCache.swift'),
                str(TV/'TVRecordingTransfer.swift'),str(TV/'Tests/RecordingCache/main.swift'),'-o',str(binary)],check=True)
            subprocess.run([str(binary),str(TV/'Resources/Recordings.json')],check=True)


if __name__=='__main__':unittest.main()
