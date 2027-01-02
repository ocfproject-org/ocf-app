#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Preserve bounded primary compiler diagnostics from the owned SDK stage."""
from pathlib import Path
import re
import sys

MAX_FILES = 12
MAX_BYTES = 150_000
MAX_READ = 2 * 1024 * 1024


def capture(work: Path, evidence: Path) -> None:
    work, evidence = work.resolve(), evidence.resolve()
    assert evidence.is_relative_to(work) and evidence.is_dir()
    candidates = list(work.glob("build-*/vcpkg-manifest-install.log"))
    trees = work / "vcpkg/buildtrees"
    if trees.is_dir():
        candidates.extend(p for p in trees.rglob("*.log")
                          if p.name.endswith("-err.log") or "error" in p.name.lower())
    candidates = sorted((p for p in candidates if p.is_file() and not p.is_symlink()
                         and p.resolve().is_relative_to(work)),
                        key=lambda p: p.stat().st_mtime_ns, reverse=True)[:MAX_FILES]
    for i, source in enumerate(candidates):
        with source.open("rb") as handle:
            handle.seek(max(0, source.stat().st_size - MAX_READ))
            lines = handle.read(MAX_READ).decode(errors="replace").splitlines()
        selected = set(range(max(0, len(lines) - 80), len(lines)))
        for j, line in enumerate(lines):
            if re.search(r"error:|failed|fatal|could not|not found|assertion", line, re.I):
                selected.update(range(max(0, j - 2), min(len(lines), j + 3)))
        data = "\n".join(lines[j] for j in sorted(selected)[-220:])
        data = data.replace(str(work), "<owned-sdk-stage>")
        relative = source.relative_to(work)
        content = f"{relative}\n{data}\n".encode()[-MAX_BYTES:]
        (evidence / f"dependency-{i:02d}.txt").write_bytes(content)
        print(f"--- primary dependency log: {relative} ---", file=sys.stderr)
        print(data[-18_000:], file=sys.stderr)


if __name__ == "__main__":
    capture(Path(sys.argv[1]), Path(sys.argv[2]))
