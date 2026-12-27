"""Credential-free exact note staging, archive readback and reviewed chapter contracts."""
from pathlib import Path
from importlib import import_module
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import unittest
import warnings
from unittest.mock import patch
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "packaging"))
stage = import_module("stage-localized-release-notes")
sync = stage.sync
notes = sync.notes
VERSION = "0.1.0-alpha.302"
FEATURE = ["Test release.", "New features", "• A reviewed feature."]
MAINTENANCE = "- Maintenance release. No user-facing app changes.\n"


def chapter(version, line=MAINTENANCE):
    return f"\n## {version} — public prerelease\n\nTest release.\n\nInstallation and updates\n\n{line}"


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def review(blocks=FEATURE):
    return {"schema": 1, "chapters": [{"source_sha256": notes.fingerprint("public prerelease", blocks),
            "blocks": blocks, "locales": {locale: {"title_suffix": "— " + locale,
            "blocks": [("• " + locale + " " + block[2:]) if block.startswith("• ")
                       else locale + " " + block for block in blocks]}
            for locale in notes.SUPPORTED}}]}


class LocalizedStageTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name) / "archive"
        self.source = Path(self.temp.name) / "immutable-source"
        # Retain the real reviewed .293 translation template but use an
        # isolated English history fixture. Never depend on .300 or .302
        # remaining unpublished/missing when this PR is merged into later main.
        old_version = "0.1.0-alpha.123"
        self.base = ("# Changelog\n\n## Unreleased\n\n- Keep.\n" +
                     chapter(sync.TEMPLATE_VERSION) + chapter(old_version))
        for locale, path in sync.PACK_PATHS.items():
            actual = json.loads((ROOT / path).read_bytes())["notes"][sync.TEMPLATE_VERSION]
            prior = {"title": actual["title"].replace(sync.TEMPLATE_VERSION, old_version, 1),
                     "source_sha256": notes.fingerprint(old_version + " — public prerelease",
                                                       sync.MAINTENANCE),
                     "blocks": actual["blocks"]}
            raw = json.dumps({"schema": 1, "locale": locale,
                              "notes": {sync.TEMPLATE_VERSION: actual, old_version: prior}},
                             ensure_ascii=False, indent=2).encode() + b"\n"
            for directory in (self.root, self.source):
                dest = directory / path
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(raw)
        self.original = self.current()
        self.frozen = (self.base + chapter("0.1.0-alpha.300") + chapter(VERSION)).encode()
        (self.root / "CHANGELOG.md").write_bytes(self.frozen)

    def current(self):
        return {path: (self.root / path).read_bytes() for path in sync.PACK_PATHS.values()}

    def run_stage(self):
        return stage.materialize(self.root, VERSION, digest(self.frozen))

    def test_exact_missing_300_and_302_in_all_four_release_packs(self):
        result = self.run_stage()
        self.assertEqual(result, self.current())
        self.assertEqual((self.root / "CHANGELOG.md").read_bytes(), self.frozen)
        for locale, path in sync.PACK_PATHS.items():
            prior = json.loads(self.original[path])["notes"]
            after = json.loads(result[path])["notes"]
            self.assertEqual({k: after[k] for k in prior}, prior)
            self.assertEqual(set(after) - set(prior), {"0.1.0-alpha.300", VERSION})
            self.assertEqual(after[VERSION]["blocks"], prior[sync.TEMPLATE_VERSION]["blocks"])
            notes.validate(notes.parse_release_notes(self.frozen.decode()), json.loads(result[path]), locale)
        self.assertEqual(self.run_stage(), result)

    def test_any_locale_bad_or_feature_missing_before_any_write(self):
        path = sync.PACK_PATHS["zh-Hans"]
        broken = json.loads(self.original[path])
        broken["notes"][sync.TEMPLATE_VERSION]["source_sha256"] = "0" * 64
        (self.root / path).write_text(json.dumps(broken))
        before = self.current()
        with self.assertRaises(ValueError):
            self.run_stage()
        self.assertEqual(self.current(), before)
        (self.root / path).write_bytes(self.original[path])
        self.frozen = self.frozen.replace(chapter(VERSION).encode(),
                                          chapter(VERSION, "- A different feature.\n").encode())
        (self.root / "CHANGELOG.md").write_bytes(self.frozen)
        with self.assertRaises(ValueError):
            self.run_stage()
        self.assertEqual(self.current(), self.original)

    def test_frozen_digest_and_checkout_rejected(self):
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            stage.materialize(self.root, VERSION, "0" * 64)
        (self.root / ".git").mkdir()
        with self.assertRaisesRegex(ValueError, "disposable"):
            self.run_stage()
        self.assertEqual(self.current(), self.original)

    def test_reviewed_feature_whole_shape_versionless_and_no_historical_rewrite(self):
        self.frozen = (self.base +
                       f"\n## {VERSION} — public prerelease\n\nTest release.\n\nNew features\n\n- A reviewed feature.\n").encode()
        (self.root / "CHANGELOG.md").write_bytes(self.frozen)
        manifest = self.root / sync.FEATURE_TEMPLATE_PATH
        manifest.parent.mkdir()
        manifest.write_text(json.dumps(review(), ensure_ascii=False))
        result = self.run_stage()
        for locale, path in sync.PACK_PATHS.items():
            localized = json.loads(result[path])["notes"][VERSION]
            self.assertEqual(localized["title"], VERSION + " — " + locale)
            self.assertEqual(localized["source_sha256"], notes.fingerprint(
                VERSION + " — public prerelease", FEATURE))
            self.assertEqual(json.loads(result[path])["notes"] | json.loads(self.original[path])["notes"],
                             json.loads(result[path])["notes"])
        self.assertEqual(self.run_stage(), result)
        # Same receipt cannot authorize any extra/mixed English block.
        self.frozen += b"\nFixes\n\n- Unknown extra change.\n"
        (self.root / "CHANGELOG.md").write_bytes(self.frozen)
        with self.assertRaises(ValueError):
            self.run_stage()
        self.assertEqual(self.current(), result)

    def test_feature_manifest_invalid_and_reconciliation_guard(self):
        bad = review()
        del bad["chapters"][0]["locales"]["fr"]
        with self.assertRaisesRegex(ValueError, "four locales"):
            sync.parse_feature_templates(json.dumps(bad))
        bad = review()
        bad["chapters"][0]["source_sha256"] = "0" * 64
        with self.assertRaisesRegex(ValueError, "source receipt"):
            sync.parse_feature_templates(json.dumps(bad))
        raw = json.dumps(review(), ensure_ascii=False).encode()
        markdown = self.base + (
            f"\n## {VERSION} — public prerelease\n\nTest release.\n\nNew features\n\n- A reviewed feature.\n")
        old = {"CHANGELOG.md": self.base.encode(), sync.FEATURE_TEMPLATE_PATH: raw,
               **self.original}
        new = {"CHANGELOG.md": markdown.encode(), sync.FEATURE_TEMPLATE_PATH: raw,
               **{path: sync.reconcile_pack(markdown, old[path], locale, sync.parse_feature_templates(raw))
                  for locale, path in sync.PACK_PATHS.items()}}
        a, b = "a" * 40, "b" * 40
        def git(*args):
            if args[0] == "diff":
                return "\n".join(path for path in new if old[path] != new[path]).encode()
            ref, path = args[1].split(":", 1)
            return (old if ref == a else new)[path]
        self.assertTrue(sync.is_reconciliation(git, a, b))
        # A receipt edit is not a changelog-only synchronization.
        new[sync.FEATURE_TEMPLATE_PATH] += b"\n"
        self.assertFalse(sync.is_reconciliation(git, a, b))

    def test_zip_and_desktop_readback_exact_bytes_duplicate_missing(self):
        result = self.run_stage()
        for prefix in ("assets/flutter_assets/", "base/assets/flutter_assets/"):
            archive = self.root / "test.zip"
            members = {prefix + path: raw for path, raw in result.items()}
            members[prefix + "CHANGELOG.md"] = self.frozen
            def write(items, duplicate=None):
                with ZipFile(archive, "w") as out:
                    for path, raw in items.items():
                        out.writestr(path, raw)
                    if duplicate:
                        with warnings.catch_warnings():
                            warnings.simplefilter("ignore")
                            out.writestr(duplicate, items[duplicate])
            def check():
                stage.verify_zip(self.source, archive, prefix + "CHANGELOG.md",
                                 VERSION, self.frozen, digest(self.frozen))
            write(members)
            check()
            path = prefix + sync.PACK_PATHS["fr"]
            for bad in ({k: v for k, v in members.items() if k != path},
                        {**members, path: b"tampered"}):
                write(bad)
                with self.assertRaises(ValueError):
                    check()
            write(members, duplicate=path)
            with self.assertRaises(ValueError):
                check()
        verifier = import_module("verify-release-candidate")
        prefix = "data/flutter_assets/"
        rows = [(prefix + path, raw, True, len(raw)) for path, raw in result.items()]
        with patch.dict(os.environ, {"OCF_BUNDLED_SHA256": digest(self.frozen)}):
            verifier.verify_desktop_localized_notes(prefix, rows, lambda raw, limit: raw[:limit],
                                                    self.frozen, VERSION, source_root=self.source)
            with self.assertRaises(ValueError):
                verifier.verify_desktop_localized_notes(prefix, rows[:-1], lambda raw, limit: raw[:limit],
                                                        self.frozen, VERSION, source_root=self.source)

    def test_workflow_ordinary_only_after_frozen_notes_and_readback_before_upload(self):
        text = (ROOT / ".github/workflows/app-release-candidates.yml").read_text()
        stage_call = 'python3 packaging/stage-localized-release-notes.py stage "$work" "$VERSION" "$OCF_BUNDLED_SHA256"'
        verify_call = 'python3 packaging/stage-localized-release-notes.py verify-zip "$PWD" "$file" "$member" "$VERSION"'
        self.assertIn('if [[ "$joint" == true && "$FORMAT" != preview-apk && "$OCF_REQUIRE_BUNDLED_SNAPSHOT" == true ]]; then', text)
        self.assertLess(text.index('cp -- "$out/bundled-changelog.md" "$work/CHANGELOG.md"'), text.index(stage_call))
        self.assertLess(text.index(stage_call), text.index('case "$FORMAT" in', text.index(stage_call)))
        self.assertLess(text.index('unzip -p "$file" "$member" | cmp - "$out/bundled-changelog.md"'), text.index(verify_call))
        self.assertLess(text.index(verify_call), text.index('- id: upload-apk'))
        self.assertEqual(text.count(stage_call), 1)
        self.assertEqual(text.count(verify_call), 1)

    def test_cli_stages_real_frozen_entry(self):
        subprocess.run([sys.executable, str(ROOT / "packaging/stage-localized-release-notes.py"),
                        "stage", str(self.root), VERSION, digest(self.frozen)], check=True)
        self.assertEqual(self.current(), self.run_stage())

if __name__ == "__main__":
    unittest.main()
