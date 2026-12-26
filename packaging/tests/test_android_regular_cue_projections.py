# SPDX-License-Identifier: Apache-2.0
"""Always-run evidence for the exact reviewed ordinary text inputs.

This does not execute upstream Core projection. The ordinary staging command
reproduces Browse and Preparation from its pinned Core worktree; the tests
below independently exercise the committed bytes, identities and cue order.
"""
import hashlib
import json
from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[2]
PINS = json.loads((ROOT / "packaging/regular-locale-pins.json").read_bytes())
LOCALES = {
    "es": (
        "Activa ",
        "9bb005252ea4d4cfb17bc733727c8f7e16451d9712909f075cec47048daa5431",
        "Activa el acceso a Once",
        "Activa el cierre del acceso a Once",
    ),
    "pt-BR": (
        "Ative ",
        "1622be7a467e6bb44d1ce2e86928a2effc4642bbf5b3540358443c4ea7628709",
        "Ative a abertura do canal do Foco Onze",
        "Ative o fechamento do canal do Foco Onze",
    ),
    "fr": (
        "Active ",
        "8b1e119724d808daaaa4b2b2368b677510bb9d6328f8a0fd1e3f7336c46e76a8",
        " Active l’accès Onze. ",
        " Active la libération de l’accès Onze. ",
    ),
    "zh-Hans": (
        "启动",
        "7ba99fdf0ed8409c3e6fdfe4d3d810d575b451c63cf32509d7af6412877d1798",
        "启动十一状态接入通道开启",
        "启动十一状态接入通道关闭",
    ),
}


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


class OrdinaryCueProjectionTest(unittest.TestCase):
    def test_every_browse_command_preserves_order_and_reviewed_provenance(self):
        detail_path = "assets/catalog/function-guides.json"
        detail_raw = (ROOT / detail_path).read_bytes()
        guide_sha = sha(detail_raw)
        self.assertEqual(guide_sha, PINS["english"][detail_path])
        guides = json.loads(detail_raw)["guides"]
        self.assertEqual(len(guides), 59)
        self.assertEqual(list(LOCALES), PINS["locale_order"])
        for locale, (prefix, _, _, _) in LOCALES.items():
            with self.subTest(locale=locale):
                source = f"localization/browse-cue-drafts/browse-cues-{locale}.json"
                packaged = f"assets/catalog/function-locales-draft/browse-cues-{locale}.json"
                raw = (ROOT / ("localization/zh-hans-regular-payload/" + packaged if locale == "zh-Hans" else source)).read_bytes()
                self.assertEqual(sha(raw), PINS["localized"][packaged])
                data = json.loads(raw)
                self.assertEqual(
                    {k: v for k, v in data.items() if k != "functions"},
                    {
                        "schema_version": 1,
                        "locale": locale,
                        "status": "translation-draft",
                        "source_revision": PINS["provenance"]["core_zh_hans" if locale == "zh-Hans" else "core_fr" if locale == "fr" else "core"],
                        "guide_sha256": guide_sha,
                    },
                )
                functions = data["functions"]
                self.assertEqual(functions.keys(), guides.keys())
                self.assertEqual(sum(map(len, functions.values())), 74)
                for function_id, guide in guides.items():
                    with self.subTest(function=function_id):
                        expected = [row["command_id"] for row in guide["commands"]]
                        if function_id == "OCF-FND-001":
                            expected.append("OCF-CMD-FND-001-ACCESS-CLOSE")
                        actual = functions[function_id]
                        self.assertEqual([row["command_id"] for row in actual], expected)
                        self.assertEqual(len(expected), len(set(expected)))
                        for row in actual:
                            self.assertEqual(set(row), {"command_id", "cue"})
                            if locale == "fr" and row["command_id"] == "OCF-CMD-FND-001-ACCESS-CLOSE":
                                # Preserve the exact punctuation of the documented special
                                # catalog-only phrase; never substitute an activation cue.
                                self.assertEqual(row["cue"], "active, la libération, de l’accès, Onze")
                            else:
                                self.assertTrue(row["cue"].startswith(prefix))
                                self.assertTrue(row["cue"][len(prefix):].strip())

    def test_standalone_preparation_preserves_site_digest_and_six_cue_uses(self):
        for locale, (_, transcript_sha, open_cue, close_cue) in LOCALES.items():
            with self.subTest(locale=locale):
                path = f"assets/catalog/preparation-locales-draft/{locale}.json"
                raw = (ROOT / ("localization/zh-hans-regular-payload/" + path if locale == "zh-Hans" else path)).read_bytes()
                self.assertEqual(sha(raw), PINS["localized"][path])
                data = json.loads(raw)
                self.assertEqual(set(data), {
                    "schema_version", "locale", "status", "source_commit",
                    "recording_id", "title", "category", "transcript",
                })
                self.assertEqual(data["schema_version"], 1)
                self.assertEqual(data["locale"], locale)
                self.assertEqual(data["status"], "provisional")
                self.assertEqual(data["source_commit"], PINS["provenance"]["core_zh_hans" if locale == "zh-Hans" else "core_fr" if locale == "fr" else "core"])
                self.assertEqual(data["recording_id"], "preparation-learning")
                self.assertTrue(data["title"].strip())
                self.assertTrue(data["category"].strip())
                transcript = data["transcript"]
                self.assertEqual(sha(transcript.encode("utf-8")), transcript_sha)
                selected = re.findall(re.escape(open_cue) + "|" + re.escape(close_cue), transcript) if locale == "zh-Hans" else re.findall(r"«([^»]+)»", transcript)
                self.assertEqual(selected, [open_cue, close_cue] * 3)
                # Do not count paragraphs as events: localized resources may
                # contain internal blank lines. The upstream exact 52-event
                # identity check belongs to the pinned staging projector.


if __name__ == "__main__":
    unittest.main()
