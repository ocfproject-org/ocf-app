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
  <queries><intent><action android:name="android.intent.action.INSTALL_PACKAGE"/></intent>
    <intent><action android:name="android.settings.MANAGE_UNKNOWN_APP_SOURCES"/><data android:scheme="package"/></intent></queries>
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

    def test_only_exact_scoped_settings_query_is_allowed(self):
        scoped = '<intent><action android:name="android.settings.MANAGE_UNKNOWN_APP_SOURCES"/><data android:scheme="package"/></intent>'
        for bad in ('', scoped.replace('package', 'https'), scoped.replace('</intent>', '<action android:name="android.settings.SETTINGS"/></intent>'), scoped.replace('</intent>', '<category android:name="android.intent.category.DEFAULT"/></intent>'), scoped + scoped):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                self.check("github-preview", PREVIEW.replace(scoped, bad))
        for channel in ('play', 'fdroid', 'labs', 'preview'):
            with self.assertRaises(ValueError): self.check(channel, '<queries>' + scoped + '</queries><application/>')

    def test_historical_manifest_only_exact_version_scope(self):
        scoped = '<intent><action android:name="android.settings.MANAGE_UNKNOWN_APP_SOURCES"/><data android:scheme="package"/></intent>'
        old = PREVIEW.replace(scoped, '')
        def root(body, code='2289', version='0.1.0-alpha.289'):
            return verifier.ET.fromstring(f'<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="org.ocfproject.ocf.preview" android:versionCode="{code}" android:versionName="{version}">{body}</manifest>')
        verifier._check_root(root(old), 'github-preview', historical_preview=True)
        for candidate in (root(old, '2290', '0.1.0-alpha.290'), root(PREVIEW), root(old.replace('exported="false"','exported="true"'))):
            with self.assertRaises(ValueError): verifier._check_root(candidate, 'github-preview', historical_preview=True)
        with self.assertRaises(ValueError): self.check('github-preview', old)
        with self.assertRaises(ValueError): verifier._check_root(root(old), 'play', historical_preview=True)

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
