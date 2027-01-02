# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import copy
import json
import os
import tempfile
from zipfile import ZipFile
import warnings
import unittest
from unittest.mock import patch
import subprocess
from types import SimpleNamespace

import admission as a
import ledger as l
from publisher import Hold, sha, canonical


class HeldGuidedDeliveryBoundaryTests(unittest.TestCase):
    def test_default_hold_and_explicit_held_observation_never_return_candidate(self):
        import guided_android_postcandidate as held
        fields=(object(),object(),object(),object())
        with patch.object(held,'observe_play') as observe:
            with self.assertRaisesRegex(Hold,'exact post-candidate delivery admission held'):
                a.held_guided_delivery_boundary(a.guided_android.GUIDED,*fields)
            observe.assert_not_called()
            with self.assertRaisesRegex(Hold,'exact post-candidate delivery admission held'):
                a.held_guided_delivery_boundary(a.guided_android.GUIDED,*fields,held_observation=True)
            observe.assert_called_once_with(*fields)
            observe.reset_mock()
            # Owner-approved normal scope continues only through the usual
            # downstream production checks; explicit observation never does.
            self.assertIsNone(a.held_guided_delivery_boundary(a.guided_android.PENDING,*fields))
            observe.assert_not_called()
            with self.assertRaisesRegex(Hold,'Existing Alpha pending-store candidate verified; exact post-candidate delivery admission held'):
                a.held_guided_delivery_boundary(a.guided_android.PENDING,*fields,held_observation=True)
            observe.assert_called_once_with(*fields)
            observe.reset_mock()
            with self.assertRaisesRegex(Hold,'not an ordinary delivery route'):
                a.held_guided_delivery_boundary(a.guided_android.ORDINARY,*fields,held_observation=True)
            observe.assert_not_called()
            self.assertIsNone(a.held_guided_delivery_boundary(a.guided_android.ORDINARY,*fields))
            observe.assert_not_called()


