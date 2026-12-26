# SPDX-License-Identifier: Apache-2.0
from pathlib import Path
import copy
import json
import os
import tempfile
import unittest
from unittest.mock import patch
import subprocess

import admission as a
import ledger as l
from publisher import Hold, sha, canonical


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

    def test_actual_conditional_289_archive_five_locale_limit(self):
        source=json.loads((a.ROOT/"release-notes/conditional-aggregate-locale-draft.json").read_text())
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
        notes,selection,omitted=a.play_notes(text,packs,version)
        self.assertEqual(len(notes),5)
        self.assertFalse(selection)  # Exact source-bound compact pack selected.
        self.assertEqual(len(omitted), 7)
        self.assertTrue(all(0<len(row["text"])<=500 for row in notes))


class PolicyLedgerTests(unittest.TestCase):
    def fixture(self,build=289,phase="intent"):
        row={"schema":1,"phase":phase,"package":"org.ocfproject.ocf","track":"alpha","build":build,
             "source":"a"*40,"release_run_id":15,"workflow_run_id":16,"candidate_sha256":"b"*64,
             "preflight_sha256":"c"*64}
        if phase=="done":
            row.update(signed_sha256="d"*64,provider_receipt_sha256="e"*64,commit_accepted=True)
        return row

    def test_checked_in_policy_disabled(self):
        with self.assertRaisesRegex(Hold,"unadmitted"):
            a.policy(actual=False)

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
        with self.assertRaisesRegex(Hold,"unresolved"):
            l.validate_history({(289,"intent"):self.fixture()},290)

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
        self.assertNotIn("key_password",text.lower())
        self.assertLess(text.index("make-intent"),text.index("sign.sh"))
        self.assertLess(text.index("verify_signed.sh"),text.index("publisher.py deliver"))
        self.assertLess(text.index("publisher.py deliver"),text.index("make-done"))
        self.assertEqual(text.count("publisher.py deliver"),1)
        self.assertNotIn("google-github-actions/auth",text.split("  reserve:",1)[1].split("  delivery:",1)[0])


if __name__ == "__main__":
    unittest.main()
