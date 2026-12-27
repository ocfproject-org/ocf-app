"""Credential-free proof of immutable authored compact receipt without self-reference."""
import copy
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import admission as a
from authored_compact_source import AuthoredSourceProof, FRAGMENTS, LEGACY, REGISTRY
from cumulative_compact import LOCALES, SCOPE, manifest_path, original_hashes, read_reviewed, validate
from cumulative_notes import render
from publisher import Hold, canonical, sha
from public_release_history import PublicHistoryEntry

NAME = "fix-exact-playback-resume.txt"
VERSION = "0.1.0-alpha.999"
TEXT = {
    "en-US": "Restored playback resumes without resetting the chosen saved Focus bed or the listener’s selected volume.",
    "es": "La reproducción restaurada se reanuda sin restablecer el fondo Focus guardado elegido ni el volumen del oyente.",
    "pt-BR": "A reprodução restaurada é retomada sem redefinir a base Focus salva escolhida nem o volume do ouvinte.",
    "fr": "La reprise de la lecture restaurée conserve le fond Focus enregistré choisi et le volume de l’auditeur.",
    "zh-Hans": "恢复播放时保留用户选定的已保存 Focus 声底和所选音量。",
}
COMPACT = {
    "en-US": "Resume restores playback, retaining the selected saved Focus bed and volume.",
    "es": "Al reanudar se conservan el fondo Focus guardado elegido y el volumen.",
    "pt-BR": "A retomada preserva a base Focus salva escolhida e o volume.",
    "fr": "La reprise conserve le fond Focus enregistré choisi et le volume.",
    "zh-Hans": "恢复播放保留所选已保存 Focus 声底及音量。",
}
VALUES = {l: "• " + text for l, text in TEXT.items()}
COMPACT_VALUES = {l: "• " + text for l, text in COMPACT.items()}
BLOCKS = ["Test release.", "Fixes", VALUES["en-US"]]


def notes(version, blocks):
    return "## " + version + " — public prerelease\n\n" + "\n\n".join(
        b.replace("• ", "- ", 1) if b.startswith("• ") else b for b in blocks) + "\n"


def reference(entry, index=2, blocks=BLOCKS):
    return {"version":entry.version,"source":entry.source,"index":index,
            "source_sha256":a.localized.fingerprint(entry.version+" — public prerelease",blocks)}


