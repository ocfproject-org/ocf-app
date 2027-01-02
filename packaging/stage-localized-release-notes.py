#!/usr/bin/env python3
"""Bind reviewed localized history to exact frozen build notes, without Git or network."""
import argparse
import hashlib
import json
from importlib import import_module
from pathlib import Path
import re
import stat
from zipfile import ZipFile, BadZipFile
from bundled_changelog import (LIMIT, verify_notes, POLICY_PATH, POLICY_BYTES,
                                LATEST_PUBLISHED_VERSIONS, WINDOW_MARKER, PUBLIC)

sync = import_module("sync-repository-changelog")
MAX_PACK = 8 * 1024 * 1024


def require(ok, message):
    if not ok:
        raise ValueError(message)


def regular_read(root, relative, limit):
    cursor = root
    for part in relative.split("/"):
        cursor = cursor / part
        require(not cursor.is_symlink(), "Refusing symlinked localized note: " + relative)
    require(cursor.is_file() and 0 < cursor.stat().st_size <= limit,
            "Missing, empty or oversized localized note: " + relative)
    return cursor.read_bytes()


def localized_window(markdown, packs, source_root):
    """Trim only disposable generated language assets for an exact window."""
    parser = sync.notes
    markers = markdown.splitlines().count(WINDOW_MARKER)
    if markers == 0:
        return packs  # old frozen package bytes stay exactly replayable
    if markers != 1:
        raise ValueError("Unbound in-app history window")
    try:
        require(regular_read(source_root, POLICY_PATH, 1024) == POLICY_BYTES.encode(),
                "Unbound in-app history window")
    except ValueError as exc:
        raise ValueError("Unbound in-app history window") from exc
    source = parser.parse_release_notes(markdown)
    if len(source) > LATEST_PUBLISHED_VERSIONS or any(not PUBLIC.match(v["title"]) for v in source.values()):
        raise ValueError("Invalid packaged in-app history window")
    result = {}
    for path, raw in packs.items():
        data = json.loads(raw, object_pairs_hook=parser._unique_object)
        data["notes"] = {v: data["notes"][v] for v in source}
        parser.validate(source, data, data["locale"])
        result[path] = (json.dumps(data, ensure_ascii=False, indent=2) + "\n").encode()
    return result


def expected_packs(source_root, frozen, version, notes_sha):
    """Compute the only admissible four package files from immutable inputs."""
    require(re.fullmatch(r"[0-9a-f]{64}", notes_sha) and
            hashlib.sha256(frozen).hexdigest() == notes_sha,
            "Frozen localized changelog SHA-256 mismatch")
    verify_notes(frozen, version)
    markdown = frozen.decode("utf-8")
    original = sync.notes.parse_release_notes(markdown)
    require(original[version]["title"] == version + " — public prerelease",
            "Ordinary localized notes require exact public prerelease identity")
    features = sync.load_feature_templates(source_root)
    generated = {path: sync.reconcile_pack(markdown, regular_read(source_root, path, MAX_PACK),
                                           locale, features)
                 for locale, path in sync.PACK_PATHS.items()}
    generated = localized_window(markdown, generated, source_root)
    require(all(0 < len(raw) <= MAX_PACK for raw in generated.values()),
            "Oversized materialized localized note")
    return generated


def materialize(root, version, notes_sha):
    """Validate every locale before writing any of them in a disposable archive."""
    require(root.is_dir() and not root.is_symlink() and not (root / ".git").exists(),
            "Use a disposable source archive, never a checkout")
    frozen = regular_read(root, "CHANGELOG.md", LIMIT)
    generated = expected_packs(root, frozen, version, notes_sha)
    for path, raw in generated.items():
        dest = root / path
        if dest.read_bytes() != raw:
            dest.write_bytes(raw)
    return generated


def verify_members(prefix, rows, read, expected):
    """Require exactly one regular member of the exact source-bound bytes per locale."""
    paths = {prefix + path: raw for path, raw in expected.items()}
    seen = set()
    for name, item, regular, size in rows:
        if name not in paths:
            continue
        raw = paths[name]
        require(name not in seen and regular and size == len(raw) and size <= MAX_PACK,
                "Missing, duplicated or invalid packaged localized note: " + name)
        require(read(item, size + 1) == raw,
                "Packaged localized note differs from reviewed bytes: " + name)
        seen.add(name)
    require(seen == paths.keys(), "Missing packaged localized release-note members")


def verify_zip(source_root, archive_path, notes_member, version, frozen, notes_sha):
    require(notes_member in ("assets/flutter_assets/CHANGELOG.md",
                             "base/assets/flutter_assets/CHANGELOG.md"),
            "Unknown Android note archive member")
    expected = expected_packs(source_root, frozen, version, notes_sha)
    with ZipFile(archive_path) as archive:
        entries = archive.infolist()
        english = [item for item in entries if item.filename == notes_member]
        require(len(english) == 1 and english[0].file_size == len(frozen) and
                not stat.S_ISLNK(english[0].external_attr >> 16) and
                archive.read(english[0]) == frozen,
                "Packaged English changelog differs from frozen bytes")
        verify_members(notes_member.removesuffix("CHANGELOG.md"),
                       ((item.filename, item, not item.is_dir() and
                         stat.S_IFMT(item.external_attr >> 16) in (0, stat.S_IFREG), item.file_size)
                        for item in entries),
                       lambda item, limit: archive.read(item), expected)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    stage = commands.add_parser("stage")
    stage.add_argument("root", type=Path)
    stage.add_argument("version")
    stage.add_argument("notes_sha")
    verify = commands.add_parser("verify-zip")
    verify.add_argument("source_root", type=Path)
    verify.add_argument("archive", type=Path)
    verify.add_argument("notes_member")
    verify.add_argument("version")
    verify.add_argument("notes", type=Path)
    verify.add_argument("notes_sha")
    args = parser.parse_args()
    try:
        if args.command == "stage":
            materialize(args.root, args.version, args.notes_sha)
        else:
            verify_zip(args.source_root, args.archive, args.notes_member,
                       args.version, args.notes.read_bytes(), args.notes_sha)
    except (ValueError, OSError, KeyError, BadZipFile) as error:
        parser.error(str(error))
    print("Verified all four exact frozen localized release-note packs")


if __name__ == "__main__":
    main()
