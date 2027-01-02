# SPDX-License-Identifier: Apache-2.0
"""Bounded app-only snapshot, independent of public/store release history."""
from dataclasses import replace
import hashlib
from importlib import import_module
import json
from pathlib import Path
import random
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from bundled_history_snapshot import freeze_bundled_changelog, replay_bundled_changelog
from desktop_promotion import ownership_marker
from inapp_history import (build_window, LATEST_PUBLISHED_VERSIONS,
                           POLICY_BYTES, POLICY_PATH, WINDOW_MARKER, window_for_source)
from public_release_history import newest_public_history, older_public_history
from release_order import Snapshot, complete_bundled_history, frozen_chapters
from release_plan_receipt import LINE, PREFIX, frozen_plan
notes = import_module("check-localized-release-notes")
reserve = import_module("reserve_release_plan")
localized_window = import_module("stage-localized-release-notes").localized_window

VERSION = lambda n: f"0.1.0-alpha.{n}"
TAG = lambda n: "v" + VERSION(n)
SHA = lambda n: f"{n:040x}"
MAXIMUM = 2000


def chapter(n, suffix="public prerelease"):
    return f"## {VERSION(n)} — {suffix}\n\nTest release.\n\nFixes\n\n- Corrected {n}.\n"


def public(n):
    return (f"# OCF App {VERSION(n)}\n\nTest release.\n\n## Fixes\n\n- Corrected {n}.\n"
            f"\nSource: {SHA(n)}\nPrevious release source: {SHA(0)}\n")


def published(n):
    text = public(n)
    marker = (f"{PREFIX} {TAG(n)} {SHA(n)} {SHA(0)} "
              f"{hashlib.sha256(text.encode()).hexdigest()} {'1' * 64} -->")
    return {"id": n, "tag_name": TAG(n), "draft": False, "prerelease": True,
            "published_at": "2027-01-02T01:00:00Z", "body": text + "\n" +
            ownership_marker(SHA(n)) + "\n" + marker + "\n"}


def render(*tracked):
    return "# Changelog\n\n" + chapter(MAXIMUM) + "\n## Unreleased\n\n- Pending.\n\n" + "\n".join(tracked)


def state(rows, windowed=True):
    number = [int(r["tag_name"].rsplit(".", 1)[1]) for r in rows]
    tags = {TAG(n): SHA(n) for n in [*number, MAXIMUM]}
    parents = [SHA(n) for n in sorted([*number, MAXIMUM], reverse=True)]
    return Snapshot(SHA(MAXIMUM), TAG(MAXIMUM), tags,
                    {r["tag_name"]: r for r in rows}, parents, windowed)


