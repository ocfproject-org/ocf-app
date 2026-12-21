"""Project complete ordered display cues from exact Core function drafts."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

from ocf_tools.function_text_preview import preview_function
from ocf_tools.locale import LocaleCatalog

HERE = Path(__file__).resolve().parent
REGISTRY = json.loads(HERE.joinpath("private-locale-registry.json").read_bytes())


def project(core, detail, out):
    revision = subprocess.check_output(
        ["git", "-C", str(core), "rev-parse", "HEAD"], text=True
    ).strip()
    if revision != REGISTRY["core_revision"] or subprocess.check_output(
        ["git", "-C", str(core), "status", "--porcelain"]
    ):
        raise ValueError("expected the exact clean Core locale revision")
    catalog = LocaleCatalog(core / "locales")
    raw = detail.read_bytes()
    guides = json.loads(raw)["guides"]
    for locale in REGISTRY["locales"]:
        functions = {}
        for function_id, english in guides.items():
            localized = preview_function(locale, function_id, catalog=catalog)["guide"]
            commands = {row["id"]: row for row in localized["commands"]}
            order = [row["command_id"] for row in english["commands"]]
            if len(order) != len(set(order)) or not set(order) <= commands.keys():
                raise ValueError(f"{locale} {function_id}: locale command identity mismatch")
            functions[function_id] = [
                {"command_id": command, "cue": commands[command]["spoken_cue"]}
                for command in (*order, *(key for key in commands if key not in order))
            ]
        if len(functions) != 59 or sum(map(len, functions.values())) != 74:
            raise ValueError("expected full published Browse coverage")
        data = {
            "schema_version": 1,
            "locale": locale,
            "status": "translation-draft",
            "source_revision": revision,
            "guide_sha256": hashlib.sha256(raw).hexdigest(),
            "functions": functions,
        }
        dest = out / f"browse-cues-{locale}.json"
        dest.write_text(json.dumps(data, ensure_ascii=False, sort_keys=True, indent=2) + "\n", encoding="utf-8")
        print(locale, hashlib.sha256(dest.read_bytes()).hexdigest())


if __name__ == "__main__":
    argument = argparse.ArgumentParser(description=__doc__)
    for name in ("core", "detail", "output"):
        argument.add_argument(name, type=Path)
    args = argument.parse_args()
    project(args.core, args.detail, args.output)
