#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Keep Windows native qualification's working files outside the release checkout."""

import argparse
import os
from pathlib import Path
import re
import runpy
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def require_clean(repo, source, stage):
    def git(*args):
        return subprocess.check_output(["git", "-C", str(repo), *args])
    if not re.fullmatch(r"[a-f0-9]{40}", source) or git("rev-parse", "HEAD").strip().decode() != source:
        raise ValueError(f"{stage}: exact Windows source revision required")
    if Path(os.fsdecode(git("rev-parse", "--show-toplevel").strip())).resolve() != repo.resolve():
        raise ValueError(f"{stage}: exact checkout root required")
    status = git("status", "--porcelain", "--untracked-files=all")
    if status:
        # Hosted synthetic test checkout only; report bounded Git path/status
        # diagnostics, never the contents of an unexpected file.
        raise ValueError(f"{stage}: release checkout is dirty: {status[:4096]!r}")


def isolated_probes(repo, scratch, source, keyboard, native, receipt):
    repo, scratch = repo.resolve(strict=True), scratch.resolve(strict=True)
    if not scratch.is_dir() or scratch.is_relative_to(repo):
        raise ValueError("Windows qualification scratch must be outside checkout")
    if receipt.is_symlink():
        raise ValueError("Expected a fresh native receipt outside checkout")
    receipt = receipt.resolve()
    if not receipt.is_relative_to(scratch) or receipt.exists():
        raise ValueError("Expected a fresh native receipt outside checkout")
    require_clean(repo, source, "before native qualification")
    # MEGA and platform diagnostics can create relative working files. Neither
    # process must inherit the source checkout's CWD. No clean/reset or ignored
    # filename allowlist is used; if either changes source, packaging stays held.
    with tempfile.TemporaryDirectory(prefix="native-proof-", dir=scratch) as tmp:
        work = Path(tmp)
        try:
            subprocess.run(keyboard, cwd=work, check=True)
            result = subprocess.run(native, cwd=work, stdout=subprocess.PIPE, check=True)
            sys.stdout.buffer.write(result.stdout)
            sys.stdout.buffer.flush()
        finally:
            require_clean(repo, source, "after native qualification")
        if not result.stdout:
            raise ValueError("Missing actual native SDK receipt")
        with receipt.open("xb") as stream:
            stream.write(result.stdout)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True)
    parser.add_argument("--bundle", required=True, type=Path)
    args = parser.parse_args()
    # Reuse the exact existing protected-main/Windows-2025 job admission.
    gate = runpy.run_path(str(ROOT / "packaging/audio-sources/ordinary-desktop-sources.py"))
    gate["keyboard_preflight_scope"](args.source)
    scratch = Path(os.environ["RUNNER_TEMP"]).resolve(strict=True) / "ocf-ordinary-desktop-mega/build-work"
    bundle = args.bundle.resolve(strict=True)
    if bundle != (scratch / "bridge").resolve(strict=True):
        raise ValueError("Exact same-run Windows SDK bridge required")
    scripts = ROOT / "packaging/audio-sources"
    isolated_probes(ROOT, scratch, args.source,
                    ["powershell.exe", "-NoLogo", "-NoProfile", "-NonInteractive", "-STA", "-File",
                     str(scripts / "windows-native-keyboard-preflight.ps1")],
                    [sys.executable, str(scripts / "desktop-source-native-test.py"), str(bundle)],
                    scratch / "native-runtime-proof.json")


if __name__ == "__main__":
    main()
