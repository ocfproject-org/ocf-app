import hashlib
import json
from pathlib import Path
import runpy
import unittest

ROOT = Path(__file__).resolve().parents[2]
STAGE = runpy.run_path(str(ROOT / "tool/stage-private-locale-preview.py"))


class PrivateBrowseCuesTest(unittest.TestCase):
    def test_every_canonical_command_is_projected_in_order(self):
        detail = json.loads((ROOT / "assets/catalog/function-guides.json").read_bytes())["guides"]
        for locale, prefix in (("es", "Activa "), ("pt-BR", "Ative ")):
            with self.subTest(locale=locale):
                name = f"browse-cues-{locale}"
                raw = (ROOT / f"localization/browse-cue-drafts/{name}.json").read_bytes()
                self.assertEqual(hashlib.sha256(raw).hexdigest(), STAGE["GUIDE_PINS"][name])
                rows = json.loads(raw)["functions"]
                self.assertEqual(rows.keys(), detail.keys())
                self.assertEqual(sum(map(len, rows.values())), 74)
                for fid, guides in detail.items():
                    expected = [item["command_id"] for item in guides["commands"]]
                    if fid == "OCF-FND-001":
                        expected.append("OCF-CMD-FND-001-ACCESS-CLOSE")
                    self.assertEqual([item["command_id"] for item in rows[fid]], expected)
                    for item in rows[fid]:
                        self.assertTrue(item["cue"].startswith(prefix))

    def test_release_transform_keeps_canonical_fallback(self):
        path = ROOT / "lib/official_page.dart"
        ordinary = path.read_text()
        staged = STAGE["render_private_browse_source"](ordinary)
        self.assertIn("(row.isPreparation ? preparation?.title : reviewedFor(row)?.title) ?? row.title", staged)
        self.assertIn("displayTitle(first)", staged)
        self.assertIn("displayTitle(offer)", staged)
        self.assertIn("Grabación oficial en inglés", staged)
        self.assertIn("Gravação oficial em inglês", staged)
        self.assertIn("SelectableText(preparation.transcript)", staged)
        self.assertIn("final playbackTitle = localizedTitle ?? offer.title;", staged)
        self.assertIn("'title': playbackTitle", staged)
        self.assertIn("title: playbackTitle,", staged)
        self.assertIn("onStarted: _handoffPlayback", staged)
        self.assertIn("start(offer, file.path, consent);", staged)
        self.assertIn("reading?.transcript case final transcript?", staged)
        self.assertIn("if (row.isPreparation && preparation != null)", staged)
        self.assertNotIn("displayTitle(first)", ordinary)
        self.assertEqual(path.read_text(), ordinary)
