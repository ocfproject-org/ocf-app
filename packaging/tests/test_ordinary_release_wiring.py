# SPDX-License-Identifier: Apache-2.0
"""Static and fail-closed contract tests: no SDK, Gradle, signer, or release needed."""
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile
import textwrap
import unittest

ROOT = Path(__file__).resolve().parents[2]
PACKAGING = ROOT / "packaging"
WORKFLOW = ROOT / ".github/workflows/app-release-candidates.yml"
WORKFLOW_PATCH = PACKAGING / "ordinary-release-workflow.patch"


def run(*args, env=None):
    return subprocess.run(args, cwd=ROOT, env=env, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)


def proposed_workflow():
    # Verify the actual activation candidate without dispatching releases.
    return WORKFLOW.read_text()


class OrdinaryReleaseWiringTests(unittest.TestCase):
    def test_shell_entrypoints_parse(self):
        for name in ("build-android-eyes-open-preview.sh", "rehearse-play-aab.sh",
                     "stage-regular-locale-payload.sh", "check-regular-android-package.sh"):
            with self.subTest(script=name):
                result = run("bash", "-n", str(PACKAGING / name))
                self.assertEqual(result.returncode, 0, result.stderr)

    def test_incomplete_joint_options_fail_before_any_tool(self):
        with tempfile.TemporaryDirectory() as temp:
            env = {**os.environ, "FLUTTER_SDK": temp, "ANDROID_HOME": temp,
                   "GRADLE_BIN": temp + "/must-not-run", "SOURCE_DATE_EPOCH": "1"}
            play = str(PACKAGING / "rehearse-play-aab.sh")
            preview = str(PACKAGING / "build-android-eyes-open-preview.sh")
            for args, message in (
                (["bash", play, temp, "--regular-locale-payload", temp], "Ordinary locale Play requires"),
                (["bash", play, temp, "--source-revision", "a" * 40], "Ordinary locale Play requires"),
                (["bash", preview, temp, temp, "0.1.0-alpha.1", "1", "arm64",
                  "--regular-locale-payload", temp], "Ordinary locale Preview requires"),
                (["bash", preview, temp, temp, "0.1.0-alpha.1", "1", "arm64-x64",
                  "--github-direct-signing-input"], "requires a separate single-ABI input"),
            ):
                with self.subTest(args=args):
                    response = run(*args, env=env)
                    self.assertNotEqual(response.returncode, 0)
                    self.assertIn(message, response.stderr)
                    self.assertNotIn("must-not-run", response.stderr)

    def test_source_policy_admits_exact_verified_desktop_locales(self):
        policy = json.loads((PACKAGING / "ordinary-release-capabilities.json").read_text())
        self.assertEqual(policy, {"schema": 1,
                                  "android_regular_locale_renderer": "es-pt-BR-fr-zh-Hans-measured-v3",
                                  "linux_renderer": "measured-v1",
                                  "desktop_regular_locale": "es-pt-BR-fr-zh-Hans-v3",
                                  "desktop_guided": "qualified-current-package-v1"})

    def test_changed_workflow_shell_blocks_parse(self):
        text = proposed_workflow()
        for start, end in (
            ("- name: Build and inspect the versioned Debian package", "- id: upload"),
            ("- name: Prepare pinned locale projector dependencies", "- name: Verify unsigned package"),
            ("- name: Verify unsigned package, keep only signing inputs", "- id: upload-apk"),
        ):
            body = text.split(start, 1)[1].split(end, 1)[0].split("run: |\n", 1)[1]
            # A successor may insert another YAML step before the old end
            # marker. Parse the actual current step, never a later YAML body.
            body = re.split(r"(?m)^      - ",body,maxsplit=1)[0]
            body = textwrap.dedent(body)
            # GitHub expression substitution precedes shell parsing.
            body = re.sub(r"\$\{\{.*?\}\}", "1", body)
            result = run("bash", "-n", "-c", body)
            self.assertEqual(result.returncode, 0, result.stderr)

    def test_proposed_workflow_keeps_release_and_distribution_boundaries(self):
        text = proposed_workflow()
        self.assertIn('branches: [main, feat/automatic-release-train, "fix/release-*"]', text)
        self.assertIn('["apk","aab","preview-arm64","preview-x64"]', text)
        self.assertIn("prepare_joint_payload play \"$BUILD\" arm64-x64", text)
        self.assertIn('prepare_joint_payload github-preview "$((2000 + 10#$BUILD))" "$abi"', text)
        self.assertIn('grep -Fq \'prepare_joint_payload()\' "$work/.github/workflows/app-release-candidates.yml"', text)
        self.assertIn('refs/heads/fix/release-ordinary-capability-rehearsal-20261224', text)
        self.assertIn("--github-direct-signing-input --experimental-visual-sources", text)
        self.assertIn("--fetch --measured-regular", text)
        self.assertIn('OCF_LINUX_EXPERIMENTAL_VISUAL_SOURCES="$experimental"', text)
        self.assertIn('bash packaging/check-linux-measured-engine.sh "$unpacked/usr/lib/ocf-preview/lib/libocf_engine.so"', text)
        self.assertIn('[[ "$FORMAT" == preview-apk && "$GITHUB_EVENT_NAME" == workflow_dispatch ]]', text)
        self.assertIn('if: matrix.format == \'preview-apk\'', text)
        self.assertIn('unzip -p "$file" "$member" | cmp - "$out/bundled-changelog.md"', text)
        self.assertIn('locale-package-receipt.json', text)
        self.assertIn("Publish only verified desktop installers from main", text)
        self.assertIn('bash packaging/fdroid/build-unsigned.sh "$work" "$VERSION" "$BUILD" --online', text)
        self.assertNotIn("apksigner sign", text)
        self.assertNotIn("jarsigner ", text)

    def test_ordinary_desktop_locales_are_fail_closed_and_independent(self):
        text = proposed_workflow()
        rehearsal = "refs/heads/fix/release-desktop-locale-activation-20261224"
        linux = text.split("  linux:\n", 1)[1].split("  windows:\n", 1)[0]
        windows = text.split("  windows:\n", 1)[1].split("  android:\n", 1)[0]
        verify = text.split("  verify-desktop:\n", 1)[1].split("  windows-setup:\n", 1)[0]
        setup = text.split("  windows-setup:\n", 1)[1].split("  publish-desktop:\n", 1)[0]
        for part in (linux, windows, verify):
            self.assertIn(rehearsal, part)
            self.assertIn("REQUIRE_DESKTOP_LOCALES", part)
            self.assertIn("OCF_BUNDLED_SHA256", part)
            self.assertIn("desktop_regular_locale", part)
        self.assertIn('OCF_ORDINARY_DESKTOP_LOCALES="$desktop_locales"', linux)
        self.assertIn("--channel github-windows-preview", windows)
        self.assertIn("-StagedLocaleSource", windows)
        self.assertIn('locale_args=(--locale-source "$SOURCE" --locale-build "$BUILD")', verify)
        self.assertIn('"${locale_args[@]}" || return 1', verify)
        self.assertIn('test "$verified" -gt 0', verify)
        self.assertIn(rehearsal, setup)
        self.assertIn("already-verified ZIP", setup)
        for name in ("publish-desktop", "publish-windows-setup", "tag", "freeze-plan"):
            part = re.split(r"\n  [a-z][a-z0-9-]*:\n", text.split("  " + name + ":\n", 1)[1], maxsplit=1)[0]
            self.assertIn("refs/heads/main", part)
            self.assertNotIn(rehearsal, part)

    def test_both_build_helpers_pass_exact_receipt_and_package_checks(self):
        for name, channel in (("build-android-eyes-open-preview.sh", "github-preview"),
                              ("rehearse-play-aab.sh", "play")):
            with self.subTest(script=name):
                source = (PACKAGING / name).read_text()
                self.assertIn("register-regular-locale-payload.py", source)
                self.assertIn("--app-revision", source)
                self.assertNotIn("--test-use-receipt-identity", source)
                self.assertIn("-Pocf-regular-locale-channel=" + channel, source)
                self.assertIn("-Pocf-regular-locale-receipt-sha256=$locale_digest", source)
                self.assertIn("-Pocf-regular-locale-app-revision=$locale_revision", source)
                self.assertIn("OCF_REGULAR_LOCALE_PAYLOAD=true", source)
                self.assertIn("OCF_MAIN_PROJECTM_ANALYSIS=true", source)
                self.assertIn("check-regular-android-package.sh", source)
                self.assertIn("unset OCF_ANDROID_SIGNING_DIR", source)
        play = (PACKAGING / "rehearse-play-aab.sh").read_text()
        self.assertIn(":app:bundleRelease", play)
        self.assertIn("base/manifest/AndroidManifest.xml", play)
        self.assertIn("Unexpected signature", play)
