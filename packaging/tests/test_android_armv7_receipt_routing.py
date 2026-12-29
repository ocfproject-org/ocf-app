# SPDX-License-Identifier: Apache-2.0
"""Keep the private ARMv7 receipt and legacy Preview pair separate."""
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

PACKAGING = Path(__file__).resolve().parents[1]


class Armv7ReceiptRoutingTest(unittest.TestCase):
    def invoke(self, names, armv7=False):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            paths = [root / name for name in names]
            for path in paths:
                path.touch()
            args = [sys.executable, str(PACKAGING / 'android-update-receipt.py'),
                    '--build-tools', str(root), '--tag', 'v0.1.0-alpha.355',
                    '--build', '2355', '--cert-sha256', 'a' * 64]
            if armv7:
                args.append('--armv7-only')
            return subprocess.run([*args, *map(str, paths)], capture_output=True, text=True)

    def test_legacy_route_refuses_armv7(self):
        result = self.invoke(['ocf-preview_0.1.0-alpha.355_android_armv7.apk'])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Invalid or repeated APK filename', result.stderr)
        self.assertEqual(result.stdout, '')

    def test_armv7_route_refuses_legacy_and_mixed(self):
        arm64 = 'ocf-preview_0.1.0-alpha.355_android_arm64.apk'
        armv7 = 'ocf-preview_0.1.0-alpha.355_android_armv7.apk'
        result = self.invoke([arm64], armv7=True)
        self.assertIn('Invalid or repeated APK filename', result.stderr)
        result = self.invoke([armv7, arm64], armv7=True)
        self.assertIn('ARMv7 receipt requires exactly one APK', result.stderr)
        self.assertEqual(result.stdout, '')

    def test_universal_abi_set_unchanged(self):
        # Import the verifier, not a duplicated copy of its architecture map.
        sys.path.insert(0, str(PACKAGING))
        try:
            spec = importlib.util.spec_from_file_location('delivery', PACKAGING / 'check-android-delivery.py')
            module = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(module)
        finally:
            sys.path.remove(str(PACKAGING))
        self.assertEqual(set(module.UNIVERSAL_ABI_MACHINES), {'arm64-v8a', 'x86_64'})
        self.assertEqual(module.ABI_MACHINES['armeabi-v7a'], 'ARM')


if __name__ == '__main__':
    unittest.main()
