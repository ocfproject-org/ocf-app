# SPDX-License-Identifier: Apache-2.0
import hashlib
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[1] / 'verify-historical-preview-predecessor.py'
spec = importlib.util.spec_from_file_location('previous_preview', SCRIPT)
previous = importlib.util.module_from_spec(spec)
spec.loader.exec_module(previous)


class HistoricalPreviewTest(unittest.TestCase):
    def test_exact_pair_only_zero_fallback_on_bad_hash(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            pinned = {}
            files = []
            for name, (abi, _, _) in previous.PINNED.items():
                path = root / name
                data = abi.encode()
                path.write_bytes(data)
                files.append(path)
                pinned[name] = (abi, len(data), hashlib.sha256(data).hexdigest())
            raw = json.dumps({'schema': 1, 'tag': previous.TAG, 'assets': [
                {'file': name, 'package': previous.PACKAGE, 'abi': abi, 'build': previous.CODE,
                 'minimumSdk': 24, 'signerSha256': previous.SIGNER,
                 'bytes': size, 'sha256': sha} for name, (abi, size, sha) in sorted(pinned.items())]}).encode()
            receipt = root / 'receipt.json'
            receipt.write_bytes(raw)
            with patch.object(previous, 'PINNED', pinned), patch.object(previous, 'RECEIPT_SHA', hashlib.sha256(raw).hexdigest()):
                previous.verify_pins(receipt, files)
                with self.assertRaises(ValueError): previous.verify_pins(receipt, files[:1])
                with self.assertRaises(ValueError): previous.verify_pins(receipt, [files[0], files[0]])
                files[0].write_bytes(b'X' * files[0].stat().st_size)
                with self.assertRaisesRegex(ValueError, 'hash mismatch'): previous.verify_pins(receipt, files)
                receipt.write_bytes(raw + b' ')
                with self.assertRaisesRegex(ValueError, 'receipt'): previous.verify_pins(receipt, files)

    def test_production_manifest_gate_has_no_historical_command_option(self):
        self.assertNotIn('--historical', (SCRIPT.parent / 'check-android-installer-manifest.py').read_text())
        self.assertNotIn('historical_preview', (SCRIPT.parent / 'android-update-receipt.py').read_text())


if __name__ == '__main__':
    unittest.main()
