"""Scoped Settings-help checks for the optional staged Android locale lane."""
import json
from pathlib import Path
import runpy
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]
HELP = runpy.run_path(str(ROOT / "tool" / "stage-private-locale-preview.py"))[
    "android_canary_help"
]


class AndroidLocaleCanaryHelpTest(unittest.TestCase):
    def copy(self, locale):
        name = f"app_{locale.replace('-', '_')}.arb"
        return (ROOT / "lib" / "l10n" / name).read_text(encoding="utf-8")

    def test_only_preview_help_is_added_in_all_three_languages(self):
        for locale, scope, official in (
            ("en", "menus, displayed cues, and scripts", "matching transcripts remain in English"),
            ("es", "menús, las frases de activación", "transcripciones de esas grabaciones siguen en inglés"),
            ("pt-BR", "menus, os comandos de ativação", "transcrições dessas gravações continuam em inglês"),
        ):
            with self.subTest(locale=locale):
                original = self.copy(locale)
                before = json.loads(original)
                after = json.loads(HELP(locale, original))
                wording = after.pop("previewLanguageHelp")
                self.assertIn(scope, wording)
                self.assertIn(official, wording)
                self.assertEqual(before, after)
                self.assertEqual(original, self.copy(locale))

    def test_size_cap_allows_exact_english_source(self):
        source = ROOT / 'lib/l10n/app_en.arb'
        self.assertGreater(source.stat().st_size, 128 << 10)
        cap = HELP.__globals__['CANARY_ARB_MAX_BYTES']
        content = HELP.__globals__['read_regular'](source, cap)
        self.assertEqual(content.decode(), self.copy('en'))
        with tempfile.TemporaryDirectory() as scratch:
            specimen = Path(scratch) / 'bounded.arb'
            specimen.write_bytes(b'x' * cap)
            self.assertEqual(len(HELP.__globals__['read_regular'](specimen, cap)), cap)
            specimen.write_bytes(b'x' * (cap + 1))
            with self.assertRaisesRegex(ValueError, 'file exceeds size guard'):
                HELP.__globals__['read_regular'](specimen, cap)

    def test_conflicting_copy_fails_closed(self):
        with self.assertRaisesRegex(ValueError, "unexpected existing Preview"):
            HELP("pt-BR", '{"@@locale":"pt_BR","previewLanguageHelp":"already present"}')

    def test_never_accepts_generic_portuguese_input(self):
        with self.assertRaises(KeyError):
            HELP("pt", self.copy("pt"))


if __name__ == "__main__":
    unittest.main()