class InAppWindowTests(unittest.TestCase):
    def test_latest_one_hundred_at_all_boundaries_including_beyond_audit_cap(self):
        for count in (0, 98, 99, 100, 101, 201, 1001, 1500):
            with self.subTest(count=count):
                rows = [published(n) for n in range(1, count+1)]
                random.Random(42).shuffle(rows)
                s = state(rows)
                window = complete_bundled_history(s, render())
                chosen = [VERSION(MAXIMUM), *[VERSION(n) for n in
                          range(count, max(0, count-99), -1)]]
                self.assertEqual(list(notes.parse_release_notes(window)), chosen)
                self.assertEqual(len(chosen), min(count+1, LATEST_PUBLISHED_VERSIONS))
                self.assertEqual(window.count(WINDOW_MARKER), 1)
                self.assertIn(chapter(MAXIMUM).rstrip(), window)
                self.assertEqual(len(s.older_public()), min(count, 99))
                if count > 1000:
                    with self.assertRaisesRegex(ValueError, "oversized"):
                        older_public_history(VERSION(MAXIMUM), rows, s.tags, s.parents)

    def test_old_body_budget_not_accumulated_but_retained_budget_and_per_body_still_checked(self):
        rows = [published(n) for n in range(1, 151)]
        s=state(rows)
        retained = s.older_public()
        kept_bytes = sum(len(e.markdown.encode()) for e in retained)
        with patch("public_release_history.MAX_BUNDLED_BYTES", kept_bytes):
            self.assertEqual(s.older_public(), retained)
            with self.assertRaisesRegex(ValueError, "byte budget"):
                older_public_history(VERSION(MAXIMUM), rows, s.tags, s.parents)
        with patch("public_release_history.MAX_BUNDLED_BYTES", kept_bytes - 1):
            with self.assertRaisesRegex(ValueError, "retained.*byte budget"):
                s.older_public()
        rows[0]["body"] += "x" * (1024*1024)
        with self.assertRaisesRegex(ValueError, "Not a published"):
            newest_public_history(VERSION(MAXIMUM), rows, s.tags, s.parents)

    def test_old_malformed_duplicate_and_late_published_order_are_not_overlooked(self):
        rows = [published(n) for n in range(1, 202)]
        s=state(rows)
        original=s.older_public()
        self.assertEqual(original[0].version, VERSION(201))
        # The oldest release is not retained but its receipt still must verify.
        altered=dict(rows[0], body=rows[0]["body"].replace("Corrected", "Tampered"))
        with self.assertRaisesRegex(ValueError, "SHA-256"):
            newest_public_history(VERSION(MAXIMUM), [altered, *rows[1:]], s.tags, s.parents)
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            newest_public_history(VERSION(MAXIMUM), [*rows, rows[0]], s.tags, s.parents)
        # Publish timestamp/order does not reorder versions. A reserved gap is
        # not a chapter until its exact public receipt is present.
        late=dict(rows[99], published_at="2027-05-02T01:00:00Z")
        self.assertEqual(newest_public_history(VERSION(MAXIMUM), [*rows[:99], *rows[100:], late], s.tags, s.parents), original)
        draft=dict(rows[-1], draft=True, published_at=None)
        after=state([*rows[:-1],draft])
        self.assertEqual(after.older_public()[0].version,VERSION(200))
        self.assertNotIn(VERSION(201), notes.parse_release_notes(complete_bundled_history(after,render())))

    def test_legacy_public_fill_and_private_exclusion_preserve_exact_content(self):
        rows=[published(n) for n in range(1, 99)]
        s=state(rows)
        tracked=render(chapter(100,"private preview"), chapter(99,"public prerelease · 2026-12-10"), chapter(20))
        expected=complete_bundled_history(s,tracked)
        source=notes.parse_release_notes(expected)
        self.assertEqual(len(source),100)
        self.assertEqual(list(source)[:3], [VERSION(MAXIMUM), VERSION(99),VERSION(98)])
        self.assertNotIn(VERSION(100),source)
        self.assertIn(chapter(99,"public prerelease · 2026-12-10").rstrip(),expected)
        self.assertIn("## Unreleased\n\n- Pending.",expected)
        with self.assertRaisesRegex(ValueError,"Duplicate"):
            build_window(render(chapter(99),chapter(99)),VERSION(MAXIMUM),s.older_public())
        with self.assertRaisesRegex(ValueError,"conflicts"):
            build_window(render(chapter(20,"private preview")),VERSION(MAXIMUM),s.older_public())
        with self.assertRaisesRegex(ValueError,"differs"):
            build_window(render(chapter(20).replace("Corrected","Changed")),VERSION(MAXIMUM),s.older_public())

    def test_normal_freeze_reservation_and_publication_verify_exact_window_no_write_on_replay(self):
        s=state([published(i) for i in range(1,202)])
        source=render()
        plain=public(MAXIMUM).encode()
        records={}
        def create(tag, body):
            self.assertNotIn(tag,records)
            records[tag]={"id":456,"tag_name":tag,"prerelease":True,"draft":True,"body":body}
            return records[tag]
        def find(tag): return [records[tag]] if tag in records else []
        rendered=lambda _: (plain, source.encode())
        outputs=[]
        got=reserve.reserve(s.source,s.tag,lambda:SHA(0),rendered,find,create,
              add_history=lambda raw:complete_bundled_history(s,raw.decode()).encode(),receive_bundled=outputs.append)
        body=records[s.tag]["body"]
        snap=replay_bundled_changelog(body,got[1])
        self.assertEqual(snap,outputs[0])
        self.assertEqual(len(notes.parse_release_notes(snap.decode())),100)
        with patch.object(import_module("render-github-prerelease-notes"),"render",return_value=source):
            self.assertEqual(frozen_chapters(s,records[s.tag]),([],[]))
            unfrozen=complete_bundled_history(s,source).replace("- Corrected 201.","- Changed.")
            for altered in (unfrozen, complete_bundled_history(s,source).replace(WINDOW_MARKER,""),
                            complete_bundled_history(s,source)+"\n"+chapter(1)):
                raw=altered.encode()
                _, mark=frozen_plan(s.tag,s.source,None,lambda:SHA(0),lambda _:(plain,raw))
                altered_row=dict(records[s.tag],body="\n".join([plain.decode(),ownership_marker(s.source),mark,freeze_bundled_changelog(raw,mark)]))
                with self.assertRaisesRegex(ValueError,"exact in-app history window"):
                    frozen_chapters(s,altered_row)
        # Existing reservation replay never consults/rebuilds the window.
        replay=reserve.reserve(s.source,s.tag,lambda:self.fail("baseline moved"),rendered,find,
              lambda *_:self.fail("release rewritten"),add_history=lambda _:self.fail("history rebuilt"))
        self.assertEqual(got,replay)
        self.assertEqual(body,records[s.tag]["body"])

    def test_unwindowed_old_frozen_replay_still_requires_full_old_history(self):
        rows=[published(i) for i in range(1,202)]
        old=state(rows,windowed=False)
        full=complete_bundled_history(old,render()).encode()
        self.assertEqual(len(notes.parse_release_notes(full.decode())),202)
        _, mark=frozen_plan(old.tag,old.source,None,lambda:SHA(0),lambda _:(public(MAXIMUM).encode(),full))
        row={"body":"\n".join([public(MAXIMUM),ownership_marker(old.source),mark,freeze_bundled_changelog(full,mark)])}
        self.assertEqual(frozen_chapters(old,row),([],[]))
        self.assertEqual(replay_bundled_changelog(row["body"],mark),full)

    def test_late_publication_inside_window_requires_new_evidence_but_older_does_not(self):
        rows=[published(i) for i in range(2,202) if i != 190]
        original=state(rows)
        source=render()
        raw=complete_bundled_history(original,source).encode()
        _,mark=frozen_plan(original.tag,original.source,None,lambda:SHA(0),
                          lambda _:(public(MAXIMUM).encode(),raw))
        row={"body":"\n".join([public(MAXIMUM),ownership_marker(original.source),mark,
                               freeze_bundled_changelog(raw,mark)])}
        with patch.object(import_module("render-github-prerelease-notes"),"render",return_value=source):
            self.assertEqual(frozen_chapters(state([*rows,published(1)]),row),([],[]))
            with self.assertRaisesRegex(ValueError,"exact in-app history window"):
                frozen_chapters(state([*rows,published(190)]),row)

    def test_normal_reserve_cli_wires_windowed_source_with_no_extra_release_mutation(self):
        import contextlib
        import io
        import os
        s=state([published(i) for i in range(1,202)])
        source=render()
        public_text=public(MAXIMUM)
        expected=complete_bundled_history(s,source).encode()
        captured=[]
        env={"GITHUB_ACTIONS":"true","GITHUB_REPOSITORY":"ocfproject-org/ocf-app",
             "GITHUB_REF":"refs/heads/main","GITHUB_EVENT_NAME":"push",
             "GITHUB_SHA":s.source,"GITHUB_RUN_ATTEMPT":"1"}
        def gh(*args):
            if args[:3] == ("api","--method","POST"):
                body=next(x.removeprefix("body=") for x in args if x.startswith("body="))
                captured.append(body)
                return json.dumps({"id":999,"tag_name":s.tag,"prerelease":True,"draft":True,"body":body})
            self.assertEqual(args[:1],("api",))
            return json.dumps({"object":{"type":"commit","sha":s.source}})
        def fake_render(_root,_old,_source,_version,*,bundled=False):
            return source if bundled else public_text
        with TemporaryDirectory() as tmp:
            output=Path(tmp)/"bundle.md"
            argv=["reserve_release_plan.py","--source",s.source,"--version",s.tag[1:],
                  "--previous",SHA(0),"--github-outputs","--bundled-output",str(output)]
            with patch.dict(os.environ,env,clear=True), patch.object(sys,"argv",argv), \
                 patch.object(reserve,"wait_before_freeze",return_value=s), \
                 patch.object(reserve,"gh",side_effect=gh), \
                 patch.object(reserve.notes,"render",side_effect=fake_render), \
                 patch.object(reserve.planner,"published_baseline",return_value=SHA(0)), \
                 patch.object(reserve.subprocess,"run"), contextlib.redirect_stdout(io.StringIO()):
                reserve.main()
            self.assertEqual(output.read_bytes(),expected)
        self.assertEqual(len(captured),1)  # synthetic POST only
        mark=next(line for line in captured[0].splitlines() if line.startswith(PREFIX))
        self.assertEqual(replay_bundled_changelog(captured[0],mark),expected)
        self.assertTrue(captured[0].startswith(public_text.rstrip()))
        self.assertEqual(len(notes.parse_release_notes(expected.decode())),100)

    def test_append_only_repository_history_remains_full_after_bounded_snapshot(self):
        sync=import_module("sync-repository-changelog")
        validator=import_module("validate-repository-changelog-candidate")
        rows=[published(i) for i in range(1,202)]
        old="# Changelog\n\n## Unreleased\n\n- Pending.\n\n"+"\n".join(chapter(i) for i in range(201,0,-1))
        s=state(rows)
        raw=complete_bundled_history(s,render(*(chapter(i) for i in range(201,0,-1)))).encode()
        _,mark=frozen_plan(s.tag,s.source,None,lambda:SHA(0),lambda _:(public(MAXIMUM).encode(),raw))
        current=published(MAXIMUM)
        current["body"]="\n".join([public(MAXIMUM),ownership_marker(s.source),mark,freeze_bundled_changelog(raw,mark)])
        result,newest,_,_,count=sync.reconcile(old,[*rows,current],s.tags,s.parents)
        self.assertEqual((newest,count),(MAXIMUM,1))
        self.assertEqual(len(sync.sections(result)[2]),202)
        validator.validate_chapters(old,result,raw.decode(),s.tag,1)
        self.assertEqual(len(notes.parse_release_notes(raw.decode())),100)

    def test_policy_is_selected_by_exact_source_and_localized_disposable_packs_are_bounded(self):
        def reader(*args):
            if args[1]=="old": return ""
            if args[0]=="ls-tree":
                raw=POLICY_BYTES.encode()
                oid=hashlib.sha1(f"blob {len(raw)}\0".encode()+raw).hexdigest()
                return f"100644 blob {oid}\t{POLICY_PATH}"
            raise AssertionError("unexpected source policy read")
        self.assertFalse(window_for_source(reader,"old"))
        self.assertTrue(window_for_source(reader,"new"))
        with self.assertRaisesRegex(ValueError,"mode"):
            window_for_source(lambda *_:"120000 blob a\t"+POLICY_PATH,"new")
        with self.assertRaisesRegex(ValueError,"Unsupported"):
            window_for_source(lambda *_:"100644 blob "+"a"*40+"\t"+POLICY_PATH,"new")
        with TemporaryDirectory() as tmp:
            policy=Path(tmp)/POLICY_PATH
            policy.parent.mkdir()
            policy.write_text(POLICY_BYTES)
            s=state([published(i) for i in range(1,5)])
            markdown=complete_bundled_history(s,render())
            source=notes.parse_release_notes(markdown)
            generated={}
            for locale in notes.SUPPORTED:
                payload={"schema":1,"locale":locale,"notes":{
                    k:{"title":v["title"],"blocks":v["blocks"],"source_sha256":notes.fingerprint(v["title"],v["blocks"])}
                    for k,v in source.items()}}
                payload["notes"][VERSION(999)]={"title":"not displayed"}
                generated[locale]=json.dumps(payload).encode()
            old=generated.copy()
            trimmed=localized_window(markdown,generated,Path(tmp))
            self.assertEqual(old,generated)
            for locale, data in trimmed.items():
                self.assertEqual(list(json.loads(data)["notes"]),list(source))
            self.assertEqual(localized_window(markdown.replace(WINDOW_MARKER,""),generated,Path(tmp)),generated)
            policy.unlink()
            with self.assertRaisesRegex(ValueError,"Unbound"):
                localized_window(markdown,generated,Path(tmp))


if __name__ == "__main__":
    unittest.main()
