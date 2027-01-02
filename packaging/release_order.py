#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Order ordinary main release freezes without cancelling queued workflows.

The immutable tag reservation orders publication: every newer first freeze
waits for older reserved, not-yet-public original runs to settle, and a late
older run that has not frozen cannot create a draft after a newer reservation.
An earlier owned draft can finish its independent desktop build; a retry
cannot newly publish an older chapter after a newer tag reserves order.
"""
from __future__ import annotations

import argparse
from dataclasses import dataclass
from importlib import import_module
import json
import os
import re
import subprocess
import sys
import time

from bundled_history_snapshot import replay_bundled_changelog
from desktop_promotion import REPO, ownership_marker, tag_for_main_push
from public_release_history import insert_public_history, newest_public_history, older_public_history, verified_entry
from inapp_history import build_window, window_for_source
from release_plan_receipt import LINE, PREFIX, TAG

localized = import_module("check-localized-release-notes")
SHA = re.compile(r"[0-9a-f]{40}\Z")
ALPHA = re.compile(TAG + r"\Z")
WORKFLOW = ".github/workflows/app-release-candidates.yml"
REPO_ID = 1481042039
ACTIVE = {"queued", "in_progress", "requested", "waiting", "pending"}
TERMINAL = {"success", "failure", "cancelled", "timed_out", "skipped", "neutral",
            "action_required", "stale", "startup_failure"}
WAIT_SECONDS = 35 * 60
POLL_SECONDS = 15


class Pending(ValueError):
    """Actual metadata is moving or an earlier first publication may complete."""


def require(condition, message):
    if not condition:
        raise ValueError(message)


def git(*args):
    return subprocess.check_output(["git", "--no-replace-objects", *args],
                                   text=True, stderr=subprocess.DEVNULL).strip()


def gh(path, *, paginate=False):
    # Keep metadata GET-only. The ordinary runner's installed CLI supports
    # --paginate and --jq; compact JSON is emitted once per page.
    cmd = ["gh", "api", "-H", "Cache-Control: no-cache, no-store", "-H", "Pragma: no-cache"]
    if paginate:
        cmd += ["--paginate", "--jq", "."]
    raw = subprocess.check_output([*cmd, f"repos/{REPO}/{path}"],
                                  text=True, stderr=subprocess.DEVNULL)
    if not paginate:
        return json.loads(raw)
    pages = [json.loads(line) for line in raw.splitlines() if line.strip()]
    require(bool(pages), "Missing paginated release-order metadata")
    return pages


def alpha(tag):
    require(isinstance(tag, str) and ALPHA.fullmatch(tag), "Invalid ordinary alpha tag")
    return int(tag.rsplit(".", 1)[1])


def tag_rows(pages, wire):
    observed = {}
    for page in pages:
        require(isinstance(page, list), "Invalid tag inventory page")
        for row in page:
            ref, obj = row["ref"], row["object"]
            require(isinstance(ref, str) and ref.startswith("refs/tags/"),
                    "Unexpected release tag ref")
            name = ref.removeprefix("refs/tags/")
            if not ALPHA.fullmatch(name):
                continue
            require(name not in observed and obj.get("type") == "commit"
                    and SHA.fullmatch(obj.get("sha", "")),
                    "Duplicate or non-lightweight ordinary release tag")
            observed[name] = obj["sha"]
    actual = {}
    for line in wire.splitlines():
        sha, ref = line.split("\t")
        name = ref.removeprefix("refs/tags/")
        require(ref.startswith("refs/tags/") and ALPHA.fullmatch(name)
                and SHA.fullmatch(sha) and name not in actual,
                "Unexpected ordinary tag in Git transport")
        actual[name] = sha
    if actual != observed:
        raise Pending("Actual Git and API release tag inventories differ; wait")
    return observed


def release_rows(pages, tags):
    observed = {}
    for page in pages:
        require(isinstance(page, list), "Invalid public release inventory page")
        for row in page:
            tag = row.get("tag_name")
            if not isinstance(tag, str) or not ALPHA.fullmatch(tag):
                continue
            if tag in observed:
                raise Pending("Ordinary release list moved during pagination")
            if tag not in tags:
                # A concurrent tag or draft may appear between these GETs.
                raise Pending("Release inventory advanced beyond tag inventory")
            require(type(row.get("draft")) is bool and type(row.get("id")) is int
                    and row["id"] > 0 and row.get("prerelease") is True
                    and (row["draft"] or bool(row.get("published_at"))),
                    "Invalid ordinary release lifecycle")
            observed[tag] = row
    return observed


def main_chain():
    head = gh("git/ref/heads/main")["object"]
    require(head.get("type") == "commit" and SHA.fullmatch(head.get("sha", "")),
            "Invalid actual main head")
    # Isolated Actions checkout only; no tags/resources are pushed or moved.
    git("fetch", "--no-tags", "origin", head["sha"])
    require(git("rev-parse", "FETCH_HEAD") == head["sha"], "Unexpected main fetch result")
    chain = git("rev-list", "--first-parent", head["sha"]).splitlines()
    if gh("git/ref/heads/main")["object"] != head:
        raise Pending("Current main changed during release-order observation")
    return chain


@dataclass
class Snapshot:
    source: str
    tag: str
    tags: dict
    releases: dict
    parents: list
    inapp_window: bool = False

    def __post_init__(self):
        require(self.tags.get(self.tag) == self.source and self.source in self.parents,
                "Candidate is not the exact reserved first-parent main tag")
        positions = {source: i for i, source in enumerate(self.parents)}
        pos = positions[self.source]
        self.lower = {}
        self.higher = {}
        for tag, source in self.tags.items():
            require(source in positions, "Ordinary release tag is outside first-parent main")
            if tag == self.tag:
                continue
            require(source != self.source, "Duplicate ordinary tag source")
            if alpha(tag) < alpha(self.tag):
                require(positions[source] > pos, "Older release tag is not an ancestor")
                self.lower[tag] = source
            else:
                require(positions[source] < pos, "Newer release tag is not a descendant")
                self.higher[tag] = source

    @property
    def public(self):
        row = self.releases.get(self.tag)
        return bool(row and row["draft"] is False)

    def older_public(self):
        # Full audit stays unchanged for legacy snapshots. New app bundles
        # verify all owned receipts but retain at most 99 earlier chapters.
        collect = newest_public_history if self.inapp_window else older_public_history
        return collect(self.tag[1:], self.releases.values(), self.tags,
                       self.parents[self.parents.index(self.source):])


def snapshot(source, tag):
    require(SHA.fullmatch(source) and ALPHA.fullmatch(tag), "Invalid release ordering identity")
    require(git("remote", "get-url", "origin") in
            (f"https://github.com/{REPO}", f"https://github.com/{REPO}.git"),
            "Noncanonical release-order remote")
    parents = main_chain()
    tags = tag_rows(gh("git/matching-refs/tags/v0.1.0-alpha.?per_page=100", paginate=True),
                    git("ls-remote", "--refs", "origin", "refs/tags/v0.1.0-alpha.*"))
    releases = release_rows(gh("releases?per_page=100", paginate=True), tags)
    if gh("git/ref/heads/main")["object"].get("sha") != parents[0]:
        raise Pending("Current main moved during tag and release inventory")
    return Snapshot(source, tag, tags, releases, parents, window_for_source(git, source))


def original_run(source):
    query = f"actions/workflows/app-release-candidates.yml/runs?head_sha={source}&branch=main&event=push&per_page=100"
    pages = gh(query, paginate=True)
    totals = set()
    runs = {}
    for page in pages:
        total = page.get("total_count")
        require(type(total) is int and total >= 0, "Invalid original-run inventory")
        totals.add(total)
        for row in page["workflow_runs"]:
            run = row.get("id")
            require(type(run) is int and run > 0 and run not in runs
                    and row.get("path", "").split("@")[0] == WORKFLOW
                    and row.get("head_sha") == source and row.get("head_branch") == "main"
                    and row.get("event") == "push"
                    and row.get("repository", {}).get("id") == REPO_ID
                    and row.get("head_repository", {}).get("id") == REPO_ID
                    and type(row.get("run_attempt")) is int and row["run_attempt"] >= 1,
                    "Unexpected or duplicate older original release run")
            runs[run] = row
    if totals != {len(runs)} or not runs:
        raise Pending("Exact older reserved release run is not yet observable")
    require(len(runs) == 1, "Ambiguous older original release run")
    return next(iter(runs.values()))


def older_publication_settled(state):
    """The lower tag was reserved before the newer freeze's ordering decision."""
    for tag, source in state.lower.items():
        row = state.releases.get(tag)
        if row and not row["draft"]:
            continue
        run = original_run(source)
        status, conclusion = run.get("status"), run.get("conclusion")
        if status in ACTIVE and conclusion is None:
            return False
        require(status == "completed" and conclusion in TERMINAL,
                "Unexpected older original release lifecycle")
        # A successful ordinary tagged run must have published. Never interpret
        # an API delay as a gap. Failed/cancelled runs may already have published
        # desktop before some other job failed; inspect the actual publisher job.
        if conclusion == "success":
            return False
        # Every actual attempt can have published, even if a targeted retry
        # did not include the publisher job. A failed last attempt cannot
        # erase the publication receipt from its successful earlier attempt.
        require(run["run_attempt"] <= 20, "Older release attempt history requires independent audit")
        for attempt in range(1, run["run_attempt"] + 1):
            jobs = gh(f"actions/runs/{run['id']}/attempts/{attempt}/jobs?per_page=100",
                      paginate=True)
            counts = {page["total_count"] for page in jobs}
            rows = [job for page in jobs for job in page["jobs"]]
            if counts != {len(rows)} or len({job["id"] for job in rows}) != len(rows):
                raise Pending("Older release job inventory moved during pagination")
            publishers = [job for job in rows
                          if job.get("name") == "Publish only verified desktop installers from main"]
            require(len(publishers) <= 1, "Ambiguous older desktop publication job")
            if publishers and publishers[0].get("conclusion") == "success":
                return False
        if row is not None:
            # Cross-check current draft by immutable release ID; if it became
            # public the aggregate inventory must catch up before new freezing.
            direct = gh(f"releases/{row['id']}")
            require(direct.get("id") == row["id"] and direct.get("tag_name") == tag,
                    "Older reserved draft identity changed")
            if direct.get("draft") is False:
                return False
            require(direct.get("draft") is True, "Unknown older release draft state")
        # Terminal nonpublishing tagged history is a gap, never a guessed note.
    return True


