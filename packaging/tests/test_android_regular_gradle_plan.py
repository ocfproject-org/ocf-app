# SPDX-License-Identifier: Apache-2.0
import runpy
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]
verify = runpy.run_path(str(ROOT / "packaging/check-regular-gradle-plan.py"))["verify"]
COMPILE = "\n".join(name + " SKIPPED" for name in (
    ":app:compileFlutterBuildRelease",
    ":app:compileReleaseKotlin",
    ":app:compileReleaseJavaWithJavac",
))
PLAY = COMPILE + "\n:app:packageReleaseBundle SKIPPED"
PREVIEW = COMPILE + "\n:app:assembleRelease SKIPPED"


class RegularGradlePlanTest(unittest.TestCase):
    def test_exact_unsigned_package_targets(self):
        self.assertEqual(verify("play", PLAY), ":app:packageReleaseBundle")
        self.assertEqual(verify("github-preview", PREVIEW), ":app:assembleRelease")

    def test_never_allow_sign_install_or_finalize(self):
        for task in (
            ":app:signReleaseBundle", ":app:validateSigningRelease",
            ":app:installRelease", ":app:bundleRelease",
            ":app:publishRelease", ":app:uploadRelease",
            ":plugin:signReleaseBundle",
        ):
            with self.subTest(task=task):
                with self.assertRaisesRegex(ValueError, task):
                    verify("play", PLAY + "\n" + task + " SKIPPED")
                with self.assertRaisesRegex(ValueError, task):
                    verify("github-preview", PREVIEW + "\n" + task + " SKIPPED")

    def test_require_compile_package_and_dry_run(self):
        for plan in (COMPILE, PREVIEW, PLAY.replace(":app:compileReleaseKotlin SKIPPED", "")):
            with self.assertRaises(ValueError):
                verify("play", plan)
        with self.assertRaisesRegex(ValueError, "dry-run task status"):
            verify("play", PLAY.replace("SKIPPED", "SUCCESS"))
        with self.assertRaises(ValueError):
            verify("unknown", PLAY)


if __name__ == "__main__":
    unittest.main()
