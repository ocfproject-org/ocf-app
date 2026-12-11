# SPDX-License-Identifier: Apache-2.0
from importlib import import_module
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
check = import_module("verify-release-candidate").assert_preserved_changelog


class ReleaseHistoryTest(unittest.TestCase):
    def test_only_new_version_may_change(self):
        tracked = "# Changelog\n\n## 0.1.0-alpha.139\n\n- Published history.\n"
        restored = "## 0.1.0-alpha.140\n\n- New release.\n\n"
        version = "0.1.0-alpha.140"
        check((restored + tracked.split("\n\n", 1)[1]).encode(), tracked, version)
        with self.assertRaisesRegex(ValueError, "dropped or rewrote"):
            check(restored.encode(), tracked, version)
        altered = restored + tracked.split("\n\n", 1)[1].replace("Published", "Changed")
        with self.assertRaisesRegex(ValueError, "dropped or rewrote"):
            check(altered.encode(), tracked, version)
