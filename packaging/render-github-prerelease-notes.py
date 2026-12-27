#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Render reviewed OCF App notes from an exact ancestor-to-candidate range."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import unicodedata


FRAGMENTS = "release-notes/fragments/"
GROUPS = {
    "feature": "New features",
    "fix": "Fixes",
    "locale": "Language updates",
    "install": "Installation and updates",
}
FILENAME = re.compile(r"(feature|fix|locale|install)-[a-z0-9]+(?:-[a-z0-9]+)*\.txt")
SHA = re.compile(r"[0-9a-f]{40}")
VERSION = re.compile(r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)-alpha\.[1-9][0-9]*")
LINK = re.compile(r"(?:\b[a-z][a-z0-9+.-]*://|\bwww\.)", re.IGNORECASE)
NEUTRAL = set("&<>[]\\*_~|@" + chr(96))


def git(repo, *args):
    return subprocess.run(
        ["git", "--no-replace-objects", "-C", str(repo), *args],
        check=True, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
    ).stdout


def read_line(data, *, github=True):
    value = data.decode("utf-8")
    value = value[:-1] if value.endswith("\n") else value
    if (not value or len(value) > 280 or value != value.strip()
            or any(unicodedata.category(c).startswith("C") for c in value)
            or any(mark in value for mark in "\u2028\u2029") or LINK.search(value)):
        raise ValueError("fragments must be one plain-text line, up to 280 characters, without links")
    if not github:
        # The in-app reader treats double asterisks as bold markup.
        if "**" in value:
            raise ValueError("fragments must not include inline emphasis")
        return value
    return "".join(f"&#{ord(c)};" if c in NEUTRAL else c for c in value)


def conventional_lines(repo, previous, source):
    helper = Path(__file__).resolve().parent / "conventional-notes" / "summaries.mjs"
    raw = subprocess.check_output(
        ["node", str(helper), str(repo), previous, source], text=True
    )
    entries = json.loads(raw)
    if not isinstance(entries, list) or len(entries) > 1000:
        raise ValueError("invalid commit-summary list")
    for entry in entries:
        if (not isinstance(entry, dict) or set(entry) != {"kind", "text", "commit"}
                or entry["kind"] not in ("fix", "feature")
                or not isinstance(entry["commit"], str)
                or not SHA.fullmatch(entry["commit"])
                or not isinstance(entry["text"], str)):
            raise ValueError("invalid conventional commit summary")
        yield entry["kind"], entry["commit"], entry["text"]


def reviewed_at(repo, source):
    """Activation is source-bound: historical tagged renderers stay unchanged."""
    import reviewed_release_fragments as review
    record = git(repo, "ls-tree", source, "--", review.REVIEW_PATH)
    if not record:
        return None
    if not record.startswith(b"100644 blob "):
        raise ValueError("Release review manifest must be an ordinary file")
    def read(relative):
        if not git(repo, "ls-tree", source, "--", relative).startswith(b"100644 blob "):
            raise ValueError("Missing or unsafe reviewed release fragment: " + relative)
        return git(repo, "cat-file", "blob", f"{source}:{relative}")
    return review.check_bytes(review.parse(read(review.REVIEW_PATH)), read)


def validate_review_change(repo, before, after):
    """Fail closed for an actual candidate; exact changelog reconciliation is exempt."""
    from importlib import import_module
    import reviewed_release_fragments as review
    current = reviewed_at(repo, after)
    if current is None:
        return False
    if import_module("sync-repository-changelog").is_reconciliation(
            lambda *args: git(repo, *args), before, after):
        return False
    prior = reviewed_at(repo, before) or {}
    raw = git(repo, "diff", "--no-ext-diff", "--no-renames", "--name-status", "-z",
              before, after, "--", FRAGMENTS)
    fields = raw[:-1].split(b"\0") if raw.endswith(b"\0") else []
    if raw and (not fields or len(fields) % 2):
        raise ValueError("Invalid reviewed fragment change list")
    review.validate_delta(prior, current,
        [(status.decode(), path.decode()) for status, path in zip(fields[::2], fields[1::2])])
    return True


