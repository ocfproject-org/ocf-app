# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import runpy
import unittest

MODULE = runpy.run_path(str(Path(__file__).resolve().parents[1] / "export-listening-help.py"))
article = MODULE["article"]


class ListeningHelpExportTests(unittest.TestCase):
    def test_existing_links_and_heading_identity(self):
        page = article("glossary", "# Glossary\n\n## Energy Ball\n\n**Tip:** read [guide](../start/#prepare).\n")
        section, = page["sections"]
        self.assertEqual(section["id"], "energy-ball")
        self.assertEqual(section["blocks"][0], {
            "text": "Tip: read guide.",
            "links": [{"label": "guide", "href": "https://ocfproject.org/start/#prepare"}],
        })

    def test_unreviewed_markup_and_duplicate_anchors_fail_closed(self):
        for source in (
            "# Help\n\n[bad](http://example.com)\n",
            "# Help\n\n<script>bad</script>\n",
            "# Help\n\n## Duplicated\n\n## Duplicated\n",
        ):
            with self.subTest(source=source), self.assertRaises(ValueError):
                article("start", source)


if __name__ == "__main__":
    unittest.main()
