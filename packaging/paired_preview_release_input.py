"""Validate explicit paired Preview inputs before allowing an unsigned signer handoff."""
import argparse
import hashlib
from pathlib import Path
import re
import shutil

from bundled_changelog import verify_notes


# An owner already received a valid in-place Preview at code 2239. GitHub
# releases cannot see it. Advance this floor if another private APK is delivered.
DELIVERED_PREVIEW_FLOOR = 2239


def validate(version, public_code, source, website, changelog, digest):
    match = re.fullmatch(r"0\.1\.0-alpha\.([1-9][0-9]{0,8})", version)
    if match is None:
        raise ValueError("expected an exact numeric Preview version")
    code = 2000 + int(match[1])
    if not 1 <= public_code < code or not DELIVERED_PREVIEW_FLOOR < code:
        raise ValueError("candidate must exceed both public and delivered private Preview")
    if not all(re.fullmatch(r"[0-9a-f]{40}", value) for value in (source, website)):
        raise ValueError("exact App and verified website revisions required")
    if not re.fullmatch(r"[0-9a-f]{64}", digest) or hashlib.sha256(changelog).hexdigest() != digest:
        raise ValueError("frozen changelog digest mismatch")
    verify_notes(changelog, version)
    return code


def export_unsigned(output, apk, receipt, changelog):
    # mkdir is exclusive; never overwrite an earlier signer handoff.
    output.mkdir(mode=0o700)
    try:
        for name, path in (
            ("unsigned-preview.apk", apk),
            ("receipt.json", receipt),
            ("CHANGELOG.md", changelog),
        ):
            with (output / name).open("xb") as stream, path.open("rb") as source:
                shutil.copyfileobj(source, stream)
        with (output / "SHA256SUMS.txt").open("x", encoding="ascii") as checksums:
            for path in sorted(output.iterdir()):
                if path.name != "SHA256SUMS.txt":
                    checksums.write(f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.name}\n")
    except BaseException:
        shutil.rmtree(output)
        raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("public_code", type=int)
    parser.add_argument("source")
    parser.add_argument("website")
    parser.add_argument("changelog", type=Path)
    parser.add_argument("changelog_sha256")
    parser.add_argument("verified_copy", type=Path)
    parser.add_argument("--export", nargs=3, metavar=("NEW_DIRECTORY", "VERIFIED_UNSIGNED_APK", "RECEIPT"))
    args = parser.parse_args()
    data = args.changelog.read_bytes()
    validate(args.version, args.public_code, args.source, args.website, data, args.changelog_sha256)
    if args.export:
        export_unsigned(*map(Path, args.export), args.changelog)
    else:
        with args.verified_copy.open("xb") as stream:
            stream.write(data)


if __name__ == "__main__":
    main()