def render(repo, previous, source, version, *, bundled=False, private=False):
    """Render reviewed fragments and optional filtered first-parent subjects."""
    if not all(SHA.fullmatch(sha) for sha in (previous, source)) or not VERSION.fullmatch(version):
        raise ValueError("use two full commit SHAs and the planned alpha version")
    try:
        for sha in (previous, source):
            if git(repo, "cat-file", "-t", sha) != b"commit\n":
                raise ValueError("release endpoints must be commits")
        git(repo, "merge-base", "--is-ancestor", previous, source)
        raw = git(repo, "diff", "--no-ext-diff", "--no-renames", "--name-status", "-z",
                  previous, source, "--", FRAGMENTS)
        fields = raw[:-1].split(b"\0") if raw.endswith(b"\0") else []
        if raw and (not fields or len(fields) % 2):
            raise ValueError("invalid fragment change list")
        grouped = {key: [] for key in GROUPS}
        for status, path_bytes in zip(fields[::2], fields[1::2]):
            path = path_bytes.decode("utf-8")
            name = path[len(FRAGMENTS):]
            match = FILENAME.fullmatch(name)
            if status != b"A" or not path.startswith(FRAGMENTS) or not match:
                raise ValueError("release fragments must be added once under a valid category filename")
            record = git(repo, "ls-tree", source, "--", path)
            if not record.startswith(b"100644 blob "):
                raise ValueError("release fragments must be ordinary non-executable files")
            data = git(repo, "cat-file", "blob", f"{source}:{path}")
            grouped[match[1]].append((name, read_line(data, github=not bundled)))
        reviewed = None
        # Only new candidate source activates the strict contract. Legacy
        # source objects still render byte-for-byte for frozen replay.
        if not private and git(repo, "ls-tree", source, "--", "release-notes/localized-fragments.json"):
            reviewed = reviewed_at(repo, source)
            commits = git(repo, "rev-list", "--first-parent", f"{previous}..{source}").decode().splitlines()
            for commit in reversed(commits):
                if not git(repo, "ls-tree", commit, "--", "release-notes/localized-fragments.json"):
                    continue
                parent = git(repo, "rev-parse", commit + "^1").decode().strip()
                validate_review_change(repo, parent, commit)
            if not any(grouped.values()):
                raise ValueError("No specific reviewed release notes for ordinary candidate")
        if not private and reviewed is None and os.environ.get("OCF_CONVENTIONAL_NOTES") == "1":
            for kind, commit, subject in conventional_lines(repo, previous, source):
                safe = read_line(subject.encode("utf-8"), github=not bundled)
                if not any(existing == safe for _, existing in grouped[kind]):
                    grouped[kind].append((f"zz-commit-{commit}", safe))
        if bundled:
            history = git(repo, "cat-file", "blob", f"{source}:CHANGELOG.md").decode("utf-8")
            if any(line.split(maxsplit=2)[:2] == ["##", version] for line in history.splitlines()):
                raise ValueError("planned version already appears in bundled history")
    except subprocess.CalledProcessError as exc:
        raise ValueError("commit history unavailable or previous release is not an ancestor") from exc
    if bundled:
        channel = "private preview" if private else "public prerelease"
        lines = [f"## {version} — {channel}", "", "Test release.", ""]
    else:
        lines = [f"# OCF App {version}", "", "Test release.", ""]
    if any(grouped.values()):
        for category, title in GROUPS.items():
            if grouped[category]:
                lines.extend([title if bundled else f"## {title}", ""])
                lines.extend(f"- {value}" for _, value in sorted(grouped[category]))
                lines.append("")
    else:
        # Use a normal section so installed update readers accept a
        # maintenance-only release. Historical replay uses the tagged source
        # renderer and retains that release's original frozen bytes.
        title = GROUPS["install"]
        lines.extend([title if bundled else f"## {title}", "",
                      "- Maintenance release. No user-facing app changes.", ""])
    if bundled:
        sections = re.search(r"^## ", history, re.MULTILINE)
        if sections is None:
            raise ValueError("bundled history must contain existing release headings")
        intro, existing = history[:sections.start()], history[sections.start():]
        return intro.rstrip() + "\n\n" + "\n".join(lines) + "\n" + existing
    else:
        lines.extend([f"Source: {source}", f"Previous release source: {previous}", ""])
    return "\n".join(lines)