class NotesTests(unittest.TestCase):
    def synthetic(self, long=False):
        version = "0.1.0-alpha.99999"
        entry = {"title":version+" — public prerelease",
                 "blocks":["Test release.","New features","• New feature.",
                           "Fixes","• "+"A"*250+".","• "+"B"*250+"."] if long else
                          ["Test release.","New features","• New feature.","Fixes","• Corrected behavior."]}
        text = "## "+entry["title"]+"\n\n"+"\n\n".join(
            b.replace("• ","- ",1) if b.startswith("• ") else b for b in entry["blocks"])+"\n"
        packs={}
        for lang in list(a.LOCALES)[1:]:
            packs[lang]={"schema":1,"locale":lang,"notes":{version:{
                "title":version+" — translated","source_sha256":a.localized.fingerprint(entry["title"],entry["blocks"]),
                "blocks":entry["blocks"].copy()}}}
        return text.encode(), packs, version

    def test_all_locale_notes_fit(self):
        text,packs,version=self.synthetic()
        notes,selected,omitted=a.play_notes(text,packs,version)
        self.assertEqual({row["language"] for row in notes},set(a.LOCALES.values()))
        self.assertEqual(selected,[2,4])
        self.assertEqual(omitted,[])
        self.assertTrue(all("Corrected behavior." in row["text"] for row in notes))

    def test_over_limit_aligned_whole_bullets_no_truncation(self):
        text,packs,version=self.synthetic(True)
        notes,selected,omitted=a.play_notes(text,packs,version)
        self.assertTrue(selected and omitted)
        self.assertEqual(set(selected)|set(omitted),{2,4,5})
        for row in notes:
            self.assertLessEqual(len(row["text"]),500)
            self.assertTrue("A"*250+"." in row["text"] or "B"*250+"." in row["text"])
            self.assertTrue(row["text"].splitlines()[-1] in a.FOOTER.values())

    def scope_fixture(self, text, version, product, excluded):
        chapter = a.localized.parse_release_notes(text.decode())[version]
        folder = product / "release-notes" / "play-channel-scope"
        folder.mkdir(parents=True, exist_ok=True)
        path = folder / f"{version}.json"
        data = {
            "schema": 1,
            "source_sha256": a.localized.fingerprint(chapter["title"], chapter["blocks"]),
            "excluded": [{"index": i, "reason": reason,
                          "bullet_sha256": sha(chapter["blocks"][i].encode())}
                         for i, reason in excluded],
        }
        path.write_bytes(canonical(data))
        return path, data

    def test_channel_only_notes_use_explicit_translated_play_maintenance(self):
        text,packs,version=self.synthetic()
        original=copy.deepcopy(packs)
        with tempfile.TemporaryDirectory() as tmp:
            product=Path(tmp)
            self.assertIsNone(a.play_channel_scope(text,version,product))
            path,data=self.scope_fixture(text,version,product,
                [(2,"apple-only"),(4,"github-preview-only")])
            scope=a.play_channel_scope(text,version,product)
            self.assertEqual(scope["manifest_sha256"],sha(path.read_bytes()))
            notes,selected,omitted=a.play_notes(text,packs,version,channel_scope=scope)
            self.assertEqual(selected,[])
            self.assertEqual(omitted,[2,4])
            self.assertEqual(notes,[{"language":a.LOCALES[lang],"text":a.PLAY_CHANNEL_MAINTENANCE[lang]}
                                    for lang in a.LOCALES])
            self.assertTrue(all(0 < len(row["text"]) <= 500 for row in notes))
            self.assertNotIn("New feature.",notes[0]["text"])
            self.assertNotIn("Corrected behavior.",notes[0]["text"])
            self.assertEqual(packs,original)
            del packs["zh-Hans"]
            with self.assertRaises(Hold):
                a.play_notes(text,packs,version,channel_scope=scope)

    def test_channel_scope_partial_keeps_whole_aligned_play_bullets(self):
        text,packs,version=self.synthetic()
        with tempfile.TemporaryDirectory() as tmp:
            product=Path(tmp)
            path,data=self.scope_fixture(text,version,product,[(4,"github-preview-only")])
            scope=a.play_channel_scope(text,version,product)
            notes,selected,omitted=a.play_notes(text,packs,version,channel_scope=scope)
            self.assertEqual(selected,[2]); self.assertEqual(omitted,[4])
            self.assertTrue(all(row["text"]=="• New feature." for row in notes))
            packs["fr"]["notes"][version]["source_sha256"]="0"*64
            with self.assertRaises(ValueError):
                a.play_notes(text,packs,version,channel_scope=scope)

    def test_scope_rejects_stale_fingerprint_wrong_bullet_invalid_reason_duplicate(self):
        text,packs,version=self.synthetic()
        with tempfile.TemporaryDirectory() as tmp:
            product=Path(tmp)
            path,data=self.scope_fixture(text,version,product,[(2,"apple-only")])
            variants=[]
            bad=copy.deepcopy(data); bad["source_sha256"]="0"*64; variants.append(bad)
            bad=copy.deepcopy(data); bad["excluded"][0]["bullet_sha256"]="0"*64; variants.append(bad)
            bad=copy.deepcopy(data); bad["excluded"][0]["reason"]="unreviewed"; variants.append(bad)
            bad=copy.deepcopy(data); bad["excluded"][0]["index"]=1; variants.append(bad)
            bad=copy.deepcopy(data); bad["excluded"].append(bad["excluded"][0]); variants.append(bad)
            for variant in variants:
                with self.subTest(variant=variant):
                    path.write_bytes(canonical(variant))
                    with self.assertRaises(Hold):
                        a.play_channel_scope(text,version,product)
            path.write_bytes(canonical(data))
            with self.assertRaises(Hold):
                a.play_channel_scope(text.replace(b"New feature.",b"Changed feature."),version,product)

    def test_scope_cannot_silently_reintroduce_exclusions_via_compact_pack(self):
        text,packs,version=self.synthetic(True)
        with tempfile.TemporaryDirectory() as tmp:
            product=Path(tmp)
            self.scope_fixture(text,version,product,[(2,"apple-only")])
            scope=a.play_channel_scope(text,version,product)
            folder=product/"release-notes"/"play-compact"; folder.mkdir()
            (folder/f"{version}.json").write_text("{}")
            with patch.object(a,"ROOT",product), self.assertRaisesRegex(Hold,"Compact note pack"):
                a.play_notes(text,packs,version,channel_scope=scope)

    def test_stale_locale_fingerprint_refuses(self):
        text,packs,version=self.synthetic()
        packs["es"]["notes"][version]["source_sha256"]="0"*64
        with self.assertRaises(ValueError):
            a.play_notes(text,packs,version)

    def test_missing_locale_refuses(self):
        text,packs,version=self.synthetic()
        packs.pop("zh-Hans")
        with self.assertRaises(Hold):
            a.play_notes(text,packs,version)

    def maintenance(self, version="0.1.0-alpha.293"):
        title=lambda v: v+" — public prerelease"
        chapter=lambda v: "## "+title(v)+"\n\n"+"\n\n".join(
            b.replace("• ","- ",1) if b.startswith("• ") else b for b in a.MAINTENANCE_BLOCKS)+"\n"
        text=(chapter(version)+"\n"+chapter(a.MAINTENANCE_VERSION)).encode()
        packs={lang:json.loads((a.ROOT/f"assets/help/release-notes-{lang}.json").read_text())
               for lang in list(a.LOCALES)[1:]}
        # The reviewed source now embeds the maintenance entries through .293.
        # Exercise the missing-entry projection with an isolated in-memory
        # copy, not by weakening the actual shipped archive.
        for pack in packs.values():
            pack["notes"].pop(version, None)
        return text,packs,version

    def test_actual_frozen_293_maintenance_projection_uses_exact_vetted_280(self):
        text,packs,version=self.maintenance()
        original=copy.deepcopy(packs)
        projected,receipt=a.maintenance_projection(text,packs,version)
        self.assertEqual(packs,original)
        self.assertEqual(receipt["scope"],"play-notes-only-not-embedded")
        self.assertEqual(receipt["target_source_sha256"],"7169bcfc82b79be5d84d491cc156d87e7abb11e37d2ce08e1cea44c8a86ae109")
        self.assertEqual(receipt["template_source_sha256"],a.MAINTENANCE_SOURCE_SHA)
        notes,selected,omitted=a.play_notes(text,projected,version)
        self.assertEqual(selected,[2]); self.assertFalse(omitted)
        self.assertEqual(len(notes),5)
        for lang in list(a.LOCALES)[1:]:
            row=projected[lang]["notes"][version]
            self.assertEqual(row["blocks"],packs[lang]["notes"][a.MAINTENANCE_VERSION]["blocks"])
            self.assertEqual(receipt["projected_translation_sha256"][lang],sha(canonical(row)))
            self.assertNotIn(version,packs[lang]["notes"])
        self.assertTrue(all(0<len(row["text"])<=500 for row in notes))

    def test_maintenance_changed_source_or_title_or_version_refuses(self):
        text,packs,version=self.maintenance()
        for bad in (text.replace(b"No user-facing app changes.",b"New features.",1),
                    text.replace(b"No user-facing app changes.",b"Different maintenance.",1),
                    text.replace(b"public prerelease",b"special release",1),
                    text.replace(b"No user-facing app changes.",b"Changed source.",2)):
            with self.assertRaises(Hold): a.maintenance_projection(bad,packs,version)
        with self.assertRaises(Hold): a.maintenance_projection(text,packs,"0.1.0-alpha.294")
        historical,pp,v=self.maintenance("0.1.0-alpha.279")
        for pack in pp.values(): pack["notes"].pop(v,None)
        with self.assertRaises(Hold): a.maintenance_projection(historical,pp,v)

    def test_maintenance_changed_template_or_missing_locale_refuses(self):
        text,packs,version=self.maintenance()
        packs["es"]["notes"][a.MAINTENANCE_VERSION]["blocks"][2]+=" changed"
        with self.assertRaisesRegex(Hold,"translation changed"):
            a.maintenance_projection(text,packs,version)
        text,packs,version=self.maintenance()
        packs["fr"]["notes"][a.MAINTENANCE_VERSION]["source_sha256"]="0"*64
        with self.assertRaises(ValueError): a.maintenance_projection(text,packs,version)
        packs.pop("zh-Hans")
        with self.assertRaises(Hold): a.maintenance_projection(text,packs,version)

    def test_existing_or_partial_translation_not_overridden_and_feature_refuses(self):
        text,packs,version=self.synthetic()
        self.assertEqual(a.maintenance_projection(text,packs,version),(packs,None))
        for pack in packs.values(): pack["notes"].pop(version)
        with self.assertRaises(Hold): a.maintenance_projection(text,packs,version)
        text,packs,version=self.maintenance()
        packs["es"]["notes"][version]={"title":"bad"}
        self.assertEqual(a.maintenance_projection(text,packs,version),(packs,None))
        with self.assertRaises(ValueError): a.play_notes(text,packs,version)

    def test_actual_conditional_289_archive_five_locale_limit(self):
        source=json.loads((a.ROOT/"release-notes/aggregate-alpha.289-evidence.json").read_text())
        version=source["conditional_candidate_version"]
        headings={"feature":"New features","fix":"Fixes","locale":"Language updates"}
        body=["Test release."]
        previous=None
        for frag in source["ordered_fragments"]:
            kind=frag.split("-",1)[0]
            if kind != previous:
                body.append(headings[kind])
                previous=kind
            body.append("• "+source["fragments"][frag]["english"])
        title=version+" — public prerelease"
        self.assertEqual(a.localized.fingerprint(title,body),source["english_source_sha256"])
        text=("## "+title+"\n\n"+"\n\n".join(
            b.replace("• ","- ",1) if b.startswith("• ") else b for b in body)+"\n").encode()
        packs={lang:json.loads((a.ROOT/f"assets/help/release-notes-{lang}.json").read_text())
               for lang in list(a.LOCALES)[1:]}
        self.assertEqual(a.maintenance_projection(text,packs,version),(packs,None))
        notes,selection,omitted=a.play_notes(text,packs,version)
        self.assertEqual(sha(canonical(notes)),"43ca14ae30cc1430c6e5fff6193fbc065b77669fa2fbfb686670e0a7b311fdc9")
        self.assertEqual(len(notes),5)
        self.assertFalse(selection)  # Exact source-bound compact pack selected.
        self.assertEqual(len(omitted), 7)
        self.assertTrue(all(0<len(row["text"])<=500 for row in notes))


    def test_actual_frozen_293_embedded_maintenance_and_frozen_294_feature(self):
        raw = (a.ROOT / "release-notes/frozen-alpha.293-changelog.md").read_bytes()
        packs = {lang: json.loads((a.ROOT / f"assets/help/release-notes-{lang}.json").read_text())
                 for lang in list(a.LOCALES)[1:]}
        for number in range(290,294):
            version = f"0.1.0-alpha.{number}"
            self.assertEqual(a.maintenance_projection(raw,packs,version),(packs,None))
            notes,selection,omitted = a.play_notes(raw,packs,version)
            self.assertEqual(selection,[2]); self.assertFalse(omitted)
            self.assertEqual(len(notes),5)
        draft = json.loads((a.ROOT / "release-notes/aggregate-alpha.294-evidence.json").read_text())
        version = draft["conditional_candidate_version"]
        apple = draft["fragments"]["fix-apple-about-privacy-support.txt"]["english"]
        preview = draft["fragments"]["install-preview-preflight-permission.txt"]["english"]
        next_chapter = (f"## {version} — public prerelease\n\nTest release.\n\n"
                        f"Fixes\n\n- {apple}\n\nInstallation and updates\n\n- {preview}\n").encode()
        frozen294 = (a.ROOT / "release-notes/frozen-alpha.294-changelog.md").read_bytes()
        self.assertEqual(sha(frozen294), "063b0eb7daa6d5d31eecc194be2d81a2d98a819a0cb8bebfee66cba2fcf7d35d")
        self.assertEqual(a.localized.parse_release_notes(frozen294.decode())[version],
                         a.localized.parse_release_notes(next_chapter.decode())[version])
        self.assertEqual(a.maintenance_projection(next_chapter,packs,version),(packs,None))
        notes,selection,omitted = a.play_notes(next_chapter,packs,version)
        self.assertEqual(selection,[2,4]); self.assertFalse(omitted)
        # No scope is attached to the already frozen .294 chapter. Its exact
        # previously approved canonical projection must remain unchanged.
        self.assertIsNone(a.play_channel_scope(next_chapter,version,a.ROOT))
        self.assertEqual(sha(canonical(notes)),"3dec8841c87f67eb1a58afa8b2ab22e4cb1aa1f8a6d0217d37f6cb62e988914a")
        self.assertEqual({n["language"] for n in notes},set(a.LOCALES.values()))
        self.assertTrue(all(0<len(n["text"])<=500 for n in notes))
        self.assertIn("Google Play updates are unchanged",notes[0]["text"])
        self.assertIn("iPhone, iPad and Mac",notes[0]["text"])
        self.assertTrue(all(len(row["text"].splitlines()) == 2 for row in notes))
        # A feature note may never use the maintenance template fallback.
        missing = copy.deepcopy(packs)
        for pack in missing.values():
            pack["notes"].pop(version)
        with self.assertRaises(Hold):
            a.maintenance_projection(next_chapter,missing,version)


    def test_conditional_295_actual_help_note_projection(self):
        draft = json.loads((a.ROOT / "release-notes/conditional-aggregate-locale-draft.json").read_text())
        version = draft["conditional_candidate_version"]
        self.assertEqual(version, "0.1.0-alpha.295")
        fragment = "fix-current-help-and-screenshots.txt"
        self.assertEqual(draft["ordered_fragments"], [fragment])
        english = draft["fragments"][fragment]["english"]
        chapter = (f"## {version} — public prerelease\n\nTest release.\n\n"
                   f"Fixes\n\n- {english}\n").encode()
        packs = {lang: json.loads((a.ROOT / f"assets/help/release-notes-{lang}.json").read_text())
                 for lang in list(a.LOCALES)[1:]}
        self.assertIsNone(a.play_channel_scope(chapter, version, a.ROOT))
        self.assertEqual(a.maintenance_projection(chapter, packs, version), (packs, None))
        notes, selection, omitted = a.play_notes(chapter, packs, version)
        self.assertEqual(selection, [2]); self.assertFalse(omitted)
        self.assertEqual(sha(canonical(notes)), "7c02f392a24de65e1d3771c8090429be5c8630ef64dabb6d07d467418ee3f506")
        self.assertEqual([len(n["text"]) for n in notes], [259, 324, 291, 305, 86])
        # No source-bound translation may silently fall back to maintenance.
        missing = copy.deepcopy(packs)
        for pack in missing.values():
            pack["notes"].pop(version)
        with self.assertRaises(Hold):
            a.maintenance_projection(chapter, missing, version)


