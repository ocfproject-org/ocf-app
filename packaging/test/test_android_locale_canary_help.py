"""Scoped Settings-help checks for the optional staged Android locale lane."""
import json
from pathlib import Path
import runpy
import unittest


ROOT = Path(__file__).resolve().parents[2]
HELP = runpy.run_path(str(ROOT / "tool" / "stage-private-locale-preview.py"))[
    "android_canary_help"
]


class AndroidLocaleCanaryHelpTest(unittest.TestCase):
    def copy(self, locale):
        name = f"app_{locale.replace('-', '_')}.arb"
        return (ROOT / "lib" / "l10n" / name).read_text(encoding="utf-8")

    def test_only_help_changes_in_current_spanish_and_brazilian_portuguese(self):
        for locale, personal, official in (
            ("es", "funciones personales", "grabaciones oficiales siguen en inglés"),
            ("pt-BR", "Funções pessoais", "gravações oficiais continuam em inglês"),
        ):
            with self.subTest(locale=locale):
                original = self.copy(locale)
                before = json.loads(original)
                after = json.loads(HELP(locale, original))
                wording = after.pop("languageHelp")
                self.assertIn(personal, wording)
                self.assertIn(official, wording)
                self.assertNotEqual(wording, before.pop("languageHelp", None))
                self.assertEqual(before, after)
                self.assertEqual(original, self.copy(locale))

    def test_conflicting_regional_copy_fails_closed(self):
        with self.assertRaisesRegex(ValueError, "unexpected existing pt-BR"):
            HELP("pt-BR", '{"@@locale":"pt_BR","languageHelp":"already present"}')

    def test_never_accepts_english_or_generic_portuguese_input(self):
        for locale in ("en", "pt"):
            with self.subTest(locale=locale), self.assertRaises(KeyError):
                HELP(locale, self.copy(locale))


if __name__ == "__main__":
    unittest.main()
