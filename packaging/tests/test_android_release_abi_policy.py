# SPDX-License-Identifier: Apache-2.0
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'packaging'))
import android_release_abi as abi


class AndroidAbiPolicyTest(unittest.TestCase):
    def test_held_and_historical_never_widen(self):
        self.assertEqual(abi.profile(None), abi.LEGACY_PROFILE)
        held=b'{"schema":1,"activation":"held","qualification":{}}'
        self.assertEqual(abi.profile(held), abi.LEGACY_PROFILE)
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp); marker=root/abi.MARKER; marker.parent.mkdir(); marker.write_bytes(held)
            self.assertEqual(abi.from_tree(root), abi.LEGACY_PROFILE)
        source = subprocess.check_output(['git', '-C', str(ROOT), 'rev-parse', 'HEAD'], text=True).strip()
        marker=ROOT/abi.MARKER
        activation=json.loads(marker.read_bytes())['activation'] if marker.is_file() else 'held'
        if activation == 'held':
            self.assertEqual(abi.from_tree(ROOT), abi.LEGACY_PROFILE)
            self.assertEqual(abi.from_git(ROOT, source), abi.LEGACY_PROFILE)
        elif activation == 'qualified':
            self.assertEqual(abi.from_tree(ROOT), abi.TRIPLE_PROFILE)
            self.assertEqual(abi.from_git(ROOT, source), abi.TRIPLE_PROFILE)
        else:
            self.assertEqual(activation,'preview-alpha-pending-store')
            for scope in (None,'production','unrelated'):
                with self.assertRaises(ValueError):abi.from_tree(ROOT,scope)
                with self.assertRaises(ValueError):abi.from_git(ROOT,source,scope)
            for scope in ('github-preview','play-alpha','preview-alpha-candidates'):
                self.assertEqual(abi.from_tree(ROOT,scope),abi.TRIPLE_PROFILE)
                self.assertEqual(abi.from_git(ROOT,source,scope),abi.TRIPLE_PROFILE)
        self.assertEqual(abi.abis(abi.LEGACY_PROFILE), ('arm64-v8a', 'x86_64'))

    def test_qualification_is_closed_and_distinct(self):
        for value in ({'schema': 1, 'activation': 'qualified', 'qualification': {}},
                      {'schema': 1, 'activation': 'held', 'qualification': {'fake':'a'*64}},
                      {'schema': True, 'activation': 'held', 'qualification': {}},
                      {'schema': 1, 'activation': 'qualified', 'qualification': dict.fromkeys(abi.QUALIFICATION, 'a'*64)}):
            with self.assertRaises(ValueError):
                abi.profile(json.dumps(value).encode())
        with self.assertRaises(ValueError):
            abi.profile(b'{"schema":1,"schema":1,"activation":"held","qualification":{}}')
        receipts = {key: hashlib.sha256(key.encode()).hexdigest() for key in abi.QUALIFICATION}
        raw = json.dumps({'schema': 1, 'activation': 'qualified', 'qualification': receipts}).encode()
        self.assertEqual(abi.profile(raw), abi.TRIPLE_PROFILE)
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp); p = root / abi.MARKER; p.parent.mkdir(); p.write_bytes(raw)
            with self.assertRaises(ValueError):
                abi.candidate_profile({}, root)
            self.assertEqual(abi.candidate_profile({'android_abi_profile': abi.TRIPLE_PROFILE}, root), abi.TRIPLE_PROFILE)
            p.unlink(); p.symlink_to('/dev/null')
            with self.assertRaises(ValueError):
                abi.from_tree(root)

    def test_activation_marker_is_exact_git_blob(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            def git(*args):
                return subprocess.check_output(['git','-C',str(root),*args], stderr=subprocess.DEVNULL).decode().strip()
            git('init','-q'); git('config','user.email','qa@example.invalid'); git('config','user.name','QA')
            # Self-contained pre-marker history: a squash, rebase or deleted
            # PR branch must never make this regression depend on remote ancestry.
            git('commit','--allow-empty','-qm','legacy'); legacy=git('rev-parse','HEAD')
            p=root/abi.MARKER;p.parent.mkdir();p.write_text('{"schema":1,"activation":"held","qualification":{}}')
            git('add',abi.MARKER);git('commit','-qm','held');held=git('rev-parse','HEAD')
            # Even an independently committed synthetic qualified marker must
            # not retroactively widen historical or held product commits.
            evidence = {key: hashlib.sha256(key.encode()).hexdigest() for key in abi.QUALIFICATION}
            p.write_text(json.dumps({'schema':1, 'activation':'qualified', 'qualification':evidence}))
            git('add',abi.MARKER);git('commit','-qm','synthetic-qualified');qualified=git('rev-parse','HEAD')
            self.assertEqual(abi.from_git(root,legacy),abi.LEGACY_PROFILE)
            self.assertEqual(abi.from_git(root,held),abi.LEGACY_PROFILE)
            self.assertEqual(abi.from_git(root,qualified),abi.TRIPLE_PROFILE)
            p.write_text('{"schema":1,"activation":"qualified","qualification":{}}')
            self.assertEqual(abi.from_git(root,legacy),abi.LEGACY_PROFILE)
            self.assertEqual(abi.from_git(root,held),abi.LEGACY_PROFILE)
            self.assertEqual(abi.from_git(root,qualified),abi.TRIPLE_PROFILE)
            with self.assertRaises(ValueError): abi.from_tree(root)

if __name__ == '__main__': unittest.main()
