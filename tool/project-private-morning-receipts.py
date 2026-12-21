import hashlib, json, re, sys
from pathlib import Path
from ocf_tools.locale import LocaleCatalog
from ocf_tools.function_text_preview import preview_function

REGISTRY = json.loads(
    Path(__file__).with_name("private-locale-registry.json").read_text(encoding="utf-8")
)
PINS = {tag: REGISTRY["core_revision"] for tag in sorted(REGISTRY["locales"])}
PREFIX = {tag: row["prefix"].lower() for tag, row in REGISTRY["locales"].items()}
APP = REGISTRY["app_revision"]
APP_SHA = "ff23a290c950895b69ddcb046586f14339ba9256222ae233ec8e1a0235894935"
SOURCE = "22e65458a575e0a876a46f5d76b779521f758dc4"


def digest(x):
    return hashlib.sha256(x).hexdigest()


def require(x, error):
    if not x:
        raise ValueError(error)


def encode(x):
    return (json.dumps(x, sort_keys=True, indent=2, ensure_ascii=False) + "\n").encode()


def main(root):
    en_blob = (root / "morning-cues.json").read_bytes()
    require(digest(en_blob) == APP_SHA, "English Morning cue authority mismatch")
    en = json.loads(en_blob)
    require(
        en["schema"] == 1 and len(en["subjects"]) == 59 and len(en["originals"]) == 65,
        "unexpected English coverage",
    )
    require(len({r["command"] for r in en["originals"]}) == 65, "duplicate original ID")
    for loc, core in PINS.items():
        catalog = LocaleCatalog(root / "core" / "locales")
        require(not catalog.problems, loc + " published locale validation issues")
        subjects = []
        for fid, e in sorted(en["subjects"].items()):
            guide = e["guide"]
            require(
                guide["commit"] == SOURCE and guide["locale"] == "en-US",
                fid + " canonical guide mismatch",
            )
            fields = guide["snapshot"]["fields"]
            canonical = {
                k.split(".")[1]: v
                for k, v in fields.items()
                if k.endswith(".role") and v in {"activation", "mode"}
            }
            preview = preview_function(loc, fid, catalog=catalog)["guide"]
            translated = {
                r["id"]: r
                for r in preview["commands"]
                if r["role"] in {"activation", "mode"}
            }
            require(
                canonical.keys() == translated.keys(),
                fid + " role/ID coverage mismatch",
            )
            rows = []
            for command, role in sorted(canonical.items()):
                row = translated[command]
                require(row["role"] == role, fid + " changed command role")
                cue = row["spoken_cue"]
                display = row["display_cue"]
                require(
                    cue
                    and cue.strip() == cue
                    and isinstance(display, str)
                    and display.strip() == display,
                    fid + " invalid cue",
                )
                require(
                    re.split(r"[-\s]", cue.lower())[0] == PREFIX[loc],
                    fid + " unexpected locale-native prefix",
                )
                require(
                    cue != fields[f"command.{command}.spoken_cue"],
                    fid + " unchanged English spoken cue",
                )
                rows.append(
                    {
                        "command_id": command,
                        "role": role,
                        "spoken_cue": cue,
                        "display_cue": display,
                    }
                )
            subjects.append(
                {"function_id": fid, "title": preview["title"], "commands": rows}
            )
        count = sum(len(x["commands"]) for x in subjects)
        require(
            count == 62
            and len({c["command_id"] for s in subjects for c in s["commands"]}) == 62,
            loc + " incomplete eligible cue projection",
        )
        blob = encode(
            {
                "schema": "ocf-private-morning-cue-preview/v1",
                "status": "provisional",
                "locale": loc,
                "core_revision": core,
                "app_revision": APP,
                "english_asset_sha256": APP_SHA,
                "canonical_guide_source": SOURCE,
                "official_originals_localized": False,
                "subjects": subjects,
            }
        )
        (root / "out" / f"morning-cues-{loc}.json").write_bytes(blob)
        print(loc, len(subjects), count, digest(blob))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
