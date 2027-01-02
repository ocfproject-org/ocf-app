"""Prepare exact ordinary desktop build inputs without changing the Git checkout."""

import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import tarfile
import tempfile
from contextlib import contextmanager

CHANNELS = ("github-linux-deb", "github-windows-preview")


@contextmanager
def staged_source(repo, scratch, source, channel, version, build, notes, notes_sha):
    if channel not in CHANNELS or not re.fullmatch(r"[0-9a-f]{40}", source):
        raise ValueError("Exact desktop channel and source revision required")
    if not re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]*", version) or not 1 <= build <= 65535:
        raise ValueError("Exact desktop release version and build required")
    repo, scratch = repo.resolve(), scratch.resolve()

    def git(*args):
        return subprocess.check_output(["git", "-C", str(repo), *args]).strip()

    if repo != Path(os.fsdecode(git("rev-parse", "--show-toplevel"))).resolve():
        raise ValueError("Use the exact Git checkout root")
    if scratch.is_relative_to(repo):
        raise ValueError("Scratch must be outside checkout")
    if git("rev-parse", "HEAD").decode() != source:
        raise ValueError("Checkout must be clean and at exact source")
    status = git("status", "--porcelain", "--untracked-files=all")
    if status:
        # Preserve the same strict source guard and identify unexpected paths
        # in the build diagnostic, never reading their contents.
        raise ValueError(f"Checkout must be clean and at exact source: {status[:4096]!r}")
    notes_bytes = notes.read_bytes()
    if not re.fullmatch(r"[0-9a-f]{64}", notes_sha) or hashlib.sha256(notes_bytes).hexdigest() != notes_sha:
        raise ValueError("Frozen changelog SHA-256 mismatch")
    with tempfile.TemporaryDirectory(prefix="ocf-desktop-", dir=scratch) as tmp:
        root = Path(tmp)
        archive, payload = root / "source", root / "payload"
        archive.mkdir()
        with tempfile.TemporaryFile() as tar:
            subprocess.run(["git", "-C", str(repo), "-c", "core.autocrlf=false",
                            "-c", "core.eol=lf", "archive", source], stdout=tar, check=True)
            tar.seek(0)
            with tarfile.open(fileobj=tar) as unpack:
                unpack.extractall(archive, filter="data")
        bash = "bash"
        if os.name == "nt":
            # Avoid the Windows WSL shim: use the Git for Windows shell
            # belonging to the same Git used for the exact archive.
            git_exec = Path(os.fsdecode(git("--exec-path")))
            bash = str(git_exec.parents[2] / "bin" / "bash.exe")
            if not Path(bash).is_file():
                raise ValueError("Git for Windows bash not found")
        subprocess.run([
            bash, "packaging/stage-regular-locale-payload.sh",
            source, channel, version, str(build), str(payload),
        ], cwd=repo, env={**os.environ, "OCF_LOCALE_PYTHON": sys.executable}, check=True)
        subprocess.run([
            sys.executable, "packaging/register-regular-locale-payload.py",
            str(archive), str(payload), "--channel", channel, "--app-revision",
            source, "--version-name", version, "--version-code", str(build),
        ], cwd=repo, check=True)
        changelog = archive / "CHANGELOG.md"
        if not changelog.is_file() or changelog.is_symlink():
            raise ValueError("Missing regular archived changelog")
        changelog.write_bytes(notes_bytes)
        subprocess.run([
            sys.executable, str(Path(__file__).with_name("stage-localized-release-notes.py")),
            "stage", str(archive), version, notes_sha,
        ], cwd=repo, check=True)
        epoch = git("show", "-s", "--format=%ct", source).decode()
        yield archive, {
            **os.environ,
            "OCF_DESKTOP_LOCALE_PAYLOAD": "1",
            "OCF_DESKTOP_LOCALE_REVISION": source,
            "OCF_DESKTOP_LOCALE_VERSION": version,
            "OCF_DESKTOP_LOCALE_BUILD": str(build),
            "SOURCE_DATE_EPOCH": epoch,
            "OCF_FROZEN_CHANGELOG_SHA256": notes_sha,
            "OCF_LINUX_PREVIEW_VERSION": f"{version}+{build}",
        }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for path in ("repo", "scratch", "notes"):
        parser.add_argument("--" + path, required=True, type=Path)
    for value in ("source", "version", "notes-sha"):
        parser.add_argument("--" + value, required=True)
    parser.add_argument("--channel", required=True, choices=CHANNELS)
    parser.add_argument("--build", required=True, type=int)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    if len(args.command) < 2 or args.command[0] != "--":
        parser.error("supply a staged-source consumer after --")
    with staged_source(args.repo, args.scratch, args.source, args.channel,
                       args.version, args.build, args.notes, args.notes_sha) as (source, env):
        subprocess.run(args.command[1:], cwd=source, env=env, check=True)


if __name__ == "__main__":
    main()
