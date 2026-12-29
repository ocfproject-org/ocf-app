#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Sanitize two actual runner pip-inspect graphs for held source qualification.

Run pip inspect --local using the two exact interpreters identified in the
native build. The input files stay on the disposable runner. This helper
never installs packages, downloads wheels, or admits a build for release.
"""
import argparse
import json
import re
from pathlib import Path


def sanitize(snapshot):
    if not isinstance(snapshot, dict) or snapshot.get("version") != "1":
        raise ValueError("Expected pip-inspect schema 1")
    env = snapshot.get("environment")
    if (not isinstance(env, dict) or env.get("platform_system") != "Windows"
            or str(env.get("platform_machine", "")).lower() not in {"amd64", "x86_64"}
            or not re.fullmatch(r"3\.\d+\.\d+", str(env.get("python_full_version", "")))):
        raise ValueError("Expected Windows x64 codegen interpreter")
    installed = snapshot.get("installed")
    if not isinstance(installed, list) or not 1 <= len(installed) <= 128:
        raise ValueError("Invalid bounded installed graph")
    seen = set()
    rows = []
    for item in installed:
        if not isinstance(item, dict) or "direct_url" in item:
            raise ValueError("Direct or editable dependency is not admissible")
        meta = item.get("metadata")
        if not isinstance(meta, dict):
            raise ValueError("Missing package metadata")
        name, version = meta.get("name"), meta.get("version")
        if not isinstance(name, str) or not isinstance(version, str):
            raise ValueError("Invalid package identity")
        name = re.sub(r"[-_.]+", "-", name.lower())
        if (not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", name)
                or not re.fullmatch(r"[0-9][A-Za-z0-9.+!_-]{0,95}", version)
                or name in seen):
            raise ValueError("Unpinned or duplicate package identity")
        seen.add(name)
        requirements = meta.get("requires_dist", [])
        if (not isinstance(requirements, list) or len(requirements) > 256
                or not all(isinstance(r, str) and 0 < len(r) <= 4096
                           and not any(ord(c) < 32 or ord(c) == 127 for c in r)
                           and "@" not in r and "://" not in r and "\\" not in r
                           for r in requirements)):
            raise ValueError("Unsupported or nonportable dependency metadata")
        rows.append({"metadata": {"name": name, "version": version,
                                     "requires_dist": sorted(requirements)}})
    return {"version": "1", "environment": {
        "platform_system": "Windows", "platform_machine": "AMD64",
        "python_full_version": env["python_full_version"]},
        "installed": sorted(rows, key=lambda row: row["metadata"]["name"])}


def load(path):
    if not path.is_file() or path.is_symlink() or not 0 < path.stat().st_size <= 4 * 1024**2:
        raise ValueError("Missing or oversized runner inspection")
    return sanitize(json.loads(path.read_bytes()))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bootstrap", type=Path, required=True)
    parser.add_argument("--codegen", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.bootstrap.resolve() == args.codegen.resolve():
        raise ValueError("Require separate interpreter graphs")
    graphs = {"bootstrap": load(args.bootstrap), "codegen": load(args.codegen)}
    for label, component in (("bootstrap", "virtualenv"), ("codegen", "ply")):
        names = {r["metadata"]["name"] for r in graphs[label]["installed"]}
        if not {"pip", component} <= names:
            raise ValueError("Expected codegen interpreter components are absent")
    output = json.dumps(graphs, sort_keys=True, separators=(",", ":")) + "\n"
    with args.output.open("x", encoding="utf-8", newline="\n") as stream:
        stream.write(output)


if __name__ == "__main__":
    main()
