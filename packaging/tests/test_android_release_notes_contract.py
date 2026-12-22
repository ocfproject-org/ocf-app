# SPDX-License-Identifier: Apache-2.0
"""Exercise the release renderer and its Android update-reader contract."""
import hashlib
from importlib import import_module
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from public_release_history import verified_entry

renderer = import_module("render-github-prerelease-notes")
MAINTENANCE = "- Maintenance release. No user-facing app changes."
SOURCE_247 = "26fe7ade4106cdd4c9662d9685bcaaefaec92efe"
PREVIOUS_247 = "c812a5412f312c127ab607e979e4b1250be20f06"
NOTES_247 = (
    "# OCF App 0.1.0-alpha.247\n\nTest release.\n\n"
    f"{MAINTENANCE}\n\n"
    f"Source: {SOURCE_247}\nPrevious release source: {PREVIOUS_247}\n"
)
NOTES_247_DIGEST = "171b6a56f8ccc010ea99b4dc5f348cccba79f8c396715f25415d8866624318e3"
BUNDLED_247_DIGEST = "f4b4c1a786db97a257f622e0ed3f6f1bf31734d34804b60e4b0e4e49b36c529b"


class AndroidReleaseNotesContractTest(unittest.TestCase):
    def test_new_maintenance_release_uses_the_existing_android_section_grammar(self):
        with TemporaryDirectory() as directory:
            repo = Path(directory)

            def git(*args):
                return subprocess.check_output(
                    ["git", "-C", str(repo), *args], text=True
                ).strip()

            git("init", "-q")
            git("config", "user.name", "Tests")
            git("config", "user.email", "tests@example.invalid")
            git("config", "core.hooksPath", "/dev/null")
            (repo / "CHANGELOG.md").write_text("# Changelog\n\n## Unreleased\n")
            git("add", "CHANGELOG.md")
            git("commit", "-qm", "chore: initial release")
            previous = git("rev-parse", "HEAD")
            git("commit", "--allow-empty", "-qm", "chore: maintenance")
            source = git("rev-parse", "HEAD")
            version = "0.1.0-alpha.248"
            # The existing Android parser requires this version, an accepted
            # section before its first bullet, and the exact-form Source line.
            self.assertEqual(
                renderer.render(repo, previous, source, version),
                f"# OCF App {version}\n\nTest release.\n\n"
                f"## Installation and updates\n\n{MAINTENANCE}\n\n"
                f"Source: {source}\nPrevious release source: {previous}\n",
            )
            self.assertIn(
                f"\nInstallation and updates\n\n{MAINTENANCE}\n\n",
                renderer.render(repo, previous, source, version, bundled=True),
            )

    def test_frozen_247_public_notes_remain_verified(self):
        # The canonical note bytes and marker come from the published .247
        # release. Frozen historical replay still uses the tagged renderer.
        self.assertEqual(hashlib.sha256(NOTES_247.encode()).hexdigest(), NOTES_247_DIGEST)
        marker = (
            f"<!-- ocf-release-plan:v1 v0.1.0-alpha.247 {SOURCE_247} "
            f"{PREVIOUS_247} {NOTES_247_DIGEST} {BUNDLED_247_DIGEST} -->"
        )
        body = (
            NOTES_247
            + f"\n<!-- ocf-desktop-release-source:{SOURCE_247} -->\n{marker}\n"
        )
        release = dict(
            tag_name="v0.1.0-alpha.247",
            draft=False,
            prerelease=True,
            published_at="2026-12-22T09:23:48Z",
            body=body,
        )
        entry = verified_entry(release, SOURCE_247)
        self.assertIn(MAINTENANCE, entry.markdown)
        self.assertNotIn("Installation and updates", entry.markdown)
        edited = body.replace(MAINTENANCE, f"## Installation and updates\n\n{MAINTENANCE}")
        with self.assertRaisesRegex(ValueError, "frozen SHA-256"):
            verified_entry(dict(release, body=edited), SOURCE_247)


if __name__ == "__main__":
    unittest.main()
