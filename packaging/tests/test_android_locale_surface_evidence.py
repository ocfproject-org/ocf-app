import contextlib
import importlib.util
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

SCRIPT = Path(__file__).resolve().parents[2] / 'tool' / 'audit_locale_surfaces.py'
spec = importlib.util.spec_from_file_location('audit_locale_surfaces', SCRIPT)
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


class InventoryTest(unittest.TestCase):
    def make(self, root, path, value):
        write = root / path
        write.parent.mkdir(parents=True, exist_ok=True)
        write.write_text(value, encoding="utf-8")

    def test_source_and_platform_sites(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            self.make(root, "lib/example.dart", """
// showDialog(context: context);
class ExamplePage extends StatelessWidget {
  Widget build(BuildContext context) {
    const log = 'showDialog is not called here';
    showDialog<void>(context: context, builder: (_) => AlertDialog(title: Text('Keep offline')));
    return PopupMenuButton<String>(tooltip: 'More options', itemBuilder: makeItems);
  }
}
""")
            self.make(root, "android/app/src/main/res/values/strings.xml",
                      '<resources><string name="download_notice">Downloading</string></resources>')
            rows = {r["id"]: r for r in audit.inventory(root) if r["kind"] != "manual"}
            self.assertEqual(sum(r["symbol"] == "showDialog" for r in rows.values()), 1)
            self.assertTrue(any(r["symbol"] == "ExamplePage" for r in rows.values()))
            self.assertTrue(any(r.get("source_literal") == "Keep offline" for r in rows.values()))
            self.assertTrue(any(r.get("source_literal") == "More options" for r in rows.values()))
            resources = [r for r in rows.values() if r["kind"] == "native-resource"]
            self.assertEqual(resources[0]["platforms"], ["android"])
            self.assertEqual(resources[0]["symbol"], "download_notice")

    def test_morning_route_family_and_manual_identity_inventory(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            for name in ("historical_morning_display", "morning_cue_picker", "morning_playback"):
                self.make(root, f"lib/{name}.dart", "Widget build() => Text('Original');")
            rows = audit.inventory(root)
            for name in ("historical_morning_display", "morning_cue_picker", "morning_playback"):
                row = next(r for r in rows if r["id"].startswith(f"lib/{name}.dart::"))
                self.assertIn("My Morning", row["entry"])
            self.assertTrue(any(r["id"] == "manual::morning-id-parity" for r in rows))

    def test_drift_distinguishes_copy_changes_from_line_offsets(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            def current(source):
                self.make(root, "lib/example.dart", source)
                return audit.snapshot(audit.inventory(root))
            original = current("Widget build() => Text('Play');")
            self.assertEqual(original, current("\n\nWidget build() => Text('Play');"))
            self.assertNotEqual(original, current("Widget build() => Text('Pause');"))
            self.assertNotEqual(original, current("Widget build() => Text('Play');\nshowDialog<void>();"))

    def test_reviewed_baseline_is_explicit_and_detects_source_drift(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            self.make(root, "lib/example.dart", "Widget build() => Text('Play');")
            baseline = root / "reviewed.json"
            baseline.write_text(json.dumps(audit.snapshot(audit.inventory(root))))
            with mock.patch.object(audit, "ROOT", root), \
                    contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                with mock.patch("sys.argv", ["audit", "check"]):
                    with self.assertRaises(SystemExit) as caught:
                        audit.main()
                    self.assertEqual(caught.exception.code, 2)
                with mock.patch("sys.argv", ["audit", "check", "--baseline", str(baseline)]):
                    self.assertEqual(audit.main(), 0)
                    self.make(root, "lib/example.dart", "Widget build() => Text('Pause');")
                    self.assertEqual(audit.main(), 1)

    def test_source_only_never_counts_as_installed_or_widget(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            rows = [{"id": "dialog", "kind": "dialog", "platforms": ["android"], "line": 1}]
            path = root / "evidence.json"
            def evaluate(data):
                self.make(root, path.name, json.dumps(data))
                return audit.evaluate(root, rows, path)
            sha = "1" * 40
            incomplete = {
                "schema": 1, "inventory_sha256": audit.fingerprint(rows),
                "source_commit": sha, "sites": {"dialog": {"es": {
                    "source": "localized", "entry": "Settings > Test", "observed_copy": "Prueba",
                }}},
            }
            result = evaluate(incomplete)
            self.assertNotIn("es/source", result)
            self.assertIn("es/android", result)
            self.assertIn("es/widget", result)
            self.assertIn("pt-BR/source", result)
            self.make(root, "test/real_fixture_test.dart", "void main() {}")
            for locale in audit.LOCALES:
                incomplete["sites"]["dialog"][locale] = {
                    "source": "unchanged-english" if locale == "en" else "localized",
                    "observed_copy": "Observed on screen", "entry": "Settings > Test",
                    "widget": "test/real_fixture_test.dart",
                    "installed": {"android": {
                        "source_commit": sha, "package_sha256": "2" * 64,
                        "run": "exact-run", "device": "emulator API 35", "result": "passed",
                    }},
                }
            self.assertFalse(evaluate(incomplete))
            incomplete["sites"]["dialog"]["es"]["installed"]["android"]["source_commit"] = "9" * 40
            self.assertIn("es/android", evaluate(incomplete))


class StrictReleaseEvidenceTest(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.root = Path(scratch.name)
        self.rows = [
            {"id": "dialog", "kind": "dialog", "platforms": ["android", "linux"]},
            {"id": "notification", "kind": "native", "platforms": ["android"]},
        ]
        self.commit = "1" * 40
        self.artifact_path = self.root / "artifacts.json"
        self.receipt_path = self.root / "evidence.json"
        self.manifest = {"schema": 1, "source_commit": self.commit, "targets": {
            "android-direct-arm64": {"platform": "android", "package_sha256": "2" * 64},
            "android-direct-x64": {"platform": "android", "package_sha256": "3" * 64},
            "linux-deb-x64": {"platform": "linux", "package_sha256": "4" * 64},
        }}
        (self.root / "test").mkdir()
        (self.root / "test/dialog_test.dart").write_text("void main() {}")
        self.evidence = {
            "schema": 2, "source_commit": self.commit,
            "inventory_sha256": audit.fingerprint(self.rows), "sites": {},
        }
        for row in self.rows:
            self.evidence["sites"][row["id"]] = {
                locale: {
                    "source": "unchanged-english" if locale == "en" else "localized",
                    "observed_copy": "Synthetic observed copy", "entry": "Settings > Test",
                    "widget": "test/dialog_test.dart",
                    "installed": {
                        platform: {
                            target: {
                                "source_commit": self.commit,
                                "package_sha256": artifact["package_sha256"],
                                "run": "synthetic-fixture", "device": "synthetic-fixture",
                                "result": "passed",
                            }
                            for target, artifact in self.manifest["targets"].items()
                            if artifact["platform"] == platform
                        } for platform in row["platforms"]
                    },
                } for locale in audit.LOCALES
            }

    def result(self):
        self.artifact_path.write_text(json.dumps(self.manifest))
        self.receipt_path.write_text(json.dumps(self.evidence))
        return audit.evaluate(self.root, self.rows, self.receipt_path,
                              artifacts=self.artifact_path, source_commit=self.commit)

    def android_proofs(self, locale):
        return self.evidence["sites"]["dialog"][locale]["installed"]["android"]

    def test_exact_distinct_installers_pass_in_the_same_locale(self):
        self.assertFalse(self.result())

    def test_disparate_hashes_cannot_pass_with_the_same_commit(self):
        self.android_proofs("es")["android-direct-arm64"]["package_sha256"] = "a" * 64
        self.android_proofs("pt-BR")["android-direct-x64"]["package_sha256"] = "2" * 64
        self.assertEqual(self.result(), {
            "es/android/android-direct-arm64": 1,
            "pt-BR/android/android-direct-x64": 1,
        })

    def test_missing_installer_or_untested_locale_never_pass(self):
        self.android_proofs("es").pop("android-direct-arm64")
        self.evidence["sites"]["dialog"].pop("pt-BR")
        missing = self.result()
        self.assertIn("es/android/android-direct-arm64", missing)
        self.assertIn("pt-BR/source", missing)
        self.assertIn("pt-BR/android/android-direct-x64", missing)
        self.assertIn("pt-BR/linux/linux-deb-x64", missing)

    def test_wrong_locale_and_wrong_platform_target_rejected(self):
        reviews = self.evidence["sites"]["dialog"]
        reviews["pt"] = reviews.pop("pt-BR")
        with self.assertRaisesRegex(ValueError, "Invalid locale rows"):
            self.result()
        reviews["pt-BR"] = reviews.pop("pt")
        self.android_proofs("es")["linux-deb-x64"] = {}
        with self.assertRaisesRegex(ValueError, "Unexpected installed target"):
            self.result()

    def test_unavailable_requires_installer_match_run_device_and_reason(self):
        proof = self.android_proofs("es")["android-direct-arm64"]
        proof.update(result="not-available", availability_reason="Feature disabled in this channel")
        self.assertFalse(self.result())
        for property, bad in (("package_sha256", "3" * 64), ("run", ""), ("device", ""),
                              ("availability_reason", " "), ("source_commit", "9" * 40)):
            with self.subTest(property=property):
                previous = proof[property]
                proof[property] = bad
                self.assertEqual(self.result(), {"es/android/android-direct-arm64": 1})
                proof[property] = previous

    def test_all_unavailable_cannot_stand_in_for_exercising_a_locale(self):
        for site in self.rows:
            proof = self.evidence["sites"][site["id"]]["pt-BR"]["installed"]["android"]
            proof["android-direct-x64"].update(
                result="not-available", availability_reason="Synthetic unavailable surface",
            )
        self.assertEqual(self.result(), {
            "pt-BR/android/android-direct-x64/no-passed-site": 1,
        })

    def test_manifest_cannot_omit_platform_or_change_commit(self):
        self.manifest["targets"].pop("linux-deb-x64")
        with self.assertRaisesRegex(ValueError, "omits inventoried platforms"):
            self.result()
        self.manifest["source_commit"] = "b" * 40
        with self.assertRaisesRegex(ValueError, "exact release commit"):
            self.result()

    def test_schema_one_draft_cannot_pass_strict_release(self):
        self.evidence["schema"] = 1
        with self.assertRaisesRegex(ValueError, "requires evidence schema 2"):
            self.result()

    def test_duplicate_targets_cannot_hide_a_different_installer(self):
        self.artifact_path.write_text(
            '{"schema":1,"source_commit":"' + self.commit + '",'
            '"targets":{"android-arm64":{},"android-arm64":{}}}'
        )
        with self.assertRaisesRegex(ValueError, "Duplicate JSON key: android-arm64"):
            audit.release_artifacts(self.artifact_path, self.rows, self.commit)


if __name__ == "__main__":
    unittest.main()