def carry_private_history(current, previous, version, prior_version):
    """Keep unchanged, shipped versions absent from source history."""
    def version_key(value):
        if not VERSION.fullmatch(value):
            raise ValueError("invalid private preview history version")
        prefix, alpha = value.split("-alpha.")
        return (*map(int, prefix.split(".")), int(alpha))

    if version_key(prior_version) >= version_key(version):
        raise ValueError("the previous private preview must precede this build")
    pattern = re.compile(r"(?m)^(## ([0-9.]+-alpha\.[0-9]+)(?=\s|$).*)$")
    existing = [heading[1] for heading in pattern.findall(current)]
    additions = []
    seen = set()
    headings = list(re.finditer(r"(?m)^## .*$", previous))
    for index, heading in enumerate(headings):
        if not (match := pattern.fullmatch(heading[0])):
            continue
        number = match[2]
        if number in seen or version_key(number) > version_key(prior_version):
            raise ValueError("duplicate or future release in previous changelog")
        seen.add(number)
        if number in existing:
            continue
        end = headings[index + 1].start() if index + 1 < len(headings) else len(previous)
        block = previous[heading.start():end].strip()
        if re.search(r"(?m)^- \S", block):
            additions.append((number, block))
    if prior_version not in seen:
        raise ValueError("the previous private preview is missing from its changelog")
    for number, block in sorted(additions, key=lambda row: version_key(row[0]), reverse=True):
        older = next(
            (heading for heading in pattern.finditer(current)
             if version_key(heading[2]) < version_key(number)),
            None,
        )
        if older is None:
            current = current.rstrip() + "\n\n" + block + "\n"
        else:
            current = current[:older.start()] + block + "\n\n" + current[older.start():]
    return current


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--repo", type=Path, default=Path.cwd(), help="root of the app checkout")
    cli.add_argument("--previous", required=True)
    cli.add_argument("--source", required=True)
    cli.add_argument("--version", required=True)
    cli.add_argument("--bundled", action="store_true", help="render offline in-app changelog with existing history")
    cli.add_argument("--private", action="store_true", help="label a bundled LAN preview accurately")
    cli.add_argument("--prior-history", type=Path, help="CHANGELOG.md extracted from the previous verified private APK")
    cli.add_argument("--prior-version", help="version of that previous private APK")
    cli.add_argument("--output", type=Path, help="write exact UTF-8 bytes")
    args = cli.parse_args()
    if bool(args.prior_history) != bool(args.prior_version) or (args.prior_history and not args.private):
        cli.error("prior history and version must be supplied together for a private bundle")
    if args.private and not args.bundled:
        cli.error("--private requires --bundled")
    try:
        if args.bundled and not args.private and (
            os.getenv("OCF_BUNDLED_PLAN") or os.getenv("OCF_BUNDLED_SNAPSHOT")
            or os.getenv("OCF_REQUIRE_BUNDLED_SNAPSHOT") == "true"
        ):
            from bundled_history_snapshot import replay_bundled_changelog
            from release_plan_receipt import LINE

            plan = os.environ.get("OCF_BUNDLED_PLAN", "")
            receipt = LINE.fullmatch(plan)
            if not receipt or receipt.group(1, 2, 3) != (
                f"v{args.version}", args.source, args.previous,
            ):
                raise ValueError("Frozen changelog does not match requested release identity")
            notes = replay_bundled_changelog(os.environ.get("OCF_BUNDLED_SNAPSHOT", ""), plan).decode("utf-8")
        else:
            notes = render(args.repo, args.previous, args.source, args.version, bundled=args.bundled, private=args.private)
        if args.prior_history:
            with args.prior_history.open("rb") as handle:
                prior = handle.read(1024 * 1024 + 1)
            if len(prior) > 1024 * 1024:
                raise ValueError("previous changelog is too large")
            notes = carry_private_history(notes, prior.decode("utf-8"), args.version, args.prior_version)
    except (ValueError, OSError) as exc:
        cli.error(str(exc))
    if args.output:
        args.output.write_bytes(notes.encode("utf-8"))
    else:
        sys.stdout.buffer.write(notes.encode("utf-8"))


if __name__ == "__main__":
    main()
