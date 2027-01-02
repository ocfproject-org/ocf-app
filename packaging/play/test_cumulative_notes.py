"""Credential-free cumulative Play projection and immutable provider-predecessor binding."""
import copy
import json
import os
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import admission as a
import ledger as l
from cumulative_notes import render
from publisher import Hold, sha, canonical


class CumulativeNotesTests(unittest.TestCase):
    def setUp(self):
        self.prior={"build":295,"source":"a"*40}
        self.c={"build":311,"version":"0.1.0-alpha.311"}
        self.tv=next(row for row in json.loads((a.ROOT/"release-notes/localized-chapters.json").read_text())["chapters"]
                     if row["source_sha256"]=="f39634d079ee8218220aa883f3a76f8f30831e9bde8e0bada5ada8124e5409aa")
        self.rows=[]
        self.packs={lang:{"schema":1,"locale":lang,"notes":{}} for lang in list(a.LOCALES)[1:]}

    def add(self,n,blocks=None,translated=None):
        blocks=blocks or a.MAINTENANCE_BLOCKS
        version=f"0.1.0-alpha.{n}";title=version+" — public prerelease"
        markdown="## "+title+"\n\n"+"\n\n".join(
            b.replace("• ","- ",1) if b.startswith("• ") else b for b in blocks)+"\n"
        self.rows.append(SimpleNamespace(version=version,source=("%040x"%n),markdown=markdown))
        translations=translated or {lang:blocks for lang in self.packs}
        for lang,pack in self.packs.items():
            pack["notes"][version]={"title":version+" — "+lang,
                                     "blocks":translations[lang].copy(),
                                     "source_sha256":a.localized.fingerprint(title,blocks)}
        return version

    def plan(self,raw=None,rows=None,scope=lambda entry:None):
        return render(raw if raw is not None else "\n".join(r.markdown for r in self.rows).encode(),
                      self.packs,self.c,self.prior,self.rows if rows is None else rows,
                      scope_loader=scope,localized=a.localized,regions=a.LOCALES,
                      maintenance=a.MAINTENANCE_BLOCKS,channel_maintenance=a.PLAY_CHANNEL_MAINTENANCE)

    def add_tv(self,n=310):
        return self.add(n,self.tv["blocks"],{lang:x["blocks"] for lang,x in self.tv["locales"].items()})

    def test_actual_tv_receipt_survives_next_maintenance_and_unpublished_gap(self):
        self.add(296)
        tv=self.add_tv()
        self.add(311)
        notes,projection,kind=self.plan()
        self.assertEqual(kind,"source-bound-cumulative-complete")
        self.assertEqual(projection["selected"],[{"version":tv,"index":2}])
        self.assertEqual(projection["predecessor"],self.prior)
        self.assertEqual(projection["notes_sha256"],sha(canonical(notes)))
        self.assertEqual(notes,[{"language":a.LOCALES[lang],"text":
                                 self.tv["blocks"][2] if lang=="en-US" else
                                 self.tv["locales"][lang]["blocks"][2]} for lang in a.LOCALES])
        self.assertTrue(all(0<len(row["text"])<=500 for row in notes))

    def test_missing_or_unpublished_chapter_and_history_translation_change_block(self):
        self.add(296);tv=self.add_tv();self.add(311)
        with self.assertRaisesRegex(Hold,"missing or differs"):
            self.plan(rows=[self.rows[0],self.rows[-1]])
        bad="\n".join(r.markdown for r in self.rows).replace("Compatible Android TV","Different Android TV",1).encode()
        with self.assertRaisesRegex(Hold,"differs from verified"):
            self.plan(raw=bad)
        self.packs["fr"]["notes"][tv]["source_sha256"]="0"*64
        with self.assertRaises(ValueError):
            self.plan()

    def test_no_omission_when_cumulative_size_exceeds_play_limit(self):
        self.add(310,["Test release.","New features","• "+"A"*300])
        self.add(311,["Test release.","Fixes","• "+"B"*300])
        with self.assertRaisesRegex(Hold,"exceed 500"):
            self.plan()

    def test_compound_after_every_single_only_when_compact_over_limit(self):
        self.add(310,["Test release.","New features","• "+"A"*300])
        self.add(311,["Test release.","Fixes","• "+"B"*300])
        calls=[]
        def single(refs,values):
            calls.append("single")
            return values,{"occurrences":refs}
        def compound(groups):
            calls.append("compound")
            texts={lang:"• Reviewed complete compound" for lang in a.LOCALES}
            return texts,{"members":[{"occurrences":g["occurrences"]} for g in groups],
                          "compact_sha256":sha(canonical(texts))}
        def run(s,c):
            return render("\n".join(r.markdown for r in self.rows).encode(),
                          self.packs,self.c,self.prior,self.rows,scope_loader=lambda e:None,
                          localized=a.localized,regions=a.LOCALES,maintenance=a.MAINTENANCE_BLOCKS,
                          channel_maintenance=a.PLAY_CHANNEL_MAINTENANCE,compact_loader=s,
                          compound_loader=c)
        _,receipt,kind=run(single,compound)
        self.assertEqual(kind,"source-bound-cumulative-compound-complete")
        self.assertEqual(calls,["single","single","compound"])
        self.assertEqual(len(receipt["compound"]["members"]),2)
        calls.clear()
        def short_single(refs,values):
            calls.append("single")
            return {lang:"• Reviewed short" for lang in a.LOCALES},{"occurrences":refs}
        _,receipt,kind=run(short_single,compound)
        self.assertEqual(kind,"source-bound-cumulative-compact-complete")
        self.assertEqual(calls,["single","single"])
        self.assertNotIn("compound",receipt)
        with self.assertRaisesRegex(Hold,"Missing complete compound proof"):
            run(single,lambda groups:({lang:"• Invalid" for lang in a.LOCALES},{}))

    def test_dedupe_only_exact_all_language_bullets(self):
        blocks=["Test release.","New features","• Identical feature"]
        self.add(309,blocks); self.add(310,blocks); self.add(311)
        notes,projection,_=self.plan()
        self.assertEqual(len(projection["selected"]),1)
        self.assertIn("identical-all-locale-bullet",[row["reason"] for row in projection["skipped"]])
        self.packs["es"]["notes"]["0.1.0-alpha.310"]["blocks"][2]+=" Variant"
        notes,projection,_=self.plan()
        self.assertEqual(len(projection["selected"]),2)

    def test_reviewed_channel_only_skips_exact_bullet_not_whole_feature_chapter(self):
        tv=self.add_tv()
        self.add(311)
        def scope(entry):
            if entry.version!=tv: return None
            parsed=a.localized.parse_release_notes(entry.markdown)[entry.version]
            return {"source_sha256":a.localized.fingerprint(parsed["title"],parsed["blocks"]),
                    "excluded":[{"index":2,"reason":"github-preview-only",
                                 "bullet_sha256":sha(parsed["blocks"][2].encode())}]}
        notes,projection,kind=self.plan(scope=scope)
        self.assertEqual(kind,"source-bound-cumulative-channel-maintenance")
        self.assertEqual(notes,[{"language":a.LOCALES[lang],"text":a.PLAY_CHANNEL_MAINTENANCE[lang]} for lang in a.LOCALES])
        self.assertFalse(projection["selected"])
        self.assertIn("reviewed-channel-exclusion",[r["reason"] for r in projection["skipped"]])

    def test_public_range_exact_tag_and_first_parent_gap(self):
        prior={"build":295,"source":"a"*40}
        c={"build":311,"source":"d"*40}
        published=[{"tag_name":f"v0.1.0-alpha.{n}","draft":False}
                   for n in (295,310,311)]
        # An unpublished .304 must not be filled by guessing a chapter.
        published.append({"tag_name":"v0.1.0-alpha.304","draft":True})
        source={295:"a"*40,310:"c"*40,311:"d"*40}
        previous={295:"0"*40,310:"a"*40,311:"c"*40}
        def fakegit(*args):
            if args[0]=="rev-list": return "\n".join(["d"*40,"c"*40,"a"*40,"0"*40])
            return source[int(args[1].split(".")[-1].split("^")[0])]
        def fakegh(path,*,pages=False):
            if path.startswith("releases?"): return [published]
            n=int(path.rsplit(".",1)[1]);return {"object":{"type":"commit","sha":source[n]}}
        def fakeentry(row,commit):
            n=int(row["tag_name"].rsplit(".",1)[1])
            return SimpleNamespace(version=row["tag_name"][1:],source=commit,previous=previous[n])
        with patch.object(a,"git",side_effect=fakegit),patch.object(a,"gh",side_effect=fakegh),patch.object(a.history,"verified_entry",side_effect=fakeentry):
            self.assertEqual([e.version for e in a.verified_cumulative_public_range(c,prior)],
                             ["0.1.0-alpha.310","0.1.0-alpha.311"])
            previous[310]="d"*40
            with self.assertRaisesRegex(Hold,"earlier first-parent"):
                a.verified_cumulative_public_range(c,prior)
            previous[310]="a"*40
            published.pop(0)
            with self.assertRaisesRegex(Hold,"predecessor"):
                a.verified_cumulative_public_range(c,prior)

    def test_exact_current_maintenance_if_no_applicable_change(self):
        self.add(309);self.add(311)
        notes,projection,kind=self.plan()
        self.assertEqual(kind,"source-bound-cumulative-maintenance")
        self.assertEqual(projection["selected"],[{"version":"0.1.0-alpha.311","index":2}])
        self.assertTrue(all(len(row["text"])<=500 for row in notes))


