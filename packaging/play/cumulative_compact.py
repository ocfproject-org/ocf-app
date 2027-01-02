# SPDX-License-Identifier: Apache-2.0
"""Reviewed compact projection for a whole exact aligned cumulative bullet.

No automated summarization. Each original locale is fully partitioned into
reviewed semantic claims, with one nonempty localized concise counterpart
per claim. Source receipts, exact original hashes and reviewed occurrence
allowlists bind all applicable original text. Human semantic review is still
required: a hash proves identity and complete segmentation, not translation.
"""
from publisher import Hold, canonical, decode, require, sha, HEX
import re

SCOPE = "reviewed-cumulative-play-bullet-only-not-embedded"
DIRECTORY = "release-notes/play-cumulative-compact"
MAX_MANIFEST = 32768
LOCALES = {"en-US", "es", "pt-BR", "fr", "zh-Hans"}
REF_KEYS = {"source", "version", "source_sha256", "index"}
VERSION = re.compile(r"0[.]1[.]0-alpha[.][1-9][0-9]{0,8}\Z")
SHA = re.compile(r"[0-9a-f]{40}\Z")
CLAIM = re.compile(r"[a-z][a-z0-9-]{1,63}\Z")
FRAGMENT = re.compile(r"(?:feature|fix|locale|install)-[a-z0-9]+(?:-[a-z0-9]+)*\.txt\Z")
BAD_TEXT = re.compile(r"[<>]|https?://|[\x00-\x1f\x7f]", re.I)


def original_hashes(values):
    require(isinstance(values, dict) and set(values) == LOCALES
            and all(isinstance(v, str) and 0 < len(v) <= 500 for v in values.values()),
            "Compact cumulative original locales are invalid")
    return {lang: sha(text.encode("utf-8")) for lang, text in values.items()}


def manifest_path(values):
    return DIRECTORY + "/" + sha(canonical(original_hashes(values))) + ".json"


def checked_reference(ref):
    require(isinstance(ref, dict) and set(ref) == REF_KEYS
            and isinstance(ref["source"], str) and SHA.fullmatch(ref["source"])
            and isinstance(ref["version"], str) and VERSION.fullmatch(ref["version"])
            and isinstance(ref["source_sha256"], str) and HEX.fullmatch(ref["source_sha256"])
            and type(ref["index"]) is int and 0 <= ref["index"] < 1024,
            "Invalid compact cumulative reviewed source reference")
    return canonical(ref)


def checked_locale_parts(parts):
    require(isinstance(parts, dict) and set(parts) == LOCALES
            and all(isinstance(v, str) and v.strip() and len(v) <= 500
                    and not BAD_TEXT.search(v) for v in parts.values()),
            "Compact cumulative claim has missing or unsafe locale text")
    return parts


