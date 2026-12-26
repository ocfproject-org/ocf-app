# SPDX-License-Identifier: Apache-2.0
import copy
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import portable_locale_admission as admission


class PortableAdmissionTest(unittest.TestCase):
    def setUp(self):
        self.work = tempfile.TemporaryDirectory()
        self.addCleanup(self.work.cleanup)
        self.root = Path(self.work.name)
        self.files = {}
        for name in admission.required_assets():
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(name, encoding="utf-8")
            self.files[name] = admission.file_digest(path)
        self.registry = self.root / "registry.json"
        self.registry.write_text(json.dumps({
            "schema": 1, "core_revision": "2" * 40, "locales": {
                tag: {
                    "language": choice, "prefix": prefix,
                    "personal": self.files[f"assets/personal/provisional/{tag}.json"],
                    "morning": self.files[f"assets/practice/morning-cues-{tag}.json"],
                    "affirmations": self.files[f"assets/practice/affirmations-{tag}.json"],
                }
                for tag, choice, prefix in (
                    ("es", "spanish", "ACTIVA"), ("pt-BR", "brazilianPortuguese", "ATIVE")
                )
            }
        }), encoding="utf-8")
        ids = ("first-run", "language-persistence", "browse-assets",
               "preparation-learning", "help-assets")
        self.sites = [
            {"id": f"manual::{name}", "platforms": ["linux", "windows", "macos", "ios"],
             "kind": "manual"}
            for name in sorted(ids)
        ]
        self.inv_sha = admission.hash_bytes(json.dumps(
            self.sites, sort_keys=True, ensure_ascii=False,
        ).encode())
        self.plan = {
            "schema": 1, "status": "provisional", "target": {
                "platform": "linux", "architecture": "x64", "channel": "linux-direct",
            },
            "version": "0.1.0-alpha.240", "locales": ["es", "pt-BR"], "revisions": {
                "app": "1" * 40, "core": "2" * 40, "audio": "3" * 40, "website": "4" * 40,
            }, "inventory_sha256": self.inv_sha, "registry_sha256": admission.file_digest(self.registry),
            "assets": self.files,
        }

    def read(self, data, digest=None):
        path = self.root / "plan.json"
        path.write_text(json.dumps(data), encoding="utf-8")
        return admission.read_plan(path, digest or admission.file_digest(path))

    def test_frozen_registry_and_exact_complete_asset_inventory(self):
        plan = self.read(self.plan)
        admission.verify_registry(plan, self.registry)
        admission.verify_assets(plan, self.root)
        with self.assertRaisesRegex(ValueError, "frozen"):
            self.read(self.plan, "f" * 64)
        (self.root / "assets/personal/en-US.json").write_text("changed", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "asset digest mismatch"):
            admission.verify_assets(plan, self.root)
        (self.root / "assets/personal/en-US.json").write_text("assets/personal/en-US.json", encoding="utf-8")
        (self.root / "assets/personal/provisional/es.json").unlink()
        with self.assertRaisesRegex(ValueError, "Missing staged asset"):
            admission.verify_assets(plan, self.root)

    def test_no_store_or_android_receipt_and_no_simulator_target(self):
        for target in (
            {"platform": "android", "architecture": "arm64", "channel": "android-preview-locale"},
            {"platform": "ios", "architecture": "x64", "channel": "ios-personal-signing"},
            {"platform": "macos", "architecture": "arm64", "channel": "app-store"},
            {"platform": "linux", "architecture": "arm64", "channel": "linux-direct"},
        ):
            with self.subTest(target=target), self.assertRaises(ValueError):
                self.read({**self.plan, "target": target})
        with self.assertRaises(ValueError):
            admission.read_json(b'{"schema":1,"schema":2}')

    def test_target_gate_missing_sibling_does_not_hold_linux(self):
        receipt = {"inventory_sha256": self.inv_sha, "sites": self.sites}
        fixture = self.root / "test/real_test.dart"
        fixture.parent.mkdir()
        fixture.write_text("void main() {}", encoding="utf-8")
        package = "a" * 64
        evidence = {
            "schema": 1, "source_commit": "1" * 40, "inventory_sha256": self.inv_sha,
            "sites": {
                row["id"]: {
                    locale: {
                        "source": "unchanged-english" if locale == "en" else "localized",
                        "entry": "real entry", "observed_copy": "real text", "widget": "test/real_test.dart",
                        "installed": {"linux": {
                            "source_commit": "1" * 40, "package_sha256": package,
                            "run": "real run", "device": "Linux x64", "result": "passed",
                        }},
                    }
                    for locale in ("en", "es", "pt-BR")
                }
                for row in self.sites
            },
        }
        self.assertFalse(admission.verify_target_evidence(self.plan, receipt, evidence, package, self.root))
        detached = {**self.plan, "target": {
            "platform": "windows", "architecture": "x64", "channel": "windows-direct",
        }}
        self.assertTrue(admission.verify_target_evidence(detached, receipt, evidence, package, self.root))
        self.assertTrue(admission.verify_target_evidence(self.plan, receipt, evidence, "b" * 64, self.root))
        modified = copy.deepcopy(receipt)
        modified["sites"].pop()
        with self.assertRaisesRegex(ValueError, "frozen digest"):
            admission.verify_target_evidence(self.plan, modified, evidence, package, self.root)
        proof = evidence["sites"]["manual::first-run"]["es"]["installed"]["linux"]
        proof.update(result="not-available", availability_reason="No device at hand")
        self.assertTrue(admission.verify_target_evidence(self.plan, receipt, evidence, package, self.root))


if __name__ == "__main__":
    unittest.main()
