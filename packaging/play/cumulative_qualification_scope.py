# SPDX-License-Identifier: Apache-2.0
"""Review-only exact historical local QA exclusions, not a production route.

The allowlist below is one reviewed literal, not a name/keyword classifier.
Do not invoke this module in admission until its separate policy is reviewed.
It cannot omit a mixed privacy, feature, ABI compatibility or availability
bullet, even under an approved-looking fragment filename. No source or
historical release bytes are modified.
"""
import re

from publisher import Hold, decode, require, sha

SCOPE = "reviewed-historical-local-qa-only-play-not-embedded"
DIRECTORY = "release-notes/play-cumulative-qualification-scope"
VERSION = re.compile(r"0[.]1[.]0-alpha[.]([1-9][0-9]{0,8})\Z")
SHA = re.compile(r"[0-9a-f]{40}\Z")
LOCALES = {"en-US", "es", "pt-BR", "fr", "zh-Hans"}
MAX_BYTES = 32768
# Pure local synthetic build preparation, not a distribution claim.
REVIEWED = {
    "install-local-sources-package-qualification.txt": (
        "acd41c455a179ce650c7e5f6830efa6d1666a8abfb385d37233a627911bda87e",
        "Prepare separate unsigned Android Sources package qualification builds with a synthetic version and explicit local-only marker. These builds are not eligible for signing or release; ordinary protected release admission is unchanged.",
    ),
}


def validate(raw, entry, target, source, packs, *, localized, fragment_proof):
    """Validate one explicitly reviewed QA-only historical occurrence."""
    require(isinstance(raw, bytes) and 0 < len(raw) <= MAX_BYTES,
            "Invalid local QA scope manifest size")
    try:
        manifest = decode(raw)
    except (ValueError, UnicodeError):
        raise Hold("Malformed local QA scope manifest") from None
    old, new = VERSION.fullmatch(entry.version), VERSION.fullmatch(target)
    require(old and new and int(old[1]) < int(new[1]),
            "Local QA scope cannot exclude current/future release")
    require(SHA.fullmatch(entry.source) and SHA.fullmatch(entry.previous)
            and entry.source != entry.previous, "Missing immutable local QA source range")
    parsed = localized.parse_release_notes(entry.markdown)
    original = source.get(entry.version)
    require(set(parsed) == {entry.version} and original == parsed[entry.version]
            and original["title"] == entry.version + " — public prerelease",
            "Local QA scope full public chapter differs")
    fingerprint = localized.fingerprint(original["title"], original["blocks"])
    require(isinstance(manifest, dict) and set(manifest) ==
            {"schema", "scope", "version", "source", "previous", "source_sha256", "excluded"}
            and type(manifest["schema"]) is int and manifest["schema"] == 1
            and manifest["scope"] == SCOPE and manifest["version"] == entry.version
            and manifest["source"] == entry.source and manifest["previous"] == entry.previous
            and manifest["source_sha256"] == fingerprint
            and isinstance(manifest["excluded"], list) and len(manifest["excluded"]) == 1,
            "Local QA scope is not bound to exact immutable release")
    require(set(packs) == LOCALES - {"en-US"}, "Missing exact local QA locale packs")
    blocks = {"en-US": original["blocks"]}
    for lang, pack in packs.items():
        localized.validate(source, pack, lang, [entry.version])
        blocks[lang] = pack["notes"][entry.version]["blocks"]
    indices = [i for i, b in enumerate(blocks["en-US"]) if b.startswith("• ")]
    require(all([i for i, b in enumerate(blocks[lang]) if b.startswith("• ")] == indices
                for lang in blocks), "Local QA locale bullet alignment differs")
    row = manifest["excluded"][0]
    require(isinstance(row, dict) and set(row) ==
            {"index", "reason", "source_fragment", "original_sha256"}
            and type(row["index"]) is int and row["index"] in indices
            and row["reason"] == "local-qualification-only",
            "Invalid local QA exclusion")
    selector = row["source_fragment"]
    require(isinstance(selector, dict) and set(selector) == {"name", "source_sha256"}
            and isinstance(selector["name"], str) and selector["name"] in REVIEWED, "Unreviewed local QA fragment")
    digest, literal = REVIEWED[selector["name"]]
    require(selector["source_sha256"] == digest and sha((literal + "\n").encode()) == digest,
            "Local QA fragment digest differs from reviewed literal")
    index = row["index"]
    values = {lang: text[index] for lang, text in blocks.items()}
    require(values["en-US"] == "• " + literal, "Local QA literal contains unreviewed material")
    require(row["original_sha256"] == {lang: sha(value.encode()) for lang, value in values.items()},
            "Local QA locale bullet hashes differ")
    ref = {"source": entry.source, "version": entry.version,
           "source_sha256": fingerprint, "index": index}
    proof = fragment_proof.verify_fragment(selector, ref, values)
    require(isinstance(proof, dict) and proof.get("reference") == ref
            and proof.get("previous") == entry.previous
            and proof.get("fragment") == selector["name"]
            and proof.get("fragment_sha256") == digest,
            "Missing exact immutable reviewed local QA fragment proof")
    return {"schema": 1, "scope": SCOPE, "version": entry.version, "source": entry.source,
            "previous": entry.previous, "source_sha256": fingerprint,
            "manifest_sha256": sha(raw), "excluded": [{**row, "source_review": proof}]}
