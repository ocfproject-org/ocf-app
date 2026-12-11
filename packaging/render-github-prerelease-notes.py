#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Render reviewed OCF App notes from an exact ancestor-to-candidate range."""
import argparse
from pathlib import Path
import re
import subprocess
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


def render(repo, previous, source, version, *, bundled=False, private=False):
    """Read only committed fragments, never commit subjects, issues or logs."""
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
        lines.extend(["No user-facing changes were listed for this range.", ""])
    if bundled:
        sections = re.search(r"^## ", history, re.MULTILINE)
        if sections is None:
            raise ValueError("bundled history must contain existing release headings")
        intro, existing = history[:sections.start()], history[sections.start():]
        return intro.rstrip() + "\n\n" + "\n".join(lines) + "\n" + existing
    else:
        lines.extend([f"Source: {source}", f"Previous release source: {previous}", ""])
    return "\n".join(lines)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--repo", type=Path, default=Path.cwd(), help="root of the app checkout")
    cli.add_argument("--previous", required=True)
    cli.add_argument("--source", required=True)
    cli.add_argument("--version", required=True)
    cli.add_argument("--bundled", action="store_true", help="render offline in-app changelog with existing history")
    cli.add_argument("--private", action="store_true", help="label a bundled LAN preview accurately")
    args = cli.parse_args()
    if args.private and not args.bundled:
        cli.error("--private requires --bundled")
    try:
        notes = render(args.repo, args.previous, args.source, args.version, bundled=args.bundled, private=args.private)
    except (ValueError, OSError) as exc:
        cli.error(str(exc))
    print(notes, end="")


if __name__ == "__main__":
    main()
