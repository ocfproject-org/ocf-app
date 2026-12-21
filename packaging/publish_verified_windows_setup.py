#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Append tested Windows Setup bytes to an exact already-public desktop release."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from urllib.parse import urlencode
from zipfile import BadZipFile, ZipFile

from desktop_promotion import REPO, promote, tag_for_main_push
from publish_verified_desktop import MAX_PACKAGE, check_body, digest, gh


def stage(archive_path, expected_digest, version, output):
    if not re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]{0,8}", version):
        raise ValueError("Invalid Windows Setup version")
    if digest(archive_path) != expected_digest:
        raise ValueError("Windows Setup Actions artifact digest does not match")
    name = f"ocf-preview_{version}_windows-x64-setup.exe"
    receipt = name + ".sha256"
    with ZipFile(archive_path) as archive:
        if sorted(archive.namelist()) != sorted([name, receipt]):
            raise ValueError("Unexpected or duplicate Windows Setup artifact entries")
        package = archive.getinfo(name)
        check = archive.getinfo(receipt)
        if not (0 < package.file_size <= MAX_PACKAGE and 0 < check.file_size <= 1024):
            raise ValueError("Unexpected Windows Setup asset size")
        sidecar = archive.read(check)
        match = re.fullmatch(rb"([a-f0-9]{64})  " + re.escape(name.encode()) + rb"\r?\n", sidecar)
        if not match:
            raise ValueError("Invalid Windows Setup checksum sidecar")
        with archive.open(package) as reader, (output / name).open("xb") as writer:
            if reader.read(2) != b"MZ":
                raise ValueError("Windows Setup asset must be a Windows executable")
            writer.write(b"MZ")
            shutil.copyfileobj(reader, writer)
        expected = "sha256:" + match[1].decode()
        if digest(output / name) != expected:
            raise ValueError("Windows Setup checksum mismatch")
        (output / receipt).write_bytes(sidecar)
    return {name: expected, receipt: digest(output / receipt)}


def require_public_zip(release, version, zip_sha):
    name = f"ocf-preview_{version}_windows-x64.zip"
    matching = [row for row in release["assets"] if row.get("name") == name]
    if not (
        release.get("draft") is False
        and release.get("published_at")
        and len(matching) == 1
        and matching[0].get("state") == "uploaded"
        and matching[0].get("digest") == f"sha256:{zip_sha}"
    ):
        raise ValueError("Exact upstream Windows ZIP is not on the public release")



def require_same_run_artifact(artifact, env, source, expected):
    run_id = env["GITHUB_RUN_ID"]
    current = env["GITHUB_RUN_ATTEMPT"]
    prefix = f"ocf-windows-setup-x64-{source}-{run_id}-"
    name = artifact.get("name")
    attempt = re.fullmatch(re.escape(prefix) + r"([1-9][0-9]{0,8})", name or "")
    workflow = artifact.get("workflow_run") or {}
    if not (
        artifact.get("expired") is False
        and attempt
        and re.fullmatch(r"[1-9][0-9]{0,8}", current)
        and int(attempt[1]) <= int(current)
        and artifact.get("digest") == expected
        and str(workflow.get("id")) == run_id
        and workflow.get("head_sha") == source
        and 0 < artifact["size_in_bytes"] <= MAX_PACKAGE + 1024**2
    ):
        raise ValueError("Setup artifact is not the exact same-run tested output")


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    for field in ("source", "version", "body-sha256", "release-id", "artifact-id",
                  "artifact-digest", "zip-sha256"):
        cli.add_argument("--" + field, required=True)
    args = cli.parse_args()
    try:
        if not all(re.fullmatch(r"[a-f0-9]{64}", value) for value in
                   (args.body_sha256, args.artifact_digest, args.zip_sha256)):
            raise ValueError("Invalid promotion digest")
        if not all(re.fullmatch(r"[1-9][0-9]*", value) for value in
                   (args.release_id, args.artifact_id)):
            raise ValueError("Invalid release or artifact identity")
        env = os.environ
        tag = tag_for_main_push(env, args.source, args.version, {"type": "commit", "sha": args.source})
        api = f"repos/{REPO}"

        def find(_tag):
            tag_for_main_push(env, args.source, args.version,
                              json.loads(gh(f"{api}/git/ref/tags/{tag}"))["object"])
            release = json.loads(gh(f"{api}/releases/{args.release_id}"))
            if release.get("id") != int(args.release_id):
                raise ValueError("Setup promotion release ID changed")
            require_public_zip(release, args.version, args.zip_sha256)
            return release

        endpoint = f"{api}/actions/artifacts/{args.artifact_id}"
        artifact = json.loads(gh(endpoint))
        expected = "sha256:" + args.artifact_digest
        require_same_run_artifact(artifact, env, args.source, expected)

        with tempfile.TemporaryDirectory(prefix="ocf-publish-windows-setup-") as tmp:
            work = Path(tmp)
            archive = work / "candidate.zip"
            with archive.open("xb") as file:
                subprocess.run(["gh", "api", f"{endpoint}/zip"], stdout=file, check=True)
            files = stage(archive, expected, args.version, work)

            def upload(release_id, name):
                url = f"https://uploads.github.com/{api}/releases/{release_id}/assets"
                gh("--method", "POST", f"{url}?{urlencode({'name': name})}",
                   "-H", "Content-Type: application/octet-stream", "--input", str(work / name))

            def no_draft(_):
                raise ValueError("Setup promotion never publishes a draft or edits release metadata")

            promote(tag, args.source, files, find, upload, no_draft,
                    lambda release: check_body(release, args.body_sha256))
            print(f"Verified published Setup pair read back for {tag}, release {args.release_id}")
    except (BadZipFile, KeyError, OSError, TypeError, ValueError, subprocess.CalledProcessError) as error:
        cli.error(str(error))


if __name__ == "__main__":
    main()
