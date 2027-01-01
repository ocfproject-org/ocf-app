#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Promote verified desktop bytes on an exact main push, without running them."""
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path
from urllib.parse import urlencode
from zipfile import BadZipFile, ZipFile

from desktop_promotion import REPO, promote, tag_for_main_push
from release_order import latest_attempt, wait_first_publication

MAX_PACKAGE = 256 * 1024**2
SUFFIXES = {"linux": "linux_amd64.deb", "windows": "windows-x64.zip"}


def digest(path):
    checksum = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            checksum.update(block)
    return "sha256:" + checksum.hexdigest()


def stage(archive_path, expected_digest, version, destination, *, platform=None):
    if not re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]{0,8}", version):
        raise ValueError("Invalid desktop version")
    if digest(archive_path) != expected_digest:
        raise ValueError("Verified artifact archive digest does not match")
    if platform is not None and platform not in SUFFIXES:raise ValueError("Unknown verified platform scope")
    allowed = {f"ocf-preview_{version}_{suffix}": f"SHA256SUMS-{lane}.txt"
               for lane, suffix in SUFFIXES.items() if platform is None or lane==platform}
    with ZipFile(archive_path) as archive:
        members = archive.namelist()
        selected = {name: receipt for name, receipt in allowed.items() if name in members}
        if not selected or sorted(members) != sorted([*selected, *selected.values()]):
            raise ValueError("Unexpected, missing or duplicate upload entries")
        hashes = {}
        for name, receipt in selected.items():
            package = archive.getinfo(name)
            check = archive.getinfo(receipt)
            if not (0 < package.file_size <= MAX_PACKAGE and 0 < check.file_size <= 1024):
                raise ValueError("Unexpected validated member size")
            data = archive.read(check)
            pattern = rb"([a-f0-9]{64})  " + re.escape(name.encode("ascii")) + rb"\n"
            match = re.fullmatch(pattern, data)
            if not match:
                raise ValueError("Invalid validated checksum receipt")
            with archive.open(package) as incoming, (destination / name).open("xb") as outgoing:
                shutil.copyfileobj(incoming, outgoing)
            hashes[name] = digest(destination / name)
            if hashes[name] != "sha256:" + match[1].decode("ascii"):
                raise ValueError("Validated package does not match its checksum")
            (destination / receipt).write_bytes(data)
            hashes[receipt] = digest(destination / receipt)
        return hashes


def check_body(release, expected):
    body = release.get("body")
    if not isinstance(body, str) or hashlib.sha256(body.encode("utf-8")).hexdigest() != expected:
        raise ValueError("Frozen release body changed before promotion")


