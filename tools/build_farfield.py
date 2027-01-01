# SPDX-License-Identifier: Apache-2.0
"""Build a static Farfield SDK and embed only OCF's Quick Play catalog."""

import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

FOCUS = Path(__file__).resolve().parents[1] / "assets" / "focus"
ALIASES = {"focus-11": "focus-11-gamma-theta-pink", "wake-beta": "wake"}


def catalog():
    beds = json.loads((FOCUS / "official-beds.json").read_text())["beds"]
    presets = json.loads((FOCUS / "farfield-presets.json").read_text())["presets"]
    seen = set()
    for row in beds + presets:
        key = f"focus-{row['level']}" if "level" in row else row["id"]
        if not re.fullmatch(r"[a-z0-9-]+", key) or key in seen or row["seconds"] != 1200:
            raise ValueError(f"Unexpected Quick Play entry: {row}")
        seen.add(key)
        yield key


def generate(root):
    sys.path.insert(0, str(root))
    from farfield.native import compile_bed
    from farfield.session import load_session

    keys = list(catalog())
    lines = [
        "#pragma once",
        "#include <cstddef>",
        "#include <string_view>",
        "namespace ocf {",
        "inline constexpr const char* farfield_ids[] = {" +
        ", ".join(json.dumps(key) for key in keys) + "};",
        "struct FarfieldPlan { const unsigned char* data; std::size_t size; };",
        "inline FarfieldPlan farfield_plan(std::string_view id) {",
    ]
    for key in keys:
        session = load_session(root / "presets" / (ALIASES.get(key, key) + ".yaml"))
        if session.sample_rate != 48000:
            raise ValueError(f"{key} must run at 48 kHz")
        plan = compile_bed(session)
        lines.extend([f'  if (id == "{key}") {{', "    static constexpr unsigned char plan[] = {"])
        for start in range(0, len(plan), 24):
            lines.append("      " + ",".join(map(str, plan[start:start + 24])) + ",")
        lines.extend(["    };", "    return {plan, sizeof(plan)};", "  }"])
    return "\n".join(lines + ["  return {nullptr, 0};", "}", "}", ""])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--farfield", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--target", help="Zig target triple (defaults to host)")
    args = parser.parse_args()
    root = args.farfield.resolve(strict=True)
    out = args.output.resolve()
    header = generate(root)
    cmd = ["zig", "build", "-Dstatic=true", "-Doptimize=ReleaseFast", "-Dcpu=baseline",
           "--prefix", str(out)]
    if args.target:
        cmd.append("-Dtarget=" + args.target)
    subprocess.run(cmd, cwd=root, check=True)
    (out / "include" / "ocf_farfield_plans.hpp").write_text(header)
    for name in ("LICENSE", "NOTICE"):
        shutil.copyfile(root / name, out / name)


if __name__ == "__main__":
    main()
