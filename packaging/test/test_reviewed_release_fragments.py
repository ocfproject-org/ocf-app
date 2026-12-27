import hashlib
from importlib import import_module
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
renderer = import_module("render-github-prerelease-notes")
review = import_module("reviewed_release_fragments")
sync = import_module("sync-repository-changelog")

class ReviewedFragmentTests(unittest.TestCase):
    def setUp(self):
        t = tempfile.TemporaryDirectory()
        self.addCleanup(t.cleanup)
        self.repo = Path(t.name)
        for args in (("init", "-q"), ("config", "user.name", "Tests"), ("config", "user.email", "tests@example.invalid")):
            self.git(*args)
        self.write("CHANGELOG.md", "# App changelog\n\n## Unreleased\n\nNothing.\n")
        self.previous = self.commit()
        self.records = {}

    def git(self, *args):
        return subprocess.check_output(["git", "-C", str(self.repo), *args], text=True).strip()

    def write(self, path, text):
        p = self.repo / path
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding="utf-8")

    def commit(self):
        self.git("add", ".")
        self.git("commit", "-qm", "fixture")
        return self.git("rev-parse", "HEAD")

    def fragment(self, name, text):
        self.write(review.FRAGMENTS + name, text + "\n")
        self.records[name] = {"text": text, "source_sha256": hashlib.sha256((text+"\n").encode()).hexdigest(),
                              "locales": {l: f"{l}: specific test explanation." for l in review.LOCALES}}
        self.registry()
    def registry(self):
        self.write(review.REVIEW_PATH, json.dumps({"schema":1,"fragments":self.records})+"\n")
    def render(self, source, previous=None):
        return renderer.render(self.repo, previous or self.previous, source, "0.1.0-alpha.999")

    def test_source_bound_activation_preserves_legacy_and_refuses_unnoted_future(self):
        self.write("packaging/legacy.py", "# old")
        legacy = self.commit()
        self.assertIn("Maintenance release", self.render(legacy))
        self.fragment("install-review.txt", "Require exact authored release notes.")
        start = self.commit()
        self.assertIn("Require exact authored release notes.", self.render(start))
        self.write("packaging/next.py", "# a real build change")
        no_note = self.commit()
        # Even if previous publication is stale and the range has old notes,
        # the new unnoted release cannot pass.
        with self.assertRaisesRegex(ValueError, "specific reviewed note"):
            self.render(no_note)

    def test_multiple_reviewed_merges_render_all_specific_notes(self):
        self.fragment("install-review.txt", "Require exact authored release notes.")
        self.commit()
        self.fragment("fix-second.txt", "Correct an actual playback failure.")
        source = self.commit()
        result = self.render(source)
        self.assertIn("Require exact authored release notes.", result)
        self.assertIn("Correct an actual playback failure.", result)
        self.assertNotIn("Maintenance release", result)
        self.assertTrue(renderer.validate_review_change(self.repo, self.git("rev-parse", source+"^1"),source))

    def test_bogus_fragment_or_translation_digest_fails(self):
        self.fragment("install-filler.txt", "Maintenance release. No user-facing app changes.")
        source=self.commit()
        with self.assertRaisesRegex(ValueError,"vague"):
            self.render(source)

    def test_unbound_translation_and_historical_mutation_fail(self):
        self.fragment("install-review.txt", "Require exact authored release notes.")
        before = self.commit()
        self.records["install-review.txt"]["locales"].pop("fr")
        self.registry()
        after=self.commit()
        with self.assertRaisesRegex(ValueError,"Invalid"):
            renderer.validate_review_change(self.repo,before,after)
        self.records["install-review.txt"]["locales"]["fr"]="Changed old translation without new note."
        self.fragment("fix-new.txt","Correct a newly observed defect.")
        changed=self.commit()
        with self.assertRaisesRegex(ValueError,"cannot be edited"):
            renderer.validate_review_change(self.repo,before,changed)

    def test_mixed_reviewed_fragments_compose_exact_locale_and_fail_missing(self):
        self.fragment("feature-one.txt", "Introduce a specific feature.")
        self.fragment("fix-two.txt", "Fix the same exact playback issue.")
        source=self.commit()
        blocks = ["Test release.","New features","• Introduce a specific feature.","Fixes","• Fix the same exact playback issue."]
        translated=review.translate(blocks,renderer.reviewed_at(self.repo,source),"fr")
        self.assertEqual(translated["blocks"][2],"• fr: specific test explanation.")
        self.assertIsNone(review.translate(blocks+["• Unreviewed change"],self.records,"fr"))

    def test_registry_exact_bytes_and_once_only(self):
        self.fragment("install-review.txt", "Require exact authored release notes.")
        parent=self.commit()
        self.write(review.FRAGMENTS+"install-review.txt", "Actually different.\n")
        after=self.commit()
        with self.assertRaisesRegex(ValueError,"differs"):
            renderer.validate_review_change(self.repo,parent,after)

    def test_exact_legacy_and_fragment_overlap_cannot_change_translation(self):
        self.fragment("install-review.txt", "Require exact authored release notes.")
        records=review.load(self.repo)
        blocks=["Test release.","Installation and updates","• Require exact authored release notes."]
        digest=sync.notes.fingerprint("public prerelease",blocks)
        legacy={"source_sha256":digest,"blocks":blocks,"locales":{
            locale:review.translate(blocks,records,locale) for locale in review.LOCALES}}
        chapters={digest:legacy}
        self.assertEqual(sync.ReviewedTemplates(chapters,records),chapters)
        legacy["locales"]["fr"]["blocks"][-1]="• Inconsistent translated note."
        with self.assertRaisesRegex(ValueError,"Reviewed fragment and legacy chapter translations disagree"):
            sync.ReviewedTemplates(chapters,records)

    def test_staged_pack_uses_reviewed_composed_fragment(self):
        self.fragment("install-review.txt", "Require exact authored release notes.")
        records=review.load(self.repo)
        root=Path(__file__).resolve().parents[2]
        md=(root/"CHANGELOG.md").read_text()
        future="0.1.0-alpha.999"
        md += "\n## "+future+" — public prerelease\n\nTest release.\n\nInstallation and updates\n\n- Require exact authored release notes.\n"
        for locale,path in sync.PACK_PATHS.items():
            raw=(root/path).read_bytes()
            packed=sync.reconcile_pack(md,raw,locale,sync.ReviewedTemplates({},records))
            data=json.loads(packed)
            self.assertEqual(data["notes"][future]["blocks"][2],f"• {locale}: specific test explanation.")
            self.assertEqual(data["notes"]["0.1.0-alpha.293"],json.loads(raw)["notes"]["0.1.0-alpha.293"])

if __name__=="__main__":
    unittest.main()
