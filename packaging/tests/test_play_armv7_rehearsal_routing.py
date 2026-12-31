# SPDX-License-Identifier: Apache-2.0
"""Verify qualification is explicit and legacy Play stays on two ABIs."""
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import unittest

PACKAGING = Path(__file__).resolve().parents[1]


class PlayArmv7RehearsalRoutingTest(unittest.TestCase):
    def test_incomplete_armv7_rehearsal_cannot_build(self):
        with tempfile.TemporaryDirectory() as temp:
            result = subprocess.run(['bash', str(PACKAGING / 'rehearse-play-aab.sh'), temp,
                                     '--include-armv7'], capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('requires exact ordinary locale and measured renderer', result.stderr)

    def test_play_armv7_delivery_is_explicit_and_exact(self):
        sys.path.insert(0, str(PACKAGING))
        try:
            spec = importlib.util.spec_from_file_location('delivery', PACKAGING / 'check-android-delivery.py')
            delivery = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(delivery)
        finally:
            sys.path.remove(str(PACKAGING))
        with tempfile.TemporaryDirectory() as temp:
            apk = Path(temp) / 'fixture.apk'
            apk.touch()
            base = dict(cert_sha256='a' * 64, apk=[apk], universal=False,
                        abi='armeabi-v7a', package='org.ocfproject.ocf', play_armv7_rehearsal=False)
            with self.assertRaisesRegex(ValueError, 'explicit Play rehearsal'):
                delivery.check(SimpleNamespace(**base))
            for changes in ({'package':'org.ocfproject.ocf.preview'}, {'abi':'arm64-v8a'}, {'universal':True}):
                with self.assertRaisesRegex(ValueError, 'exact ordinary package and selected ABI'):
                    delivery.check(SimpleNamespace(**(base | {'play_armv7_rehearsal':True} | changes)))
        self.assertEqual(set(delivery.UNIVERSAL_ABI_MACHINES), {'arm64-v8a', 'x86_64'})


if __name__ == '__main__':
    unittest.main()