class StagedNotesAdmissionTests(unittest.TestCase):
    PREFIX = "base/assets/flutter_assets/"

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.product = Path(self.temp.name) / "product"
        self.product.mkdir()
        for path in (*a.STAGED_NOTE_TOOLS, "packaging/regular-locale-pins.json"):
            self.write(path, (a.ROOT / path).read_bytes())
        self.template_version = a.staged_notes.sync.TEMPLATE_VERSION
        self.paths = {lang: f"assets/help/release-notes-{lang}.json" for lang in list(a.LOCALES)[1:]}
        for lang, path in self.paths.items():
            prior = json.loads((a.ROOT/path).read_text())["notes"][self.template_version]
            self.write(path, canonical({"schema": 1, "locale": lang,
                                        "notes": {self.template_version: prior}}))

    def write(self, path, raw):
        dest = self.product/path
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(raw)

    def chapter(self, version, blocks=a.MAINTENANCE_BLOCKS):
        return ("## "+version+" — public prerelease\n\n"+"\n\n".join(
            b.replace("• ", "- ", 1) if b.startswith("• ") else b for b in blocks)+"\n").encode()

    def candidate(self, build=305, blocks=a.MAINTENANCE_BLOCKS, scope="ordinary"):
        version=f"0.1.0-alpha.{build}"
        raw=self.chapter(version, blocks)+b"\n"+self.chapter(self.template_version)
        return {"build": build, "version": version, "delivery_scope": scope,
                "bundled_notes_sha256": sha(raw)}, raw

    def staged(self, c, raw):
        return a.staged_notes.expected_packs(self.product, raw, c["version"],
                                            c["bundled_notes_sha256"])

    def read_packaged(self, c, raw, files, duplicate=None):
        archive=Path(self.temp.name)/"fixture.aab"
        with ZipFile(archive,"w") as z:
            for path, content in files.items():
                z.writestr(self.PREFIX + path, content)
            if duplicate:
                with warnings.catch_warnings():
                    warnings.simplefilter("ignore")
                    z.writestr(self.PREFIX + duplicate, files[duplicate])
        with ZipFile(archive) as z:
            return a.packaged_locale_packs(c, self.product, z, raw)

    def test_activation_ordinary_and_bootstrap_no_downgrade(self):
        for number, staged in ((289,False),(304,False),(305,True),(99999,True)):
            c, _ = self.candidate(number)
            self.assertIs(a.requires_staged_notes(c), staged)
        c, _ = self.candidate(289,scope="bootstrap-289")
        self.assertFalse(a.requires_staged_notes(c))
        for changed in (dict(c,build=305,version="0.1.0-alpha.305"),
                        dict(c,delivery_scope="unknown"),dict(c,version="0.1.0-alpha.305")):
            with self.assertRaises(Hold):
                a.requires_staged_notes(changed)

    def test_actual_template_staged_maintenance_exact_old_record_and_five_notes(self):
        c,raw=self.candidate()
        files=self.staged(c,raw)
        packs=self.read_packaged(c,raw,files)
        for lang,path in self.paths.items():
            prior=json.loads((self.product/path).read_bytes())["notes"]
            self.assertEqual({v:packs[lang]["notes"][v] for v in prior},prior)
            self.assertEqual(set(packs[lang]["notes"])-set(prior),{c["version"]})
        notes,selected,omitted=a.play_notes(raw,packs,c["version"],compact_product=self.product)
        self.assertEqual(selected,[2])
        self.assertFalse(omitted)
        self.assertEqual(len(notes),5)
        self.assertTrue(all(0<len(row["text"])<=500 for row in notes))
        self.assertEqual(a.maintenance_projection(raw,packs,c["version"]),(packs,None))

    def test_new_staged_input_rejects_raw_missing_duplicate_and_changed_history(self):
        c,raw=self.candidate()
        files=self.staged(c,raw)
        path=self.paths["es"]
        for bad in ({p:(self.product/p).read_bytes() for p in files},
                    {p:b for p,b in files.items() if p!=path}):
            with self.assertRaises(ValueError):
                self.read_packaged(c,raw,bad)
        with self.assertRaises(ValueError):
            self.read_packaged(c,raw,files,duplicate=path)
        changed=json.loads(files[path])
        changed["notes"][self.template_version]["blocks"][2]+=" Changed previous translation."
        with self.assertRaises(ValueError):
            self.read_packaged(c,raw,{**files,path:canonical(changed)})
        with self.assertRaises(ValueError):
            self.read_packaged(dict(c,bundled_notes_sha256="0"*64),raw,files)
        # The post-activation source may never remove/replace the staged verifier and
        # silently re-admit unchanged raw notes via the legacy path.
        tool=self.product/a.STAGED_NOTE_TOOLS[0]
        tool.write_bytes(b"modified")
        with self.assertRaisesRegex(Hold,"verifier differs"):
            self.read_packaged(c,raw,files)
        tool.unlink()
        with self.assertRaises(ValueError):
            self.read_packaged(c,raw,files)

    def test_legacy_pre_activation_and_bootstrap_keep_exact_raw_gate(self):
        files={path:(self.product/path).read_bytes() for path in self.paths.values()}
        for build,scope in ((304,"ordinary"),(289,"bootstrap-289")):
            c,raw=self.candidate(build,scope=scope)
            self.assertEqual(self.read_packaged(c,raw,files),
                             {lang:json.loads(files[path]) for lang,path in self.paths.items()})
            path=self.paths["fr"]
            modified=json.loads(files[path])
            modified["notes"][self.template_version]["blocks"][2]+=" Changed."
            with self.assertRaisesRegex(Hold,"exact product source"):
                self.read_packaged(c,raw,{**files,path:canonical(modified)})

    def test_new_staged_compact_source_only_and_whole_bullet_limit(self):
        raw,packs,version=NotesTests().synthetic(long=True)
        original=a.localized.parse_release_notes(raw.decode())[version]
        receipt={"schema":1,"source_sha256":a.localized.fingerprint(original["title"],original["blocks"]),
                 "notes":{lang:"Exact product compact "+lang for lang in a.LOCALES}}
        relative=f"release-notes/play-compact/{version}.json"
        # The staged product has none; a newer control-only file is not admissible.
        control=Path(self.temp.name)/"control"
        path=control/relative; path.parent.mkdir(parents=True); path.write_bytes(canonical(receipt))
        with patch.object(a,"ROOT",control):
            notes,selection,omitted=a.play_notes(raw,packs,version,compact_product=self.product)
            self.assertTrue(selection and omitted)
            self.assertTrue(all(len(item["text"])<=500 for item in notes))
            self.assertTrue(all(item["text"].splitlines()[-1] in a.FOOTER.values() for item in notes))
        self.write(relative,canonical(receipt))
        notes,selection,omitted=a.play_notes(raw,packs,version,compact_product=self.product)
        self.assertFalse(selection)
        self.assertTrue(all(item["text"].startswith("Exact product compact") for item in notes))
        (self.product/relative).unlink()
        (self.product/relative).symlink_to(path)
        with self.assertRaisesRegex(Hold,"Unsafe exact product compact"):
            a.play_notes(raw,packs,version,compact_product=self.product)

    def test_actual_tv_feature_receipt_and_limits_without_guessed_version(self):
        raw_manifest=(a.ROOT/"release-notes/localized-chapters.json").read_bytes()
        manifest=json.loads(raw_manifest)
        actual=next(row for row in manifest["chapters"]
                    if row["source_sha256"]=="f39634d079ee8218220aa883f3a76f8f30831e9bde8e0bada5ada8124e5409aa")
        self.write("release-notes/localized-chapters.json",raw_manifest)
        c,raw=self.candidate(99999,actual["blocks"])
        files=self.staged(c,raw)
        packs=self.read_packaged(c,raw,files)
        notes,selected,omitted=a.play_notes(raw,packs,c["version"],compact_product=self.product)
        self.assertEqual(selected,[2])
        self.assertFalse(omitted)
        self.assertEqual(
            notes,[{"language":a.LOCALES[lang],"text":actual["blocks"][2] if lang=="en-US"
                    else actual["locales"][lang]["blocks"][2]} for lang in a.LOCALES])
        self.assertTrue(all(0<len(row["text"])<=500 for row in notes))
        extra=actual["blocks"]+["Fixes","• Unknown unreviewed change."]
        bad,unknown=self.candidate(99999,extra)
        with self.assertRaisesRegex(ValueError,"feature translation"):
            self.read_packaged(bad,unknown,files)


