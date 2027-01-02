# SPDX-License-Identifier: Apache-2.0
"""Exact reviewed compound compact notes for one complete Play window.

The ordinary admission route invokes this only after every single review
passes but their combined notes still exceed the cap. Each input must already
be a verified applicable all-locale occurrence group, and its ordinary
per-bullet reviewed compact receipt must validate. An exact compound review
can consolidate overlapping claims into one concise bullet, but may not
discard any source portions, occurrence, or locale. Hashes prove binding
and coverage, not semantic equivalence; the compact text is explicitly
reviewed. Distinct review location and no fallback on invalid content.
"""
import re

from publisher import Hold, canonical, decode, require, sha
import cumulative_compact as single

SCOPE = "reviewed-cumulative-play-compound-only-not-embedded"
DIRECTORY = "release-notes/play-cumulative-compound"
MAX_BYTES = 131072
MAX_MEMBERS = 80
MAX_CLAIMS = 80


def member_hashes(groups):
    require(isinstance(groups, list) and 0 < len(groups) <= MAX_MEMBERS,
            "Missing or oversized applicable compound members")
    hashes = []
    refs = []
    for group in groups:
        require(isinstance(group, dict) and set(group) == {"occurrences", "values"}
                and isinstance(group["occurrences"], list) and group["occurrences"],
                "Invalid applicable compound member")
        hashes.append(single.original_hashes(group["values"]))
        refs.extend(single.checked_reference(ref) for ref in group["occurrences"])
    require(len({canonical(h) for h in hashes}) == len(hashes)
            and len(set(refs)) == len(refs),
            "Duplicate compound original or occurrence")
    keys = [(r["version"], r["index"]) for group in groups for r in group["occurrences"]]
    require(len(set(keys)) == len(keys), "Ambiguous compound occurrence")
    return hashes


def manifest_path(groups):
    return DIRECTORY + "/" + sha(canonical(member_hashes(groups))) + ".json"


def verify_member_review(member, group, hashes, path, raw, authored_proof):
    keys = {"original_sha256", "references"}
    require(isinstance(member, dict)
            and set(member) in (keys, keys | {"authored_fragment"})
            and member["original_sha256"] == hashes
            and isinstance(member["references"], list)
            and len(member["references"]) <= 200,
            "Compound member identity or reference allowlist differs")
    allowed = [single.checked_reference(ref) for ref in member["references"]]
    actual = [single.checked_reference(ref) for ref in group["occurrences"]]
    require(len(set(allowed)) == len(allowed)
            and set(allowed) <= set(actual)
            and len({(ref["version"], ref["index"]) for ref in member["references"]}) == len(allowed),
            "Unexpected, duplicate or unverified compound member occurrence")
    selector = member.get("authored_fragment")
    if "authored_fragment" in member:
        require(isinstance(selector, dict) and set(selector) == {"name", "source_sha256"}
                and isinstance(selector["name"], str) and single.FRAGMENT.fullmatch(selector["name"])
                and isinstance(selector["source_sha256"], str)
                and single.HEX.fullmatch(selector["source_sha256"]),
                "Invalid compound authored fragment selector")
    receipts = []
    for ref, key in zip(group["occurrences"], actual):
        if key in allowed:
            continue
        require(selector is not None and authored_proof is not None,
                "Missing exact reviewed compound occurrence")
        # The original per-bullet proof is validated separately. For a
        # self-authored compound receipt bind the actual immutable fragment
        # and the *compound* bytes in that occurrence's own source.
        proof = authored_proof.verify_fragment(selector, ref, group["values"])
        require(isinstance(proof, dict) and proof.get("reference") == ref
                and proof.get("fragment") == selector["name"]
                and proof.get("fragment_sha256") == selector["source_sha256"]
                and authored_proof.blob(ref["source"], path, MAX_BYTES) == raw,
                "Missing byte-identical immutable authored compound occurrence")
        receipts.append(proof)
    return receipts


