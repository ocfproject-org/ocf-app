# SPDX-License-Identifier: Apache-2.0
"""Synthetic package/proof contract tests; no provider or release authorization."""
import copy
import hashlib
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

M = runpy.run_path(str(Path(__file__).resolve().parents[1] / "audio-sources/ordinary-desktop-sources.py"))
ROOT = M["ROOT"]
SRC = "a" * 40
VER = "0.1.0-alpha.999"
RUN = "123"
ATTEMPT = "2"


class OrdinarySourcesTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.path = Path(self.tmp.name)

    def bridge(self, platform):
        lib = b"native synthetic bridge"
        notices = {"mega-sdk-license.txt": b"synthetic upstream notice",
                   "vcpkg/icu.txt": b"synthetic dependency notice"}
        target = M["TARGETS"][platform]
        return {"schema": 1, "provider": "mega", "app_source": SRC,
                "source_files": {f.relative_to(ROOT).as_posix(): M["digest"](f) for f in
                                 sorted((ROOT / "native/audio_sources").iterdir())
                                 if f.is_file() and f.suffix in (".h", ".cpp", ".txt")},
                **M["PINNED"]["PINS"], "target": target, "library": M["PINNED"]["LIB"][target],
                "sha256": hashlib.sha256(lib).hexdigest(),
                "notices": {k: hashlib.sha256(v).hexdigest() for k, v in notices.items()}}, lib, notices

    def fixture(self, platform="windows", mutate=None):
        bridge, lib, notices = self.bridge(platform)
        base = "usr/lib/ocf-preview/" if platform == "linux" else ""
        prefix = base + "data/ocf_audio_sources_notices/"
        files = {base + ("lib/" if platform == "linux" else "") + bridge["library"]: lib,
                 prefix + "bridge-receipt.json": M["canonical"](bridge),
                 **{prefix + k: v for k, v in notices.items()}}
        if mutate:
            mutate(files)
        package = self.path / ("candidate.deb" if platform == "linux" else "candidate.zip")
        if platform == "windows":
            with ZipFile(package, "w") as z:
                for key, val in files.items():
                    z.writestr(key, val)
        else:
            root = self.path / "deb"
            (root / "DEBIAN").mkdir(parents=True)
            (root / "DEBIAN/control").write_text("Package: test-sources\nVersion: 1\nArchitecture: amd64\nMaintainer: test <test@example.invalid>\nDescription: synthetic package\n")
            for key, val in files.items():
                path = root / key
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(val)
            subprocess.run(["dpkg-deb", "--build", str(root), str(package)], check=True, stdout=subprocess.DEVNULL)
        proof = {**M["identity"](SRC, platform, VER, RUN, ATTEMPT),
                 "package_sha256": M["digest"](package), "bridge": bridge,
                 "native": M["NATIVE"], "ui": M["UI"][platform]}
        return package, proof

    def verify(self, package, proof, platform="windows"):
        M["verify"](package, proof, SRC, platform, VER, RUN, ATTEMPT)

    def test_held_default_historical_and_current_candidate(self):
        held = self.path / "held-gate.json"
        held.write_text(json.dumps({"schema": 1, "activation": "held", "reviewed_feature": None}))
        self.assertFalse(M["enabled"](held))
        self.assertFalse(M["enabled"](self.path / "absent"))
        # Candidate preparation selects the independently reviewed feature.
        # Package proof and production admission remain separately required.
        self.assertTrue(M["enabled"]())

    def test_bad_activation_rejected(self):
        p = self.path / "gate.json"
        for value in ({"schema": 1, "activation": "held", "reviewed_feature": SRC},
                      {"schema": 1, "activation": "reviewed-ordinary", "reviewed_feature": SRC},
                      {"schema": 1, "activation": "unknown", "reviewed_feature": None}):
            p.write_text(json.dumps(value))
            with self.assertRaises(ValueError):
                M["enabled"](p)

    def test_keyboard_preflight_routes_only_exact_reviewed_windows_main(self):
        source = M["git"]("rev-parse", "HEAD")
        env = {"GITHUB_ACTIONS": "true", "RUNNER_ENVIRONMENT": "github-hosted",
               "GITHUB_REPOSITORY": "ocfproject-org/ocf-app", "GITHUB_EVENT_NAME": "push",
               "GITHUB_REF": "refs/heads/main", "GITHUB_REF_PROTECTED": "true",
               "GITHUB_SHA": source, "RUNNER_OS": "Windows", "GITHUB_JOB": "windows",
               "SOURCE": source, "GITHUB_WORKFLOW_REF": "ocfproject-org/ocf-app/.github/workflows/app-release-candidates.yml@refs/heads/main"}
        with patch.object(M["host_platform"], "system", return_value="Windows"):
            with patch.dict(os.environ, env, clear=True):
                M["keyboard_preflight_scope"](source)
                with self.assertRaises(ValueError):
                    M["keyboard_preflight_scope"]("b" * 40)
            for key in env:
                invalid = {**env, key: "invalid"}
                with self.subTest(key=key), patch.dict(os.environ, invalid, clear=True), self.assertRaises(ValueError):
                    M["keyboard_preflight_scope"](source)
        with patch.dict(os.environ, env, clear=True), patch.object(M["host_platform"], "system", return_value="Linux"), self.assertRaises(ValueError):
            M["keyboard_preflight_scope"](source)

    def test_exact_windows_package(self):
        self.verify(*self.fixture())

    @unittest.skipUnless(shutil.which("dpkg-deb"), "Linux package tooling")
    def test_exact_debian_package(self):
        self.verify(*self.fixture("linux"), platform="linux")

    def test_wrong_identity_and_missing_runtime(self):
        package, proof = self.fixture()
        for field, wrong in (("source", "b" * 40), ("version", "0.1.0-alpha.998"),
                             ("run", "124"), ("attempt", "1"), ("platform", "linux"),
                             ("package_sha256", "0" * 64), ("native", {}), ("ui", {})):
            invalid = {**proof, field: wrong}
            with self.subTest(field=field), self.assertRaises(ValueError):
                self.verify(package, invalid)

    def test_provider_transfer_not_claimed(self):
        package, proof = self.fixture()
        for field in ("native", "ui"):
            invalid = copy.deepcopy(proof)
            invalid[field]["providerNetworkTransfer"] = "passed"
            with self.assertRaises(ValueError):
                self.verify(package, invalid)

    def test_actual_packaged_library_and_notices_required(self):
        prefix = "data/ocf_audio_sources_notices/"
        mutations = (lambda f: f.pop("ocf_desktop_audio_sources.dll"),
                     lambda f: f.update({"ocf_desktop_audio_sources.dll": b"changed"}),
                     lambda f: f.pop(prefix + "mega-sdk-license.txt"),
                     lambda f: f.update({prefix + "vcpkg/icu.txt": b"changed"}),
                     lambda f: f.update({prefix + "unreviewed.txt": b"extra"}),
                     lambda f: f.update({prefix + "bridge-receipt.json": b"{}"}))
        for mutate in mutations:
            with self.subTest(mutate=mutate), self.assertRaises(ValueError):
                self.verify(*self.fixture(mutate=mutate))

    def test_receipt_must_match_exact_native_source_and_pins(self):
        package, proof = self.fixture()
        for key, val in (("sdk", SRC), ("target", "linux-x64"), ("source_files", {})):
            invalid = copy.deepcopy(proof)
            invalid["bridge"][key] = val
            with self.assertRaises(ValueError):
                self.verify(package, invalid)

    def test_extracted_linux_smoke_private_session_and_diagnostic_not_admitted(self):
        smoke = (ROOT / "packaging/smoke-release-deb.sh").read_text()
        for anchor in ('XDG_RUNTIME_DIR="$work/profile/runtime"', 'dbus-run-session -- bash',
                       'xprop -id "$window" _NET_WM_PID', 'Map State: IsViewable',
                       '"_NET_WM_PID(CARDINAL) = $child"', '"$matched" == 1',
                       'kill -0 "$child"', 'Ambiguous owned extracted windows'):
            self.assertIn(anchor, smoke)
        self.assertIn('dpkg-deb -x "$package" "$work/extracted"', smoke)
        workflow = (ROOT / ".github/workflows/app-release-candidates.yml").read_text()
        linux = workflow.split("  linux:\n", 1)[1].split("  windows-sources-sdk:\n", 1)[0]
        self.assertLess(linux.index('bash packaging/smoke-release-deb.sh'), linux.index('- id: upload'))
        self.assertIn('if: failure() && steps.sources-mode.outputs.enabled', linux)
        self.assertIn('name: ocf-linux-failed-diagnostic-', linux)
        self.assertNotIn('name: ocf-linux-failed-diagnostic-', workflow.split('  verify-desktop:\n', 1)[1])

    def test_existing_independent_promotion_pipeline_stays_bound(self):
        text = (ROOT / ".github/workflows/app-release-candidates.yml").read_text()
        linux = text.split("  linux:\n", 1)[1].split("  windows-sources-sdk:\n", 1)[0]
        windows = text.split("  windows:\n", 1)[1].split("  android:\n", 1)[0]
        verify = text.split("  verify-desktop:\n", 1)[1].split("  windows-setup:\n", 1)[0]
        sdk = text.split("  windows-sources-sdk:\n", 1)[1].split("  windows:\n", 1)[0]
        self.assertIn("runs-on: windows-2022", sdk)
        self.assertIn("ordinary-desktop-sources.py prepare", sdk)
        self.assertIn("ordinary-desktop-sources.py prepare", linux)
        self.assertNotIn("ordinary-desktop-sources.py prepare", windows)
        self.assertIn("runs-on: windows-2025", windows)
        self.assertIn("windows-sources-sdk]", windows)
        self.assertIn("needs.windows-sources-sdk.outputs.artifact-digest", windows)
        self.assertIn("windows-sources-sdk-artifact.py", windows)
        self.assertLess(windows.index("windows-sources-sdk-artifact.py"), windows.index("isolated-windows-native-sources-proof.py"))
        self.assertIn("windows-guided-held-package-ui.ps1", windows)
        for part in (linux, windows):
            self.assertIn("stage-desktop-sources.py --prepared", part)
            self.assertIn("ordinary-desktop-sources.py record", part)
            self.assertLess(part.index("ordinary-desktop-sources.py record"), part.index("- id: upload"))
        self.assertIn("actions/artifacts/$proof_id", verify)
        self.assertIn(".workflow_run.head_sha == $source", verify)
        self.assertIn("ordinary-desktop-sources.py verify", verify)
        self.assertIn("linux-installed-admission.sh", verify)
        self.assertIn("test \"$verified\" -gt 0", verify)
        self.assertLess(verify.index("ordinary-desktop-sources.py verify"), verify.index('cp -- "$work/$platform/"* "$stage/"'))


if __name__ == "__main__":
    unittest.main()
