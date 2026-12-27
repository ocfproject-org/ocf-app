# SPDX-License-Identifier: Apache-2.0
"""Check the exact localized changelog admission contract used for app assets."""
from copy import deepcopy
import hashlib
from importlib import import_module
import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "packaging"))
verifier = import_module("check-localized-release-notes")
VERSION = "0.1.0-alpha.247"
HEADING = f"{VERSION} — public prerelease"
BUNDLED = f"## {HEADING}\n\nTest release.\n\n- Maintenance release. No user-facing app changes.\n"
DIGEST = "0f7d32af555aa87f109adcd1fe9fd40ca0027eeffabdef1f36f1defc04ed4975"


def pack(locale):
    return json.loads((ROOT / "assets/help" / f"release-notes-{locale}.json").read_text(encoding="utf-8"))


class LocalizedReleaseNotesContractTest(unittest.TestCase):
    def test_all_checked_in_english_entries_bind_to_each_real_full_archive(self):
        source = verifier.parse_release_notes((ROOT / "CHANGELOG.md").read_text(encoding="utf-8"))
        self.assertGreaterEqual(len(source), 49)
        for locale in verifier.SUPPORTED:
            with self.subTest(locale=locale):
                translations = pack(locale)
                self.assertGreaterEqual(len(translations["notes"]), 146)
                verifier.validate(source, translations, locale)

    def test_exact_published_target_and_extra_archive_entries(self):
        source = verifier.parse_release_notes(BUNDLED)
        self.assertEqual(verifier.fingerprint(HEADING, source[VERSION]["blocks"]), DIGEST)
        for locale in verifier.SUPPORTED:
            translations = pack(locale)
            verifier.validate(source, translations, locale, [VERSION])
            self.assertEqual(translations["notes"][VERSION]["source_sha256"], DIGEST)
            with self.assertRaisesRegex(ValueError, "not in the exact English source"):
                verifier.validate(source, translations, locale, ["0.1.0-alpha.999"])

    def test_prepared_next_release_entry_binds_to_exact_feature_fragments(self):
        # The next entry remains conditional on the exact selected aggregate
        # and published predecessor. Every new fragment must have translations.
        manifest = json.loads((ROOT / "release-notes/conditional-aggregate-locale-draft.json").read_text(encoding="utf-8"))
        self._assert_exact_fragment_receipt(manifest, next_draft=True)

    def test_published_alpha284_fragment_receipt_and_archive_remain_exact(self):
        # Frozen published French/aggregate note is not widened to include
        # later features. The new draft must preserve this historical entry.
        manifest = json.loads((ROOT / "release-notes/aggregate-alpha.284-evidence.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["conditional_candidate_version"], "0.1.0-alpha.284")
        self._assert_exact_fragment_receipt(manifest, next_draft=False)

    def test_published_alpha287_fragment_receipt_and_archive_remain_exact(self):
        # Preserve the published aggregate when preparing subsequent features.
        manifest = json.loads((ROOT / "release-notes/aggregate-alpha.287-evidence.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["conditional_candidate_version"], "0.1.0-alpha.287")
        self._assert_exact_fragment_receipt(manifest, next_draft=False)

    def test_published_alpha288_fragment_receipt_and_archive_remain_exact(self):
        manifest = json.loads((ROOT / "release-notes/aggregate-alpha.288-evidence.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["conditional_candidate_version"], "0.1.0-alpha.288")
        self._assert_exact_fragment_receipt(manifest, next_draft=False)

    def test_published_alpha289_fragment_receipt_and_archive_remain_exact(self):
        manifest = json.loads((ROOT / "release-notes/aggregate-alpha.289-evidence.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["conditional_candidate_version"], "0.1.0-alpha.289")
        self._assert_exact_fragment_receipt(manifest, next_draft=False)

    def test_published_alpha294_fragment_receipt_and_archive_remain_exact(self):
        # The former conditional .294 manifest is now retained byte-for-byte
        # as historical evidence; .295 must never mutate its archive suffix.
        manifest = json.loads((ROOT / "release-notes/aggregate-alpha.294-evidence.json").read_text(encoding="utf-8"))
        self.assertEqual(manifest["conditional_candidate_version"], "0.1.0-alpha.294")
        self._assert_exact_fragment_receipt(manifest, next_draft=False)

    def _assert_exact_fragment_receipt(self, manifest, *, next_draft):
        version = manifest["conditional_candidate_version"]
        base = set(manifest["previous_fragments"])
        fragments_root = ROOT / "release-notes/fragments"
        current = {p.name for p in fragments_root.glob("*.txt")}
        records = manifest["fragments"]
        self.assertTrue(base.issubset(current))
        if next_draft:
            self.assertTrue(set(records).issubset(current - base))
            # The historical next-draft receipt is frozen to the original
            # .295 chapter. Later chapters use version-neutral reviewed
            # whole-chapter receipts or the exact localized fragment registry.
            # Alternative baselines may repeat only literally identical
            # reviewed bullets across chapters, without altering .295 history.
            self._assert_version_neutral_fragments(fragments_root, current - base - set(records))
        else:
            self.assertTrue(set(records).issubset(current - base), "Published fragments are immutable")
        groups = {"feature": "New features", "fix": "Fixes",
                  "locale": "Language updates", "install": "Installation and updates"}
        title = f"{version} — public prerelease"
        blocks = ["Test release."]
        block_names = []
        for category, heading in groups.items():
            names = sorted(n for n in records if n.startswith(category + "-"))
            if not names:
                continue
            blocks.append(heading)
            block_names.append((heading, names))
            for name in names:
                raw = (fragments_root / name).read_bytes()
                record = records[name]
                self.assertEqual(hashlib.sha256(raw).hexdigest(), record["source_sha256"])
                self.assertEqual(raw.decode("utf-8").strip(), record["english"])
                blocks.append("• " + record["english"])
        ordered = [n for _, names in block_names for n in names]
        self.assertEqual(set(ordered), set(records), "Every fragment has a supported release-note category")
        self.assertEqual(ordered, manifest["ordered_fragments"])
        self.assertEqual(verifier.fingerprint(title, blocks), manifest["english_source_sha256"])
        source = {version: {"title": title, "blocks": blocks}}
        # This is the actual renderer's grouped/filename-sorted note content,
        # and every preceding published entry is preserved byte-for-byte.
        marker = f'    "{manifest["previous_version"]}": {{'.encode()
        for locale in verifier.SUPPORTED:
            with self.subTest(locale=locale):
                data = pack(locale)
                verifier.validate(source, data, locale, [version])
                entry = data["notes"][version]
                if locale not in manifest["locale_headings"]:
                    # New locales were not part of historical release-time
                    # translated-fragment attestations. Never rewrite them.
                    # The complete actual frozen bundle is checked separately.
                    self.assertEqual(locale, "zh-Hans")
                    continue
                heads = manifest["locale_headings"][locale]
                self.assertEqual(entry["title"], heads["title"])
                expected = [heads["Test release."]]
                for heading, names in block_names:
                    expected.append(heads[heading])
                    expected.extend("• " + records[n]["translations"][locale] for n in names)
                self.assertEqual(entry["blocks"], expected)
                if next_draft:
                    # Published entries may have been reconciled after this frozen draft.
                    checked_in = verifier.parse_release_notes((ROOT / "CHANGELOG.md").read_text(encoding="utf-8"))
                    preceding = list(data["notes"])[:list(data["notes"]).index(version)]
                    for published in preceding:
                        self.assertIn(published, checked_in)
                        self.assertGreater(int(published.rsplit(".", 1)[1]), int(version.rsplit(".", 1)[1]))
                        verifier.validate(checked_in, data, locale, [published])
                offset = list(data["notes"]).index(version)
                self.assertEqual(len(data["notes"]) - offset - 1, manifest["prior_entry_count"])
                raw_pack = (ROOT / "assets/help" / f"release-notes-{locale}.json").read_bytes()
                self.assertEqual(hashlib.sha256(raw_pack[raw_pack.index(marker):]).hexdigest(),
                                 manifest["prior_archive_suffix_sha256"][locale])

    def _assert_version_neutral_fragments(self, fragments_root, unbound):
        sync = import_module("sync-repository-changelog")
        chapters = sync.load_feature_templates(ROOT)
        # The registry parser verifies schema, locale completeness, exact
        # English source bytes and canonical SHA. Ensure the new receipt
        # cannot refer to an old frozen fragment, and an overlapping legacy
        # whole-chapter receipt agrees literally in every locale.
        registry = chapters.fragments
        self.assertTrue(set(registry).issubset(unbound))
        for name, record in registry.items():
            raw = (fragments_root / name).read_bytes()
            self.assertEqual(hashlib.sha256(raw).hexdigest(), record["source_sha256"])
            self.assertEqual(raw.decode("utf-8").strip(), record["text"])
            self.assertEqual(set(record["locales"]), set(verifier.SUPPORTED))
        groups = {"feature": "New features", "fix": "Fixes",
                  "locale": "Language updates", "install": "Installation and updates"}
        matched = set()
        for chapter in chapters.values():
            by_heading = {heading: [] for heading in groups.values()}
            chapter_names = set()
            heading = None
            self.assertEqual(chapter["blocks"][0], "Test release.")
            for block in chapter["blocks"][1:]:
                if block in by_heading:
                    heading = block
                    continue
                self.assertIsNotNone(heading)
                self.assertTrue(block.startswith("• "))
                names = [
                    name for name in unbound
                    if groups.get(name.split("-", 1)[0]) == heading
                    and "• " + (fragments_root / name).read_text(encoding="utf-8").strip() == block
                ]
                self.assertEqual(len(names), 1, "Reviewed chapter bullet must bind one later fragment")
                # The parser requires literal agreement in every locale
                # whenever a bullet appears in multiple exact chapters.
                self.assertNotIn(names[0], chapter_names, "Later fragment must not repeat inside a chapter")
                chapter_names.add(names[0])
                matched.add(names[0])
                if names[0] in registry:
                    for locale in verifier.SUPPORTED:
                        index = chapter["blocks"].index(block)
                        self.assertEqual(chapter["locales"][locale]["blocks"][index],
                                         "• " + registry[names[0]]["locales"][locale],
                                         "Overlapping reviewed receipts must agree exactly")
                by_heading[heading].append(names[0])
            expected = ["Test release."]
            for category, section in groups.items():
                if by_heading[section]:
                    expected.append(section)
                    expected.extend("• " + (fragments_root / name).read_text(encoding="utf-8").strip()
                                    for name in sorted(by_heading[section]))
            self.assertEqual(chapter["blocks"], expected, "Reviewed chapter must use exact renderer heading and fragment order")
        self.assertEqual(matched | set(registry), unbound,
                         "Every later fragment needs an exact reviewed chapter or fragment receipt")

    def test_chinese_full_actual_frozen_bundle(self):
        raw = (ROOT / "localization/zh-hans-regular-payload/frozen-alpha288-changelog.md").read_bytes()
        self.assertEqual(hashlib.sha256(raw).hexdigest(),
                         "9370bfe4d64884526852a267ea81cf08ddbdd8bb70c95b50ae66b68d8b0067ab")
        source = verifier.parse_release_notes(raw.decode("utf-8"))
        self.assertEqual(len(source), 187)
        chinese = pack("zh-Hans")
        self.assertTrue(set(source).issubset(chinese["notes"]))
        verifier.validate(source, chinese, "zh-Hans")

    def test_all_four_archives_cover_actual_frozen_alpha293_alpha294_and_conditional_next(self):
        raw293 = (ROOT / "release-notes/frozen-alpha.293-changelog.md").read_bytes()
        self.assertEqual(hashlib.sha256(raw293).hexdigest(),
                         "2f4ec875b50fb969691f5777620c7d1dda81c862ba3b152206158f4718261fed")
        source293 = verifier.parse_release_notes(raw293.decode("utf-8"))
        self.assertEqual(len(source293), 192)
        raw294 = (ROOT / "release-notes/frozen-alpha.294-changelog.md").read_bytes()
        self.assertEqual(hashlib.sha256(raw294).hexdigest(),
                         "063b0eb7daa6d5d31eecc194be2d81a2d98a819a0cb8bebfee66cba2fcf7d35d")
        source294 = verifier.parse_release_notes(raw294.decode("utf-8"))
        self.assertEqual(len(source294), 193)
        self.assertEqual(set(source294) - set(source293), {"0.1.0-alpha.294"})
        self.assertEqual({version: source294[version] for version in source293}, source293)
        conditional = json.loads((ROOT / "release-notes/conditional-aggregate-locale-draft.json").read_text(encoding="utf-8"))
        next_version = conditional["conditional_candidate_version"]
        self.assertEqual(conditional["previous_version"], "0.1.0-alpha.294")
        self.assertEqual(conditional["previous_bundled_sha256"], hashlib.sha256(raw294).hexdigest())
        for locale in verifier.SUPPORTED:
            data = pack(locale)
            tracked = verifier.parse_release_notes((ROOT / "CHANGELOG.md").read_text(encoding="utf-8"))
            self.assertEqual(set(data["notes"]), set(source294) | {next_version} | set(tracked))
            verifier.validate(tracked, data, locale)
            verifier.validate(source293, data, locale)
            verifier.validate(source294, data, locale)
            # Every backfilled maintenance chapter retains the exact reviewed
            # historical wording, only its version identity differs.
            template = data["notes"]["0.1.0-alpha.280"]
            for number in range(290, 294):
                version = f"0.1.0-alpha.{number}"
                self.assertEqual(source293[version]["blocks"], source293["0.1.0-alpha.280"]["blocks"])
                self.assertEqual(data["notes"][version]["blocks"], template["blocks"])

    def test_rejects_missing_stale_whitespace_and_wrong_locale(self):
        source = verifier.parse_release_notes(BUNDLED)
        for locale in verifier.SUPPORTED:
            original = pack(locale)
            for kind in ["missing", "stale", "blank", "wrong locale", "changed version", "shape"]:
                with self.subTest(locale=locale, kind=kind):
                    data = deepcopy(original)
                    entry = data["notes"][VERSION]
                    if kind == "missing":
                        del data["notes"][VERSION]
                    elif kind == "stale":
                        entry["source_sha256"] = "0" * 64
                    elif kind == "blank":
                        entry["blocks"][0] = "  "
                    elif kind == "wrong locale":
                        data["locale"] = "en"
                    elif kind == "changed version":
                        entry["title"] = "0.1.0-alpha.248"
                    else:
                        entry["blocks"].append("extra")
                    with self.assertRaises(ValueError):
                        verifier.validate(source, data, locale, [VERSION])
            edited = verifier.parse_release_notes(BUNDLED.replace("Test release.", "Changed source."))
            with self.assertRaisesRegex(ValueError, "source receipt"):
                verifier.validate(edited, original, locale, [VERSION])

    def test_full_source_mode_checks_each_entry_not_only_the_target(self):
        older = "0.1.0-alpha.65"
        title = f"{older} — private preview · 2026-12-04"
        text = BUNDLED + f"\n## {title}\n\nWrapped\nparagraph.\n\n- One\ncontinued\n- Two\n"
        source = verifier.parse_release_notes(text)
        self.assertEqual(source[older]["blocks"], ["Wrapped paragraph.", "• One continued", "• Two"])
        for locale in verifier.SUPPORTED:
            data = pack(locale)
            # Current target still passes, but the invented older source cannot
            # reuse an unrelated real archive record.
            verifier.validate(source, data, locale, [VERSION])
            with self.assertRaises(ValueError):
                verifier.validate(source, data, locale)
            data["notes"][older] = {
                "title": f"{older} — translated · 2026-12-04",
                "source_sha256": verifier.fingerprint(title, source[older]["blocks"]),
                "blocks": ["Translated paragraph.", "• First", "• Second"],
            }
            verifier.validate(source, data, locale)
            data["notes"][older]["title"] = f"{older} — translated · 2026-12-05"
            with self.assertRaisesRegex(ValueError, "identity"):
                verifier.validate(source, data, locale)

    def test_cli_duplicate_source_heading_and_pack_key_rejected(self):
        with self.assertRaisesRegex(ValueError, "duplicate"):
            verifier.parse_release_notes(BUNDLED + BUNDLED)
        with TemporaryDirectory() as folder:
            source = Path(folder) / "CHANGELOG.md"
            source.write_text(BUNDLED, encoding="utf-8")
            args = [
                sys.executable,
                str(ROOT / "packaging/check-localized-release-notes.py"),
                "--changelog", str(source),
                "--locale", "es",
                "--require-version", VERSION,
                "--pack", str(ROOT / "assets/help/release-notes-es.json"),
            ]
            result = subprocess.run(args, capture_output=True, text=True, check=True)
            self.assertIn("1 release entries verified", result.stdout)
            duplicate = Path(folder) / "duplicate.json"
            duplicate.write_text('{"schema":1,"schema":1,"locale":"es","notes":{}}', encoding="utf-8")
            result = subprocess.run(args[:-1] + [str(duplicate)], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Duplicate note-pack JSON key", result.stderr)


if __name__ == "__main__":
    unittest.main()
