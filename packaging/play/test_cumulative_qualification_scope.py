"""Review-only fixed literal qualification scope and fail-closed controls."""
import copy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import admission as a
from authored_compact_source import AuthoredSourceProof, FRAGMENTS, REGISTRY
from cumulative_qualification_scope import REVIEWED, SCOPE, validate
from public_release_history import PublicHistoryEntry
from publisher import Hold, canonical, sha

V = "0.1.0-alpha.9991"
NOW = "0.1.0-alpha.9992"
QA = next(iter(REVIEWED))
DIGEST, LITERAL = REVIEWED[QA]
MIXED_NAME = "install-sources-reviewed-multi-abi-package-path.txt"
LANGS = set(a.LOCALES) - {"en-US"}


class LocalQualificationReviewTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.repo = Path(temp.name)
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "Synthetic scope test")
        self.git("config", "user.email", "test@example.invalid")
        self.write("README", b"before")
        self.base = self.commit()
        registry = json.loads((a.ROOT / REGISTRY).read_bytes())
        records = {name: registry["fragments"][name] for name in (QA, MIXED_NAME)}
        for name, record in records.items():
            self.write(FRAGMENTS + name, (record["text"]+"\n").encode())
        self.write(REGISTRY, canonical({"schema":1,"fragments":records}))
        self.old = self.commit()
        blocks = ["Test release.", "Installation and updates",
                  "• "+LITERAL, "• "+records[MIXED_NAME]["text"]]
        text = f"## {V} — public prerelease\n\n" + "\n\n".join(
            b.replace("• ", "- ", 1) if b.startswith("• ") else b for b in blocks)+"\n"
        self.entry = PublicHistoryEntry(V, self.old, self.base, text)
        self.source = a.localized.parse_release_notes(text)
        digest = a.localized.fingerprint(self.source[V]["title"], blocks)
        self.packs = {lang:{"schema":1,"locale":lang,"notes":{V:{
            "title":V+" — public prerelease", "source_sha256":digest,
            "blocks":["Test release.","Installation and updates",
                       "• "+records[QA]["locales"][lang],
                       "• "+records[MIXED_NAME]["locales"][lang]]}}} for lang in LANGS}
        self.manifest = {"schema":1,"scope":SCOPE,"version":V,"source":self.old,
                         "previous":self.base,"source_sha256":digest,
                         "excluded":[self.row(2, QA, DIGEST)]}
        self.proof = AuthoredSourceProof(self.repo,[self.entry],localized=a.localized,
                                         parse_legacy=a.staged_notes.sync.parse_feature_templates)

    def git(self,*args):
        return subprocess.check_output(["git","-C",str(self.repo),*args],text=True).strip()

    def write(self,path,raw):
        p=self.repo/path
        p.parent.mkdir(parents=True,exist_ok=True)
        p.write_bytes(raw)

    def commit(self):
        self.git("add",".")
        self.git("commit","-qm","synthetic immutable source")
        return self.git("rev-parse","HEAD")

    def row(self,index,name,digest):
        return {"index":index,"reason":"local-qualification-only",
                "source_fragment":{"name":name,"source_sha256":digest},
                "original_sha256":{"en-US":sha(self.source[V]["blocks"][index].encode()),
                                   **{lang:sha(self.packs[lang]["notes"][V]["blocks"][index].encode())
                                      for lang in LANGS}}}

    def check(self,m=None,target=NOW,packs=None):
        return validate(canonical(self.manifest if m is None else m),self.entry,target,
                        self.source,self.packs if packs is None else packs,
                        localized=a.localized,fragment_proof=self.proof)

    def test_exact_review_and_mixed_bullet_retained(self):
        proof=self.check()
        self.assertEqual([r["index"] for r in proof["excluded"]],[2])
        self.assertEqual(proof["excluded"][0]["source_review"]["fragment"],QA)
        self.assertIn("technical metadata privacy",self.source[V]["blocks"][3])

    def test_reject_exact_mixed_fragment_and_spoof(self):
        m=copy.deepcopy(self.manifest)
        mixed=(a.ROOT/FRAGMENTS/MIXED_NAME).read_bytes()
        m["excluded"]=[self.row(3,MIXED_NAME,sha(mixed))]
        with self.assertRaisesRegex(Hold,"Unreviewed"):
            self.check(m)
        m["excluded"]=[self.row(3,QA,DIGEST)]
        with self.assertRaisesRegex(Hold,"unreviewed material"):
            self.check(m)

    def test_tampered_review_digest_locale_and_current_rejected(self):
        for field in ("source","previous","source_sha256"):
            m=copy.deepcopy(self.manifest)
            m[field]="0"*len(m[field])
            with self.assertRaises(Hold):self.check(m)
        m=copy.deepcopy(self.manifest)
        m["excluded"][0]["original_sha256"]["fr"]="0"*64
        with self.assertRaises(Hold):self.check(m)
        m=copy.deepcopy(self.manifest)
        m["excluded"][0]["source_fragment"]["source_sha256"]="0"*64
        with self.assertRaises(Hold):self.check(m)
        with self.assertRaises(Hold):self.check(target=V)

    def test_no_broadened_production_route(self):
        self.assertNotIn("cumulative_qualification_scope", (a.ROOT/"packaging/play/admission.py").read_text())
