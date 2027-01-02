"""Exact historical Apple-only scope, real Git source proof, no provider access."""
import copy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import admission as a
from authored_compact_source import AuthoredSourceProof, FRAGMENTS, LEGACY
from cumulative_historical_scope import SCOPE, DIRECTORY, validate, load
from cumulative_notes import render
from public_release_history import PublicHistoryEntry
from publisher import Hold, canonical, sha

V = "0.1.0-alpha.9991"
NOW = "0.1.0-alpha.9992"
APPLE_NAME = "install-ios-private-test-signing.txt"
ANDROID_NAME = "install-android-update-recovery.txt"
APPLE = "• Private iPhone testing prep: registered single-device signing, encrypted delivery. No Store/TestFlight upload."
ANDROID = "• Verified Android update resumes correctly after network reconnect."
# Exact renderer sorted filenames: Android before iOS.
CHAPTER = ["Test release.", "Installation and updates", ANDROID, APPLE]
LANGS = set(a.LOCALES) - {"en-US"}


def markdown(version, blocks):
    return "## " + version + " — public prerelease\n\n" + "\n\n".join(
        line.replace("• ", "- ", 1) if line.startswith("• ") else line for line in blocks) + "\n"


class HistoricalAppleScopeTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.repo = self.root / "source"
        self.repo.mkdir()
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "Synthetic scope test")
        self.git("config", "user.email", "test@example.invalid")
        self.write("README", "before")
        self.base = self.commit()
        self.apple_fragment = (APPLE[2:] + "\n").encode()
        self.android_fragment = (ANDROID[2:] + "\n").encode()
        self.write(FRAGMENTS + APPLE_NAME, self.apple_fragment)
        self.write(FRAGMENTS + ANDROID_NAME, self.android_fragment)
        literal = {lang: {"title_suffix": "— public prerelease", "blocks": [
            "Test release.", "Installation and updates", "• " + lang + " " + ANDROID[2:],
            "• " + lang + " " + APPLE[2:]]} for lang in LANGS}
        review = {"schema": 1, "chapters": [{"source_sha256": a.localized.fingerprint("public prerelease", CHAPTER),
                                             "blocks": CHAPTER, "locales": literal}]}
        self.write(LEGACY, canonical(review))
        self.old = self.commit()
        self.entry = PublicHistoryEntry(V, self.old, self.base, markdown(V, CHAPTER))
        self.write("README", "current")
        self.new = self.commit()
        self.target = PublicHistoryEntry(NOW, self.new, self.old, markdown(NOW, ["Test release.", "Fixes",
                                         "• Android update history highlights detailed verified changes."]))
        self.raw = (self.entry.markdown + "\n" + self.target.markdown).encode()
        self.source = a.localized.parse_release_notes(self.raw.decode())
        self.packs = {lang: {"schema": 1, "locale": lang, "notes": {}} for lang in LANGS}
        for lang, pack in self.packs.items():
            for version, chapter in self.source.items():
                pack["notes"][version] = {"title": chapter["title"], "blocks": [
                    "• " + lang + " " + block[2:] if block.startswith("• ") else block for block in chapter["blocks"]],
                    "source_sha256": a.localized.fingerprint(chapter["title"], chapter["blocks"])}
        self.manifest = {"schema": 1, "scope": SCOPE, "version": V, "source": self.entry.source,
                         "previous": self.entry.previous,
                         "source_sha256": a.localized.fingerprint(self.source[V]["title"], CHAPTER),
                         "excluded": [self.exclusion(3, APPLE_NAME, self.apple_fragment)]}
        self.proof = self.proof_for(self.entry)

    def git(self, *args):
        return subprocess.check_output(["git", "--no-replace-objects", "-C", str(self.repo), *args],
                                       stderr=subprocess.DEVNULL, text=True).strip()

    def write(self, path, value):
        where = self.repo / path
        where.parent.mkdir(parents=True, exist_ok=True)
        where.write_bytes(value if isinstance(value, bytes) else value.encode())

    def commit(self):
        self.git("add", ".")
        self.git("commit", "-qm", "synthetic immutable source")
        return self.git("rev-parse", "HEAD")

    def proof_for(self, entry):
        return AuthoredSourceProof(self.repo, [entry, self.target], localized=a.localized,
                                   parse_legacy=a.staged_notes.sync.parse_feature_templates)

    def exclusion(self, index, name, fragment):
        return {"index": index, "reason": "apple-only",
                "source_fragment": {"name": name, "source_sha256": sha(fragment)},
                "original_sha256": {"en-US": sha(CHAPTER[index].encode()), **{
                    lang: sha(self.packs[lang]["notes"][V]["blocks"][index].encode()) for lang in LANGS}}}

    def check(self, manifest=None, entry=None, target=NOW, source=None, packs=None, proof=None):
        return validate(canonical(self.manifest if manifest is None else manifest), entry or self.entry, target,
                        self.source if source is None else source, self.packs if packs is None else packs,
                        localized=a.localized, fragment_proof=proof or self.proof)

    def test_exact_historical_apple_only_preserves_all_android_and_current_notes(self):
        before = copy.deepcopy(self.source)
        before_packs = copy.deepcopy(self.packs)
        scope = self.check()
        # No scope manifest existed in the old immutable source; new review
        # still binds that source, chapter, all 5 locale hashes and exact fragment.
        self.assertEqual(self.git("ls-tree", self.old, "--", DIRECTORY), "")
        proof = scope["excluded"][0]["source_review"]
        self.assertEqual(proof["reference"]["source"], self.old)
        self.assertEqual(proof["previous"], self.base)
        self.assertEqual(proof["fragment"], APPLE_NAME)
        self.assertEqual(proof["review_kind"], "legacy-whole-chapter")
        result, receipt, _ = render(self.raw, self.packs, {"version": NOW, "build": 9992},
                                    {"build": 9990, "source": self.base}, [self.entry, self.target],
                                    scope_loader=lambda entry: scope if entry.version == V else None,
                                    localized=a.localized, regions=a.LOCALES, maintenance=a.MAINTENANCE_BLOCKS,
                                    channel_maintenance=a.PLAY_CHANNEL_MAINTENANCE)
        self.assertEqual(receipt["selected"], [{"version": V, "index": 2}, {"version": NOW, "index": 2}])
        self.assertEqual(receipt["skipped"], [{"version": V, "index": 3, "reason": "reviewed-channel-exclusion"}])
        self.assertTrue(all("Private iPhone" not in row["text"] and "Android update resumes" in row["text"]
                            and "Android update history" in row["text"] for row in result))
        self.assertEqual(self.source, before)
        self.assertEqual(self.packs, before_packs)
        self.assertIn(APPLE, self.source[V]["blocks"])

    def test_reviewed_fix_apple_selector_still_requires_immutable_proof(self):
        # An Apple-only fix is eligible for explicit review, never for automatic
        # omission. The exact source proof still checks its immutable category,
        # occurrence, complete locale text and reviewed registry bytes.
        bad = copy.deepcopy(self.manifest)
        bad["excluded"][0]["source_fragment"]["name"] = "fix-apple-store-signing.txt"
        with self.assertRaisesRegex(Hold, "category differs"):
            self.check(bad)
        bad["excluded"][0]["source_fragment"]["name"] = "fix-android-store-signing.txt"
        with self.assertRaisesRegex(Hold, "Apple distribution fragment"):
            self.check(bad)
        actual = json.loads((a.ROOT / DIRECTORY / "0.1.0-alpha.379.json").read_bytes())
        rows = actual["excluded"]
        self.assertEqual(len(rows), 14)
        self.assertEqual({row["index"] for row in rows}, {2,3,4,5,*range(9,19)})
        self.assertEqual(sum(row["source_fragment"]["name"].startswith("fix-") for row in rows), 4)
        self.assertTrue(all(row["reason"] == "apple-only" and
                            set(row["original_sha256"]) == set(a.LOCALES) for row in rows))

    def test_wrong_source_previous_chapter_version_current_target_held(self):
        for field, value in (("source", "d" * 40), ("previous", "d" * 40),
                             ("source_sha256", "d" * 64), ("version", "0.1.0-alpha.9990")):
            with self.subTest(field=field), self.assertRaises(Hold):
                self.check({**self.manifest, field: value})
        with self.assertRaisesRegex(Hold, "current/future"):
            self.check(target=V)

    def test_locale_hash_alignment_missing_extra_and_other_reason_held(self):
        for lang in a.LOCALES:
            bad = copy.deepcopy(self.manifest)
            bad["excluded"][0]["original_sha256"][lang] = "f" * 64
            with self.assertRaisesRegex(Hold, "locale bullet hashes"):
                self.check(bad)
        for lang in LANGS:
            bad = copy.deepcopy(self.manifest)
            bad["excluded"][0]["original_sha256"].pop(lang)
            with self.assertRaises(Hold):
                self.check(bad)
        for index, reason in ((1, "apple-only"), (3, "github-preview-only"), (3, "other")):
            bad = copy.deepcopy(self.manifest)
            bad["excluded"][0].update(index=index, reason=reason)
            with self.assertRaises(Hold):
                self.check(bad)
        bad = copy.deepcopy(self.manifest)
        bad["excluded"].append(bad["excluded"][0])
        with self.assertRaises(Hold):
            self.check(bad)

    def test_wrong_index_or_exact_android_fragment_cannot_be_omitted(self):
        bad = copy.deepcopy(self.manifest)
        bad["excluded"][0]["index"] = 2
        with self.assertRaisesRegex(Hold, "locale bullet hashes"):
            self.check(bad)
        # Even constructing a new exact hash vector for this Android update
        # cannot present its ordinary Android source fragment as Apple-only.
        bad["excluded"] = [self.exclusion(2, ANDROID_NAME, self.android_fragment)]
        with self.assertRaisesRegex(Hold, "Apple distribution fragment"):
            self.check(bad)
        # A misleading Apple selector with the exact Android occurrence also fails
        # the immutable blob/full frozen bullet proof, not just the name filter.
        bad["excluded"][0]["source_fragment"] = {"name": APPLE_NAME, "source_sha256": sha(self.apple_fragment)}
        with self.assertRaises(Hold):
            self.check(bad)

    def test_tampered_full_chapter_or_actual_locale_bullet_held(self):
        source = copy.deepcopy(self.source)
        source[V]["blocks"][2] += " modified"
        with self.assertRaisesRegex(Hold, "full public chapter"):
            self.check(source=source)
        packs = copy.deepcopy(self.packs)
        packs["fr"]["notes"][V]["blocks"][3] += " modifié"
        with self.assertRaisesRegex(Hold, "locale bullet hashes"):
            self.check(packs=packs)

    def test_unreviewed_or_mutated_immutable_source_fragment_held(self):
        bad = copy.deepcopy(self.manifest)
        bad["excluded"][0]["source_fragment"]["source_sha256"] = "d" * 64
        with self.assertRaisesRegex(Hold, "fragment differs"):
            self.check(bad)
        bad = copy.deepcopy(self.manifest)
        bad["excluded"][0]["source_fragment"]["name"] = "install-ios-not-present.txt"
        with self.assertRaisesRegex(Hold, "not added"):
            self.check(bad)
        # Reusing the same earlier fragment in an unrelated later range cannot
        # make it newly authored, even though the immutable blob still exists.
        later = PublicHistoryEntry(V, self.new, self.old, self.entry.markdown)
        bad = {**self.manifest, "source": later.source, "previous": later.previous}
        with self.assertRaisesRegex(Hold, "not added"):
            self.check(bad, entry=later, proof=self.proof_for(later))

    def test_missing_both_preserves_primary_missing_counterpart_and_conflicts_held(self):
        product, control = self.root / "product", self.root / "control"
        paths = [root / DIRECTORY / (V + ".json") for root in (product, control)]
        for path in paths:
            path.parent.mkdir(parents=True)

        def call(primary=None):
            return load(product, control, self.entry, NOW, self.source, self.packs, primary,
                        localized=a.localized, regular_read=a.staged_notes.regular_read, fragment_proof=self.proof)

        primary = {"scope": "historical-original"}
        self.assertIs(call(primary), primary)
        paths[0].write_bytes(canonical(self.manifest))
        with self.assertRaisesRegex(Hold, "counterpart"):
            call()
        paths[1].write_bytes(canonical(self.manifest) + b" ")
        with self.assertRaisesRegex(Hold, "differ"):
            call()
        paths[1].write_bytes(canonical(self.manifest))
        with self.assertRaisesRegex(Hold, "conflicts"):
            call(primary)
        self.assertEqual(call(), self.check())
        paths[0].unlink()
        paths[0].symlink_to(paths[1])
        with self.assertRaisesRegex(Hold, "Unsafe"):
            call()


if __name__ == "__main__":
    unittest.main()
