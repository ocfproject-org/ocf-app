# SPDX-License-Identifier: Apache-2.0
"""Prove a reviewed compact fragment was authored in each exact release range.

The admission caller supplies only independently verified public history
entries. No provider reads, mutable checkout data, or release SHA guesses.
"""
import re
import subprocess

from cumulative_compact import FRAGMENT, LOCALES, MAX_MANIFEST, SHA, manifest_path
from publisher import Hold, decode, require, sha

REGISTRY = "release-notes/localized-fragments.json"
LEGACY = "release-notes/localized-chapters.json"
FRAGMENTS = "release-notes/fragments/"
MAX_REVIEW = 4 * 1024 * 1024
HEADINGS = {"feature": "New features", "fix": "Fixes", "locale": "Language updates",
            "install": "Installation and updates"}


class AuthoredSourceProof:
    def __init__(self, repo, entries, *, localized, parse_legacy):
        self.repo = repo
        self.entries = tuple(entries)
        self.localized = localized
        self.parse_legacy = parse_legacy

    def git(self, *args):
        try:
            return subprocess.check_output(["git", "--no-replace-objects", "-C", str(self.repo), *args],
                                           stderr=subprocess.DEVNULL)
        except (OSError, subprocess.CalledProcessError):
            raise Hold("Immutable authored compact source unavailable") from None

    def blob(self, source, path, limit):
        require(SHA.fullmatch(source), "Invalid immutable compact source")
        row = self.git("ls-tree", "-z", source, "--", path)
        if not row:
            return None
        match = re.fullmatch(rb"100644 blob ([a-f0-9]{40})\t" + re.escape(path.encode()) + rb"\0", row)
        require(match is not None, "Unsafe immutable authored compact blob")
        oid = match[1].decode()
        size = self.git("cat-file", "-s", oid).strip()
        require(re.fullmatch(rb"[0-9]+", size) and 0 < int(size) <= limit,
                "Missing, empty or oversized immutable authored compact blob")
        data = self.git("cat-file", "blob", oid)
        require(len(data) == int(size), "Immutable authored compact blob changed")
        return data

    @staticmethod
    def heading(blocks, index):
        return next((block for block in reversed(blocks[:index]) if block in HEADINGS.values()), None)

    def registry_review(self, source, selector, text, values):
        raw = self.blob(source, REGISTRY, MAX_REVIEW)
        if raw is None:
            return None, False
        try:
            manifest = decode(raw)
        except (ValueError, UnicodeError):
            raise Hold("Malformed immutable compact fragment review registry") from None
        require(isinstance(manifest, dict) and set(manifest) == {"schema", "fragments"}
                and type(manifest["schema"]) is int and manifest["schema"] == 1
                and isinstance(manifest["fragments"], dict) and bool(manifest["fragments"]),
                "Invalid immutable compact fragment review registry")
        records = manifest["fragments"]
        if selector["name"] not in records:
            return None, True
        record = records[selector["name"]]
        require(isinstance(record, dict) and set(record) == {"source_sha256", "text", "locales"}
                and record["source_sha256"] == selector["source_sha256"] and record["text"] == text
                and isinstance(record["locales"], dict) and set(record["locales"]) == LOCALES - {"en-US"}
                and all(isinstance(record["locales"][lang], str)
                        and "• " + record["locales"][lang] == values[lang] for lang in record["locales"]),
                "Immutable authored fragment registry differs from exact frozen locale bullets")
        return sha(raw), True

    def legacy_review(self, source, blocks, heading, values, *, registry_present):
        raw = self.blob(source, LEGACY, MAX_REVIEW)
        if raw is None:
            return None
        try:
            templates = self.parse_legacy(raw)
        except (ValueError, KeyError, TypeError, UnicodeError):
            raise Hold("Malformed immutable legacy compact chapter review") from None
        matches = []
        for chapter in templates.values():
            for index, block in enumerate(chapter["blocks"]):
                if block != values["en-US"] or self.heading(chapter["blocks"], index) != heading:
                    continue
                require(all(chapter["locales"][lang]["blocks"][index] == values[lang]
                            for lang in LOCALES - {"en-US"}),
                        "Immutable legacy compact review differs from exact frozen locale bullets")
                matches.append(chapter["blocks"] == blocks)
        # Before the strict compositional registry, staging required an exact
        # whole chapter. After activation a reviewed old literal can compose
        # with newer registered bullets, but unknown current text never can.
        if not matches or not (registry_present or any(matches)):
            return None
        return sha(raw), "legacy-whole-chapter" if any(matches) else "legacy-composed-literal"

    def verify_fragment(self, selector, ref, values):
        """Exact immutable fragment addition and all-locale authored review.

        This proves literal source identity, never a semantic channel choice.
        Compact admission additionally requires the historical compact blob.
        """
        matches = [row for row in self.entries if row.version == ref["version"]]
        require(len(matches) == 1 and matches[0].source == ref["source"],
                "Authored compact occurrence is not the exact verified public entry")
        entry = matches[0]
        source, previous = entry.source, entry.previous
        require(SHA.fullmatch(source) and SHA.fullmatch(previous) and previous != source,
                "Invalid authored compact first-parent source range")
        parents = self.git("rev-list", "--first-parent", "--max-count=10000", source).decode().splitlines()
        require(parents and parents[0] == source and previous in parents[1:],
                "Authored compact baseline is not an earlier first-parent source")
        parsed = self.localized.parse_release_notes(entry.markdown)
        require(set(parsed) == {entry.version}, "Authored compact chapter is not the exact verified public entry")
        original = parsed[entry.version]
        blocks, index = original["blocks"], ref["index"]
        require(original["title"] == entry.version + " — public prerelease"
                and self.localized.fingerprint(original["title"], blocks) == ref["source_sha256"]
                and index < len(blocks) and blocks[index] == values["en-US"]
                and values["en-US"].startswith("• "), "Authored compact reference differs from exact frozen chapter")
        name = selector["name"]
        require(FRAGMENT.fullmatch(name), "Invalid authored compact fragment name")
        heading = HEADINGS[name.split("-", 1)[0]]
        require(self.heading(blocks, index) == heading, "Authored compact fragment category differs from frozen chapter")
        path = FRAGMENTS + name
        require(self.git("diff", "--no-ext-diff", "--no-renames", "--name-status", "-z",
                         previous, source, "--", path) == b"A\0" + path.encode() + b"\0",
                "Authored compact fragment was not added in the exact public release range")
        text = values["en-US"][2:]
        fragment = self.blob(source, path, 4096)
        require(fragment is not None and sha(fragment) == selector["source_sha256"]
                and fragment == (text + "\n").encode(), "Immutable authored compact fragment differs from frozen bullet")
        registry_digest, registry_present = self.registry_review(source, selector, text, values)
        legacy = self.legacy_review(source, blocks, heading, values, registry_present=registry_present)
        require(registry_digest is not None or legacy is not None,
                "Missing exact immutable authored fragment or legacy chapter translation review")
        review_kind, review_digest = ("fragment-registry", registry_digest) if registry_digest is not None else (legacy[1], legacy[0])
        return {"reference": ref, "previous": previous, "fragment": name,
                "fragment_sha256": selector["source_sha256"], "review_kind": review_kind,
                "review_manifest_sha256": review_digest}

    def __call__(self, selector, ref, values, raw_manifest):
        proof = self.verify_fragment(selector, ref, values)
        historical_manifest = self.blob(ref["source"], manifest_path(values), MAX_MANIFEST)
        require(historical_manifest == raw_manifest,
                "Authored compact receipt was not byte-identical in the immutable occurrence source")
        return {**proof, "occurrence_manifest_sha256": sha(raw_manifest)}
