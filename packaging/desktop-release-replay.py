#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Read-only exact public desktop replay identity and frozen-history outputs."""
import argparse
import hashlib
import importlib
import json
from pathlib import Path
import re
import runpy
import subprocess

from bundled_history_snapshot import PREFIX as SNAPSHOT_PREFIX
from release_plan_receipt import HEX, PREFIX, SHA, TAG

REPLAY = importlib.import_module("replay-preview-release").replay


def verify_desktop_release(tag, source, tag_record, releases, first_parent, render_public):
    """Require both actually delivered desktop packages and their checksum receipts."""
    previous, bundled, _ = REPLAY(tag, source, tag_record, releases, first_parent, render_public)
    release = releases[0]  # REPLAY checks exact unique public, frozen source and ownership.
    version = tag[1:]
    expected = {f"ocf-preview_{version}_linux_amd64.deb", f"ocf-preview_{version}_windows-x64.zip",
                "SHA256SUMS-linux.txt", "SHA256SUMS-windows.txt"}
    assets = release.get("assets")
    if not isinstance(assets, list) or any(not isinstance(a, dict) for a in assets):
        raise ValueError("Missing public desktop artifact records")
    chosen = [a for a in assets if isinstance(a.get("name"), str) and a["name"] in expected]
    if len(chosen) != len(expected) or {a["name"] for a in chosen} != expected or any(
        a.get("state") != "uploaded" or type(a.get("id")) is not int or a["id"] <= 0
        or type(a.get("size")) is not int or a["size"] <= 0
        or not isinstance(a.get("digest"), str) or not re.fullmatch("sha256:" + HEX, a["digest"])
        for a in chosen
    ) or len({a["id"] for a in chosen}) != len(expected):
        raise ValueError("Exact public Linux/Windows package/checksum pair is missing or ambiguous")
    lines = release["body"].splitlines()
    return {
        "previous": previous,
        "bundled-sha256": hashlib.sha256(bundled).hexdigest(),
        "bundled-plan": next(line for line in lines if line.startswith(PREFIX)),
        "bundled-snapshot": next(line for line in lines if line.startswith(SNAPSHOT_PREFIX)),
    }


def exact_source(repo, source, tag):
    def git(*args):
        return subprocess.check_output(["git", "--no-replace-objects", "-C", str(repo), *args], text=True).strip()
    if not re.fullmatch(SHA, source) or not re.fullmatch(TAG, tag):
        raise ValueError("Invalid exact desktop replay source or tag")
    if git("rev-parse", "HEAD") != source or git("status", "--porcelain"):
        raise ValueError("Expected exact clean tag source")
    if git("rev-parse", f"refs/tags/{tag}^{{commit}}") != source:
        raise ValueError("Published tag missing or changed in local checkout")
    caps = json.loads((repo / "packaging/ordinary-release-capabilities.json").read_bytes())
    if not isinstance(caps, dict) or caps.get("schema") != 1 or caps.get("desktop_regular_locale") != "es-pt-BR-fr-v2" or caps.get("linux_renderer") != "measured-v1":
        raise ValueError("Tag predates admitted ordinary desktop locale/renderer support")
    required = ("prepare-linux-projectm.sh", "check-linux-measured-engine.sh",
                "rehearse-linux-prerelease.sh", "build-windows-preview.ps1",
                "with-ordinary-desktop-source.py", "verify-release-candidate.py",
                "render-github-prerelease-notes.py")
    if any(not (repo / "packaging" / name).is_file() for name in required):
        raise ValueError("Tag lacks a required exact ordinary desktop build or admission helper")
    gate = runpy.run_path(str(repo / "packaging/regular-locale-payload.py"))
    pins = gate["load_pins"]()
    for channel in ("github-linux-deb", "github-windows-preview"):
        gate["receipt"](pins, channel, source, tag[1:], int(tag.rsplit(".", 1)[-1]))
    return git("rev-list", "--first-parent", source).splitlines()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("source", "tag"):
        parser.add_argument("--" + name, required=True)
    for name in ("repo", "tag-json", "release-jsonl"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    try:
        history = exact_source(args.repo, args.source, args.tag)
        def render(previous):
            return subprocess.check_output(["python3", "packaging/render-github-prerelease-notes.py",
                                            "--previous", previous, "--source", args.source,
                                            "--version", args.tag[1:]], cwd=args.repo)
        receipt = verify_desktop_release(args.tag, args.source, json.loads(args.tag_json.read_bytes()),
                                         [json.loads(line) for line in args.release_jsonl.read_text().splitlines()],
                                         history, render)
        for key, value in receipt.items():
            print(f"{key}={value}")
    except (ValueError, OSError, subprocess.CalledProcessError, KeyError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
