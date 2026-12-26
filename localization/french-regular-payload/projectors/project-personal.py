import hashlib, importlib.util, json, os, re, sys
from collections import defaultdict
from pathlib import Path
import yaml

REGISTRY = json.loads(
    Path(__file__).with_name("private-locale-registry.json").read_text(encoding="utf-8")
)


def sha(x):
    return hashlib.sha256(x).hexdigest()


def req(b, m):
    if not b:
        raise ValueError(m)


def yaml_read(p):
    return yaml.safe_load(p.read_bytes())


def json_bytes(x):
    return (json.dumps(x, ensure_ascii=False, sort_keys=True, indent=2) + "\n").encode()


def main(d):
    source = d / "app" / "assets/personal/en-US.json"
    en = source.read_bytes()
    req(
        sha(en) == "fbd4553eab68d4988d7d77342c2fa47ef35e220cc15d05b6df0a26f624f7ce8c",
        "English SHA mismatch",
    )
    app = json.loads(en)
    timing = {
        f["id"]: [
            (e["id"], s["id"], e["prompt"])
            for s in f["sections"]
            for e in s["events"]
            if e.get("prompt") is not None
        ]
        for f in app["functions"]
    }
    req(len(timing) == len(app["functions"]) == 59, "unexpected catalog")
    keys = {k for ev in timing.values() for _, _, k in ev}
    req(
        sum(map(len, timing.values())) == 2556 and len(keys) == 235,
        "timing coverage mismatch",
    )
    HELD = {
        "hplus.optional.affirmation.gateway",
        "hplus.optional.affirmation.synccreation",
    }
    req(not keys & HELD, "held resources in frozen input")
    from ocf_tools.locale import LocaleCatalog
    from ocf_tools.function_text_preview import preview_function
    from ocf_tools.cue_templates import scan, validate_contract, reject_unexpanded
    from ocf_tools.shared_state_cues import load as load_registry

    spec = importlib.util.spec_from_file_location(
        "app_projector", d / "app" / "tool/project-personal-draft.py"
    )
    projector = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(projector)
    receipt = {
        "schema": "ocf-local-private-locale-projection-receipt/v1",
        "app_revision": REGISTRY["app_revision"],
        "english_asset_sha256": sha(en),
        "shared_revision": "OCF-SHARED-SESSION-003",
        "excluded_held_keys": sorted(HELD),
        "locales": {},
    }
    for loc in sorted(REGISTRY["locales"]):
        revision = REGISTRY["core_revision"]
        core = d / "core"
        catalog = LocaleCatalog(core / "locales")
        req(not catalog.problems, loc + " locale catalog problems")
        registry = load_registry(core)
        req(
            registry["narration_revision"] == receipt["shared_revision"],
            "shared registry revision mismatch",
        )
        localized = core / "locales" / loc
        english = core / "locales" / "en-US"
        named = "shared-session-003.yaml"
        files = {p.name: yaml_read(p) for p in sorted(localized.glob("*.yaml"))}
        en_files = {p.name: yaml_read(p) for p in sorted(english.glob("*.yaml"))}
        named_local = files[named]["entries"]
        named_en = en_files[named]["entries"]
        req(
            set(named_en) - set(named_local) == HELD
            and not set(named_local) - set(named_en),
            loc + " named resource keys mismatch",
        )
        maps = defaultdict(list)
        for fn, data in files.items():
            for key, row in data.get("entries", {}).items():
                if key in keys:
                    maps[key].append(fn)
        req(set(maps) == keys, loc + " missing localized keys")
        dup = {k: v for k, v in maps.items() if len(v) > 1}
        req(
            len(dup) == 12 and all(named in v for v in dup.values()),
            loc + " ambiguous shared resources",
        )
        symbols = set()
        anchors = {}

        def shared_text(key, row, anchor_rows, locale, allowed_status):
            req(
                row["status"] in allowed_status and not row.get("variables"),
                locale + " invalid shared status or variables " + key,
            )
            text = row["text"]
            contract = row.get("cue_template")
            if contract is not None:
                validate_contract(contract)
                req(
                    set(contract) == {"shared_state", "allowed"}
                    and contract["shared_state"] == registry["id"],
                    "invalid shared state selector: " + key,
                )
                parts = scan(text)
                used = {p["symbol"] for p in parts if "symbol" in p}
                req(
                    len(used) == 1 and used == set(contract["allowed"]),
                    "invalid shared state use " + key,
                )
                symbol = next(iter(used))
                auth = registry["cues"][symbol]
                req(
                    key in auth["authorized_resources"]
                    and auth["spoken_key"] == auth["display_key"],
                    "unauthorized resource " + key,
                )
                anchor = anchor_rows[auth["spoken_key"]]
                req(
                    anchor["status"] in allowed_status
                    and not anchor.get("variables")
                    and not anchor.get("cue_template"),
                    "invalid literal anchor " + key,
                )
                literal = anchor["text"]
                req(
                    literal.strip() and "{" not in literal and "}" not in literal,
                    "invalid anchor text " + key,
                )
                if locale == loc:
                    symbols.add(symbol)
                    anchors[symbol] = literal
                text = "".join(p["text"] if "text" in p else literal for p in parts)
            req(bool(text.strip()), locale + " empty shared resource " + key)
            reject_unexpanded(text)
            return text

        previews = {
            fid: preview_function(loc, fid, catalog=catalog) for fid in sorted(timing)
        }
        texts = {}
        origins = {}
        for key in sorted(keys):
            path = named if key in named_local else maps[key][0]
            origins[key] = path
            if key.startswith("hplus.function."):
                fid = key.split(".")[2].upper()
                hits = [
                    e["text"]
                    for e in previews[fid]["script_sections"]
                    if e["key"] == key
                ]
                if hits:
                    req(len(hits) == 1, loc + " ambiguous function-owned lookup " + key)
                    text = hits[0]
                else:
                    # The timed app corpus may use a function-owned alert outside the function-only exporter sequence.
                    # Only use a literal extra when it belongs to the same validated authoring file.
                    author = previews[fid]["source"]["file"]
                    req(
                        path == author and files[path]["function_id"] == fid,
                        "invalid voice alert owner " + key,
                    )
                    row = files[path]["entries"][key]
                    req(
                        row["status"] == "draft"
                        and not row.get("cue_template")
                        and not row.get("variables"),
                        loc + " unresolved voice alert " + key,
                    )
                    text = row["text"]
                    req(bool(text.strip()), loc + " empty voice alert " + key)
                    reject_unexpanded(text)
                    req(
                        en_files[path]["entries"][key]["text"]
                        == app["prompts"][key]["text"],
                        "frozen English extra drift " + key,
                    )
            else:
                data = files[path]
                req(
                    data["locale"] == loc and data["domain"] == "narration",
                    loc + " invalid shared source " + key,
                )
                text = shared_text(
                    key, data["entries"][key], named_local, loc, {"draft"}
                )
                canonical = shared_text(
                    key,
                    en_files[path]["entries"][key],
                    named_en,
                    "en-US",
                    {"canonical", "reviewed"},
                )
                req(
                    canonical == app["prompts"][key]["text"],
                    "frozen English shared drift " + key,
                )
            req(
                text != app["prompts"][key]["text"] or (loc, key, text) in {
                    ("fr", "hplus.shared.relaxation.short.six", "Six."),
                    ("fr", "focus.count.six", "Six."),
                    ("fr", "hplus.shared.focus10.enter", "10"),
                    ("fr", "hplus.shared.focus11.open", "11"),
                },
                loc + " identical English text " + key,
            )
            texts[key] = text
        req(
            symbols == {"state.access.open", "state.access.close"}
            and len(set(anchors.values())) == 2,
            loc + " invalid shared anchors",
        )
        providers = d / ("providers-" + loc)
        providers.mkdir()
        manifest = {"locale": loc, "core_revision": revision, "functions": []}
        for fid, events in timing.items():
            f = {
                "schema": "ocf-complete-session-text-preview/v1",
                "status": "provisional",
                "scope": "default-narration-text-only",
                "production_authorized": False,
                "official_audio_available": False,
                "locale": loc,
                "function_id": fid,
                "template": {
                    "id": app["template"]["id"],
                    "revision": receipt["shared_revision"],
                },
                "events": [
                    {"id": event, "section": section, "key": key, "text": texts[key]}
                    for event, section, key in events
                ],
            }
            raw = json_bytes(f)
            (providers / (fid + ".json")).write_bytes(raw)
            manifest["functions"].append(
                {
                    "id": fid,
                    "title": previews[fid]["guide"]["title"],
                    "sha256": sha(raw),
                }
            )
        output = projector.project(manifest, providers)
        final = json.loads(output)
        req(
            not final["production_authorized"]
            and not final["official_audio_available"]
            and final["status"] == "provisional",
            "unexpected privilege",
        )
        req(len(final["functions"]) == 59, "projection function count")
        for f in final["functions"]:
            req(
                f["status"] == "ready-for-text-preview"
                and [(e["event"], e["section"], e["key"]) for e in f["events"]]
                == timing[f["id"]],
                "timing drift " + f["id"],
            )
            for e in f["events"]:
                req(
                    e["locale"] == loc
                    and e["text"] == texts[e["key"]]
                    and e["revision"] == sha(e["text"].encode()),
                    "app prompt revision drift " + f["id"],
                )
        (d / "deliver" / (loc + ".json")).write_bytes(output)
        receipt["locales"][loc] = {
            "core_revision": revision,
            "artifact_sha256": sha(output),
            "artifact_bytes": len(output),
            "ready": len(final["functions"]),
            "gated": 0,
            "prompt_keys": len(keys),
            "event_occurrences": sum(map(len, timing.values())),
            "duplicate_prompt_keys_bound_to_named_revision": len(dup),
            "provider_manifest_sha256": sha(json_bytes(manifest)),
            "source_file_hashes": {
                f: sha((localized / f).read_bytes())
                for f in sorted(set(origins.values()) | {named})
            },
        }
    req(source.read_bytes() == en, "English asset mutated")
    (d / "deliver" / "receipt.json").write_bytes(json_bytes(receipt))
    for loc, r in receipt["locales"].items():
        print(
            loc,
            r["ready"],
            r["gated"],
            r["prompt_keys"],
            r["event_occurrences"],
            r["artifact_bytes"],
            r["artifact_sha256"],
        )


if __name__ == "__main__":
    main(Path(sys.argv[1]))
