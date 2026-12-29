# SPDX-License-Identifier: Apache-2.0
"""Synthetic adversarial archive checks plus the actual immutable English baseline."""
import copy
import io
import json
from pathlib import Path
import runpy
import sys
import tempfile
import unittest
import warnings
import zipfile


ROOT = Path(__file__).resolve().parents[2]
GATE = runpy.run_path(str(ROOT / "packaging/regular-locale-payload.py"))
APP = "a" * 40


class RegularLocalePayloadTest(unittest.TestCase):
    def setUp(self):
        self.pins = GATE["load_pins"]()
        self.payload = {
            path: ("fixture:" + path).encode()
            for kind in ("english", "localized") for path in self.pins[kind]
        }
        for kind in ("english", "localized"):
            self.pins[kind] = {
                path: GATE["sha"](self.payload[path]) for path in self.pins[kind]
            }
        self.preview = self.receipt()
        self.play = self.receipt("play", "0.1.0-alpha.248.1", 23)
        self.fdroid = self.receipt("fdroid", "0.1.0-alpha.248", 248)

    def receipt(self, channel="github-preview", name="0.1.0-alpha.248", code=2248):
        return GATE["receipt"](self.pins, channel, APP, name, code)

    def members(self, expected, archive_format):
        prefix = GATE["PREFIXES"][archive_format]
        return {
            **{prefix + path: data for path, data in self.payload.items()},
            prefix + GATE["RECEIPT"]: GATE["encode"](expected),
        }

    def check(self, members, expected, archive_format="apk", extra=()):
        output = io.BytesIO()
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            with zipfile.ZipFile(output, "w") as archive:
                for name, raw in [*members.items(), *extra]:
                    archive.writestr(name, raw)
        with zipfile.ZipFile(output) as archive:
            GATE["verify_archive"](archive, archive_format, expected)

    def test_actual_existing_english_and_guide_pins(self):
        pins = GATE["load_pins"]()
        self.assertEqual(len(pins["english"]), 5)
        self.assertEqual(len(pins["localized"]), 33)
        self.assertEqual(len(pins["locale_order"]), 4)
        GATE["verified_bytes"](ROOT, pins["english"])
        existing = {
            path: digest for path, digest in pins["localized"].items()
            if path.startswith("assets/catalog/function-locales-draft/") and
            "browse-cues-" not in path
        }
        self.assertEqual(len(existing), 12)
        GATE["verified_bytes"](ROOT, {k:v for k,v in existing.items() if not k.endswith("zh-Hans.json")})
        GATE["verified_bytes"](ROOT / "localization/zh-hans-regular-payload",
                               {k:v for k,v in existing.items() if k.endswith("zh-Hans.json")})

    def test_regular_preview_apk_and_play_aab_and_base_apk(self):
        for expected, kind in ((self.preview, "apk"), (self.play, "aab"), (self.play, "apk")):
            with self.subTest(channel=expected["channel"], kind=kind):
                self.check(self.members(expected, kind), expected, kind)
        self.assertNotEqual(self.preview["package"], self.play["package"])
        self.assertFalse(self.play["official_localized_audio_available"])
        self.assertEqual(self.preview["localized"], self.play["localized"])

    def test_distinct_fdroid_apk_receipt_never_masquerades_as_play(self):
        self.check(self.members(self.fdroid, "apk"), self.fdroid)
        self.assertEqual(self.fdroid["package"], self.play["package"])
        self.assertNotEqual(self.fdroid["channel"], self.play["channel"])
        with self.assertRaises(ValueError):
            self.check(self.members(self.fdroid, "apk"), self.play)
        with self.assertRaises(ValueError):
            self.check(self.members(self.play, "apk"), self.fdroid)
        with self.assertRaises(ValueError):
            self.check(self.members(self.fdroid, "aab"), self.fdroid, "aab")

    def test_desktop_tree_checks_exact_channel_and_bytes(self):
        for channel in ("github-linux-deb", "github-windows-preview"):
            with tempfile.TemporaryDirectory() as temp:
                root = Path(temp)
                expected = self.receipt(channel, "0.1.0-alpha.248", 248)
                for path, data in self.payload.items():
                    dest = root / path
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    dest.write_bytes(data)
                marker = root / GATE["RECEIPT"]
                marker.parent.mkdir(parents=True, exist_ok=True)
                marker.write_bytes(GATE["encode"](expected))
                GATE["verify_desktop_tree"](root, expected)
                with self.assertRaises(ValueError):
                    GATE["verify_desktop_tree"](root, self.preview)
                other = "github-linux-deb" if channel == "github-windows-preview" else "github-windows-preview"
                with self.assertRaises(ValueError):
                    GATE["verify_desktop_tree"](root, self.receipt(other, "0.1.0-alpha.248", 248))
                unexpected = root / "assets/practice/affirmations-de.json"
                unexpected.write_bytes(b"unexpected")
                with self.assertRaises(ValueError):
                    GATE["verify_desktop_tree"](root, expected)
                unexpected.unlink()
                marker.write_bytes(b"corrupt")
                with self.assertRaises(ValueError):
                    GATE["verify_desktop_tree"](root, expected)
        with self.assertRaises(ValueError):
            self.receipt("github-windows-preview", "0.1.0-alpha.248", 65536)
        with self.assertRaises(ValueError):
            self.receipt("github-linux-deb", "0.1.0-alpha.248.1", 248)

    def test_packaged_desktop_receipt_and_assets_are_fail_closed(self):
        sys.path.insert(0, str(ROOT / "packaging"))
        try:
            verifier = runpy.run_path(str(ROOT / "packaging/verify-release-candidate.py"))
        finally:
            sys.path.pop(0)
        verify = verifier["verify_desktop_locale_members"]
        marker = GATE["RECEIPT"]
        for channel in ("github-linux-deb", "github-windows-preview"):
            with self.subTest(channel=channel):
                expected = self.receipt(channel, "0.1.0-alpha.248", 248)
                prefix = "data/flutter_assets/"
                files = {**self.payload, marker: GATE["encode"](expected)}

                def check(entries, extra=()):
                    rows = [(prefix + path, data, False, True, len(data))
                            for path, data in entries.items()]
                    verify(prefix, [(prefix, b"", True, False, 0), *rows, *extra],
                           lambda data, limit: data[:limit], expected)

                check(files)
                for path in (marker, "assets/personal/en-US.json"):
                    missing = {name: data for name, data in files.items()
                               if name != path}
                    with self.assertRaises(ValueError):
                        check(missing)
                    with self.assertRaises(ValueError):
                        check({**files, path: b"changed"})
                with self.assertRaises(ValueError):
                    check(files, [(prefix + marker, b"x", False, True, 1)])
                with self.assertRaises(ValueError):
                    check(files, [(prefix + "assets/practice/affirmations-de.json",
                                   b"x", False, True, 1)])
                with self.assertRaises(ValueError):
                    check(files, [(prefix + "assets/../unsafe.json",
                                   b"x", False, True, 1)])

    def test_wrong_channel_version_and_historical_canary_rejected(self):
        for bad_channel in ("labs", "preview", "android-preview-locale"):
            with self.subTest(channel=bad_channel), self.assertRaises(ValueError):
                self.receipt(bad_channel)
        for name, code in (("0.1.0-alpha.248.1", 2248), ("0.1.0-alpha.248", 2247)):
            with self.assertRaises(ValueError):
                self.receipt(name=name, code=code)
        with self.assertRaises(ValueError):
            self.check(self.members(self.preview, "aab"), self.preview, "aab")
        with self.assertRaises(ValueError):
            self.check(self.members(self.preview, "apk"), self.play)
        members = self.members(self.preview, "apk")
        members["assets/flutter_assets/assets/locale-canary/receipt.json"] = b"old marker"
        with self.assertRaises(ValueError):
            self.check(members, self.preview)

    def test_missing_or_mixed_payload_cannot_admit_languages(self):
        for path in self.payload:
            key = "assets/flutter_assets/" + path
            members = self.members(self.preview, "apk")
            del members[key]
            with self.subTest(path=path), self.assertRaises(ValueError):
                self.check(members, self.preview)
            members[key] = b"wrong revision"
            with self.subTest(path=path), self.assertRaises(ValueError):
                self.check(members, self.preview)
        for path in ("assets/practice/affirmations-de.json",
                     "assets/catalog/function-locales-draft/en-US.json",
                     "assets/personal/provisional/pt-PT.json"):
            members = self.members(self.preview, "apk")
            members["assets/flutter_assets/" + path] = b"unreviewed"
            with self.assertRaises(ValueError):
                self.check(members, self.preview)

    def test_duplicate_noncanonical_and_wrong_module_members(self):
        members = self.members(self.play, "aab")
        path = next(iter(members))
        with self.assertRaises(ValueError):
            self.check(members, self.play, "aab", [(path, members[path])])
        for path in ("../unsafe", "base//assets/file", "base/assets/../unrelated"):
            with self.assertRaises(ValueError):
                self.check(members, self.play, "aab", [(path, b"unexpected")])
        with self.assertRaises(ValueError):
            self.check(members, self.play, "aab", [
                ("feature/assets/flutter_assets/assets/practice/morning-cues-es.json", b"shadow")
            ])

    def test_receipt_is_canonical_exact_and_not_a_publication_claim(self):
        members = self.members(self.preview, "apk")
        path = "assets/flutter_assets/" + GATE["RECEIPT"]
        for raw in (
            b'{"schema":1,"schema":1}',
            GATE["encode"]({**self.preview, "status": "reviewed"}),
            GATE["encode"]({**self.preview, "app_revision": "b" * 40}),
            GATE["encode"]({**self.preview, "official_localized_audio_available": True}),
            json.dumps(self.preview, indent=2).encode(),
        ):
            members[path] = raw
            with self.assertRaises(ValueError):
                self.check(members, self.preview)

    def test_stage_checks_all_inputs_before_output_and_never_rewrites_english(self):
        with tempfile.TemporaryDirectory() as temp:
            base = Path(temp)
            app, source, out = (base / name for name in ("app", "source", "out"))
            app.mkdir()
            source.mkdir()
            for kind, root in (("english", app), ("localized", source)):
                for path in self.pins[kind]:
                    target = root / path
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(self.payload[path])
            sample = next(iter(self.pins["localized"]))
            original = source / sample
            original.write_bytes(b"wrong")
            with self.assertRaises(ValueError):
                GATE["stage_payload"](app, source, out, self.preview)
            self.assertFalse(out.exists())
            original.write_bytes(self.payload[sample])
            # Even an equal-byte symlink is not an admitted asset.
            shadow = base / "shadow"
            shadow.write_bytes(original.read_bytes())
            original.unlink()
            original.symlink_to(shadow)
            with self.assertRaises(ValueError):
                GATE["stage_payload"](app, source, out, self.preview)
            self.assertFalse(out.exists())
            original.unlink()
            original.write_bytes(shadow.read_bytes())
            # Old private marker remains in its source and is not copied.
            old = source / "assets/locale-canary/receipt.json"
            old.parent.mkdir(parents=True)
            old.write_bytes(b"old canary")
            GATE["stage_payload"](app, source, out, self.preview)
            self.assertEqual(
                {str(path.relative_to(out)) for path in out.rglob("*") if path.is_file()},
                set(self.pins["localized"]) | {GATE["RECEIPT"]},
            )
            for path in self.pins["english"]:
                self.assertEqual((app / path).read_bytes(), self.payload[path])
                self.assertFalse((out / path).exists())
            self.assertEqual(old.read_bytes(), b"old canary")
            self.assertEqual((out / GATE["RECEIPT"]).read_bytes(), GATE["encode"](self.preview))
            with self.assertRaises(ValueError):
                GATE["stage_payload"](app, source, out, self.preview)

    def test_pin_manifest_requires_full_pair(self):
        bad = copy.deepcopy(self.pins)
        del bad["localized"]["assets/practice/affirmations-es.json"]
        with self.assertRaises(ValueError):
            GATE["validate_pins"](bad)
        bad = copy.deepcopy(self.pins)
        bad["locale_order"] = ["es"]
        with self.assertRaises(ValueError):
            GATE["validate_pins"](bad)


if __name__ == "__main__":
    unittest.main()
