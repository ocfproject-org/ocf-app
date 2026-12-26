# SPDX-License-Identifier: Apache-2.0
import json
import re
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
ANDROID = REPO / "android" / "app" / "src"
DEFAULT = ANDROID / "main" / "res" / "values" / "ocf_reminders.xml"
DRAFTS = REPO / "localization" / "android-reminders-draft"
PREFIX = "ocf_reminder_"


def strings(path):
    return [(node.attrib["name"], node.text) for node in ET.parse(path).getroot()
            if node.tag == "string" and node.attrib.get("name", "").startswith(PREFIX)]


class AndroidReminderLocales(unittest.TestCase):
    def test_drafts_have_exact_keys_and_placeholders(self):
        english = dict(strings(DEFAULT))
        self.assertEqual(len(english), len(strings(DEFAULT)))
        self.assertEqual(len(english), 40)
        def plural_count(path):
            node = ET.parse(path).find("./plurals[@name='ocf_reminder_reality_count']")
            self.assertIsNotNone(node)
            values = {row.attrib["quantity"]: row.text for row in node}
            self.assertEqual(values.keys(), {"other"})
            self.assertEqual(re.findall(r"%\d+\$[a-z]", values["other"]), ["%1$d"])
        plural_count(DEFAULT)
        for path in sorted(DRAFTS.glob("*.xml")):
            with self.subTest(path=path.name):
                plural_count(path)
                rows = strings(path)
                translated = dict(rows)
                self.assertEqual(len(rows), len(translated))
                self.assertEqual(translated.keys(), english.keys())
                for key, text in translated.items():
                    self.assertTrue(text and text.strip())
                    self.assertEqual(
                        sorted(re.findall(r"%\d+\$[a-z]", text)),
                        sorted(re.findall(r"%\d+\$[a-z]", english[key])),
                    )
        self.assertEqual({p.stem for p in DRAFTS.glob("*.xml")}, {"es", "pt-BR", "fr", "zh-Hans"})

    def test_app_source_sets_only_ship_english_reminder_resources(self):
        found = set()
        for source in ANDROID.glob("*/res/values*/*.xml"):
            for item in ET.parse(source).getroot():
                if item.attrib.get("name", "").startswith(PREFIX):
                    found.add(source)
        self.assertEqual(found, {DEFAULT})

    def test_receiver_uses_known_resources_and_generic_public_title(self):
        receiver = ANDROID / "main/kotlin/org/ocfproject/ocf/preview/OcfReminders.kt"
        text = receiver.read_text()
        self.assertEqual(set(re.findall(r"R\.string\.(ocf_reminder_\w+)", text)),
                         dict(strings(DEFAULT)).keys())
        plan = receiver.with_name("OcfReminderPlan.kt").read_text()
        ids = set(re.findall(r'"(\w+)"', plan.split("private val realityTypes = setOf(", 1)[1]
                             .split(")", 1)[0]))
        pairs = re.findall(r'"(\w+)" to \(R\.string\.(\w+)_label to R\.string\.(\w+)_prompt\)', text)
        self.assertEqual(len(pairs), 12)
        self.assertEqual({row[0] for row in pairs}, ids)
        for id, label, prompt in pairs:
            expected = PREFIX + "reality_" + re.sub("[A-Z]", lambda m: "_" + m[0].lower(), id)
            self.assertEqual(label, expected)
            self.assertEqual(prompt, expected)
        self.assertIn("getQuantityString(R.plurals.ocf_reminder_reality_count", text)
        public = text.split("val publicNotice = publicBuilder", 1)[1].split(".build()", 1)[0]
        self.assertIn("R.string.ocf_reminder_reality", public)
        self.assertNotIn("setContentText", public)
        self.assertIn("OcfReminderPlan.isRealityCard(", text)
        self.assertIn("putString(EXTRA_ACTION, event.action)", text)
        self.assertNotIn("REALITY_TITLE", text)

    def test_all_built_in_copy_matches_flutter_picker(self):
        for path, lang in ((DEFAULT, "en"), (DRAFTS / "es.xml", "es"),
                           (DRAFTS / "pt-BR.xml", "pt"), (DRAFTS / "zh-Hans.xml", "zh_Hans")):
            with self.subTest(lang=lang):
                arb = json.loads((REPO / "lib/l10n" / f"app_{lang}.arb").read_text())
                expected = {}
                for key, value in arb.items():
                    if re.fullmatch(r"realityCheck[A-Z]\w*(Label|Prompt)", key):
                        suffix = key.removeprefix("realityCheck")
                        resource = PREFIX + "reality_" + re.sub(
                            "[A-Z]", lambda match: "_" + match[0].lower(), suffix
                        ).strip("_")
                        expected[resource] = value
                self.assertEqual(len(expected), 24)
                actual = {key: value.replace("\\\\'", "'") for key, value in strings(path)
                          if key.endswith(("_label", "_prompt"))}
                self.assertEqual(actual, expected)
