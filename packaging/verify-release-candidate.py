#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify and stage a desktop Actions artifact; never publish."""
import argparse
import hashlib
from importlib import import_module
import os
from pathlib import Path
import re
import shutil
import stat
import runpy
import struct
import subprocess
import tarfile
import tempfile
from zipfile import BadZipFile, ZipFile

from bundled_changelog import LIMIT, verify_notes

SUFFIX = {"linux": "linux_amd64.deb", "windows": "windows-x64.zip"}


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def assert_preserved_changelog(packaged, tracked, version):
    verify_notes(packaged, version)
    expected = os.getenv("OCF_BUNDLED_SHA256")
    if os.getenv("OCF_REQUIRE_BUNDLED_SNAPSHOT") == "true" and not expected:
        raise ValueError("Missing frozen changelog digest")
    if expected and hashlib.sha256(packaged).hexdigest() != expected:
        raise ValueError("Installer changelog differs from the frozen receipt")
    if tracked is not None:
        text = packaged.decode("utf-8")
        # Allow verified insertions without changing or reordering tracked chapters.
        chapters = re.split(r"(?m)(?=^## )", tracked)[1:]
        cursor = 0
        if not chapters:
            raise ValueError("Missing tracked changelog chapters")
        for chapter in chapters:
            match = re.search(r"(?m)^" + re.escape(chapter), text[cursor:])
            if match is None:
                raise ValueError("Installer dropped or rewrote shipped changelog history")
            cursor += match.end()


def verify_desktop_locale_members(root_prefix, rows, read, expected):
    """Check only locale evidence in the already version-verified package."""
    gate = runpy.run_path(str(Path(__file__).with_name("regular-locale-payload.py")))
    allowed = set(expected["localized"]) | {gate["RECEIPT"]}
    required = allowed | set(expected["english"])
    files = {}
    seen = set()
    for name, item, directory, regular, size in rows:
        if not name.startswith(root_prefix) or (directory and name == root_prefix):
            continue
        key = name[len(root_prefix):].removesuffix("/")
        require(key and "\\" not in key and
                all(part not in ("", ".", "..") for part in key.split("/")),
                "Noncanonical desktop Flutter asset: " + name)
        require(key not in seen, "Duplicate desktop Flutter asset: " + key)
        seen.add(key)
        if gate["LOCALE_MEMBER"].fullmatch(key):
            require((any(path.startswith(key + "/") for path in allowed)
                     if directory else key in allowed),
                    "Unexpected desktop locale member: " + key)
        if key in required:
            limit = gate["MAX_RECEIPT"] if key == gate["RECEIPT"] else gate["MAX_ASSET"]
            require(regular and 0 < size <= limit, "Invalid desktop locale member: " + key)
            raw = read(item, limit + 1)
            require(len(raw) == size, "Truncated desktop locale member: " + key)
            files[key] = raw
    require(files.keys() == required, "Missing desktop locale receipt or member")
    require(files[gate["RECEIPT"]] == gate["encode"](expected),
            "Desktop locale receipt differs from the exact package plan")
    for path, digest in {**expected["english"], **expected["localized"]}.items():
        require(gate["sha"](files[path]) == digest,
                "Desktop locale member differs from reviewed bytes: " + path)


def verify_desktop_localized_notes(prefix, rows, read, frozen, version, *, source_root=None):
    materializer = import_module("stage-localized-release-notes")
    expected = materializer.expected_packs(source_root or Path(__file__).resolve().parents[1],
                                           frozen, version,
                                           os.getenv("OCF_BUNDLED_SHA256", ""))
    materializer.verify_members(prefix, rows, read, expected)


def reject_held_guided_members(names):
    # A held product-shaped candidate is intentionally not a production
    # authorization. Ordinary publication must stay fail-closed until the
    # exact guided delivery receipt is independently verified by this route.
    require(not any('/data/ocf_guided/' in '/'+name.removeprefix('./').rstrip('/')+'/'
                    for name in names),
            'Ordinary release cannot stage an unadmitted guided desktop candidate')


def inspect_deb(pkg, version, tracked=None, locale=None):
    for field, value in (("Package", "ocf-preview"), ("Architecture", "amd64"),
                         ("Version", version.replace("-", "~") + "-1")):
        require(subprocess.check_output(
            ["dpkg-deb", "--field", str(pkg), field], text=True
        ).strip() == value, f"Wrong Debian {field}")
    with tempfile.TemporaryFile() as tar:
        subprocess.run(["dpkg-deb", "--fsys-tarfile", str(pkg)], stdout=tar, check=True)
        tar.seek(0)
        with tarfile.open(fileobj=tar) as archive:
            entries = list(archive)
            reject_held_guided_members(i.name for i in entries)
            matches = [i for i in entries if i.name.removeprefix("./") ==
                       "usr/lib/ocf-preview/data/flutter_assets/CHANGELOG.md"]
            require(len(matches) == 1 and matches[0].isfile() and
                    matches[0].size <= LIMIT, "Invalid Debian changelog")
            with archive.extractfile(matches[0]) as handle:
                frozen = handle.read(LIMIT + 1)
                assert_preserved_changelog(frozen, tracked, version)
            if locale is not None:
                def read(item, limit):
                    with archive.extractfile(item) as stream:
                        return stream.read(limit)
                verify_desktop_locale_members(
                    "usr/lib/ocf-preview/data/flutter_assets/",
                    ((i.name.removeprefix("./"), i, i.isdir(), i.isfile(), i.size)
                     for i in entries), read, locale)
                verify_desktop_localized_notes(
                    "usr/lib/ocf-preview/data/flutter_assets/",
                    ((i.name.removeprefix("./"), i, i.isfile(), i.size)
                     for i in entries), read, frozen, version)