def gh(*args):
    return subprocess.check_output(["gh", "api", *args], text=True)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    for arg in ("source", "version", "body-sha256", "artifact-id", "artifact-digest", "release-id"):
        cli.add_argument("--" + arg, required=True)
    cli.add_argument("--platform", choices=SUFFIXES)
    cli.add_argument("--setup-artifact-id")
    cli.add_argument("--setup-artifact-digest")
    cli.add_argument("--setup-zip-sha256")
    args = cli.parse_args()
    try:
        tag = tag_for_main_push(os.environ, args.source, args.version,
                                {"type": "commit", "sha": args.source})
        if not all(re.fullmatch(r"[a-f0-9]{64}", field)
                   for field in (args.body_sha256, args.artifact_digest)):
            raise ValueError("Invalid expected digest")
        if not re.fullmatch(r"[1-9][0-9]*", args.artifact_id):
            raise ValueError("Invalid verified artifact ID")
        if not re.fullmatch(r"[1-9][0-9]*", args.release_id):
            raise ValueError("Invalid reserved release ID")
        if args.platform=='windows':
            if not (re.fullmatch(r'[1-9][0-9]*',args.setup_artifact_id or '') and
                    re.fullmatch(r'[a-f0-9]{64}',args.setup_artifact_digest or '') and
                    re.fullmatch(r'[a-f0-9]{64}',args.setup_zip_sha256 or '')):
                raise ValueError('Scoped Windows publication requires exact standard-account-tested Setup artifact')
        elif any((args.setup_artifact_id,args.setup_artifact_digest,args.setup_zip_sha256)):
            raise ValueError('Unexpected Windows Setup evidence for another publication scope')
        api = f"repos/{REPO}"

        def ensure_tag():
            tag_for_main_push(os.environ, args.source, args.version,
                              json.loads(gh(f"{api}/git/ref/tags/{tag}"))["object"])

        ensure_tag()
        artifact_endpoint = f"{api}/actions/artifacts/{args.artifact_id}"
        row = json.loads(gh(artifact_endpoint))
        run = os.environ["GITHUB_RUN_ID"]
        expected_digest = "sha256:" + args.artifact_digest
        scope=f"{args.platform}-" if args.platform else ""
        expected_name = rf"ocf-verified-desktop-{scope}{args.source}-{re.escape(run)}-[1-9][0-9]*"
        if args.platform:
            import runpy
            guide=runpy.run_path(str(Path(__file__).with_name('guided-desktop-ordinary-review.py')))
            if (not guide['enabled'](Path(__file__).resolve().parents[1]) or
                    row.get('workflow_run',{}).get('head_sha') != args.source or
                    row['name'] != f'ocf-verified-desktop-{scope}{args.source}-{run}-{os.environ["GITHUB_RUN_ATTEMPT"]}'):
                raise ValueError("Scoped verified artifact is not current reviewed guided release")
        if not (row["expired"] is False and row["digest"] == expected_digest
                and str(row["workflow_run"]["id"]) == run
                and re.fullmatch(expected_name, row["name"])
                and 0 < row["size_in_bytes"] <= 2 * MAX_PACKAGE + 1024**2):
            raise ValueError("Verified artifact is not from this exact run")

        def find(_tag):
            ensure_tag()
            # Direct lookup is tied to the freeze job's validated result.
            # Bound retries for the short-lived delay after creation/upload.
            for delay in (1, 2, 4, 0):
                try:
                    result = json.loads(gh(f"{api}/releases/{args.release_id}"))
                    break
                except subprocess.CalledProcessError:
                    if not delay:
                        raise
                    time.sleep(delay)
            if result.get("id") != int(args.release_id) or result.get("tag_name") != tag:
                raise ValueError("Reserved release identity changed")
            return result

        with tempfile.TemporaryDirectory(prefix="ocf-publish-") as tmp:
            work = Path(tmp)
            archive = work / "verified.zip"
            with archive.open("xb") as handle:
                subprocess.run(["gh", "api", f"{artifact_endpoint}/zip"], stdout=handle, check=True)
            packages = work / "uploads"
            packages.mkdir()
            hashes = stage(archive, expected_digest, args.version, packages,platform=args.platform)
            if args.platform=='windows':
                from publish_verified_windows_setup import require_same_run_artifact,stage as stage_setup
                if hashes[f'ocf-preview_{args.version}_windows-x64.zip']!='sha256:'+args.setup_zip_sha256:
                    raise ValueError('Standard-account Setup input differs from scoped verified Windows ZIP')
                setup_endpoint=f'{api}/actions/artifacts/{args.setup_artifact_id}'
                setup_metadata=json.loads(gh(setup_endpoint));setup_digest='sha256:'+args.setup_artifact_digest
                require_same_run_artifact(setup_metadata,os.environ,args.source,setup_digest)
                if setup_metadata['name']!=f'ocf-windows-setup-x64-{args.source}-{run}-{os.environ["GITHUB_RUN_ATTEMPT"]}':
                    raise ValueError('Scoped Windows Setup must be tested in this current attempt')
                setup_archive=work/'setup.zip';setup_temp=work/'verified-setup';setup_temp.mkdir()
                with setup_archive.open('xb') as handle:subprocess.run(['gh','api',f'{setup_endpoint}/zip'],stdout=handle,check=True)
                stage_setup(setup_archive,setup_digest,args.version,setup_temp)

            def upload(reserved_id, name):
                endpoint = f"https://uploads.github.com/{api}/releases/{reserved_id}/assets"
                gh("--method", "POST", f"{endpoint}?{urlencode({'name': name})}",
                   "-H", "Content-Type: application/octet-stream", "--input", str(packages / name))

            def publish(reserved_id):
                # Only the draft-to-public transition adds a chapter. An
                # already-public verified asset append never enters this gate.
                release = find(tag)
                check_body(release, args.body_sha256)
                require_id = release.get("id") == reserved_id
                if not require_id or release.get("draft") is not True:
                    raise ValueError("Reserved draft changed before first publication")
                wait_first_publication(args.source, tag, release, latest_attempt())
                gh("--method", "PATCH", f"{api}/releases/{reserved_id}",
                   "-F", "draft=false", "-f", "make_latest=false")

            result = promote(tag, args.source, hashes, find, upload, publish,
                             lambda release: check_body(release, args.body_sha256))
            print(f"Verified public release {tag} ({result['id']}): " + ", ".join(sorted(hashes)))
    except (BadZipFile, KeyError, OSError, TypeError, ValueError, subprocess.CalledProcessError) as error:
        cli.error(str(error))


if __name__ == "__main__":
    main()
