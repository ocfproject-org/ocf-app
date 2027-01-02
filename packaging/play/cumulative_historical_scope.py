# SPDX-License-Identifier: Apache-2.0
"""Exact reviewed historical Apple distribution-note scope for Play only.

No original history rewrite, heuristic keyword filtering, current-release
scope replacement or omission of other material. The ordinary frozen release
range and all translated package bytes are verified by admission first.
"""
import re
from publisher import Hold, decode, require, sha, HEX

SCOPE = "reviewed-historical-apple-only-play-not-embedded"
DIRECTORY = "release-notes/play-cumulative-historical-scope"
VERSION = re.compile(r"0[.]1[.]0-alpha[.]([1-9][0-9]{0,8})\Z")
SHA = re.compile(r"[0-9a-f]{40}\Z")
# Narrow source receipt category for explicitly reviewed Apple distribution
# preparation. Naming is an additional constraint, not a semantic decision.
APPLE_DISTRIBUTION = re.compile(r"(?:install|fix)-(?:apple|ios|tvos|macos)-[a-z0-9]+(?:-[a-z0-9]+)*[.]txt\Z")
LOCALES = {"en-US", "es", "pt-BR", "fr", "zh-Hans"}
MAX_BYTES = 32768


def validate(raw, entry, target, source, packs, *, localized, fragment_proof):
    require(isinstance(raw, bytes) and 0 < len(raw) <= MAX_BYTES, "Invalid historical scope manifest size")
    try:
        review = decode(raw)
    except (ValueError, UnicodeError):
        raise Hold("Malformed historical scope manifest") from None
    old, new = VERSION.fullmatch(entry.version), VERSION.fullmatch(target)
    require(old and new and int(old[1]) < int(new[1]), "Historical scope cannot exclude current/future release")
    require(SHA.fullmatch(entry.source) and SHA.fullmatch(entry.previous) and entry.source != entry.previous,
            "Historical scope lacks immutable verified source range")
    exact = localized.parse_release_notes(entry.markdown)
    original = source.get(entry.version)
    require(set(exact) == {entry.version} and original == exact[entry.version]
            and original["title"] == entry.version + " — public prerelease", "Historical scope full public chapter differs")
    fingerprint = localized.fingerprint(original["title"], original["blocks"])
    require(isinstance(review, dict) and set(review) ==
            {"schema", "scope", "version", "source", "previous", "source_sha256", "excluded"}
            and type(review["schema"]) is int and review["schema"] == 1 and review["scope"] == SCOPE
            and review["version"] == entry.version and review["source"] == entry.source
            and review["previous"] == entry.previous and review["source_sha256"] == fingerprint
            and isinstance(review["excluded"], list) and 1 <= len(review["excluded"]) <= 80,
            "Historical scope is not bound to exact immutable release chapter")
    require(set(packs) == LOCALES - {"en-US"}, "Missing exact localized scope packs")
    blocks = {"en-US": original["blocks"]}
    for lang, pack in packs.items():
        localized.validate(source, pack, lang, [entry.version])
        blocks[lang] = pack["notes"][entry.version]["blocks"]
    indices = [i for i, block in enumerate(blocks["en-US"]) if block.startswith("• ")]
    require(all([i for i, block in enumerate(blocks[lang]) if block.startswith("• ")] == indices
                for lang in blocks), "Historical scope localized bullet alignment differs")
    seen, exclusions = set(), []
    for row in review["excluded"]:
        require(isinstance(row, dict) and set(row) == {"index", "reason", "original_sha256", "source_fragment"}
                and type(row["index"]) is int and row["index"] in indices and row["index"] not in seen
                and row["reason"] == "apple-only" and isinstance(row["original_sha256"], dict)
                and set(row["original_sha256"]) == LOCALES, "Invalid, duplicate or non-Apple historical scope")
        selector = row["source_fragment"]
        require(isinstance(selector, dict) and set(selector) == {"name", "source_sha256"}
                and isinstance(selector["name"], str) and APPLE_DISTRIBUTION.fullmatch(selector["name"])
                and isinstance(selector["source_sha256"], str) and HEX.fullmatch(selector["source_sha256"]),
                "Historical scope requires an explicitly reviewed Apple distribution fragment")
        index = row["index"]
        seen.add(index)
        values = {lang: texts[index] for lang, texts in blocks.items()}
        require(row["original_sha256"] == {lang: sha(text.encode("utf-8")) for lang, text in values.items()},
                "Historical scope original locale bullet hashes differ")
        ref = {"source": entry.source, "version": entry.version, "source_sha256": fingerprint, "index": index}
        proof = fragment_proof.verify_fragment(selector, ref, values)
        require(isinstance(proof, dict) and proof.get("reference") == ref
                and proof.get("previous") == entry.previous and proof.get("fragment") == selector["name"]
                and proof.get("fragment_sha256") == selector["source_sha256"],
                "Missing exact immutable reviewed Apple distribution fragment proof")
        exclusions.append({**row, "source_review": proof})
    return {"schema": 1, "scope": SCOPE, "version": entry.version, "source": entry.source,
            "previous": entry.previous, "source_sha256": fingerprint, "manifest_sha256": sha(raw),
            "excluded": sorted(exclusions, key=lambda row: row["index"])}


def load(product, control, entry, target, source, packs, primary, *, localized, regular_read, fragment_proof):
    require(VERSION.fullmatch(entry.version), "Invalid historical scope path")
    relative = f"{DIRECTORY}/{entry.version}.json"

    def present(root):
        # Absence is the only no-op; dangling parent/file symlinks fail closed.
        cursor = root
        require(not cursor.is_symlink(), "Unsafe historical scope root")
        for part in relative.split("/"):
            cursor = cursor / part
            require(not cursor.is_symlink(), "Unsafe historical scope path")
            if cursor.exists() and cursor != root / relative:
                require(cursor.is_dir(), "Unsafe historical scope directory")
        return cursor.exists()

    product_present, control_present = present(product), present(control)
    if not product_present and not control_present:
        return primary
    require(product_present and control_present, "Historical scope product/control missing counterpart")
    require(primary is None, "Historical scope conflicts with original immutable source scope")
    try:
        raw = regular_read(product, relative, MAX_BYTES)
        authoritative = regular_read(control, relative, MAX_BYTES)
    except (OSError, ValueError):
        raise Hold("Missing or unsafe reviewed historical scope") from None
    require(raw == authoritative, "Historical scope product/control manifests differ")
    return validate(raw, entry, target, source, packs, localized=localized, fragment_proof=fragment_proof)
