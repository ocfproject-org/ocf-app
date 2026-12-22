# SPDX-License-Identifier: Apache-2.0
import importlib.util
from pathlib import Path
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "render-github-prerelease-notes.py"
SPEC = importlib.util.spec_from_file_location("notes", SCRIPT)
NOTES = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(NOTES)


class ReleaseNotesTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.repo = Path(directory.name)
        self.git("init", "-q")
        self.git("config", "user.name", "Tests")
        self.git("config", "user.email", "tests@example.invalid")
        self.git("config", "core.hooksPath", "/dev/null")
        self.folder = self.repo / "release-notes" / "fragments"
        self.folder.mkdir(parents=True)
        self.write("fix-old.txt", "Previously published.")
        self.previous = self.commit()

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.repo), *args], text=True).strip()

    def write(self, name, text):
        (self.folder / name).write_text(text + "\n", encoding="utf-8")

    def commit(self):
        self.git("add", ".")
        self.git("commit", "-qm", "Private commit subject (test fixture)")
        return self.git("rev-parse", "HEAD")

    def render(self, source):
        return NOTES.render(self.repo, self.previous, source, "0.1.0-alpha.121")

    def test_uses_only_range_and_escapes_plain_text(self):
        self.write("fix-zebra.txt", "Sort zadání.")
        self.write("fix-alpha.txt", "Handle [notes] & <tags> without @mentions.")
        self.write("feature-mixer.txt", "Added mixer.")
        self.write("locale-guide.txt", "Nueva guía.")
        source = self.commit()
        self.write("feature-uncommitted.txt", "Uncommitted not part of release.")
        result = self.render(source)
        self.assertLess(result.index("Added mixer."), result.index("Handle"))
        self.assertLess(result.index("Handle"), result.index("Sort zadání."))
        self.assertIn("Handle &#91;notes&#93; &#38; &#60;tags&#62; without &#64;mentions.", result)
        self.assertIn("Nueva guía.", result)
        for excluded in ("Previously published", "Private commit subject", "Uncommitted"):
            self.assertNotIn(excluded, result)
        self.assertEqual(self.render(source), result)

    def test_bundled_changelog_contains_a_single_new_release_and_exact_history(self):
        history = "# OCF app changelog\n\n## Unreleased\n\nDraft.\n\n## 0.1.0-alpha.101\n\nPrevious.\n"
        (self.repo / "CHANGELOG.md").write_text(history, encoding="utf-8")
        self.write("install-start-low.txt", "Start low, especially with headphones.")
        self.write("fix-stereo-check.txt", "Left & right controls.")
        source = self.commit()
        version = "0.1.0-alpha.121"
        result = NOTES.render(self.repo, self.previous, source, version, bundled=True)
        self.assertEqual(
            [line for line in result.splitlines() if line.startswith("## ")],
            [f"## {version} — public prerelease", "## Unreleased", "## 0.1.0-alpha.101"],
        )
        self.assertIn("- Start low, especially with headphones.", result)
        self.assertIn("- Left & right controls.", result)
        intro, first_heading, sections = history.partition("## Unreleased")
        self.assertTrue(result.startswith(intro + f"## {version}"))
        self.assertTrue(result.endswith(first_heading + sections))
        self.assertIn("## Installation and updates", self.render(source))
        self.assertIn("Left &#38; right controls.", self.render(source))

    def test_bundled_notes_reject_duplicate_installed_version(self):
        (self.repo / "CHANGELOG.md").write_text("## 0.1.0-alpha.121 — duplicated\n", encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "already appears"):
            NOTES.render(self.repo, self.previous, self.commit(), "0.1.0-alpha.121", bundled=True)

    def test_empty_range_is_explicit(self):
        self.assertIn("## Installation and updates\n\n- Maintenance release. No user-facing app changes.",
                      self.render(self.previous))

    def test_rejects_editing_existing_fragment(self):
        self.write("fix-old.txt", "Edited after publication.")
        with self.assertRaisesRegex(ValueError, "added once"):
            self.render(self.commit())

    def test_rejects_invalid_filename(self):
        self.write("uncategorized.txt", "Uncategorized.")
        with self.assertRaisesRegex(ValueError, "valid category"):
            self.render(self.commit())

    def test_rejects_symlink(self):
        (self.folder / "feature-link.txt").symlink_to("fix-old.txt")
        with self.assertRaisesRegex(ValueError, "ordinary"):
            self.render(self.commit())

    def test_rejects_multiline_urls_and_empty_content(self):
        for value in (b"", b"Two\nlines\n", b"https://example.invalid", b"Text\x00", b"A" * 281):
            with self.subTest(value=value):
                with self.assertRaises(ValueError):
                    NOTES.read_line(value)

    def test_rejects_wrong_history_or_noncommit(self):
        self.write("fix-next.txt", "Candidate.")
        source = self.commit()
        with self.assertRaisesRegex(ValueError, "not an ancestor"):
            NOTES.render(self.repo, source, self.previous, "0.1.0-alpha.121")
        with self.assertRaisesRegex(ValueError, "must be commits"):
            self.render(self.git("rev-parse", "HEAD^{tree}"))
        with self.assertRaisesRegex(ValueError, "full commit SHAs"):
            self.render("HEAD")


if __name__ == "__main__":
    unittest.main()
