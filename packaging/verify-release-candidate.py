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


def inspect_deb(pkg, version, tracked=None, locale=None, guided=None):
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
            if guided is None:reject_held_guided_members(i.name for i in entries)
            else:
                def guided_read(item,limit):
                    with archive.extractfile(item) as stream:return stream.read(limit)
                guide=runpy.run_path(str(Path(__file__).with_name('guided-desktop-ordinary-review.py')))
                guide['verify_guided_members'](((i.name.removeprefix('./'),i,i.isdir(),i.isfile(),i.size) for i in entries),guided_read,'usr/lib/ocf-preview/data/ocf_guided/',guided)
                exe=[i for i in entries if i.name.removeprefix('./')=='usr/lib/ocf-preview/ocf_preview']
                require(len(exe)==1 and exe[0].isfile() and 0<exe[0].size<=128<<20,'invalid guided native executable')
                check_guided_binary(guided_read(exe[0],exe[0].size+1))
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


def inspect_zip(pkg, version, tracked=None, locale=None, guided=None):
    with ZipFile(pkg) as archive:
        entries = archive.infolist()
        if guided is None:reject_held_guided_members(i.filename for i in entries)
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
        if guided is not None:
            prefix=notes[0].filename.removesuffix('flutter_assets/CHANGELOG.md')+'ocf_guided/'
            guide=runpy.run_path(str(Path(__file__).with_name('guided-desktop-ordinary-review.py')))
            def guided_read(item,limit):
                with archive.open(item) as stream:return stream.read(limit)
            guide['verify_guided_members'](((i.filename,i,i.is_dir(),not i.is_dir() and stat.S_IFMT(i.external_attr>>16) in (0,stat.S_IFREG),i.file_size) for i in entries),guided_read,prefix,guided)
            require(0<exes[0].file_size<=128<<20,'invalid guided native executable')
            check_guided_binary(guided_read(exes[0],exes[0].file_size+1))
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


def check_guided_binary(data):
    require(b'org.ocfproject.ocf/desktop-guided-native' in data and b'proofEvidence' not in data and b'proofOfflineStart' not in data,'production native host absent or proof diagnostic present')


def stage(artifact, digest, version, platform, output, tracked=None, locale=None, *, guided_source=None, guided_setup_dir=None):
    require(re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]{0,8}", version), "Invalid release version")
    require(re.fullmatch(r"sha256:[a-f0-9]{64}", digest) and
            sha256(artifact) == digest[7:], "Actions archive digest does not match")
    name = f"ocf-preview_{version}_{SUFFIX[platform]}"
    expected = [name, "SHA256SUMS.txt"]
    if platform == "linux":
        expected.append("release-notes.md")
    guided=None
    setup_to_copy=None
    if guided_source is not None:
        guide=runpy.run_path(str(Path(__file__).with_name('guided-desktop-ordinary-review.py')))
        require(guide['enabled'](Path(__file__).resolve().parents[1]),'ordinary guided current-package capability not reviewed')
        require(locale is not None and re.fullmatch(r'[0-9a-f]{40}',guided_source),'guided candidate requires current source and locales')
        expected.extend(['guided-build-review.json','guided-package-build.json','guided-runtime.json','guided-dependency-receipt'])
        if platform=='linux':expected.append('guided-rollback.json')
        else:expected.append(f'ocf-guided-candidate_{version}_windows-x64-setup.exe')
    require(guided_setup_dir is None or guided_source is not None and platform=='windows','unexpected Setup staging option')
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
            if guided_source is not None:
                import json
                def small(key,n=32768):
                    member=archive.getinfo(key);require(0<member.file_size<=n,'oversized guided evidence');return archive.read(member)
                build_raw=small('guided-package-build.json');review_raw=small('guided-build-review.json');guided=json.loads(review_raw)
                guide['exact_package_review'](pkg,build_raw,review_raw,json.loads(small('guided-runtime.json')),source=guided_source,version=version,platform=platform)
                guide['validate_source_inputs'](Path(__file__).resolve().parents[1],guided,small('guided-dependency-receipt'))
                require(guided['locale_receipt_sha256']==hashlib.sha256(runpy.run_path(str(Path(__file__).with_name('regular-locale-payload.py')))['encode'](locale)).hexdigest() and guided['frozen_changelog_sha256']==os.environ.get('OCF_BUNDLED_SHA256'),'guided exact staged locale/history differs')
                if platform=='linux':guide['validate_linux_rollback'](json.loads(small('guided-rollback.json',2048)),guided_source,version,sha256(pkg))
                else:
                    setup=archive.getinfo(f'ocf-guided-candidate_{version}_windows-x64-setup.exe');require(0<setup.file_size<=256<<20,'invalid guided Setup size')
                    want=json.loads(build_raw)['artifacts']['setup'];require(setup.file_size==want['bytes'],'guided Setup size differs')
                    candidate=Path(tmp)/'guided-setup.exe'
                    with archive.open(setup) as stream,candidate.open('xb') as handle:shutil.copyfileobj(stream,handle)
                    require(sha256(candidate)==want['sha256'],'same reviewed Setup bytes differ')
                    if guided_setup_dir is not None:setup_to_copy=(candidate,want['sha256'])
        require(sha256(pkg) == receipt[1], "Installer digest does not match receipt")
        inspector=inspect_deb if platform=="linux" else inspect_zip
        if guided is None:inspector(pkg,version,tracked,locale)
        else:inspector(pkg,version,tracked,locale,guided)
        (verified / f"SHA256SUMS-{platform}.txt").write_text(
            f"{receipt[1]}  {name}\n", encoding="ascii"
        )
        if setup_to_copy is not None:
            candidate,expected_setup=setup_to_copy
            require(guided_setup_dir.is_dir() and not guided_setup_dir.is_symlink(),'invalid guided Setup output')
            final=guided_setup_dir/f'ocf-preview_{version}_windows-x64-setup.exe'
            sidecar=final.with_suffix('.exe.sha256')
            require(not final.exists() and not final.is_symlink() and not sidecar.exists() and not sidecar.is_symlink(),'guided Setup staging destination exists')
            with candidate.open('rb') as inp,final.open('xb') as out:shutil.copyfileobj(inp,out)
            require(sha256(final)==expected_setup,'guided Setup staging differs')
            with sidecar.open('x',encoding='ascii',newline='\n') as out:out.write(f'{expected_setup}  {final.name}\n')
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
    cli.add_argument("--guided-source")
    cli.add_argument("--guided-setup-dir",type=Path)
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
        stage(args.artifact, args.digest, args.version, args.platform, args.output, tracked, locale, guided_source=args.guided_source, guided_setup_dir=args.guided_setup_dir)
    except (OSError, ValueError, BadZipFile, tarfile.TarError,
            subprocess.CalledProcessError) as error:
        cli.error(str(error))