class CumulativeLedgerTests(unittest.TestCase):
    def setUp(self):
        self.cfg={"bootstrap":None}
        self.c={"build":311,"version":"0.1.0-alpha.311","delivery_scope":"ordinary",
                "source":"c"*40,"control_source":"c"*40,"run_id":1234,
                "localized_release_notes_sha256":"b"*64}
        self.done={"source":"a"*40,"commit_accepted":True}
        self.entries={(295,"done"):self.done}
        self.receipt={"schema":1,"predecessor":{"build":295,"source":"a"*40},
                      "target":self.c["version"],"notes_sha256":"b"*64}
        self.c["play_cumulative_projection"]=self.receipt

    def test_predecessor_and_actual_provider_must_match(self):
        with patch.object(l,"validate_history",return_value=295), patch.dict(os.environ,{"GITHUB_RUN_ID":"17"}):
            self.assertEqual(l.cumulative_predecessor(self.cfg,self.entries,self.c,17),self.receipt["predecessor"])
            l.verify_cumulative_provider_predecessor(self.cfg,self.entries,self.c,{"current_code":295})
            with self.assertRaisesRegex(Hold,"actual provider"):
                l.verify_cumulative_provider_predecessor(self.cfg,self.entries,self.c,{"current_code":296})
            self.receipt["predecessor"]["source"]="f"*40
            with self.assertRaises(Hold):
                l.verify_cumulative_provider_predecessor(self.cfg,self.entries,self.c,{"current_code":295})

    def test_existing_intent_only_for_same_original_workflow_readback(self):
        intent={"workflow_run_id":17,"writer_source":"c"*40,"source":"c"*40,
                "release_run_id":1234,"delivery_scope":"ordinary"}
        entries={**self.entries,(311,"intent"):intent}
        with patch.object(l,"validate_history",return_value=295) as validate:
            self.assertEqual(l.cumulative_predecessor(self.cfg,entries,self.c,17),{"build":295,"source":"a"*40})
            validate.assert_called_once_with(self.entries,311)
            with self.assertRaises(Hold):
                l.cumulative_predecessor(self.cfg,entries,self.c,18)
            with self.assertRaises(Hold):
                l.cumulative_predecessor(self.cfg,{**entries,(311,"done"):self.done},self.c,17)
            with self.assertRaises(Hold):
                l.cumulative_predecessor(self.cfg,{**entries,(312,"intent"):intent},self.c,17)


if __name__=="__main__":
    unittest.main()
