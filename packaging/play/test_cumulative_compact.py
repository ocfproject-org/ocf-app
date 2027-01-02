"""Credential-free reviewed cumulative compact coverage and source binding."""
import copy
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest

import admission as a
from cumulative_notes import render
from cumulative_compact import (DIRECTORY, LOCALES, SCOPE, manifest_path, original_hashes,
                                read_reviewed, validate)
from publisher import Hold, canonical, sha

ACTUAL_VECTORS = [
    "36ec41eeb71e9b2fec63ee34eaf55e797affecb72d7b5616cfc13fac24bd1502",
    "cb9caaf7e7a829ea737e206c6f95fc8c681b0cc78f88e2f041e6c7920942fe14",
    "fdeb4b833157a576d925f5a4f35dd6daeba0af0ab8b1e61851e653e072f3646b",
]


def markdown(version, blocks):
    return "## " + version + " — public prerelease\n\n" + "\n\n".join(
        b.replace("• ", "- ", 1) if b.startswith("• ") else b for b in blocks) + "\n"


class ReviewedManifestTests(unittest.TestCase):
    def setUp(self):
        self.path = a.ROOT / DIRECTORY / (ACTUAL_VECTORS[0]+".json")
        self.raw = self.path.read_bytes()
        self.manifest = json.loads(self.raw)
        # Original full text is independently taken from the existing reviewed
        # localized chapter template, not reconstructed from compact notes.
        templates = json.loads((a.ROOT/"release-notes/localized-chapters.json").read_text())["chapters"]
        self.template = next(row for row in templates if
                             row["source_sha256"]=="f39634d079ee8218220aa883f3a76f8f30831e9bde8e0bada5ada8124e5409aa")
        self.values = {"en-US":self.template["blocks"][2],
                       **{l:x["blocks"][2] for l,x in self.template["locales"].items()}}
        self.refs = self.manifest["references"]

    def test_actual_exact_template_and_all_claim_partitions(self):
        notes, receipt = validate(self.raw, self.refs, self.values)
        self.assertEqual(manifest_path(self.values), str(self.path.relative_to(a.ROOT)))
        self.assertEqual(receipt["original_sha256"], original_hashes(self.values))
        self.assertEqual(receipt["claims"], ["compatible-tv-apps-safe-spacing-remote",
                          "remote-slider-adjust-and-exit", "fullscreen-visualizer-controls",
                          "missing-file-picker-clear-notice"])
        self.assertEqual(set(notes), LOCALES)
        self.assertEqual(notes["zh-Hans"], self.values["zh-Hans"])

    def test_original_locale_text_changed_or_missing_is_held(self):
        for lang in LOCALES:
            with self.subTest(lang=lang):
                vals = {**self.values, lang:self.values[lang]+" "}
                with self.assertRaises(Hold):
                    validate(self.raw, self.refs, vals)
                vals = {l:t for l,t in self.values.items() if l!=lang}
                with self.assertRaises(Hold):
                    validate(self.raw,self.refs,vals)

    def test_wrong_or_unreviewed_occurrence_is_held(self):
        for key,value in (("version","0.1.0-alpha.999"),("source","a"*40),
                          ("source_sha256","b"*64),("index",3)):
            with self.subTest(key=key):
                with self.assertRaisesRegex(Hold,"occurrence"):
                    validate(self.raw,[{**self.refs[0],key:value}],self.values)
        with self.assertRaises(Hold):
            validate(self.raw,self.refs+self.refs,self.values)

    def test_removed_or_modified_claim_never_passes_full_original_coverage(self):
        bad=copy.deepcopy(self.manifest)
        bad["claims"].pop()
        with self.assertRaisesRegex(Hold,"complete original"):
            validate(canonical(bad),self.refs,self.values)
        bad=copy.deepcopy(self.manifest)
        bad["claims"][0]["source"]["fr"]+="x"
        with self.assertRaisesRegex(Hold,"complete original"):
            validate(canonical(bad),self.refs,self.values)
        bad=copy.deepcopy(self.manifest)
        bad["claims"][1]["compact"].pop("es")
        with self.assertRaises(Hold):
            validate(canonical(bad),self.refs,self.values)

    def test_duplicate_claim_or_reference_or_malformed_manifest(self):
        bad=copy.deepcopy(self.manifest)
        bad["claims"][1]["id"]=bad["claims"][0]["id"]
        with self.assertRaises(Hold):validate(canonical(bad),self.refs,self.values)
        bad=copy.deepcopy(self.manifest)
        bad["references"].append(bad["references"][0])
        with self.assertRaises(Hold):validate(canonical(bad),self.refs,self.values)
        for raw in (b"",b"{",b"{}",b'{"schema":1,"schema":1}',b"x"*32769):
            with self.subTest(raw=raw[:20]),self.assertRaises(Hold):
                validate(raw,self.refs,self.values)

    def test_unsafe_or_oversized_compact_locale_is_held(self):
        for text in ("","\n", "https://example.invalid", "x"*501, "<html>"):
            bad=copy.deepcopy(self.manifest)
            bad["claims"][1]["compact"]["en-US"]=text
            with self.subTest(text=text[:20]),self.assertRaises(Hold):
                validate(canonical(bad),self.refs,self.values)

    def test_missing_product_manifest_mismatch_and_symlink_fail_closed(self):
        with tempfile.TemporaryDirectory() as tmp:
            product=Path(tmp)/"product";control=Path(tmp)/"control"
            p=product/manifest_path(self.values);c=control/manifest_path(self.values)
            p.parent.mkdir(parents=True);c.parent.mkdir(parents=True)
            c.write_bytes(self.raw)
            def read():
                return read_reviewed(product,control,self.refs,self.values,
                                     regular_read=a.staged_notes.regular_read)
            with self.assertRaisesRegex(Hold,"Missing or unsafe"):
                read()
            p.write_bytes(self.raw+b" ")
            with self.assertRaisesRegex(Hold,"manifests differ"):
                read()
            p.unlink();p.symlink_to(c)
            with self.assertRaisesRegex(Hold,"Missing or unsafe"):
                read()
            p.unlink();p.write_bytes(self.raw)
            self.assertEqual(read(),validate(self.raw,self.refs,self.values))


