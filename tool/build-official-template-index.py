#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Join verified OCF-authored template snapshots with a published audio manifest.

This ships text and editor timing, not audio or a private render receipt.
The generator uses the per-asset render source commit, never the export commit.
"""
import argparse
import hashlib
import json
import re
from pathlib import Path


def build(manifest_path, expected_digest, plans):
    original = manifest_path.read_bytes()
    if hashlib.sha256(original).hexdigest() != expected_digest:
        raise ValueError("The manifest does not match the pinned publication digest.")
    manifest = json.loads(original)
    if manifest["schema_version"] != 1 or manifest["repository"] != "ocfproject-org/open-consciousness-functions-audio":
        raise ValueError("Not a supported official publication manifest.")
    catalog = {}
    links = {}
    matched_functions = set()
    for row in manifest["assets"]:
        session = row.get("session", {})
        if row.get("format") != "mp3" or session.get("kind") != "function" or session.get("locale") != "en-US":
            continue
        source = row["provenance"]["render_source_commit"]
        asset = row["asset_id"]
        function_id = session["function_id"]
        if (not re.fullmatch(r"[0-9a-f]{40}", source)
                or not re.fullmatch(r"asset-[0-9a-f]{64}", asset)
                or session.get("edition") != manifest["edition"]
                or asset in links):
            raise ValueError(f"Invalid recording identity for {function_id}.")
        if source not in catalog:
            bundle = json.loads(plans[source].read_text(encoding="utf-8"))
            if bundle["upstreamCommit"] != source or bundle["locale"] != "en-US":
                raise ValueError("A supplied template snapshot does not match its render revision.")
            catalog[source] = bundle
        matches = [entry for entry in catalog[source]["functions"] if entry["id"] == function_id]
        if len(matches) != 1:
            raise ValueError(f"Missing exact authored template for {function_id} at {source}.")
        links[asset] = {"functionId": function_id, "renderRevision": source}
        matched_functions.add((source, function_id))
    if not links or set(catalog) != set(plans) or matched_functions != {
        (source, entry["id"]) for source, data in catalog.items() for entry in data["functions"]
    }:
        raise ValueError("Source-only snapshots and published recordings must match exactly.")
    return {
        "schemaVersion": 1, "tag": manifest["tag"], "edition": manifest["edition"],
        "manifestSha": expected_digest, "exportRevision": manifest["source_commit"],
        "catalogs": catalog, "assets": links,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("manifest_sha")
    parser.add_argument("output", type=Path)
    parser.add_argument("plans", nargs="+", type=Path,
                        help="verified per-revision exports, with the revision as parent folder")
    args = parser.parse_args()
    plans = {p.parent.name: p for p in args.plans}
    if len(plans) != len(args.plans):
        parser.error("Each render revision needs only one snapshot.")
    result = build(args.manifest, args.manifest_sha, plans)
    args.output.write_text(json.dumps(result, ensure_ascii=False, sort_keys=True,
                                      separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"Matched {len(result['assets'])} recordings to {len(result['catalogs'])} exact renders.")


if __name__ == "__main__":
    main()