class PolicyLedgerTests(unittest.TestCase):
    def fixture(self,build=289,phase="intent"):
        row={"schema":2,"phase":phase,"package":"org.ocfproject.ocf","track":"alpha","build":build,
             "source":"a"*40,"writer_source":"a"*40,"delivery_scope":"ordinary",
             "release_run_id":15,"workflow_run_id":16,"candidate_sha256":"b"*64,
             "preflight_sha256":"c"*64}
        if phase=="done":
            row.update(signed_sha256="d"*64,provider_receipt_sha256="e"*64,commit_accepted=True)
        return row

    def test_bootstrap_only_exact_owner_requested_run_from_current_control(self):
        boot=a.bootstrap_definition()
        cfg={"bootstrap":boot}
        control="f"*40
        self.assertEqual(a.candidate_scope(boot["source"],boot["run_id"],control,cfg,
                                           {"GITHUB_EVENT_NAME":"workflow_dispatch"}),"bootstrap-289")
        self.assertEqual(a.candidate_scope(control,700,control,cfg,
                                           {"GITHUB_EVENT_NAME":"workflow_run"}),"ordinary")
        for source,run,policy,event in [(boot["source"],boot["run_id"]+1,cfg,"workflow_dispatch"),
             (boot["source"],boot["run_id"],{"bootstrap":None},"workflow_dispatch"),
             (boot["source"],boot["run_id"],cfg,"workflow_run"),("e"*40,boot["run_id"],cfg,"workflow_dispatch")]:
            with self.subTest(source=source,run=run,event=event):
                with self.assertRaisesRegex(Hold,"Stale product"):
                    a.candidate_scope(source,run,control,policy,{"GITHUB_EVENT_NAME":event})

    def test_bootstrap_exact_artifact_ci_notes_binding(self):
        boot=a.bootstrap_definition()
        c={k:v for k,v in boot.items() if k not in ("schema","scope")}
        c.update(delivery_scope="bootstrap-289",control_source="f"*40)
        a.verify_bootstrap_candidate(c,{"bootstrap":boot})
        for k,v in [("artifact_id",123),("artifact_sha256","f"*64),("release_id",1),
                    ("bundled_notes_sha256","0"*64),("ci",{"head":"f"*40})]:
            with self.subTest(k=k):
                with self.assertRaisesRegex(Hold,"receipt changed"):
                    a.verify_bootstrap_candidate(dict(c,**{k:v}),{"bootstrap":boot})

    def test_bootstrap_must_precede_future_normal_delivery(self):
        boot=a.bootstrap_definition()
        cfg={"bootstrap":boot}
        c={"source":boot["source"],"run_id":boot["run_id"],"build":289,"delivery_scope":"bootstrap-289"}
        l.verify_bootstrap_sequence(cfg,{},c)
        with self.assertRaisesRegex(Hold,"already reserved"):
            l.verify_bootstrap_sequence(cfg,{(289,"intent"):self.fixture()},c)
        later={"source":"f"*40,"run_id":999,"build":290,"delivery_scope":"ordinary"}
        with self.assertRaisesRegex(Hold,"must complete"):
            l.verify_bootstrap_sequence(cfg,{},later)
        done=dict(self.fixture(phase="done"),source=boot["source"],writer_source="f"*40,
                  release_run_id=boot["run_id"],delivery_scope="bootstrap-289")
        l.record(done)
        l.verify_bootstrap_sequence(cfg,{(289,"done"):done},later)
        with self.assertRaises(Hold):
            l.verify_bootstrap_sequence({"bootstrap":None},{},c)

    def test_bootstrap_attestation_binds_current_writer_not_historical_product(self):
        boot=a.bootstrap_definition()
        row=dict(self.fixture(),source=boot["source"],writer_source="f"*40,
                 release_run_id=boot["run_id"],delivery_scope="bootstrap-289")
        l.record(row)
        with patch.object(l.subprocess,"run",return_value=SimpleNamespace(returncode=0,stdout=b"[{}]")) as run:
            l.attested(row)
            args=run.call_args.args[0]
            self.assertEqual(args[args.index("--signer-digest")+1],"f"*40)
            self.assertEqual(args[args.index("--source-digest")+1],"f"*40)
        with self.assertRaises(Hold):
            l.record(dict(row,delivery_scope="ordinary"))

    def test_admitted_policy_requires_exact_initial_bootstrap(self):
        cfg=json.loads((a.ROOT/"packaging/play/policy.json").read_text())
        cfg.update(admitted=True,track="alpha",exclusive_release_operator=True,
                   maximum_baseline=288,alpha_baseline_code=286,bootstrap=None,
                   owner_scope_receipt_sha256="a"*64,provider_baseline_receipt_sha256="b"*64)
        with tempfile.TemporaryDirectory() as temp:
            path=Path(temp)/"policy.json"
            path.write_text(json.dumps(cfg))
            with self.assertRaisesRegex(Hold,"initial .289 bootstrap required"):
                a.policy(path,actual=False)
            cfg["bootstrap"]=a.bootstrap_definition()
            path.write_text(json.dumps(cfg))
            self.assertEqual(a.policy(path,actual=False),cfg)
            cfg["publishing_overview"]="verified-empty"
            path.write_text(json.dumps(cfg))
            with self.assertRaisesRegex(Hold,"unobservable Publishing overview"):
                a.policy(path,actual=False)
            cfg["publishing_overview"]="unobservable-owner-authorized-proceed"
            cfg["maximum_baseline"]=289
            path.write_text(json.dumps(cfg))
            with self.assertRaisesRegex(Hold,"already allocated"):
                a.policy(path,actual=False)

    def test_disabled_policy_refuses_even_when_actual_baseline_is_available(self):
        checked=json.loads((a.ROOT/"packaging/play/policy.json").read_text())
        with tempfile.TemporaryDirectory() as temp:
            path=Path(temp)/"policy.json"
            disabled=dict(checked,admitted=False)
            path.write_text(json.dumps(disabled))
            with self.assertRaisesRegex(Hold,"unadmitted"):
                a.policy(path,actual=False)
        if checked["admitted"]:
            # A separately reviewed owner/provider admission is valid source;
            # actual delivery still requires both repository flags and protected main.
            self.assertEqual(a.policy(actual=False),checked)

    def test_actual_pinned_rule_readonly_omission_and_actor_timestamp(self):
        baseline=json.loads((a.ROOT/"packaging/play/immutable-rule-baseline.json").read_text())
        public=copy.deepcopy(baseline)
        public.pop("bypass_actors")
        a.verify_immutable_rule(public,baseline)
        public["updated_at"]="2026-12-26T11:19:55.720-05:00"
        with self.assertRaises(Hold):
            a.verify_immutable_rule(public,baseline)
        public["updated_at"]=baseline["updated_at"]
        public["bypass_actors"]=[{"actor_id":1}]
        with self.assertRaises(Hold):
            a.verify_immutable_rule(public,baseline)

    def test_unknown_or_wrong_track_never_admitted(self):
        row=self.fixture();row["track"]="production"
        with self.assertRaises(Hold):
            l.record(row)

    def test_unresolved_old_intent_blocks_next_code(self):
        with patch.object(l,"current_identity",return_value={"status":"in_progress","conclusion":None}), \
             self.assertRaisesRegex(Hold,"unresolved"):
            l.validate_history({(289,"intent"):self.fixture()},290)

    def burned_fixture(self):
        value=self.fixture(341)
        run={"id":value["workflow_run_id"],"path":a.WORKFLOW,"head_branch":"main",
             "head_sha":value["writer_source"],"run_attempt":1,"event":"workflow_run",
             "status":"completed","conclusion":"failure"}
        jobs=[]
        for idx,(name,conclusion) in enumerate(l.BURN_JOB_CONCLUSIONS.items(),1):
            jobs.append(dict(name=name,id=100+idx,run_id=value["workflow_run_id"],run_attempt=1,
                             head_sha=value["writer_source"],status="completed",conclusion=conclusion,
                             completed_at="2026-12-27T19:40:18Z",steps=[]))
        delivery=next(job for job in jobs if job["name"]=="delivery")
        delivery["steps"]=[dict(number=n,name=name,conclusion=state,status="completed")
                           for n,name,state in l.BURN_DELIVERY_STEPS]
        return value,run,{"jobs":jobs,"total_count":len(jobs)}

    def test_burned_reservation_preserves_high_water_accepted_provider_and_notes(self):
        value,run,jobs=self.burned_fixture()
        accepted={(338,"intent"):self.fixture(338),(338,"done"):self.fixture(338,"done")}
        entries={**accepted,(341,"intent"):value}
        def identity(row):
            return run if row["build"]==341 else {"status":"completed","conclusion":"success"}
        with patch.object(l,"current_identity",side_effect=identity), \
             patch.object(l,"git",return_value=l.PRE_SKIP_WORKFLOW), \
             patch.object(l,"gh",return_value=jobs):
            self.assertEqual(l.validate_history(entries,342),338)
            cfg={"maximum_baseline":288,"alpha_baseline_code":288,"bootstrap":None}
            l.verify_provider_baseline(cfg,{"maximum_code":338,"current_code":338},338)
            with self.assertRaisesRegex(Hold,"baseline differs"):
                l.verify_provider_baseline(cfg,{"maximum_code":341,"current_code":341},338)
            c={"build":342,"source":"b"*40,"control_source":"b"*40,"run_id":123,
               "delivery_scope":"ordinary","version":"0.1.0-alpha.342"}
            self.assertEqual(l.cumulative_predecessor(cfg,entries,c,17),{"build":338,"source":"a"*40})
            with self.assertRaisesRegex(Hold,"already reserved"):
                l.validate_history(entries,341)
            self.assertNotIn((341,"done"),entries)

    def test_only_exact_complete_first_attempt_pre_sign_failure_can_burn(self):
        value,run,jobs=self.burned_fixture()
        cases=[]
        for i,field,bad in [(4,"conclusion","success"),(5,"conclusion","success"),
                            (8,"conclusion","success"),(9,"conclusion","success"),
                            (3,"conclusion","cancelled"),(5,"name","Unreviewed signing step")]:
            altered=copy.deepcopy(jobs)
            next(j for j in altered["jobs"] if j["name"]=="delivery")["steps"][i][field]=bad
            cases.append(altered)
        for field,val in [("run_attempt",2),("head_sha","f"*40),("run_id",999),("status","in_progress")]:
            altered=copy.deepcopy(jobs); altered["jobs"][0][field]=val; cases.append(altered)
        altered=copy.deepcopy(jobs); altered["total_count"]+=1; cases.append(altered)
        altered=copy.deepcopy(jobs); altered["jobs"][0]["name"]="unknown"; cases.append(altered)
        altered=copy.deepcopy(jobs); next(j for j in altered["jobs"] if j["name"]=="delivery")["steps"].pop(5); cases.append(altered)
        for altered in cases:
            with self.subTest(altered=altered), patch.object(l,"current_identity",return_value=run), \
                 patch.object(l,"git",return_value=l.PRE_SKIP_WORKFLOW), \
                 patch.object(l,"gh",return_value=altered), self.assertRaisesRegex(Hold,"unresolved"):
                l.proven_burned_not_sent(value)
        for altered in (dict(run,status="in_progress"),dict(run,conclusion="cancelled"),dict(run,conclusion="success")):
            with patch.object(l,"current_identity",return_value=altered), self.assertRaisesRegex(Hold,"unresolved"):
                l.proven_burned_not_sent(value)
        with patch.object(l,"current_identity",return_value=run), patch.object(l,"git",return_value="f"*40), \
             self.assertRaisesRegex(Hold,"unresolved"):
            l.proven_burned_not_sent(value)
        with patch.object(l,"current_identity",side_effect=[run,dict(run,run_attempt=2)]), \
             patch.object(l,"git",return_value=l.PRE_SKIP_WORKFLOW), patch.object(l,"gh",return_value=jobs), \
             self.assertRaisesRegex(Hold,"changed during"):
            l.proven_burned_not_sent(value)

    def test_historical_workflow_migration_exact_audited_pair_only(self):
        value,run,_=self.burned_fixture()
        for pair in ((l.PRE_SKIP_WORKFLOW,l.POST_SKIP_WORKFLOW),
                     (l.PRE_SKIP_WORKFLOW,l.POST_PARTIAL_WORKFLOW),
                     (l.POST_SKIP_WORKFLOW,l.POST_PARTIAL_WORKFLOW)):
            with self.subTest(pair=pair),patch.object(l,"gh",return_value=run),patch.object(l,"git",side_effect=pair):
                self.assertEqual(l.current_identity(value),run)
        self.assertNotIn(l.POST_PARTIAL_WORKFLOW,l.AUDITED_BURN_WORKFLOWS)
        for pair in ((l.PRE_SKIP_WORKFLOW,"f"*40),(l.POST_SKIP_WORKFLOW,l.PRE_SKIP_WORKFLOW),
                     (l.POST_PARTIAL_WORKFLOW,l.PRE_SKIP_WORKFLOW),(l.POST_PARTIAL_WORKFLOW,l.POST_SKIP_WORKFLOW),
                     (l.POST_PARTIAL_WORKFLOW,"f"*40),("f"*40,l.POST_PARTIAL_WORKFLOW),
                     ("f"*40,l.POST_SKIP_WORKFLOW)):
            with patch.object(l,"gh",return_value=run),patch.object(l,"git",side_effect=pair),self.assertRaisesRegex(Hold,"audit ledger continuity"):
                l.current_identity(value)

    def test_monotonic_code_or_duplicate_reservation_refused(self):
        with self.assertRaisesRegex(Hold,"already reserved"):
            l.validate_history({(289,"intent"):self.fixture()},289)

    def test_exact_completed_prior_run_allows_next(self):
        with patch.object(l,"current_identity",return_value={"status":"completed","conclusion":"success"}):
            self.assertEqual(l.validate_history({(289,"intent"):self.fixture(),
                                                 (289,"done"):self.fixture(phase="done")},290),289)

    def test_forged_completion_source_refused(self):
        bad=self.fixture(phase="done");bad["source"]="f"*40
        with self.assertRaises(Hold):
            l.validate_history({(289,"intent"):self.fixture(),(289,"done"):bad},290)

    def test_failed_prior_run_even_with_done_holds(self):
        with patch.object(l,"current_identity",return_value={"status":"completed","conclusion":"failure"}):
            with self.assertRaisesRegex(Hold,"not confirmed"):
                l.validate_history({(289,"intent"):self.fixture(),(289,"done"):self.fixture(phase="done")},290)

    def test_direct_blob_valid_record_raw_bytes_and_attestation_required(self):
        row=self.fixture()
        raw=canonical(row)
        name=l.PREFIX+"intent-289"
        with patch.object(l,"attested") as att:
            self.assertEqual(l.parse_blob(name,l.blob_sha(raw),raw),row)
            att.assert_called_once_with(row)
        with patch.object(l,"attested",side_effect=Hold("unattested")):
            with self.assertRaisesRegex(Hold,"unattested"):
                l.parse_blob(name,l.blob_sha(raw),raw)

    def test_mutated_blob_wrong_hash_phase_or_noncanonical_ref_refused(self):
        row=self.fixture()
        raw=canonical(row)
        with patch.object(l,"attested") as att:
            for name,oid,payload in [
                (l.PREFIX+"intent-289",l.blob_sha(raw),canonical(dict(row,build=290))),
                (l.PREFIX+"intent-290",l.blob_sha(raw),raw),
                (l.PREFIX+"intent/289",l.blob_sha(raw),raw),
                (l.PREFIX+"intent-289",l.blob_sha(raw+b"\n"),raw+b"\n"),
            ]:
                with self.subTest(name=name,oid=oid):
                    with self.assertRaises(Hold):
                        l.parse_blob(name,oid,payload)
            att.assert_not_called()

    def test_unknown_duplicate_or_nested_remote_ref_refused(self):
        valid=f"{'a'*40}\t{l.PREFIX}intent-289\n".encode()
        self.assertEqual(l.parse_remote(valid),{l.PREFIX+"intent-289":"a"*40})
        for bad in (valid+valid,valid.replace(b"intent-289",b"intent/289"),
                    valid.replace(b"intent-289",b"random-289")):
            with self.assertRaises(Hold):
                l.parse_remote(bad)

    def test_nonblob_ref_and_inventory_disagreement_fail_closed(self):
        name=l.PREFIX+"intent-289"
        with patch.object(l,"gh",return_value=[[{"ref":name,"object":{"type":"tag","sha":"a"*40}}]]):
            with self.assertRaisesRegex(Hold,"non-blob"):
                l.refs()
        with patch.object(l,"gh",return_value=[[{"ref":name,"object":{"type":"blob","sha":"a"*40}}]]), \
             patch.object(l,"git_transport",return_value=SimpleNamespace(stdout=b"")):
            with self.assertRaisesRegex(Hold,"inventory differ"):
                l.refs()

    def test_provider_baseline_exact_no_external_allocation_or_missing_alpha(self):
        cfg={"maximum_baseline":288,"alpha_baseline_code":286}
        l.verify_provider_baseline(cfg,{"maximum_code":288,"current_code":286},0)
        l.verify_provider_baseline(cfg,{"maximum_code":289,"current_code":289},289)
        for maximum,provider in [(0,{"maximum_code":289,"current_code":286}),
                                 (0,{"maximum_code":288,"current_code":285}),
                                 (289,{"maximum_code":290,"current_code":289}),
                                 (289,{"maximum_code":289,"current_code":286}),
                                 (289,{"maximum_code":288,"current_code":288})]:
            with self.subTest(maximum=maximum,provider=provider):
                with self.assertRaisesRegex(Hold,"baseline differs"):
                    l.verify_provider_baseline(cfg,provider,maximum)

    def test_up_to_date_is_not_new_atomic_creation(self):
        name=l.PREFIX+"intent-289"
        new=SimpleNamespace(returncode=0,stdout=f"*\t{'a'*40}:{name}\t[new tag]\n".encode())
        self.assertTrue(l.new_ref_confirmed(new,name))
        for output in (f"=\t{'a'*40}:{name}\t[up to date]\n",
                       f"*\t{'a'*40}:{l.PREFIX}intent-290\t[new tag]\n"):
            self.assertFalse(l.new_ref_confirmed(SimpleNamespace(returncode=0,stdout=output.encode()),name))

    def test_local_git_transport_direct_blob_roundtrip(self):
        with tempfile.TemporaryDirectory() as tmp:
            bare=Path(tmp)/"bare.git"
            writer=Path(tmp)/"writer"
            reader=Path(tmp)/"reader"
            subprocess.run(["git","init","--bare","-q",str(bare)],check=True)
            subprocess.run(["git","init","-q",str(writer)],check=True)
            subprocess.run(["git","-C",str(writer),"remote","add","origin",str(bare)],check=True)
            raw=canonical(self.fixture())
            def g(repo,*args,data=None):
                return subprocess.run(["git","-C",str(repo),*args],input=data,stdout=subprocess.PIPE,stderr=subprocess.PIPE,check=False)
            obj=g(writer,"hash-object","-t","blob","-w","--stdin",data=raw).stdout.decode().strip()
            self.assertEqual(obj,l.blob_sha(raw))
            name=l.PREFIX+"intent-289"
            result=g(writer,"push","--porcelain","origin",obj+":"+name)
            self.assertTrue(l.new_ref_confirmed(result,name),result.stderr)
            self.assertFalse(l.new_ref_confirmed(g(writer,"push","--porcelain","origin",obj+":"+name),name))
            subprocess.run(["git","init","-q",str(reader)],check=True)
            subprocess.run(["git","-C",str(reader),"remote","add","origin",str(bare)],check=True)
            self.assertEqual(l.parse_remote(g(reader,"ls-remote","--refs","origin",l.PREFIX+"*").stdout),{name:obj})
            self.assertEqual(g(reader,"fetch","--no-tags","origin",name).returncode,0)
            self.assertEqual(g(reader,"cat-file","-t",obj).stdout.strip(),b"blob")
            self.assertEqual(g(reader,"cat-file","blob",obj).stdout,raw)
            # Local fixture does NOT assert remote host rules enforcement.

    def test_local_git_atomic_intent_ref_proof_only(self):
        with tempfile.TemporaryDirectory() as temp:
            repo=Path(temp)/"bare.git"
            subprocess.run(["git","init","--bare","-q",str(repo)],check=True)
            def git(*args, data=None):
                return subprocess.run(["git","--git-dir",str(repo),*args],input=data,
                                      stdout=subprocess.PIPE,stderr=subprocess.PIPE)
            obj=git("hash-object","-w","--stdin",data=canonical(self.fixture())).stdout.decode().strip()
            ref="refs/tags/ocf-play-ledger-fixture/v1/intent/289"
            self.assertEqual(git("update-ref",ref,obj,"0"*40).returncode,0)
            self.assertNotEqual(git("update-ref",ref,obj,"0"*40).returncode,0)
            self.assertEqual(git("rev-parse",ref).stdout.decode().strip(),obj)