class CompleteCompactProjectionTests(unittest.TestCase):
    def setUp(self):
        self.prior={"build":295,"source":"9018df3f1065520885e96a1d0026b493d4daf676"}
        self.c={"build":322,"version":"0.1.0-alpha.322"}
        self.rows=[]
        self.packs={lang:{"schema":1,"locale":lang,"notes":{}} for lang in list(a.LOCALES)[1:]}
        templates=json.loads((a.ROOT/"release-notes/localized-chapters.json").read_text())["chapters"]
        for vector in ACTUAL_VECTORS:
            raw=(a.ROOT/DIRECTORY/(vector+".json")).read_bytes()
            manifest=json.loads(raw)
            # Find the independently existing exact versionless reviewed
            # full-note template by every immutable original locale hash.
            for row in templates:
                if len(row["blocks"])<3 or not row["blocks"][2].startswith("• "):
                    continue
                vals={"en-US":row["blocks"][2],**{l:p["blocks"][2] for l,p in row["locales"].items()}}
                if set(vals)==LOCALES and original_hashes(vals)==manifest["original_sha256"]:
                    break
            else:
                self.fail("No matching full reviewed locale template")
            for ref in manifest["references"]:
                self.add(ref["version"],ref["source"],row["blocks"],
                         {l:p["blocks"] for l,p in row["locales"].items()})
                self.assertEqual(ref["source_sha256"],
                                 a.localized.fingerprint(ref["version"]+" — public prerelease",row["blocks"]))
        self.add(self.c["version"],"955d1c2f79f303af5e049d28ed281a000ae9ed8a",
                 a.MAINTENANCE_BLOCKS,{l:a.MAINTENANCE_BLOCKS for l in self.packs})

    def add(self,version,source,blocks,translations):
        self.rows.append(SimpleNamespace(version=version,source=source,markdown=markdown(version,blocks)))
        for lang,pack in self.packs.items():
            pack["notes"][version]={"title":version+" — "+lang,"blocks":list(translations[lang]),
                                      "source_sha256":a.localized.fingerprint(version+" — public prerelease",blocks)}

    def loader(self,refs,values):
        return read_reviewed(a.ROOT,a.ROOT,refs,values,regular_read=a.staged_notes.regular_read)

    def plan(self, loader=None):
        raw="\n".join(r.markdown for r in self.rows).encode()
        return render(raw,self.packs,self.c,self.prior,self.rows,
                      scope_loader=lambda entry:None,localized=a.localized,regions=a.LOCALES,
                      maintenance=a.MAINTENANCE_BLOCKS,channel_maintenance=a.PLAY_CHANNEL_MAINTENANCE,
                      compact_loader=loader)

    def test_actual_three_full_bullets_preserved_with_exact_duplicate_coverage(self):
        with self.assertRaisesRegex(Hold,"exceed 500"):
            self.plan()
        notes,receipt,kind=self.plan(self.loader)
        self.assertEqual(kind,"source-bound-cumulative-compact-complete")
        self.assertEqual([r["version"] for r in receipt["selected"]],
                         ["0.1.0-alpha.310","0.1.0-alpha.316","0.1.0-alpha.318"])
        self.assertEqual([r["version"] for r in receipt["skipped"] if r["reason"]=="identical-all-locale-bullet"],
                         ["0.1.0-alpha.317","0.1.0-alpha.319","0.1.0-alpha.320","0.1.0-alpha.321"])
        self.assertEqual([len(r["occurrences"]) for r in receipt["compact"]],[1,2,4])
        self.assertEqual([len(r["claims"]) for r in receipt["compact"]],[4,3,2])
        self.assertEqual([len(n["text"]) for n in notes],[500,499,499,499,288])
        self.assertEqual(receipt["notes_sha256"],sha(canonical(notes)))

    def test_unknown_future_bullet_cannot_be_silently_omitted(self):
        self.c={"build":323,"version":"0.1.0-alpha.323"}
        blocks=["Test release.","New features","• Unknown future applicable feature."]
        self.add(self.c["version"],"f"*40,blocks,{l:blocks for l in self.packs})
        with self.assertRaisesRegex(Hold,"Missing or unsafe"):
            self.plan(self.loader)

    def test_one_admission_reports_all_missing_exact_manifests_before_receipt(self):
        self.c={"build":324,"version":"0.1.0-alpha.324"}
        expected=[]
        for n, text in ((323,"• First unreviewed feature."),(324,"• Second unreviewed feature.")):
            version=f"0.1.0-alpha.{n}"
            blocks=["Test release.","New features",text]
            self.add(version,"f"*40,blocks,{lang:blocks for lang in self.packs})
            expected.append((manifest_path({lang:text for lang in a.LOCALES}),version+":2"))
        with self.assertRaisesRegex(Hold,"Pre-allocation cumulative note review needed") as caught:
            self.plan(self.loader)
        for path, occurrence in expected:
            self.assertIn(path,str(caught.exception))
            self.assertIn(occurrence,str(caught.exception))

    def test_identical_unknown_future_occurrence_needs_exact_reviewed_reference(self):
        # Exact same full locale bullet remains deduped, but a new selected
        # or duplicate occurrence cannot substitute an unreviewed source ref.
        self.c={"build":323,"version":"0.1.0-alpha.323"}
        origin="0.1.0-alpha.318"
        source=a.localized.parse_release_notes(next(r.markdown for r in self.rows if r.version==origin))
        translations={l:p["notes"][origin]["blocks"] for l,p in self.packs.items()}
        self.add(self.c["version"],"f"*40,source[origin]["blocks"],translations)
        with self.assertRaisesRegex(Hold,"occurrence"):
            self.plan(self.loader)

    def test_complete_reviewed_projection_over_limit_is_still_held(self):
        # Introduce a valid reviewed compact group whose truthful short bullet
        # cannot fit the total. The 500-character guard must still fire.
        self.c={"build":323,"version":"0.1.0-alpha.323"}
        blocks=["Test release.","New features","• Full verified extra feature and playback controls."]
        self.add(self.c["version"],"f"*40,blocks,{l:blocks for l in self.packs})
        def loader(refs,values):
            if refs[0]["version"] != self.c["version"]:
                return self.loader(refs,values)
            manifest={"schema":1,"scope":SCOPE,"original_sha256":original_hashes(values),
                      "references":refs,"claims":[{"id":"extra-feature-controls",
                      "source":values,"compact":{l:"• Extra feature & playback controls." for l in values}}]}
            return validate(canonical(manifest),refs,values)
        with self.assertRaisesRegex(Hold,"exceed 500"):
            self.plan(loader)

    def test_complete_under_limit_does_not_need_or_use_manifests(self):
        self.prior={"build":321,"source":"a"*40}
        self.rows=[r for r in self.rows if r.version==self.c["version"]]
        notes,receipt,kind=self.plan(lambda *args:self.fail("Unexpected compact loader"))
        self.assertEqual(kind,"source-bound-cumulative-maintenance")
        self.assertNotIn("compact",receipt)
        self.assertEqual(len(notes),5)


if __name__=="__main__":
    unittest.main()