def freeze_admission(state, attempt):
    own = state.releases.get(state.tag)
    if state.public:
        return True
    if state.higher and (own is None or attempt > 1):
        raise ValueError("A newer reserved main tag supersedes this unstarted or retried freeze")
    return older_publication_settled(state)


def wait_before_freeze(source, tag, attempt, *, monotonic=time.monotonic, sleep=time.sleep):
    deadline = monotonic() + WAIT_SECONDS
    while monotonic() < deadline:
        try:
            state = snapshot(source, tag)
            if freeze_admission(state, attempt) and monotonic() < deadline:
                return state
        except (Pending, subprocess.CalledProcessError):
            pass
        # The freeze caller redirects stdout into GitHub's key=value output file.
        print("Waiting for exact older release publication or terminal gap",
              file=sys.stderr, flush=True)
        remaining = deadline - monotonic()
        if remaining > 0:
            sleep(min(POLL_SECONDS, remaining))
    raise ValueError("Timed out awaiting earlier exact release publication")


def complete_bundled_history(state, rendered):
    """Normal initial freeze; the legacy path remains byte-exact."""
    history = state.older_public()
    if state.inapp_window:
        return build_window(rendered, state.tag[1:], history)
    complete = insert_public_history(rendered, state.tag[1:], history)
    verify_bundled_history(complete, history)
    return complete