class AuthoredCompactSources(unittest.TestCase):
    def setUp(self):
        work=tempfile.TemporaryDirectory();self.addCleanup(work.cleanup)
        self.root=Path(work.name);self.repo=self.root/"repo";self.repo.mkdir()
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "Synthetic test")
        self.git("config", "user.email", "test@example.invalid")
        self.write("README", "before")
        self.base=self.commit()
        self.fragment=(TEXT["en-US"]+"\n").encode()
        self.selector={"name":NAME,"source_sha256":sha(self.fragment)}
        self.manifest={"schema":2,"scope":SCOPE,"original_sha256":original_hashes(VALUES),
                       "references":[],"authored_fragment":self.selector,"claims":[{
                           "id":"resume-retains-bed-and-volume","source":VALUES,"compact":COMPACT_VALUES}]}
        self.raw=canonical(self.manifest);self.path=manifest_path(VALUES)
        self.registry={"schema":1,"fragments":{NAME:{"source_sha256":sha(self.fragment),
                       "text":TEXT["en-US"],"locales":{l:TEXT[l] for l in LOCALES-{"en-US"}}}}}
        self.template={"source_sha256":a.localized.fingerprint("public prerelease",BLOCKS),"blocks":BLOCKS,
                       "locales":{l:{"title_suffix":"— public prerelease",
                                     "blocks":["Test release.","Fixes",VALUES[l]]}
                                  for l in LOCALES-{"en-US"}}}

    def git(self,*args):
        return subprocess.check_output(["git","--no-replace-objects","-C",str(self.repo),*args],stderr=subprocess.DEVNULL,text=True).strip()

    def write(self,path,raw):
        dest=self.repo/path;dest.parent.mkdir(parents=True,exist_ok=True)
        dest.write_bytes(raw if isinstance(raw,bytes) else raw.encode())

    def commit(self):
        self.git("add",".");self.git("commit","-qm","synthetic source");return self.git("rev-parse","HEAD")

    def authored(self,*,use_registry=True,use_legacy=False,source=None,manifest=True,fragment=True,registry=None):
        if fragment:self.write(FRAGMENTS+NAME,self.fragment)
        if manifest:self.write(self.path,self.raw)
        if use_registry:self.write(REGISTRY,canonical(self.registry if registry is None else registry))
        if use_legacy:self.write(LEGACY,canonical({"schema":1,"chapters":[self.template]}))
        head=source or self.commit()
        return PublicHistoryEntry(VERSION,head,self.base,notes(VERSION,BLOCKS))

    def proof(self,*entries):
        return AuthoredSourceProof(self.repo,entries,localized=a.localized,parse_legacy=a.staged_notes.sync.parse_feature_templates)

    def admission(self,entry,*,ref=None,values=VALUES,raw=None,entries=None):
        return validate(self.raw if raw is None else raw,[reference(entry) if ref is None else ref],values,
                        authored_proof=self.proof(*(entries or [entry])))

    def test_authored_manifest_commits_before_source_sha_and_proves_exact_registry(self):
        entry=self.authored();self.assertNotIn(entry.source.encode(),self.raw)
        compact,receipt=self.admission(entry)
        self.assertEqual(compact,COMPACT_VALUES)
        proof=receipt["authored_occurrences"][0]
        self.assertEqual(proof["reference"],reference(entry));self.assertEqual(proof["previous"],self.base)
        self.assertEqual(proof["review_kind"],"fragment-registry")
        self.assertEqual(proof["occurrence_manifest_sha256"],sha(self.raw))
        self.assertEqual(proof["fragment_sha256"],sha(self.fragment))
        # Real product/control copy must be byte identical before any source proof.
        product=self.root/"product";control=self.root/"control"
        for path in (product,control):
            dst=path/self.path;dst.parent.mkdir(parents=True);dst.write_bytes(self.raw)
        actual=read_reviewed(product,control,[reference(entry)],VALUES,regular_read=a.staged_notes.regular_read,
                             authored_proof=self.proof(entry));self.assertEqual(actual,(compact,receipt))
        (control/self.path).write_bytes(self.raw+b" ")
        with self.assertRaisesRegex(Hold,"manifests differ"):
            read_reviewed(product,control,[reference(entry)],VALUES,regular_read=a.staged_notes.regular_read,
                          authored_proof=self.proof(entry))

    def test_exact_legacy_whole_chapter_authorizes_before_registry_activation(self):
        entry=self.authored(use_registry=False,use_legacy=True)
        _,receipt=self.admission(entry)
        self.assertEqual(receipt["authored_occurrences"][0]["review_kind"],"legacy-whole-chapter")

    def test_unverified_legacy_mixed_chapter_holds_without_strict_registry(self):
        entry=self.authored(use_registry=False,use_legacy=True)
        mixed=BLOCKS+["• Another feature."]
        entry=PublicHistoryEntry(entry.version,entry.source,entry.previous,notes(entry.version,mixed))
        with self.assertRaisesRegex(Hold,"Missing exact immutable"):
            self.admission(entry,ref=reference(entry,blocks=mixed))

    def test_symlinked_immutable_fragment_or_manifest_is_held(self):
        self.write("linked-fragment", self.fragment)
        self.write(self.path,self.raw)
        self.write(REGISTRY,canonical(self.registry))
        dest=self.repo/(FRAGMENTS+NAME);dest.parent.mkdir(parents=True);dest.symlink_to(self.repo/"linked-fragment")
        head=self.commit();entry=PublicHistoryEntry(VERSION,head,self.base,notes(VERSION,BLOCKS))
        with self.assertRaisesRegex(Hold,"Unsafe immutable authored compact blob"):
            self.admission(entry)
        dest.unlink();self.write(FRAGMENTS+NAME,self.fragment)
        target=self.repo/"linked-manifest";self.write("linked-manifest",self.raw)
        (self.repo/self.path).unlink();(self.repo/self.path).symlink_to(target)
        source=self.commit();entry=PublicHistoryEntry(VERSION,source,self.base,notes(VERSION,BLOCKS))
        # In this range the original fragment first existed as a symlink but
        # now is an ordinary exact file; the compact blob must independently be ordinary.
        with self.assertRaisesRegex(Hold,"Unsafe immutable authored compact blob"):
            self.admission(entry)

    def test_registry_mismatch_never_falls_back_to_exact_legacy_review(self):
        registry=copy.deepcopy(self.registry);registry["fragments"][NAME]["locales"]["fr"]+=" change"
        entry=self.authored(use_registry=True,use_legacy=True,registry=registry)
        with self.assertRaisesRegex(Hold,"registry differs"):
            self.admission(entry)

    def test_absent_source_manifest_and_mutable_checkout_cannot_authorize(self):
        entry=self.authored(manifest=False)
        self.write(self.path,self.raw)  # both current working tree copies may now match
        with self.assertRaisesRegex(Hold,"not byte-identical"):
            self.admission(entry)
        entry=self.authored();mutated=copy.deepcopy(self.manifest)
        mutated["claims"][0]["compact"]["fr"]="• Reprise conserve le fond Focus et le volume."
        raw=canonical(mutated);self.write(self.path,raw)
        with self.assertRaisesRegex(Hold,"not byte-identical"):
            self.admission(entry,raw=raw)

    def test_later_occurrence_requires_fragment_added_in_its_own_range(self):
        first=self.authored();self.write("README","next");second=self.commit()
        later=PublicHistoryEntry("0.1.0-alpha.1000",second,first.source,notes("0.1.0-alpha.1000",BLOCKS))
        with self.assertRaisesRegex(Hold,"not added"):
            self.admission(later)
        # A legitimate cumulative release with the same earlier published
        # baseline can re-include the exact identical authored fragment.
        later=PublicHistoryEntry(later.version,second,self.base,later.markdown)
        _,receipt=validate(self.raw,[reference(first),reference(later)],VALUES,
                           authored_proof=self.proof(first,later))
        self.assertEqual(len(receipt["authored_occurrences"]),2)

    def test_non_first_parent_baseline_is_held(self):
        self.git("checkout","-qb","side");self.write("side.txt","side");side=self.commit()
        self.git("checkout","-q","main");first=self.authored()
        self.git("merge","--no-ff","-qm","merge side","side");source=self.git("rev-parse","HEAD")
        entry=PublicHistoryEntry(first.version,source,side,first.markdown)
        with self.assertRaisesRegex(Hold,"first-parent"):
            self.admission(entry)

    def test_wrong_occurrence_chapter_index_category_or_bytes_held(self):
        entry=self.authored()
        for key,value in (("source","a"*40),("version","0.1.0-alpha.998"),("source_sha256","b"*64),("index",1)):
            with self.subTest(key=key),self.assertRaises(Hold):
                self.admission(entry,ref={**reference(entry),key:value})
        wrong=["Test release.","Installation and updates",VALUES["en-US"]]
        entry2=PublicHistoryEntry(entry.version,entry.source,entry.previous,notes(entry.version,wrong))
        with self.assertRaisesRegex(Hold,"category"):
            self.admission(entry2,ref=reference(entry2,blocks=wrong))
        wrong_manifest=copy.deepcopy(self.manifest);wrong_manifest["authored_fragment"]["source_sha256"]="a"*64
        with self.assertRaisesRegex(Hold,"fragment differs"):
            self.admission(entry,raw=canonical(wrong_manifest))
        with self.assertRaisesRegex(Hold,"occurrence"):
            validate(self.raw,[reference(entry)],VALUES)

    def test_v2_explicit_historical_reference_retains_exact_v1_semantics(self):
        old={"version":"0.1.0-alpha.998","source":"b"*40,"source_sha256":"c"*64,"index":2}
        self.manifest["references"]=[old];self.raw=canonical(self.manifest)
        entry=self.authored()
        compact,receipt=validate(self.raw,[old,reference(entry)],VALUES,authored_proof=self.proof(entry))
        self.assertEqual(compact,COMPACT_VALUES);self.assertEqual(len(receipt["authored_occurrences"]),1)
        with self.assertRaisesRegex(Hold,"not the exact verified public entry"):
            validate(self.raw,[{**old,"source":"d"*40},reference(entry)],VALUES,authored_proof=self.proof(entry))

    def test_complete_claims_and_total_500_gate_still_apply_to_authored_receipts(self):
        entry=self.authored()
        broken=copy.deepcopy(self.manifest);broken["claims"][0]["source"]["es"]+=" missing"
        # Commit the broken manifest so source proof is still independently valid.
        self.raw=canonical(broken);self.write(self.path,self.raw);head=self.commit()
        changed=PublicHistoryEntry(entry.version,head,self.base,entry.markdown)
        with self.assertRaisesRegex(Hold,"complete original"):
            self.admission(changed)
        # Actual full cumulative path: two old explicit source bullets plus
        # the new authored one; the old compact notes are fixture-only.
        self.raw=canonical(self.manifest);self.write(self.path,self.raw);head=self.commit()
        entry=PublicHistoryEntry(entry.version,head,self.base,entry.markdown)
        predecessors=[];packs={lang:{"schema":1,"locale":lang,"notes":{}} for lang in LOCALES-{"en-US"}}
        old_values=[]
        for n in (997,998):
            vector={l:"• "+(f"Verified older change {n}. "*12).strip() for l in LOCALES}
            blocks=["Test release.","Fixes",vector["en-US"]];version=f"0.1.0-alpha.{n}"
            old=PublicHistoryEntry(version,format(n,"040x"),"0"*40,notes(version,blocks));predecessors.append(old)
            for lang in packs:packs[lang]["notes"][version]={"title":version+" — public prerelease","blocks":["Test release.","Fixes",vector[lang]],"source_sha256":a.localized.fingerprint(version+" — public prerelease",blocks)}
            old_values.append((vector,reference(old,blocks=blocks),n))
        for lang in packs:packs[lang]["notes"][VERSION]={"title":VERSION+" — public prerelease","blocks":["Test release.","Fixes",VALUES[lang]],"source_sha256":reference(entry)["source_sha256"]}
        all_entries=[*predecessors,entry];raw="\n".join(x.markdown for x in all_entries).encode()
        def loader(refs,values):
            if values==VALUES:return validate(self.raw,refs,values,authored_proof=self.proof(entry))
            vector,ref,n=next(x for x in old_values if x[0]==values)
            manifest={"schema":1,"scope":SCOPE,"original_sha256":original_hashes(vector),"references":[ref],"claims":[{"id":"older-change","source":vector,"compact":{l:f"• Verified older change {n}." for l in LOCALES}}]}
            return validate(canonical(manifest),refs,values)
        params=dict(scope_loader=lambda entry:None,localized=a.localized,regions=a.LOCALES,
                    maintenance=a.MAINTENANCE_BLOCKS,channel_maintenance=a.PLAY_CHANNEL_MAINTENANCE)
        candidate={"build":999,"version":VERSION};prior={"build":996,"source":"0"*40}
        with self.assertRaisesRegex(Hold,"exceed 500"):
            render(raw,packs,candidate,prior,all_entries,**params)
        compact,receipt,kind=render(raw,packs,candidate,prior,all_entries,compact_loader=loader,**params)
        self.assertEqual(kind,"source-bound-cumulative-compact-complete");self.assertEqual(len(receipt["selected"]),3)
        self.assertTrue(all(len(n["text"])<=500 for n in compact));self.assertEqual(len(receipt["compact"][-1]["authored_occurrences"]),1)
        # Even valid full compact group claims cannot exceed the cap.
        def too_long(refs,values):
            if values==VALUES:return loader(refs,values)
            vector,ref,n=next(x for x in old_values if x[0]==values)
            manifest={"schema":1,"scope":SCOPE,"original_sha256":original_hashes(vector),"references":[ref],"claims":[{"id":"older-change","source":vector,"compact":{l:vector[l][:-len(" Verified older change 000.")] for l in LOCALES}}]}
            return validate(canonical(manifest),refs,values)
        with self.assertRaisesRegex(Hold,"exceed 500"):
            render(raw,packs,candidate,prior,all_entries,compact_loader=too_long,**params)

if __name__=="__main__":
    unittest.main()
