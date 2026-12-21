#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Measure one exact Windows projection and construct its candidate plan."""

import argparse
import json
from pathlib import Path

from portable_locale_admission import (
    LOCALES, confined_file, file_digest, read_json, read_plan,
    required_assets, verify_assets, verify_registry,
)
from stage_windows_portable_locale import REGISTRY, projection_digest, projection_files
from windows_portable_locale_probe import TARGET


def freeze(projection, output, runtime, audio, inventory_sha, version):
    files = projection_files(projection)
    registry = confined_file(projection, REGISTRY)
    content = read_json(registry.read_bytes())
    plan = {
        "schema": 1,
        "status": "provisional",
        "target": TARGET,
        "version": version,
        "locales": list(LOCALES),
        "revisions": {
            "app": runtime, "core": content["core_revision"],
            "audio": audio, "website": audio,
        },
        "registry_sha256": file_digest(registry),
        "inventory_sha256": inventory_sha,
        "assets": {path: file_digest(confined_file(projection, path))
                   for path in sorted(required_assets())},
    }
    verify_registry(plan, registry)
    verify_assets(plan, projection)
    with output.open("xb") as out:
        out.write((json.dumps(plan, ensure_ascii=False, sort_keys=True, indent=2) + "\n").encode())
    plan_sha = file_digest(output)
    read_plan(output, plan_sha)
    return {
        "status": "windows-source-measurement-only",
        "projection_sha256": projection_digest(files),
        "plan_sha256": plan_sha,
        "inventory_sha256": inventory_sha,
        "app_runtime_sha": runtime,
        "canonical_content_app_sha": content["app_revision"],
        "asset_count": len(plan["assets"]),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--projection", required=True, type=Path)
    parser.add_argument("--plan", required=True, type=Path)
    for key in ("runtime", "audio", "inventory-sha256", "version"):
        parser.add_argument(f"--{key}", required=True)
    args = parser.parse_args()
    try:
        result = freeze(args.projection, args.plan, args.runtime, args.audio,
                        args.inventory_sha256, args.version)
    except (OSError, ValueError, KeyError, TypeError) as exc:
        parser.exit(1, f"Windows projection could not freeze: {exc}\n")
    print(json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
