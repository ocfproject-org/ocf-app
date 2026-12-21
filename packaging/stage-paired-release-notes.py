#!/usr/bin/env python3
"""Stage only the exact translated candidate entries; preserve prior records."""
from argparse import ArgumentParser
from hashlib import sha256
import json
from pathlib import Path
import runpy

GATE = runpy.run_path(str(Path(__file__).with_name("check-localized-release-notes.py")))
TAGS = ("es", "pt-BR")


def compose(version, changelog, receipt_bytes, receipt_digest, packs):
    if sha256(receipt_bytes).hexdigest() != receipt_digest:
        raise ValueError("localized notes receipt digest mismatch")
    receipt = json.loads(receipt_bytes)
    if (receipt.get("schema") != 1 or receipt.get("status") != "candidate-only-unreserved"
            or receipt.get("version_name") != version
            or not GATE["RELEASE_ID"].fullmatch(version)
            or "." in version.rsplit("alpha.", 1)[1]
            or receipt.get("version_code") != 2000 + int(version.rsplit("alpha.", 1)[1])
            or receipt.get("changelog_sha256") != sha256(changelog).hexdigest()):
        raise ValueError("candidate notes receipt does not bind the exact version and changelog")
    records = receipt.get("locale_records")
    if not isinstance(records, dict) or set(records) != set(TAGS):
        raise ValueError("both exact localized candidate records are required")
    source = GATE["parse_release_notes"](changelog.decode("utf-8"))
    output = {}
    for tag in TAGS:
        pack = json.loads(packs[tag])
        if version in pack["notes"]:
            raise ValueError(f"refusing to replace an existing {tag} version record")
        pack["notes"][version] = records[tag]
        GATE["validate"](source, pack, tag, [version])
        output[tag] = (json.dumps(pack, ensure_ascii=False, indent=2) + "\n").encode()
    return output


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("changelog", type=Path)
    parser.add_argument("receipt", type=Path)
    parser.add_argument("receipt_digest")
    parser.add_argument("source", type=Path)
    parser.add_argument("stage", type=Path)
    args = parser.parse_args()
    names = {tag: f"release-notes-{tag}.json" for tag in TAGS}
    results = compose(args.version, args.changelog.read_bytes(), args.receipt.read_bytes(),
                      args.receipt_digest, {tag: (args.source / name).read_bytes()
                                            for tag, name in names.items()})
    for tag, blob in results.items():
        (args.stage / names[tag]).write_bytes(blob)
    print("PASS: paired candidate release notes bound to frozen English source")


if __name__ == "__main__":
    main()
