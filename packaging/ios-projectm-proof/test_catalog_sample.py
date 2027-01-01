#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
import zipfile

import catalog_sample as C


class SampleProofTest(unittest.TestCase):
    def test_representative_pinned_names_and_families(self):
        self.assertEqual(C.order('representative'),C.SAMPLE)
        self.assertEqual(C.order('exhaustive'),tuple(range(552)))
        self.assertEqual(len(C.SAMPLE),21)
        self.assertIn(275,C.SAMPLE); self.assertIn(276,C.SAMPLE)
        i=C.SAMPLE.index(486);self.assertEqual(C.SAMPLE[i:i+2],(486,487))
        rows=C.PLAN['samples']
        self.assertTrue(any(row['families']==['parameters_only'] for row in rows))
        self.assertTrue(any(row['families']==['shader'] for row in rows))
        self.assertTrue(any(row['families']==['equations'] for row in rows))
        self.assertTrue(any(len(row['matchingTextureStems'])>=4 for row in rows))
        self.assertGreaterEqual(len({stem for row in rows for stem in row['matchingTextureStems']}),10)

    def test_routine_vs_native_changes_and_explicit_scope(self):
        self.assertEqual(C.choose_scope(['lib/main.dart','docs/README.md','assets/help/new.json']),'representative')
        for path in ['ios/Runner/OcfProjectMRenderer.mm','ios/Runner/OcfOriginalPack.swift',
                     'ios/Runner/AppDelegate.swift','ios/Runner.xcodeproj/project.pbxproj',
                     'native/labs_milkdrop_original_compat.h','lib/labs_projectm_session.dart',
                     'assets/presets/new.zip','packaging/ios-projectm-proof/prepare-simulator.py',
                     'pubspec.lock']:
            with self.subTest(path=path):self.assertEqual(C.choose_scope([path]),'exhaustive')
        self.assertEqual(C.choose_scope(['lib/main.dart'],True),'exhaustive')

    def test_exact_git_tree_selection_and_unavailable_history_holds(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)
            def git(*args):return subprocess.check_output(['git','-C',tmp,*args],stderr=subprocess.DEVNULL).decode().strip()
            git('init','-q');git('config','user.name','Synthetic test');git('config','user.email','synthetic@example.invalid')
            (p/'lib').mkdir();f=p/'lib/main.dart';f.write_text('base');git('add','.');git('commit','-qm','base');base=git('rev-parse','HEAD')
            f.write_text('screen');git('add','.');git('commit','-qm','screen');head=git('rev-parse','HEAD')
            self.assertEqual(C.git_scope(p,head,base),'representative')
            with self.assertRaises(ValueError):C.git_scope(p,base,head)
            with self.assertRaises(subprocess.CalledProcessError):C.git_scope(p,head,'a'*40)
            f=p/'lib/labs_projectm_session.dart';f.write_text('native');git('add','.');git('commit','-qm','renderer');head=git('rev-parse','HEAD')
            self.assertEqual(C.git_scope(p,head,base),'exhaustive')

    def test_sample_checkpoint_cannot_pass_as_full_or_skip(self):
        self.assertTrue(C.valid_checkpoint(21,2,'pcm','representative'))
        self.assertFalse(C.valid_checkpoint(21,2,'pcm','exhaustive'))
        self.assertFalse(C.valid_checkpoint(22,2,'pcm','representative'))
        self.assertFalse(C.valid_checkpoint(21,3,'pcm','representative'))
        self.assertTrue(C.valid_checkpoint(551,21,'complete','representative'))
        self.assertFalse(C.valid_checkpoint(551,21,'complete','exhaustive'))
        self.assertTrue(C.valid_checkpoint(551,552,'complete','exhaustive'))

    def test_receipt_must_close_exact_scope_without_skips_or_false_claims(self):
        row={'stage':'first','nativeUI':True,'consent':True,'sources':5,'presetsRendered':21,
             'catalogScope':'representative','catalogOrdinals':list(C.SAMPLE),'allPresetsRendered':False,
             'presetsAvailable':552,'texturesAvailable':67,'preservedPlayback':True,'removeRedownload':True}
        C.verify_receipt(row,'first','representative')
        for invalid in ({**row,'catalogScope':'exhaustive'}, {**row,'allPresetsRendered':True},
                        {**row,'presetsRendered':552}, {**row,'catalogOrdinals':list(C.SAMPLE)[:-1]},
                        {**row,'texturesAvailable':66}, {**row,'consent':False}, {**row,'preservedPlayback':False}):
            with self.assertRaises(ValueError):C.verify_receipt(invalid,'first','representative')
        with self.assertRaises(ValueError):C.verify_receipt(row,'first','exhaustive')
        C.verify_receipt({**row,'catalogScope':'exhaustive','allPresetsRendered':True,
                         'presetsRendered':552,'catalogOrdinals':list(range(552))},'first','exhaustive')

    def test_unpinned_or_missing_cache_fails(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)
            with self.assertRaises((ValueError,OSError)):C.inspect_cache(p)
            for filename, *_ in C.PACKS:
                with zipfile.ZipFile(p/filename,'w') as z:z.writestr('fixture.milk','[preset00]')
            with self.assertRaises(ValueError):C.inspect_cache(p)

    def test_actual_pinned_pack_inventory_when_locally_available(self):
        # Portable CI tests need no extra network. The native route itself
        # always invokes verify-cache on its actual downloaded owned cache.
        folder=os.environ.get('OCF_TEST_EXACT_PINNED_PACKS')
        if not folder:self.skipTest('exact local pinned packs not provided; native route verifies actual cache')
        p=Path(folder); row=C.inspect_cache(p)
        self.assertEqual((row['presets'],row['textures']),(552,67))
        self.assertRegex(row['presetInventorySha'],r'^[0-9a-f]{64}$');self.assertRegex(row['textureInventorySha'],r'^[0-9a-f]{64}$')
        self.assertFalse(row['runtimeQualified']);self.assertFalse(row['allPresetsRendered'])
        with tempfile.TemporaryDirectory() as tmp:
            for filename,*_ in C.PACKS:shutil.copyfile(p/filename,Path(tmp)/filename)
            f=Path(tmp)/C.PACKS[0][0]
            with f.open('r+b') as handle:handle.seek(100);value=handle.read(1);handle.seek(100);handle.write(bytes([value[0]^1]))
            with self.assertRaises(ValueError):C.inspect_cache(Path(tmp))


if __name__=='__main__':unittest.main()
