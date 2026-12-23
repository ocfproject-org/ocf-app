# SPDX-License-Identifier: Apache-2.0
import json
from pathlib import Path
import re
import unittest


ROOT = Path(__file__).resolve().parents[2]


class RegularLocaleRuntimePinsTest(unittest.TestCase):
    def test_runtime_pins_are_the_exact_staging_projection(self):
        pins = json.loads((ROOT / "packaging/regular-locale-pins.json").read_text())
        source = (ROOT / "lib/regular_locale_pins.dart").read_text()
        for dart, key in (
            ("regularLocaleProvenance", "provenance"),
            ("regularEnglishAssets", "english"),
            ("regularLocalizedAssets", "localized"),
        ):
            body = re.search(rf"const {dart} = <String, String>{{(.*?)}};", source, re.S).group(1)
            pairs = re.findall(r"'([^']+)'\s*:\s*'([a-f0-9]+)'", body)
            self.assertEqual(dict(pairs), pins[key])
            self.assertEqual(len(pairs), len(pins[key]))
        tags = re.search(r"const regularLocaleTags = \[(.*?)\];", source).group(1)
        self.assertEqual(re.findall(r"'([^']+)'", tags), pins["locale_order"])


if __name__ == "__main__":
    unittest.main()
