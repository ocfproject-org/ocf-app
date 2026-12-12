#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Resolve consistent Flutter and Apple bundle versions for unsigned previews."""

import os
from pathlib import Path
import re


def resolve_identity(pubspec: str, override: str = "") -> tuple[str, str, str]:
    versions = re.findall(r"^version: ([^\r\n]+)$", pubspec, re.MULTILINE)
    if len(versions) != 1:
        raise ValueError("pubspec must declare one version")
    baseline = re.fullmatch(r"(0\.1\.0-alpha\.([1-9][0-9]{0,3}))\+([1-9][0-9]{0,3})", versions[0])
    if baseline is None or baseline[2] != baseline[3]:
        raise ValueError("pubspec alpha and build must match")
    version = override or baseline[1]
    selected = re.fullmatch(r"0\.1\.0-alpha\.([1-9][0-9]{0,3})", version)
    if selected is None:
        raise ValueError("candidate must be 0.1.0-alpha.N")
    if int(selected[1]) < int(baseline[2]):
        raise ValueError("candidate build cannot predate the source baseline")
    return version, "0.1.0", selected[1]


def main() -> None:
    app, native, build = resolve_identity(
        Path("pubspec.yaml").read_text(encoding="utf-8"),
        os.environ.get("CANDIDATE_VERSION", ""),
    )
    print(f"app_version={app}\nnative_version={native}\nbuild={build}")


if __name__ == "__main__":
    main()
