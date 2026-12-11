# SPDX-License-Identifier: Apache-2.0
import hashlib
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from desktop_promotion import ownership_marker
from public_release_history import public_history_chain, verified_entry
from release_plan_receipt import PREFIX

SOURCE = "a" * 40
PREVIOUS = "b" * 40
TAG = "v0.1.0-alpha.141"
NOTES = (
    "# OCF App 0.1.0-alpha.141\n\nTest release.\n\n## Fixes\n\n"
    "- Tested installers include release history.\n\n"
    f"Source: {SOURCE}\nPrevious release source: {PREVIOUS}\n"
)


def release(notes=NOTES):
    digest = hashlib.sha256(notes.encode()).hexdigest()
    receipt = f"{PREFIX} {TAG} {SOURCE} {PREVIOUS} {digest} {'1' * 64} -->"
    body = notes.rstrip() + "\n\n## Desktop downloads\n- Install instructions.\n\n"
    return dict(tag_name=TAG, draft=False, prerelease=True, published_at="2026-12-11T17:45:00Z",
                body=body + ownership_marker(SOURCE) + "\n" + receipt + "\n")


class PublicHistoryTests(unittest.TestCase):
    def test_owned_public_notes_render_an_offline_entry(self):
        item = verified_entry(release(), SOURCE)
        self.assertEqual((item.version, item.source, item.previous), (TAG[1:], SOURCE, PREVIOUS))
        self.assertIn("## 0.1.0-alpha.141 — public prerelease", item.markdown)
        self.assertIn("\nFixes\n\n- Tested installers include release history.", item.markdown)
        self.assertNotIn("Install instructions.", item.markdown)

    def test_the_renderer_language_and_installer_groups_are_supported(self):
        for heading in ("Language updates", "Installation and updates"):
            with self.subTest(heading=heading):
                notes = NOTES.replace("## Fixes", f"## {heading}")
                self.assertIn(f"\n{heading}\n", verified_entry(release(notes), SOURCE).markdown)

    def test_never_import_draft_wrong_tag_or_edited_notes(self):
        for row, sha, error in (
            (dict(release(), draft=True), SOURCE, "Not a published"),
            (release(), PREVIOUS, "identity"),
            (dict(release(), body=release()["body"].replace("Tested", "Untested")), SOURCE, "SHA-256"),
            (dict(release(), body=NOTES), SOURCE, "no unique"),
        ):
            with self.subTest(error=error), self.assertRaisesRegex(ValueError, error):
                verified_entry(row, sha)

    def test_drop_non_changelog_content_even_if_digested(self):
        for payload in ("- Visit https://example.com", "### Extra heading"):
            notes = NOTES.replace("- Tested installers include release history.", payload)
            with self.subTest(payload=payload), self.assertRaisesRegex(ValueError, "Unexpected"):
                verified_entry(release(notes), SOURCE)


    def test_history_honors_current_baseline_and_omits_draft_versions(self):
        manual_tag = "v0.1.0-alpha.139"
        draft_tag = "v0.1.0-alpha.140"
        manual = dict(release(), tag_name=manual_tag, body="Existing manual notes")
        draft = dict(release(), tag_name=draft_tag, draft=True)
        refs = {TAG: SOURCE, manual_tag: PREVIOUS, draft_tag: "c" * 40}
        entries = public_history_chain(SOURCE, [draft, manual, release()], refs)
        self.assertEqual([x.version for x in entries], [TAG[1:]])
        self.assertEqual(public_history_chain(PREVIOUS, [draft, manual, release()], refs), [])
        with self.assertRaisesRegex(ValueError, "same source"):
            public_history_chain(SOURCE, [release(), release()], refs)
