# SPDX-License-Identifier: Apache-2.0
import hashlib
from importlib import import_module
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from desktop_promotion import ownership_marker
from public_release_history import insert_public_history, older_public_history, verified_entry
from release_plan_receipt import PREFIX, frozen_plan

SOURCE = "a" * 40
PREVIOUS = "b" * 40
TAG = "v0.1.0-alpha.141"
NOTES = (
    "# OCF App 0.1.0-alpha.141\n\nTest release.\n\n## Fixes\n\n"
    "- Tested installers include release history.\n\n"
    f"Source: {SOURCE}\nPrevious release source: {PREVIOUS}\n"
)


def release(notes=NOTES, tag=TAG, source=SOURCE):
    digest = hashlib.sha256(notes.encode()).hexdigest()
    receipt = f"{PREFIX} {tag} {source} {PREVIOUS} {digest} {'1' * 64} -->"
    body = notes.rstrip() + "\n\n## Desktop downloads\n- Install instructions.\n\n"
    return dict(tag_name=tag, draft=False, prerelease=True, published_at="2026-12-11T17:45:00Z",
                body=body + ownership_marker(source) + "\n" + receipt + "\n")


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


    def test_history_includes_late_publish_with_same_previous_baseline(self):
        later_tag, later_sha = "v0.1.0-alpha.142", "c" * 40
        later_notes = NOTES.replace("0.1.0-alpha.141", later_tag[1:]).replace(SOURCE, later_sha)
        later = release(later_notes, tag=later_tag, source=later_sha)
        manual = dict(release(), tag_name="v0.1.0-alpha.139", body="Legacy manual notes")
        draft = dict(release(), tag_name="v0.1.0-alpha.140", draft=True)
        refs = {TAG: SOURCE, later_tag: later_sha, "v0.1.0-alpha.139": PREVIOUS}
        parents = [later_sha, SOURCE, PREVIOUS]
        entries = older_public_history("0.1.0-alpha.143", [later, draft, manual, release()], refs, parents)
        self.assertEqual([x.version for x in entries], [later_tag[1:], TAG[1:]])
        self.assertEqual([x.previous for x in entries], [PREVIOUS, PREVIOUS])
        self.assertEqual(
            [x.version for x in older_public_history(later_tag[1:], [later, release()], refs, parents)],
            [TAG[1:]],
        )
        self.assertEqual(
            [x.version for x in older_public_history("0.1.0-alpha.143", [later, release()], refs, [SOURCE])],
            [TAG[1:]],
        )
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            older_public_history("0.1.0-alpha.143", [release(), release()], refs, parents)

    def test_bundle_preserves_existing_bytes_and_replays_idempotently(self):
        chapter = verified_entry(release(), SOURCE)
        latest = "## 0.1.0-alpha.143 — public prerelease\n\n- Current release.\n\n"
        old = "## Unreleased\n\n- Keep this.\n\n## 0.1.0-alpha.139 — public prerelease\n\n- Old bytes.\n"
        base = "# OCF app changelog\n\n" + latest + old
        result = insert_public_history(base, "0.1.0-alpha.143", [chapter])
        self.assertEqual(result.replace(chapter.markdown + "\n", ""), base)
        self.assertLess(result.index(chapter.version), result.index("0.1.0-alpha.139"))
        self.assertEqual(insert_public_history(result, "0.1.0-alpha.143", [chapter]), result)

    def test_bundle_rejects_current_and_duplicate_history_entries(self):
        chapter = verified_entry(release(), SOURCE)
        base = "## 0.1.0-alpha.143 — public prerelease\n"
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            insert_public_history(base, "0.1.0-alpha.143", [chapter, chapter])
        with self.assertRaisesRegex(ValueError, "Invalid historical release version"):
            insert_public_history(chapter.markdown, chapter.version, [chapter])

    def generated_history(self, count):
        rows, refs = [], {}
        for i in range(1, count + 1):
            tag = f"v0.1.0-alpha.{i}"
            sha = f"{i:040x}"
            notes = NOTES.replace(TAG[1:], tag[1:]).replace(SOURCE, sha)
            rows.append(release(notes, tag, sha))
            refs[tag] = sha
        return rows, refs

    def test_verified_history_preserves_every_chapter_beyond_200(self):
        for count in (200, 201):
            rows, refs = self.generated_history(count)
            entries = older_public_history("0.1.0-alpha.2000", rows, refs, refs.values())
            expected = [verified_entry(row, refs[row["tag_name"]]) for row in reversed(rows)]
            self.assertEqual(entries, expected)
            base = "## 0.1.0-alpha.2000 — public prerelease\n\n- Current.\n"
            result = insert_public_history(base, "0.1.0-alpha.2000", entries)
            self.assertEqual(result, base + "\n" + "\n".join(e.markdown + "\n" for e in expected))
            self.assertEqual(insert_public_history(result, "0.1.0-alpha.2000", entries), result)

    def test_count_and_invalid_custom_limits_fail_closed(self):
        rows, refs = self.generated_history(1001)
        for limit in (True, 0, -1, 1001, 1.0):
            with self.assertRaisesRegex(ValueError, "Invalid.*limit"):
                older_public_history("0.1.0-alpha.2000", [], {}, [], limit=limit)
        with self.assertRaisesRegex(ValueError, "oversized"):
            older_public_history("0.1.0-alpha.2000", rows, refs, refs.values())
        self.assertEqual(len(older_public_history("0.1.0-alpha.2000", rows[:-1], refs, refs.values())), 1000)

    def test_exact_aggregate_utf8_byte_budgets_and_oversized_body(self):
        rows, refs = self.generated_history(2)
        chapter_bytes = sum(len(verified_entry(row, refs[row["tag_name"]]).markdown.encode()) for row in rows)
        body_bytes = sum(len(row["body"].encode()) for row in rows)
        for constant, total in (("MAX_BUNDLED_BYTES", chapter_bytes), ("MAX_VERIFIED_HISTORY_BODY_BYTES", body_bytes)):
            with patch("public_release_history." + constant, total):
                self.assertEqual(len(older_public_history("0.1.0-alpha.2000", rows, refs, refs.values())), 2)
            with patch("public_release_history." + constant, total - 1), self.assertRaisesRegex(ValueError, "byte budget"):
                older_public_history("0.1.0-alpha.2000", rows, refs, refs.values())
        with self.assertRaisesRegex(ValueError, "Not a published"):
            verified_entry(dict(release(), body=release()["body"] + "é" * (1024 * 1024)), SOURCE)
        entries = older_public_history("0.1.0-alpha.2000", rows, refs, refs.values())
        base = "## 0.1.0-alpha.2000 — public prerelease\n\n- Current.\n"
        expected = insert_public_history(base, "0.1.0-alpha.2000", entries)
        with patch("public_release_history.MAX_BUNDLED_BYTES", len(expected.encode())):
            self.assertEqual(insert_public_history(base, "0.1.0-alpha.2000", entries), expected)
        with patch("public_release_history.MAX_BUNDLED_BYTES", len(expected.encode()) - 1), self.assertRaisesRegex(ValueError, "byte budget"):
            insert_public_history(base, "0.1.0-alpha.2000", entries)


        renderer = import_module("render-github-prerelease-notes")
        with TemporaryDirectory() as tmp:
            repo = Path(tmp)

            def git(*args):
                return subprocess.check_output(["git", *args], cwd=repo, text=True).strip()

            git("init", "-q")
            git("config", "user.email", "tests@example.invalid")
            git("config", "user.name", "OCF tests")
            (repo / "CHANGELOG.md").write_text("# Changelog\n\n## Unreleased\n")
            git("add", "CHANGELOG.md")
            git("commit", "-qm", "chore: setup fixture")
            previous = git("rev-parse", "HEAD")
            git("commit", "--allow-empty", "-qm", "chore: maintain release workflow")
            source = git("rev-parse", "HEAD")

            def render(baseline):
                return tuple(
                    renderer.render(repo, baseline, source, TAG[1:], bundled=bundled).encode()
                    for bundled in (False, True)
                )

            _, receipt = frozen_plan(TAG, source, None, lambda: previous, render)
            public, _ = render(previous)
            body = public.decode() + "\n" + ownership_marker(source) + "\n" + receipt + "\n"
            row = dict(release(), body=body)
            entry = verified_entry(row, source)
            self.assertRegex(entry.markdown, "No user-facing changes|Maintenance release")
            self.assertEqual(frozen_plan(TAG, source, body, lambda: source, render), (previous, receipt))
