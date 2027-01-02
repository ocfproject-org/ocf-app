"""Credential-free compound review coverage and negative controls."""
import copy
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

import admission as a
import cumulative_compact as single
import cumulative_compound as compound
from publisher import Hold, canonical

DIGESTS = [
    "18c3c85527cc7e98f66f95e9ba0138ed5e695db01ea41e9eabe18947921f7ddb",
    "f6d764582a4c5c46b74104e92cd92f492b24ac441749b640450dbb0c2680d445",
    "ca7db993c51ae834c059b7ea0b8089b90af16c5886f39a21e76bcce43d5ff29b",
    "3630dceb5327afdd600777ae5ffef95348761b022e285d15ebf71155fab29f56",
]


class CompoundReviewTests(unittest.TestCase):
    def setUp(self):
        self.groups = []
        for d in DIGESTS:
            m = json.loads((a.ROOT/single.DIRECTORY/(d+".json")).read_bytes())
            self.groups.append({"occurrences":m["references"],"values":{
                lang:"".join(c["source"][lang] for c in m["claims"]) for lang in single.LOCALES}})
        self.path = compound.manifest_path(self.groups)
        self.raw = (a.ROOT/self.path).read_bytes()
        self.manifest = json.loads(self.raw)

    def loader(self, refs, values):
        return single.validate((a.ROOT/single.manifest_path(values)).read_bytes(),refs,values)

    def check(self,m=None,groups=None,loader=None,proof=None):
        raw=self.raw if m is None else canonical(m)
        return compound.validate(raw,self.groups if groups is None else groups,
                                 compact_loader=self.loader if loader is None else loader,authored_proof=proof)

    def test_actual_four_historical_members_preserved(self):
        notes,receipt=self.check()
        self.assertEqual(set(notes),single.LOCALES)
        self.assertEqual(len(receipt["members"]),4)
        self.assertEqual([m["occurrences"] for m in receipt["members"]],[g["occurrences"] for g in self.groups])
        self.assertEqual([m["original_sha256"] for m in receipt["members"]],compound.member_hashes(self.groups))
        self.assertEqual([c["members"] for c in receipt["claims"]],[[0,1],[2,3]])
        self.assertTrue(all(len(note)<=500 for note in notes.values()))

    def test_missing_extra_duplicate_reordered_members(self):
        for groups in (self.groups[:-1], self.groups+[self.groups[0]], self.groups[::-1]):
            with self.assertRaises(Hold):self.check(groups=groups)
        for op in ("missing","extra","reorder"):
            m=copy.deepcopy(self.manifest)
            if op=="missing":m["members"].pop()
            elif op=="extra":m["members"].append(copy.deepcopy(m["members"][0]))
            else:m["members"].reverse()
            with self.assertRaises(Hold):self.check(m)

    def test_missing_extra_or_spoofed_occurrence(self):
        for value in ([], self.groups[1]["occurrences"], self.groups[0]["occurrences"]*2):
            m=copy.deepcopy(self.manifest);m["members"][0]["references"]=value
            with self.assertRaises(Hold):self.check(m)
        m=copy.deepcopy(self.manifest)
        m["members"][0]["references"].append({**m["members"][0]["references"][0],"index":999})
        with self.assertRaises(Hold):self.check(m)

    def test_each_locale_exactly_once_and_no_dropped_claim(self):
        for lang in single.LOCALES:
            for mode in ("alter","remove"):
                m=copy.deepcopy(self.manifest)
                source=m["claims"][0]["source"][0]["text"]
                if mode=="alter":source[lang]+=" extra"
                else:source.pop(lang)
                with self.assertRaises(Hold):self.check(m)
        m=copy.deepcopy(self.manifest);m["claims"].pop()
        with self.assertRaisesRegex(Hold,"complete original member"):self.check(m)
        m=copy.deepcopy(self.manifest);m["claims"][0]["source"].append(copy.deepcopy(m["claims"][0]["source"][0]))
        with self.assertRaises(Hold):self.check(m)
        m=copy.deepcopy(self.manifest);m["claims"][1]["source"].append(copy.deepcopy(m["claims"][0]["source"][0]))
        with self.assertRaises(Hold):self.check(m)

    def test_unsafe_or_overlimit_compact_fails(self):
        for text in ("","• "+("x"*499),"• <unsafe>","• https://example.invalid","• x\n• y"):
            m=copy.deepcopy(self.manifest);m["claims"][0]["compact"]["es"]=text
            with self.assertRaises(Hold):self.check(m)

    def test_ordinary_review_cannot_be_bypassed(self):
        def missing(*_):raise Hold("Missing ordinary review")
        with self.assertRaisesRegex(Hold,"Missing ordinary review"):self.check(loader=missing)
        with self.assertRaisesRegex(Hold,"ordinary per-bullet review"):self.check(loader=lambda *_:({},{}))

    def test_product_control_byte_mismatch_and_missing_fail_closed(self):
        with TemporaryDirectory() as tmp:
            product,control=Path(tmp)/"product",Path(tmp)/"control"
            p,c=product/self.path,control/self.path
            p.parent.mkdir(parents=True);c.parent.mkdir(parents=True)
            def read():return compound.read_reviewed(product,control,self.groups,
                compact_loader=self.loader,regular_read=a.staged_notes.regular_read)
            c.write_bytes(self.raw)
            with self.assertRaisesRegex(Hold,"Missing or unsafe"):read()
            p.write_bytes(self.raw+b" ")
            with self.assertRaisesRegex(Hold,"differs"):read()
            p.unlink();p.symlink_to(c)
            with self.assertRaises(Hold):read()
            p.unlink();p.write_bytes(self.raw)
            self.assertEqual(read(),self.check())

    def test_authored_receipt_requires_actual_source_fragment_and_same_compound_blob(self):
        m=copy.deepcopy(self.manifest)
        ref=self.groups[0]["occurrences"][0]
        selector={"name":"fix-reviewed-test.txt","source_sha256":"a"*64}
        m["members"][0].update(references=[],authored_fragment=selector)
        raw=canonical(m)
        expected_path=self.path
        class SourceProof:
            def verify_fragment(self,selector,ref,values):
                return {"reference":ref,"fragment":selector["name"],"fragment_sha256":selector["source_sha256"]}
            def blob(self,source,path,limit):
                assert source==ref["source"] and path==expected_path and limit==compound.MAX_BYTES
                return raw
        proof=SourceProof()
        self.assertEqual(len(self.check(m,proof=proof)[1]["members"][0]["authored_occurrences"]),1)
        proof.blob=lambda *_:b"wrong immutable receipt"
        with self.assertRaisesRegex(Hold,"byte-identical"):self.check(m,proof=proof)
        with self.assertRaisesRegex(Hold,"Missing exact"):self.check(m)
        m["members"][0]["authored_fragment"]=None
        with self.assertRaises(Hold):self.check(m,proof=proof)

    def test_ordinary_admission_routes_through_shared_complete_review(self):
        source=(a.ROOT/"packaging/play/admission.py").read_text()
        self.assertIn("from cumulative_compound import read_reviewed as reviewed_compound",source)
        self.assertIn("compound_loader=lambda groups:reviewed_compound(product,ROOT,groups,",source)
        self.assertIn("regular_read=staged_notes.regular_read,compact_loader=compact_loader,",source)
        self.assertIn("authored_proof=authored_proof",source)
