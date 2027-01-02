"""Deterministic, lossless applicable Play notes across verified public chapters."""
from publisher import Hold, require, sha, canonical
from cumulative_compact import MissingReviewedCompact
import re


def render(changelog, packs, c, predecessor, entries, *,
           scope_loader, localized, regions, maintenance, channel_maintenance,
           compact_loader=None, compound_loader=None):
    """No provider access, version guessing, machine translation or feature truncation."""
    current = c["version"]
    lower, upper = predecessor["build"], c["build"]
    source = localized.parse_release_notes(changelog.decode("utf-8"))
    eligible = {}
    for entry in entries:
        require(entry.version not in eligible, "Duplicate cumulative public chapter")
        eligible[entry.version] = entry
    window = {version for version in source
              if re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]{0,8}", version)
              and lower < int(version.rsplit(".", 1)[1]) <= upper}
    require(current in eligible and window == set(eligible),
            "Frozen in-app history is missing or differs from published cumulative chapters")
    require(set(packs) == set(regions) - {"en-US"}, "Incomplete cumulative locale set")
    selected, skipped, reviewed = [], [], []
    seen = {}
    compact_inputs = []
    compact_projection = []
    compound_projection = None
    rendered = {lang: [] for lang in regions}
    had_channel_exclusion = False

    for version in sorted(eligible, key=lambda v: int(v.rsplit(".", 1)[1])):
        entry = eligible[version]
        parsed = localized.parse_release_notes(entry.markdown)
        require(set(parsed) == {version} and source[version] == parsed[version]
                and parsed[version]["title"] == version + " — public prerelease",
                "Frozen cumulative chapter differs from verified release source")
        original = parsed[version]
        fingerprint = localized.fingerprint(original["title"], original["blocks"])
        blocks = {"en-US": original["blocks"]}
        for lang, pack in packs.items():
            localized.validate(source, pack, lang, [version])
            blocks[lang] = pack["notes"][version]["blocks"]

        indices = [i for i, block in enumerate(blocks["en-US"]) if block.startswith("• ")]
        require(bool(indices), "No exact publishable cumulative chapter bullets")
        for lang in blocks:
            require([i for i, b in enumerate(blocks[lang]) if b.startswith("• ")] == indices,
                    "Cumulative translated bullet alignment changed")
            require(all(0 < len(blocks[lang][i]) <= 500
                        and not re.search(r"[<>]|https?://|[\x00-\x08\x0b\x0c\x0e-\x1f]", blocks[lang][i])
                        for i in indices), "Cumulative release note bullet is invalid for Play")
        scope = scope_loader(entry)
        excluded = {row["index"] for row in scope["excluded"]} if scope is not None else set()
        require(excluded <= set(indices) and
                (scope is None or scope["source_sha256"] == fingerprint),
                "Cumulative channel scope is not source-bound")
        had_channel_exclusion |= bool(excluded)
        is_maintenance = original["blocks"] == maintenance
        reviewed.append({"version": version, "source": entry.source,
                         "source_sha256": fingerprint, "maintenance": is_maintenance,
                         "channel_scope": scope})
        for i in indices:
            ref = {"version": version, "index": i}
            if i in excluded:
                skipped.append({**ref, "reason": "reviewed-channel-exclusion"})
            elif is_maintenance:
                skipped.append({**ref, "reason": "maintenance-only"})
            else:
                values = {lang: blocks[lang][i] for lang in regions}
                value = tuple(values.values())
                occurrence = {**ref, "source": entry.source, "source_sha256": fingerprint}
                if value in seen:
                    # Exact duplicate identity is still bound to its own
                    # reviewed occurrence when compact coverage is needed.
                    seen[value]["occurrences"].append(occurrence)
                    skipped.append({**ref, "reason": "identical-all-locale-bullet"})
                    continue
                group = {"occurrences": [occurrence], "values": values}
                seen[value] = group
                compact_inputs.append(group)
                selected.append(ref)
                for lang, text in values.items():
                    rendered[lang].append(text)

    if selected:
        texts = {lang: "\n".join(rendered[lang]) for lang in regions}
        kind = "source-bound-cumulative-complete"
        if any(len(text) > 500 for text in texts.values()) and compact_loader is not None:
            # Every unique applicable full bullet must have reviewed coverage.
            # No per-language selection, truncation, fallback, or omission.
            compact = {lang: [] for lang in regions}
            missing = []
            for group in compact_inputs:
                try:
                    notes, receipt = compact_loader(group["occurrences"], group["values"])
                except MissingReviewedCompact as error:
                    # Report every missing exact reviewed occurrence in one
                    # read-only admission, before any provider credential or intent.
                    # Never treat an absent or unsafe manifest as an omission.
                    missing.append(str(error))
                    continue
                require(set(notes) == set(regions) and all(isinstance(t, str) and 0 < len(t) <= 500 for t in notes.values()),
                        "Invalid complete reviewed compact cumulative coverage")
                for lang, text in notes.items():
                    compact[lang].append(text)
                compact_projection.append(receipt)
            require(not missing, "Pre-allocation cumulative note review needed:\n" + "\n".join(missing))
            require(len(compact_projection) == len(selected), "Missing reviewed compact cumulative coverage")
            texts = {lang: "\n".join(compact[lang]) for lang in regions}
            kind = "source-bound-cumulative-compact-complete"
            # Exactly reviewed compound projection only after every ordinary
            # per-bullet manifest passed. Missing/invalid compound coverage holds.
            if any(len(text)>500 for text in texts.values()) and compound_loader is not None:
                texts, compound_projection=compound_loader(compact_inputs)
                require(isinstance(compound_projection,dict)
                        and isinstance(compound_projection.get("members"),list)
                        and [m.get("occurrences") for m in compound_projection["members"]]==[g["occurrences"] for g in compact_inputs]
                        and compound_projection.get("compact_sha256")==sha(canonical(texts)),
                        "Missing complete compound proof")
                kind = "source-bound-cumulative-compound-complete"
    elif had_channel_exclusion:
        texts = dict(channel_maintenance)
        kind = "source-bound-cumulative-channel-maintenance"
    else:
        # Every published chapter was exact maintenance, so the version-bound
        # current staged maintenance bullet already says precisely what is true.
        require(source[current]["blocks"] == maintenance, "No exact cumulative note coverage")
        texts = {"en-US": maintenance[2],
                 **{lang: pack["notes"][current]["blocks"][2] for lang, pack in packs.items()}}
        selected = [{"version": current, "index": 2}]
        skipped = [row for row in skipped if
                   not (row["version"] == current and row["index"] == 2)]
        kind = "source-bound-cumulative-maintenance"
    require(set(texts) == set(regions) and all(0 < len(text) <= 500 for text in texts.values()),
            "Cumulative applicable Play notes exceed 500 characters; reviewed complete coverage required")
    result = [{"language": regions[lang], "text": texts[lang]} for lang in regions]
    projection = {"schema": 1, "scope": "all-applicable-published-chapters-since-play-predecessor",
                  "predecessor": predecessor, "target": current, "chapters": reviewed,
                  "selected": selected, "skipped": skipped,
                  "notes_sha256": sha(canonical(result))}
    if compact_projection:
        projection["compact"] = compact_projection
    if compound_projection is not None:projection["compound"]=compound_projection
    return result, projection, kind