class WorkflowTests(unittest.TestCase):
    def test_protected_auth_and_no_signed_artifact(self):
        text=(a.ROOT/a.WORKFLOW).read_text()
        self.assertIn("workflow_run:",text)
        self.assertIn("github.ref_protected",text)
        self.assertIn("github.run_attempt == 1",text)
        self.assertIn("GOOGLE_PLAY_AUTOMATION_ENABLED == 'true'",text)
        self.assertIn("GOOGLE_PLAY_UPLOAD_ENABLED == 'true'",text)
        self.assertIn("environment: google-play-closed-alpha",text)
        self.assertNotIn("credentials_json:",text)
        self.assertNotIn("actions/upload-artifact",text)
        self.assertNotIn("OCF_PLAY_STAGE: ${{ runner.temp }}",text)
        self.assertIn('OCF_PLAY_STAGE="$RUNNER_TEMP/ocf-play-deliver"',text)
        self.assertIn("Lint actual GitHub workflow contexts",(a.ROOT/".github/workflows/google-play-automation-rehearsal.yml").read_text())
        self.assertNotIn("key_password",text.lower())
        self.assertLess(text.index("make-intent"),text.index("sign.sh"))
        self.assertLess(text.index("verify_signed.sh"),text.index("publisher.py deliver"))
        self.assertLess(text.index("publisher.py deliver"),text.index("make-done"))
        self.assertEqual(text.count("publisher.py deliver"),1)
        self.assertNotIn("google-github-actions/auth",text.split("  reserve:",1)[1].split("  delivery:",1)[0])


if __name__ == "__main__":
    unittest.main()