def frozen_chapters(state, row):
    body = row.get("body")
    require(isinstance(body, str) and ownership_marker(state.source) in body.splitlines(),
            "Release history does not belong to exact source")
    markers = [line for line in body.splitlines() if line.startswith(PREFIX)]
    plan = LINE.fullmatch(markers[0]) if len(markers) == 1 else None
    require(plan is not None and plan.group(1, 2) == (state.tag, state.source),
            "Missing exact frozen release plan")
    changelog = replay_bundled_changelog(body, markers[0]).decode("utf-8")
    chapters = localized.parse_release_notes(changelog)
    require(state.tag[1:] in chapters, "Missing candidate frozen in-app chapter")
    if state.inapp_window:
        # Exact-source renderer supplies the tracked legacy public chapters;
        # rebuilding the bounded snapshot detects missing, extra, altered or
        # out-of-order chapters without requiring omitted historical bodies.
        from pathlib import Path
        render = import_module("render-github-prerelease-notes").render
        rendered = render(Path.cwd(), plan[3], state.source, state.tag[1:], bundled=True)
        expected = complete_bundled_history(state, rendered)
        require(changelog == expected, "Frozen release history differs from exact in-app history window")
        return [], []
    return history_discrepancies(changelog, state.older_public())


def history_discrepancies(changelog, entries):
    chapters = localized.parse_release_notes(changelog)
    missing = []
    changed = []
    for entry in entries:
        if entry.version not in chapters:
            missing.append(entry.version)
        elif chapters[entry.version] != localized.parse_release_notes(entry.markdown)[entry.version]:
            changed.append(entry.version)
    return missing, changed


