#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Reject stale Labs audio engines after the Alpha.287 source integration.

The symbol check is an ABI floor, not native playback or source provenance.
No device, library execution, signing material, or network access is needed.
"""
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys

REQUIRED_EXPORTS = frozenset({
    "ocf_labs_visual_enable", "ocf_labs_visual_read",
    "ocf_labs_analysis_enable", "ocf_labs_analysis_spectrum",
    "ocf_play_quick_mix_v2", "ocf_play_timeline_effects_v9",
    "ocf_render_timeline_flac_v9", "ocf_normalize_selected_audio",
})


def verify_symbols(output: str) -> None:
    exports = set(re.findall(r"(?m)^\s*[a-fA-F0-9]+\s+T\s+(ocf_[A-Za-z0-9_]+)\s*$", output))
    missing = REQUIRED_EXPORTS - exports
    if missing:
        raise ValueError("Missing current Labs engine exports: " + ", ".join(sorted(missing)))


def verify_engine(engine: Path, sdk: Path) -> None:
    nm = sdk / "ndk/27.1.12297006/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-nm"
    if not engine.is_file() or engine.is_symlink():
        raise ValueError("Expected a regular native library")
    result = subprocess.run([str(nm), "--dynamic", "--defined-only", str(engine)],
                            check=True, text=True, capture_output=True)
    verify_symbols(result.stdout)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("engine", type=Path)
    args = parser.parse_args()
    try:
        verify_engine(args.engine, Path(os.environ["ANDROID_HOME"]))
    except (OSError, KeyError, subprocess.CalledProcessError, ValueError) as exc:
        print("Labs engine ABI rejected: " +
              (str(exc) if isinstance(exc, ValueError) else "verification failed"),
              file=sys.stderr)
        return 1
    print("CURRENT_LABS_ENGINE_ABI_EXPORTS_PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
