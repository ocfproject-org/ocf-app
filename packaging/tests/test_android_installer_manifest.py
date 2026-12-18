# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "check-android-installer-manifest.py"
spec = importlib.util.spec_from_file_location("verify_manifest", SCRIPT)
verifier = importlib.util.module_from_spec(spec)
spec.loader.exec_module(verifier)

PREVIEW = """<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>
  <queries><intent><action android:name="android.intent.action.INSTALL_PACKAGE"/></intent></queries>
  <application>
    <provider android:name="org.ocfproject.ocf.preview.PreviewUpdateProvider"
        android:authorities="org.ocfproject.ocf.preview.preview-update"
        android:exported="false" android:grantUriPermissions="true"/>
  </application>"""


class InstallerManifestTest(unittest.TestCase):
    def check(self, channel, contents):
        with tempfile.TemporaryDirectory(prefix="ocf-installer-manifest-") as root:
            path = Path(root) / "AndroidManifest.xml"
            package = verifier.PACKAGES[channel]
            path.write_text(
                f'<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
                f'package="{package}">{contents}</manifest>', encoding="utf-8",
            )
            verifier.check(path, channel)

    def test_exact_github_preview_is_accepted(self):
        self.check("github-preview", PREVIEW)

    def test_default_and_store_and_labs_exclude_capability(self):
        for channel in ("play", "fdroid", "labs", "preview"):
            with self.subTest(channel=channel):
                self.check(channel, "<application/>")
                with self.assertRaises(ValueError):
                    self.check(channel, PREVIEW)

    def test_exported_provider_is_never_accepted(self):
        with self.assertRaises(ValueError):
            self.check("github-preview", PREVIEW.replace('exported="false"', 'exported="true"'))

    def test_silent_install_permission_is_never_accepted(self):
        with self.assertRaises(ValueError):
            self.check(
                "github-preview",
                PREVIEW + '<uses-permission android:name="android.permission.INSTALL_PACKAGES"/>',
            )

    def test_other_install_provider_authority_is_rejected(self):
        with self.assertRaises(ValueError):
            self.check("github-preview", PREVIEW.replace(".preview-update", ".broad-sharing"))


if __name__ == "__main__":
    unittest.main()
