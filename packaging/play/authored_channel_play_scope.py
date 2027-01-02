# SPDX-License-Identifier: Apache-2.0
"""Authored exact non-Android Play note classifications, reviewed before freeze.

No keyword-based exclusions. A classification must be present in the actual
immutable chapter source and bind an added fragment and every localized whole
bullet. Existing version-bound historical scope remains separate and intact.
"""
from cumulative_compact import FRAGMENT, LOCALES, original_hashes
from publisher import Hold, HEX, decode, require, sha

PATH = "release-notes/play-authored-channel-scope.json"
SCOPE = "reviewed-authored-platform-only-play-not-embedded"
MAX_BYTES = 32768


def load(entry, source, packs, primary, *, localized, fragment_proof):
    raw = fragment_proof.blob(entry.source, PATH, MAX_BYTES)
    if raw is None:
        return primary
    try:
        manifest = decode(raw)
    except (ValueError, UnicodeError) as error:
        raise Hold("Malformed reviewed authored platform scope") from error
    require(isinstance(manifest, dict) and set(manifest) == {"schema", "scope", "fragments"}
            and type(manifest["schema"]) is int and manifest["schema"] == 1
            and manifest["scope"] == SCOPE and isinstance(manifest["fragments"], dict)
            and 0 < len(manifest["fragments"]) <= 80, "Invalid reviewed authored platform scope")
    exact = localized.parse_release_notes(entry.markdown)
    chapter = source.get(entry.version)
    require(set(exact) == {entry.version} and chapter == exact[entry.version]
            and chapter["title"] == entry.version + " — public prerelease",
            "Authored platform scope chapter differs from exact public source")
    fingerprint = localized.fingerprint(chapter["title"], chapter["blocks"])
    require(set(packs) == LOCALES - {"en-US"}, "Incomplete authored platform scope locales")
    blocks = {"en-US": chapter["blocks"]}
    for lang, pack in packs.items():
        localized.validate(source, pack, lang, [entry.version])
        blocks[lang] = pack["notes"][entry.version]["blocks"]
    indices = [i for i, b in enumerate(blocks["en-US"]) if b.startswith("• ")]
    require(all([i for i, b in enumerate(v) if b.startswith("• ")] == indices
                for v in blocks.values()), "Authored platform scope localization differs")
    seen = set()
    previous = [] if primary is None else primary["excluded"]
    if primary is not None:
        require(primary["source_sha256"] == fingerprint and len({r["index"] for r in previous}) == len(previous),
                "Existing reviewed platform scope differs")
        seen.update(r["index"] for r in previous)
    added = []
    for name, row in manifest["fragments"].items():
        require(isinstance(name, str) and FRAGMENT.fullmatch(name)
                and isinstance(row, dict) and set(row) == {"reason", "source_sha256", "original_sha256"}
                and ((row["reason"] == "apple-only" and name.startswith((
                    "fix-apple-", "fix-ios-", "fix-tvos-", "fix-macos-",
                    "install-apple-", "install-ios-", "install-tvos-", "install-macos-")))
                     or (row["reason"] == "windows-only" and name.startswith(("fix-windows-", "install-windows-"))))
                and isinstance(row["source_sha256"], str)
                and HEX.fullmatch(row["source_sha256"]) and isinstance(row["original_sha256"], dict)
                and set(row["original_sha256"]) == LOCALES
                and all(isinstance(v, str) and HEX.fullmatch(v) for v in row["original_sha256"].values()),
                "Unreviewed authored platform fragment identity")
        # Exact English hash is only a candidate selector, never the proof.
        matches = [i for i in indices if sha(blocks["en-US"][i].encode()) == row["original_sha256"]["en-US"]]
        if not matches:
            continue
        require(len(matches) == 1, "Ambiguous authored platform note occurrence")
        index = matches[0]
        require(index not in seen, "Overlapping reviewed platform note scope")
        values = {lang: text[index] for lang, text in blocks.items()}
        require(original_hashes(values) == row["original_sha256"], "Authored platform locale hashes differ")
        selector = {"name": name, "source_sha256": row["source_sha256"]}
        ref = {"source": entry.source, "version": entry.version, "source_sha256": fingerprint, "index": index}
        proof = fragment_proof.verify_fragment(selector, ref, values)
        require(isinstance(proof, dict) and proof.get("reference") == ref
                and proof.get("previous") == entry.previous and proof.get("fragment") == name
                and proof.get("fragment_sha256") == row["source_sha256"]
                and proof.get("review_kind") == "fragment-registry",
                "Exact added authored platform fragment not verified")
        seen.add(index)
        added.append({"index": index, "reason": row["reason"], "source_fragment": selector,
                      "original_sha256": row["original_sha256"], "source_review": proof})
    if not added:
        return primary
    return {"schema": 1, "scope": SCOPE, "version": entry.version, "source": entry.source,
            "previous": entry.previous, "source_sha256": fingerprint, "manifest_sha256": sha(raw),
            "prior_scope": primary, "excluded": sorted(previous + added, key=lambda r:r["index"])}
