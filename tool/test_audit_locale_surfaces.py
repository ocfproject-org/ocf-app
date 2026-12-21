import json
from pathlib import Path
import tempfile
import unittest

import audit_locale_surfaces as audit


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


if __name__ == "__main__":
    unittest.main()