def validate(raw, groups, *, compact_loader, authored_proof=None):
    """Require complete exact membership, occurrence and locale claim partition."""
    require(isinstance(raw, bytes) and 0 < len(raw) <= MAX_BYTES,
            "Invalid compound compact manifest size")
    try:
        manifest = decode(raw)
    except (ValueError, UnicodeError):
        raise Hold("Malformed compound compact manifest") from None
    hashes = member_hashes(groups)
    path = manifest_path(groups)
    require(isinstance(manifest, dict) and set(manifest) == {"schema", "scope", "members", "claims"}
            and type(manifest["schema"]) is int and manifest["schema"] == 1 and manifest["scope"] == SCOPE
            and isinstance(manifest["members"], list) and len(manifest["members"]) == len(groups)
            and isinstance(manifest["claims"], list) and 0 < len(manifest["claims"]) <= MAX_CLAIMS,
            "Compound manifest missing/extra members or invalid schema")
    require(callable(compact_loader), "Ordinary per-bullet compact review required")
    members = []
    for member, group, original in zip(manifest["members"], groups, hashes):
        # Never use compound notes to conceal an absent/invalid ordinary review.
        _, ordinary_receipt = compact_loader(group["occurrences"], group["values"])
        require(isinstance(ordinary_receipt, dict)
                and ordinary_receipt.get("original_sha256") == original
                and ordinary_receipt.get("occurrences") == group["occurrences"]
                and isinstance(ordinary_receipt.get("manifest_sha256"), str)
                and single.HEX.fullmatch(ordinary_receipt["manifest_sha256"])
                and isinstance(ordinary_receipt.get("compact_sha256"), str)
                and single.HEX.fullmatch(ordinary_receipt["compact_sha256"]),
                "Missing exact ordinary per-bullet review")
        authored = verify_member_review(member, group, original, path, raw, authored_proof)
        members.append({"original_sha256": original, "occurrences": group["occurrences"],
                        "ordinary_compact_review": ordinary_receipt,
                        "authored_occurrences": authored})
    collected = [{lang: [] for lang in single.LOCALES} for _ in groups]
    written = {lang: [] for lang in single.LOCALES}
    seen = set()
    claims = []
    for claim in manifest["claims"]:
        require(isinstance(claim, dict) and set(claim) == {"id", "source", "compact"}
                and isinstance(claim["id"], str) and single.CLAIM.fullmatch(claim["id"])
                and claim["id"] not in seen
                and isinstance(claim["source"], list) and 0 < len(claim["source"]) <= MAX_MEMBERS,
                "Missing, malformed or duplicate compound claim")
        seen.add(claim["id"])
        touched = set()
        for part in claim["source"]:
            require(isinstance(part, dict) and set(part) == {"member", "text"}
                    and type(part["member"]) is int and 0 <= part["member"] < len(groups)
                    and part["member"] not in touched,
                    "Invalid or duplicate source partition in compound claim")
            touched.add(part["member"])
            texts = single.checked_locale_parts(part["text"])
            for lang in single.LOCALES:
                collected[part["member"]][lang].append(texts[lang])
        compact = single.checked_locale_parts(claim["compact"])
        require(all(text.startswith("• ") and text == text.strip() for text in compact.values()),
                "Compound claim requires one complete concise locale bullet")
        for lang, text in compact.items():
            written[lang].append(text)
        claims.append({"id": claim["id"], "members": sorted(touched)})
    require(all("".join(collected[index][lang]) == group["values"][lang]
                for index, group in enumerate(groups) for lang in single.LOCALES),
            "Compound claims do not cover each complete original member exactly once")
    notes = {lang: "\n".join(parts) for lang, parts in written.items()}
    require(all(0 < len(note) <= 500
                and len(note) <= len("\n".join(g["values"][lang] for g in groups))
                for lang, note in notes.items()),
            "Complete compound applicable notes exceed 500 characters")
    return notes, {"schema": 1, "scope": SCOPE, "manifest_sha256": sha(raw),
                   "members": members, "claims": claims, "compact_sha256": sha(canonical(notes))}


def read_reviewed(product, control, groups, *, regular_read, compact_loader, authored_proof=None):
    path = manifest_path(groups)
    try:
        raw = regular_read(product, path, MAX_BYTES)
        authoritative = regular_read(control, path, MAX_BYTES)
    except (OSError, ValueError):
        raise Hold("Missing or unsafe complete reviewed compound manifest: " + path) from None
    require(raw == authoritative, "Compound product/control manifest differs")
    return validate(raw, groups, compact_loader=compact_loader, authored_proof=authored_proof)
