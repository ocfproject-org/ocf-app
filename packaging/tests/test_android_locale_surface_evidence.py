import contextlib
import importlib.util
import hashlib
import io
import json
from pathlib import Path
import subprocess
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


class TargetEvidenceTest(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory()
        self.addCleanup(scratch.cleanup)
        self.out = Path(scratch.name)
        self.root = self.out / "source"
        self.root.mkdir()
        self.git("init", "-q")
        (self.root / "test").mkdir()
        (self.root / "test/dialog_test.dart").write_text("void main() {}")
        resource = self.root / "lib/l10n"
        resource.mkdir(parents=True)
        for locale in ("en", "es", "pt", "pt_BR"):
            (resource / f"app_{locale}.arb").write_text('{"example":"fixture"}')
        (self.root / ".gitignore").write_text("test/ignored.dart\n")
        self.git("add", "test", "lib", ".gitignore")
        self.git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
                 "-c", "commit.gpgsign=false",
                 "commit", "-qm", "fixture")
        self.commit = self.git("rev-parse", "HEAD").strip()
        self.package = self.out / "candidate.deb"
        self.package.write_bytes(b"synthetic package bytes")
        self.digest = hashlib.sha256(self.package.read_bytes()).hexdigest()
        self.target = "linux-deb-x64"
        self.manifest = {"schema": 1, "source_commit": self.commit, "targets": {
            self.target: {"platform": "linux", "package_sha256": self.digest},
        }}
        self.rows = audit.inventory(self.root)
        self.evidence = {
            "schema": 2, "source_commit": self.commit,
            "inventory_sha256": audit.fingerprint(self.rows), "sites": {},
        }
        for row in self.rows:
            self.evidence["sites"][row["id"]] = {
                locale: {
                    "source": "unchanged-english" if locale == "en" else "localized",
                    "observed_copy": "Synthetic observed copy", "entry": "Real route",
                    "widget": "test/dialog_test.dart",
                    "installed": {"linux": {self.target: {
                        "source_commit": self.commit, "package_sha256": self.digest,
                        "run": "fixture-run", "device": "fixture-linux", "result": "passed",
                    }}},
                } for locale in audit.LOCALES
            }
        self.artifact_path = self.out / "artifacts.json"
        self.receipt_path = self.out / "evidence.json"
        self.baseline_path = self.out / "baseline.json"
        self.baseline_path.write_text(json.dumps(audit.snapshot(self.rows)))

    def git(self, *args):
        return subprocess.check_output(
            ["git", "-C", str(self.root), *args], text=True,
            stderr=subprocess.DEVNULL,
        )

    def write(self):
        self.artifact_path.write_text(json.dumps(self.manifest))
        self.receipt_path.write_text(json.dumps(self.evidence))

    def result(self, target=None, package=None, source_commit=None, rows=None):
        self.write()
        return audit.evaluate_target(
            self.root, self.rows if rows is None else rows, self.receipt_path,
            artifacts=self.artifact_path, source_commit=source_commit or self.commit,
            target=target or self.target, package=package or self.package,
        )

    def proof(self, site="manual::first-run", locale="es"):
        return self.evidence["sites"][site][locale]["installed"]["linux"][self.target]

    def test_selected_linux_passes_without_siblings_global_stays_strict(self):
        self.assertFalse(self.result())
        with self.assertRaisesRegex(ValueError, "omits inventoried platforms"):
            audit.evaluate(self.root, self.rows, self.receipt_path,
                           artifacts=self.artifact_path, source_commit=self.commit)
        # A sibling listed without evidence is still not qualified.
        self.manifest["targets"]["windows-zip-x64"] = {
            "platform": "windows", "package_sha256": self.digest,
        }
        self.assertFalse(self.result())
        self.manifest["targets"]["linux-sibling-x64"] = {
            "platform": "linux", "package_sha256": self.digest,
        }
        self.assertFalse(self.result())
        self.assertIn("es/linux/linux-sibling-x64", self.result(target="linux-sibling-x64"))
        missing = self.result(target="windows-zip-x64")
        self.assertIn("es/windows/windows-zip-x64", missing)
        with self.assertRaisesRegex(ValueError, "omits selected target"):
            self.result(target="apple-ios-arm64")

    def test_source_package_digest_and_full_inventory_are_independent(self):
        self.package.write_bytes(b"changed bytes")
        with self.assertRaisesRegex(ValueError, "digest differs"):
            self.result()
        self.package.write_bytes(b"synthetic package bytes")
        self.proof()["package_sha256"] = "a" * 64
        self.assertIn("es/linux/linux-deb-x64", self.result())
        self.proof()["package_sha256"] = self.digest
        self.proof()["source_commit"] = "9" * 40
        self.assertIn("es/linux/linux-deb-x64", self.result())
        self.proof()["source_commit"] = self.commit
        with self.assertRaisesRegex(ValueError, "exact clean source commit"):
            self.result(source_commit="9" * 40)
        with self.assertRaisesRegex(ValueError, "complete current inventory"):
            self.result(rows=self.rows[:-1])
        self.evidence["inventory_sha256"] = "a" * 64
        with self.assertRaisesRegex(ValueError, "inventory digest"):
            self.result()

    def test_each_required_route_requires_actual_pass_in_each_language(self):
        for site in sorted(audit.TARGET_REQUIRED_SITES):
            for locale in audit.LOCALES:
                with self.subTest(site=site, locale=locale):
                    proof = self.proof(site, locale)
                    proof.update(result="not-available", availability_reason="fixture unavailable")
                    self.assertEqual(self.result(), {
                        f"{locale}/linux/{self.target}/{site}/required-passed": 1,
                    })
                    proof["result"] = "passed"
                    proof.pop("availability_reason")
        # Recomputed partial inventory cannot drop a mandatory site.
        rows = [row for row in self.rows if row["id"] != "manual::first-run"]
        self.evidence["inventory_sha256"] = audit.fingerprint(rows)
        self.evidence["sites"].pop("manual::first-run")
        with self.assertRaisesRegex(ValueError, "complete current inventory"):
            self.result(rows=rows)

    def test_optional_unavailability_requires_exact_target_evidence(self):
        proof = self.proof("manual::missing-availability")
        proof.update(result="not-available", availability_reason="fixture unsupported capability")
        self.assertFalse(self.result())
        for key, value in (("run", ""), ("device", ""), ("availability_reason", ""),
                           ("source_commit", "a" * 40), ("package_sha256", "b" * 64)):
            with self.subTest(key=key):
                old = proof[key]
                proof[key] = value
                self.assertEqual(self.result(), {"es/linux/linux-deb-x64": 1})
                proof[key] = old

    def test_missing_language_and_wrong_platform_never_qualify(self):
        self.evidence["sites"]["manual::first-run"].pop("pt-BR")
        self.assertIn("pt-BR/linux/linux-deb-x64", self.result())
        installed = self.evidence["sites"]["manual::first-run"]["es"]["installed"]
        installed["windows"] = installed.pop("linux")
        with self.assertRaisesRegex(ValueError, "wrong platform"):
            self.result()

    def test_exact_clean_checkout_and_actual_package_required(self):
        path = self.root / "test/dialog_test.dart"
        path.write_text("changed")
        with self.assertRaisesRegex(ValueError, "exact clean source commit"):
            self.result()
        self.git("checkout", "--", "test/dialog_test.dart")
        self.package.write_bytes(b"")
        with self.assertRaisesRegex(ValueError, "nonempty regular local file"):
            self.result()

    def test_ignored_untracked_fixture_cannot_replace_source_widget(self):
        (self.root / "test/ignored.dart").write_text("void main() {}")
        row = self.evidence["sites"]["manual::first-run"]["es"]
        row["widget"] = "test/ignored.dart"
        self.assertEqual(self.result(), {"es/widget": 1})

    def test_cli_target_only_and_baseline_drift(self):
        self.write()
        argv = ["audit", "target", "--target", self.target, "--package", str(self.package),
                "--evidence", str(self.receipt_path), "--artifacts", str(self.artifact_path),
                "--source-commit", self.commit, "--baseline", str(self.baseline_path)]
        with mock.patch.object(audit, "ROOT", self.root), mock.patch("sys.argv", argv), \
                contextlib.redirect_stdout(io.StringIO()) as stdout, \
                contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(audit.main(), 0)
            self.assertIn(f"Target evidence complete: {self.target}", stdout.getvalue())
            self.assertIn("No other target qualified", stdout.getvalue())
            self.assertNotIn("Inventory evidence complete.", stdout.getvalue())
            self.baseline_path.write_text(json.dumps({"sites": [], "sha256": "a" * 64}))
            self.assertEqual(audit.main(), 1)


if __name__ == "__main__":
    unittest.main()
