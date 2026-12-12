#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Verify and stage a desktop Actions artifact; never publish."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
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


def inspect_deb(pkg, version, tracked=None):
    for field, value in (("Package", "ocf-preview"), ("Architecture", "amd64"),
                         ("Version", version.replace("-", "~") + "-1")):
        require(subprocess.check_output(
            ["dpkg-deb", "--field", str(pkg), field], text=True
        ).strip() == value, f"Wrong Debian {field}")
    with tempfile.TemporaryFile() as tar:
        subprocess.run(["dpkg-deb", "--fsys-tarfile", str(pkg)], stdout=tar, check=True)
        tar.seek(0)
        with tarfile.open(fileobj=tar) as archive:
            matches = [i for i in archive if i.name.removeprefix("./") ==
                       "usr/lib/ocf-preview/data/flutter_assets/CHANGELOG.md"]
            require(len(matches) == 1 and matches[0].isfile() and
                    matches[0].size <= LIMIT, "Invalid Debian changelog")
            with archive.extractfile(matches[0]) as handle:
                assert_preserved_changelog(handle.read(LIMIT + 1), tracked, version)


def inspect_zip(pkg, version, tracked=None):
    with ZipFile(pkg) as archive:
        entries = archive.infolist()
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
        assert_preserved_changelog(archive.read(notes[0]), tracked, version)


def stage(artifact, digest, version, platform, output, tracked=None):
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
        (inspect_deb if platform == "linux" else inspect_zip)(pkg, version, tracked)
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
    args = cli.parse_args()
    try:
        tracked = args.keep_history.read_text(encoding="utf-8") if args.keep_history else None
        stage(args.artifact, args.digest, args.version, args.platform, args.output, tracked)
    except (OSError, ValueError, BadZipFile, tarfile.TarError,
            subprocess.CalledProcessError) as error:
        cli.error(str(error))