def verify_bundled_history(changelog, entries):
    missing, changed = history_discrepancies(changelog, entries)
    require(not missing and not changed,
            "Frozen release history differs from older published chapters: "
            + ", ".join(missing + changed))


def verify_public_history(state, row):
    missing, changed = frozen_chapters(state, row)
    require(not missing and not changed,
            "Frozen release history differs from older published chapters: "
            + ", ".join(missing + changed))


def allow_first_publication(state, row, attempt):
    # Existing public asset append does not create a historical chapter and
    # must not be blocked by later releases.
    if row["draft"] is False:
        return
    require(row["draft"] is True, "Invalid first-publication lifecycle")
    observed = state.releases.get(state.tag)
    if observed is None:
        raise Pending("Frozen draft is not yet observable in aggregate inventory")
    require(observed["id"] == row["id"] and observed["draft"] is True
            and observed.get("body") == row.get("body"),
            "Frozen draft identity or body changed in exact release inventory")
    require(not any(tag in state.releases for tag in state.higher),
            "A newer exact release is already frozen; no late first publication")
    require(attempt == 1 or not state.higher,
            "A newer reserved release forbids a late older retry publication")
    if not older_publication_settled(state):
        raise Pending("Earlier exact publication still pending")
    verify_public_history(state, row)


def wait_first_publication(source, tag, row, attempt, *, monotonic=time.monotonic, sleep=time.sleep):
    # Bounded read-only reconciliation before the single existing publish
    # mutation. A real newer-release hold is never retried.
    deadline = monotonic() + 90
    while monotonic() < deadline:
        try:
            allow_first_publication(snapshot(source, tag), row, attempt)
            if monotonic() < deadline:
                return
        except (Pending, subprocess.CalledProcessError):
            pass
        remaining = deadline - monotonic()
        if remaining > 0:
            sleep(min(5, remaining))
    raise ValueError("Timed out verifying exact first publication ordering")


def latest_attempt(env=os.environ):
    value = env.get("GITHUB_RUN_ATTEMPT", "")
    require(bool(re.fullmatch(r"[1-9][0-9]*", value)), "Invalid original workflow attempt")
    return int(value)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source")
    cli.add_argument("version")
    cli.add_argument("release_id", type=int)
    args = cli.parse_args()
    try:
        tag = tag_for_main_push(os.environ, args.source, args.version,
                                {"type": "commit", "sha": args.source})
        state = snapshot(args.source, tag)
        row = state.releases[tag]
        require(row["id"] == args.release_id and row["draft"] is False
                and all(k in row for k in ("published_at", "body")),
                "Expected exact published release for final history check")
        # Exact current public receipt itself and every historical chapter.
        current = verified_entry(row, state.source)
        verify_public_history(state, row)
        plan = next(line for line in row["body"].splitlines() if line.startswith(PREFIX))
        verify_bundled_history(replay_bundled_changelog(row["body"], plan).decode("utf-8"), [current])
        print("Current exact public release contains the verified in-app history window"
              if state.inapp_window else
              "Current exact public release contains all prior verified published chapters")
    except (KeyError, OSError, TypeError, ValueError, subprocess.CalledProcessError) as exc:
        cli.error(str(exc))


if __name__ == "__main__":
    main()