def validate(raw, refs, values, *, authored_proof=None):
    require(isinstance(raw, bytes) and 0 < len(raw) <= MAX_MANIFEST,
            "Missing, empty or oversized reviewed cumulative compact manifest")
    try:
        manifest = decode(raw)
    except (ValueError, UnicodeError) as error:
        raise Hold("Malformed reviewed cumulative compact manifest") from error
    hashes = original_hashes(values)
    keys = {"schema", "scope", "original_sha256", "references", "claims"}
    require(isinstance(manifest, dict) and type(manifest.get("schema")) is int
            and manifest["schema"] in (1, 2)
            and set(manifest) == (keys if manifest["schema"] == 1 else keys | {"authored_fragment"})
            and manifest["scope"] == SCOPE and manifest["original_sha256"] == hashes,
            "Compact cumulative manifest is not bound to exact all-locale original text")
    selector = manifest.get("authored_fragment")
    if manifest["schema"] == 2:
        require(isinstance(selector, dict) and set(selector) == {"name", "source_sha256"}
                and isinstance(selector["name"], str) and FRAGMENT.fullmatch(selector["name"])
                and isinstance(selector["source_sha256"], str) and HEX.fullmatch(selector["source_sha256"]),
                "Invalid authored compact fragment selector")
    reviewed = manifest["references"]
    require(isinstance(reviewed, list) and len(reviewed) <= 200
            and (manifest["schema"] == 2 or bool(reviewed)),
            "Missing compact cumulative reviewed reference allowlist")
    allowed = [checked_reference(r) for r in reviewed]
    require(len(set(allowed)) == len(allowed)
            and len({(r["version"], r["index"]) for r in reviewed}) == len(reviewed),
            "Duplicate or ambiguous compact cumulative reviewed source reference")
    actual = [checked_reference(r) for r in refs]
    require(actual and len(set(actual)) == len(actual)
            and len({(r["version"], r["index"]) for r in refs}) == len(refs),
            "Missing or duplicate exact reviewed compact cumulative occurrence")
    authored = []
    for ref, key in zip(refs, actual):
        if key in allowed:
            continue
        require(manifest["schema"] == 2 and callable(authored_proof),
                "Missing exact reviewed compact cumulative occurrence")
        proof = authored_proof(selector, ref, values, raw)
        require(isinstance(proof, dict) and proof.get("reference") == ref
                and proof.get("fragment") == selector["name"]
                and proof.get("fragment_sha256") == selector["source_sha256"],
                "Missing exact immutable authored compact occurrence proof")
        authored.append(proof)
    claims = manifest["claims"]
    require(isinstance(claims, list) and 0 < len(claims) <= 32,
            "Missing compact cumulative claim coverage")
    source_parts = {lang: [] for lang in LOCALES}
    compact_parts = {lang: [] for lang in LOCALES}
    seen = set()
    for part in claims:
        require(isinstance(part, dict) and set(part) == {"id", "source", "compact"}
                and isinstance(part["id"], str) and CLAIM.fullmatch(part["id"])
                and part["id"] not in seen,
                "Missing, malformed or duplicate compact cumulative claim")
        seen.add(part["id"])
        source = checked_locale_parts(part["source"])
        compact = checked_locale_parts(part["compact"])
        for lang in LOCALES:
            source_parts[lang].append(source[lang])
            compact_parts[lang].append(compact[lang])
    require(all("".join(source_parts[lang]) == values[lang] for lang in LOCALES),
            "Compact cumulative claims do not cover complete original locale text")
    notes = {lang: "".join(compact_parts[lang]) for lang in values}
    require(all(text.startswith("• ") and text == text.strip()
                and 0 < len(text) <= min(500, len(values[lang]))
                and not BAD_TEXT.search(text)
                for lang, text in notes.items()),
            "Compact cumulative bullet is not one valid concise reviewed locale note")
    require(any(notes[l] != values[l] for l in notes),
            "Reviewed compact cumulative bullet supplies no concise projection")
    projection = {"manifest_sha256": sha(raw), "original_sha256": hashes,
                  "occurrences": refs, "claims": [part["id"] for part in claims],
                  "compact_sha256": sha(canonical(notes))}
    if manifest["schema"] == 2:
        projection["authored_occurrences"] = authored
    return notes, projection


class MissingReviewedCompact(Hold):
    """No usable manifest in the exact product/control pair; safe review path only."""
    def __init__(self, relative, refs):
        self.relative = relative
        self.occurrences = [str(ref["version"]) + ":" + str(ref["index"]) for ref in refs]
        super().__init__("Missing or unsafe exact reviewed compact cumulative manifest: " + relative
                         + " (" + ", ".join(self.occurrences) + ")")


def read_reviewed(product, control, refs, values, *, regular_read, authored_proof=None):
    relative = manifest_path(values)
    try:
        raw = regular_read(product, relative, MAX_MANIFEST)
        authoritative = regular_read(control, relative, MAX_MANIFEST)
    except (OSError, ValueError) as error:
        raise MissingReviewedCompact(relative, refs) from error
    require(raw == authoritative, "Compact cumulative product and control manifests differ")
    return validate(raw, refs, values, authored_proof=authored_proof)