def inspect_zip(pkg, version, tracked=None, locale=None):
    with ZipFile(pkg) as archive:
        entries = archive.infolist()
        reject_held_guided_members(i.filename for i in entries)
        exes = [i for i in entries if i.filename.rsplit("/", 1)[-1] == "ocf_preview.exe"]
        notes = [i for i in entries if i.filename.endswith("/flutter_assets/CHANGELOG.md")]
        require(len(exes) == len(notes) == 1 and notes[0].file_size <= LIMIT,
                "Missing or duplicate Windows executable or changelog")
        with archive.open(exes[0]) as handle:
            header = handle.read(64)
            require(len(header) == 64 and header[:2] == b"MZ", "Invalid Windows executable")
            offset = struct.unpack_from("<I", header, 60)[0]
            require(64 <= offset <= 1024 * 1024, "Invalid Windows PE offset")
            handle.seek(offset)
            require(handle.read(6) == b"PE\0\0\x64\x86", "Expected a Windows x64 executable")
        require(archive.testzip() is None, "Corrupt Windows ZIP")
        frozen = archive.read(notes[0])
        assert_preserved_changelog(frozen, tracked, version)
        if locale is not None:
            def read(item, limit):
                with archive.open(item) as stream:
                    return stream.read(limit)
            verify_desktop_locale_members(
                notes[0].filename.removesuffix("CHANGELOG.md"),
                ((i.filename, i, i.is_dir(), not i.is_dir() and
                  not stat.S_ISLNK(i.external_attr >> 16), i.file_size)
                 for i in entries), read, locale)
            verify_desktop_localized_notes(
                notes[0].filename.removesuffix("CHANGELOG.md"),
                ((i.filename, i, not i.is_dir() and
                  stat.S_IFMT(i.external_attr >> 16) in (0, stat.S_IFREG), i.file_size)
                 for i in entries), read, frozen, version)


def stage(artifact, digest, version, platform, output, tracked=None, locale=None):
    require(re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]{0,8}", version), "Invalid release version")
    require(re.fullmatch(r"sha256:[a-f0-9]{64}", digest) and
            sha256(artifact) == digest[7:], "Actions archive digest does not match")
    name = f"ocf-preview_{version}_{SUFFIX[platform]}"
    expected = [name, "SHA256SUMS.txt"]
    if platform == "linux":
        expected.append("release-notes.md")
    require(not output.exists(), "Staging destination already exists")
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        verified = Path(tmp) / "verified"
        verified.mkdir()
        pkg = verified / name
        with ZipFile(artifact) as archive:
            require(sorted(archive.namelist()) == sorted(expected),
                    "Unexpected, duplicate or missing Actions archive entries")
            check = archive.getinfo("SHA256SUMS.txt")
            binary = archive.getinfo(name)
            require(0 < check.file_size <= 1024 and 0 < binary.file_size <= 256 * 1024**2,
                    "Unexpected archive member size")
            line = archive.read(check).decode("ascii")
            receipt = re.fullmatch(r"([a-f0-9]{64})  " + re.escape(name) + r"\r?\n", line)
            require(receipt, "Invalid installer checksum receipt")
            with archive.open(binary) as stream, pkg.open("xb") as handle:
                shutil.copyfileobj(stream, handle)
        require(sha256(pkg) == receipt[1], "Installer digest does not match receipt")
        (inspect_deb if platform == "linux" else inspect_zip)(pkg, version, tracked, locale)
        (verified / f"SHA256SUMS-{platform}.txt").write_text(
            f"{receipt[1]}  {name}\n", encoding="ascii"
        )
        verified.rename(output)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("artifact", type=Path)
    cli.add_argument("digest")
    cli.add_argument("version")
    cli.add_argument("platform", choices=SUFFIX)
    cli.add_argument("output", type=Path)
    cli.add_argument("--keep-history", type=Path)
    cli.add_argument("--locale-source")
    cli.add_argument("--locale-build", type=int)
    args = cli.parse_args()
    try:
        tracked = args.keep_history.read_text(encoding="utf-8") if args.keep_history else None
        require((args.locale_source is None) == (args.locale_build is None),
                "Require both --locale-source and --locale-build")
        locale = None
        if args.locale_source is not None:
            gate = runpy.run_path(str(Path(__file__).with_name("regular-locale-payload.py")))
            channel = {"linux": "github-linux-deb", "windows": "github-windows-preview"}[args.platform]
            locale = gate["receipt"](gate["load_pins"](), channel, args.locale_source,
                                     args.version, args.locale_build)
        stage(args.artifact, args.digest, args.version, args.platform, args.output, tracked, locale)
    except (OSError, ValueError, BadZipFile, tarfile.TarError,
            subprocess.CalledProcessError) as error:
        cli.error(str(error))
