# SPDX-License-Identifier: Apache-2.0
import importlib.util,unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location('audit',ROOT/'packaging/apple/verify-sources-package-privacy.py');P=importlib.util.module_from_spec(spec);spec.loader.exec_module(P)
class PrivacyAudit(unittest.TestCase):
    def test_symbol_hints_not_confounded_with_each_other(self):
        result=P.hints([' U _stat$INODE64',' U _statfs',' U _mach_absolute_time',' U _OBJC_CLASS_$_NSUserDefaults',' U _statisticalFoo'])
        self.assertEqual(result['NSPrivacyAccessedAPICategoryFileTimestamp'],['_stat$INODE64'])
        self.assertEqual(result['NSPrivacyAccessedAPICategoryDiskSpace'],['_statfs'])
        self.assertEqual(result['NSPrivacyAccessedAPICategorySystemBootTime'],['_mach_absolute_time'])
        self.assertEqual(result['NSPrivacyAccessedAPICategoryUserDefaults'],['_OBJC_CLASS_$_NSUserDefaults'])
    def test_actual_reviewed_app_manifests_cover_sources_reason_categories(self):
        import plistlib
        for platform in ('ios','macos'):
            actual=plistlib.loads((ROOT/platform/'Runner/PrivacyInfo.xcprivacy').read_bytes())
            self.assertTrue(P.covered(actual))
        self.assertRaises(ValueError,P.covered,{})
