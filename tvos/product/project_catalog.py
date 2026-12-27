#!/usr/bin/env python3
# SPDX-License-Identifier: Apache-2.0
"""Project only reviewed bundled public OCF guide text into the native TV catalog.

No network, recording URL, download token, transcript, private Labs content or
new translation is admitted. The normal app's exact locale pins are the source
of truth; published English and existing provisional text remain unchanged.
"""
from pathlib import Path
import argparse
import hashlib
import json
import re

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
LOCALES = ("en-US", "es", "pt-BR", "fr", "zh-Hans")
INDEX = "assets/catalog/documentation-index.json"
GUIDES = "assets/catalog/function-guides.json"
PREFIX = "assets/catalog/function-locales-draft/"
UNSAFE = re.compile(r"[\x00-\x08\x0b-\x1f\x7f\u202a-\u202e\u2066-\u2069]")
CATEGORIES = {
    "es": dict(zip(("automation", "body", "cognition", "communication", "emergency", "emotion", "experimental", "foundation", "lifestyle", "performance", "sensory", "sleep"), ("Automatización", "Cuerpo", "Cognición", "Comunicación", "Emergencia", "Emoción", "Experimental", "Fundamentos", "Estilo de vida", "Rendimiento", "Sensorial", "Sueño"))),
    "pt-BR": dict(zip(("automation", "body", "cognition", "communication", "emergency", "emotion", "experimental", "foundation", "lifestyle", "performance", "sensory", "sleep"), ("Automação", "Corpo", "Cognição", "Comunicação", "Emergência", "Emoção", "Experimental", "Fundamentos", "Estilo de vida", "Desempenho", "Sensorial", "Sono"))),
    "fr": dict(zip(("automation", "body", "cognition", "communication", "emergency", "emotion", "experimental", "foundation", "lifestyle", "performance", "sensory", "sleep"), ("Automatisation", "Corps", "Cognition", "Communication", "Urgence", "Émotion", "Expérimental", "Fondations", "Mode de vie", "Performance", "Sensoriel", "Sommeil"))),
    "zh-Hans": dict(zip(("automation", "body", "cognition", "communication", "emergency", "emotion", "experimental", "foundation", "lifestyle", "performance", "sensory", "sleep"), ("自动化", "身体", "认知", "沟通", "应急", "情绪", "实验", "基础", "生活方式", "表现", "感官", "睡眠"))),
}
# Same literal localized preparation instructions and cue-mention projection as
# lib/regular_guide_preview.dart; no additional native cue prefix introduced.
PREPARATION = {
    "es": "Completa el Aprendizaje de preparación antes de usar cualquier función de OCF. Solo quienes ya hayan aprendido con la pista oficial de preparación de Human Plus pueden omitirlo.",
    "pt-BR": "Conclua o Aprendizado de preparação antes de usar qualquer função do OCF. Apenas quem já aprendeu com a faixa oficial de preparação do Human Plus pode pular essa etapa.",
    "fr": "Terminez l’apprentissage de la préparation avant d’utiliser une fonction OCF. Seules les personnes ayant déjà appris l’exercice de préparation officiel Human Plus peuvent passer cette étape.",
    "zh-Hans": "使用任何 OCF 功能前，请完成准备学习。只有已经掌握官方 Human Plus 准备录音的人才可以跳过此步骤。",
}
MENTIONS = {"Plus Food Less": "OCF-CMD-BOD-010-FOOD-LESS", "Plus Empathize": "OCF-CMD-EMO-003-PRIMARY", "Plus Manifest": "OCF-CMD-EXP-001-PRIMARY", "Plus Cancel": "OCF-CMD-EXP-002-CANCEL", "Plus Release": "OCF-CMD-EXP-002-RELEASE", "Plus Intuition": "OCF-CMD-EXP-006-PRIMARY", "Plus Inflate": "OCF-CMD-EXP-007-PRIMARY", "Plus Deflate": "OCF-CMD-EXP-007-DEFLATE"}
PATTERN = re.compile(r"\b(?:" + "|".join(map(re.escape, MENTIONS)) + r")\b")


def require(value, message):
    if not value:
        raise ValueError(message)


def unique(pairs):
    data = {}
    for key, value in pairs:
        require(key not in data, "duplicate JSON key")
        data[key] = value
    return data


def read(path):
    require(path.is_file() and not path.is_symlink(), f"invalid source: {path}")
    raw = path.read_bytes()
    require(0 < len(raw) <= 8 * 1024 * 1024, f"invalid size: {path}")
    return raw


def decode(raw):
    return json.loads(raw, object_pairs_hook=unique)


def check_text(value, max_len=4000):
    require(isinstance(value, str) and len(value) <= max_len and not UNSAFE.search(value), "unsafe guide text")
    return value


def rows_by_id(rows, key):
    out = {}
    for row in rows:
        ident = row[key]
        require(ident not in out, "duplicate stable ID")
        out[ident] = row
    return out


def project(root=ROOT):
    pins = decode(read(root / "packaging/regular-locale-pins.json"))
    require(tuple(pins["locale_order"]) == LOCALES[1:], "unexpected admitted locale set")
    receipt = {}

    def exact(rel, source=None):
        raw = read(root / (source or rel))
        digest = hashlib.sha256(raw).hexdigest()
        require(digest == (pins["english"] | pins["localized"])[rel], f"unpinned guide asset: {rel}")
        receipt[rel] = digest
        return decode(raw)

    metadata = exact(INDEX)
    detail = exact(GUIDES)
    index = rows_by_id(metadata["functions"], "function_id")
    guides = detail["guides"]
    source = metadata["source_commit"]
    require(source == detail["source"] and len(index) == 59 and set(index) == set(guides), "guide/index identity mismatch")
    canonical_commands = {}
    english_categories = {}
    for ident, row in index.items():
        g = guides[ident]
        require(row["title"] == g["title"] and row["description"] == g["description"], "guide metadata mismatch")
        english_categories[row["primary_category"]] = row["primary_category_label"]
        for cmd in g["commands"]:
            cid = cmd["command_id"]
            require(cid not in canonical_commands, "duplicate command")
            canonical_commands[cid] = (ident, cmd)
    require(len(canonical_commands) == 73, "canonical command count changed; review native catalog")
    result = {}
    for locale in LOCALES:
        if locale == "en-US":
            titles = index
            render = lambda value: check_text(value)
            display = {cid: cmd["cue"] for cid, (_, cmd) in canonical_commands.items()}
            prose = {}
            supplemental = {}
            categories = english_categories
            preparation = detail["preparation"]
        else:
            def localized(prefix):
                rel = f"{PREFIX}{prefix}{locale}.json"
                source_rel = (f"localization/zh-hans-regular-payload/{rel}" if locale == "zh-Hans" else
                              f"localization/browse-cue-drafts/browse-cues-{locale}.json" if prefix == "browse-cues-" else rel)
                d = exact(rel, source_rel)
                require(d["locale"] == locale and d["schema_version"] == 1 and d["status"] == "translation-draft", "unexpected locale identity")
                return d
            names = localized("")
            require(names["source"]["sha256"] == receipt[INDEX] and names["source"]["catalog_source_commit"] == source, "title source mismatch")
            titles = rows_by_id(names["functions"], "function_id")
            require(set(titles) == set(index), "incomplete locale titles")
            browse = localized("browse-cues-")
            require(browse["guide_sha256"] == receipt[GUIDES] and set(browse["functions"]) == set(index), "browse cue identity mismatch")
            display = {}
            for ident, cue_rows in browse["functions"].items():
                expected = [c["command_id"] for c in guides[ident]["commands"]]
                if ident == "OCF-FND-001": expected.append("OCF-CMD-FND-001-ACCESS-CLOSE")
                require([r["command_id"] for r in cue_rows] == expected, "browse cue order mismatch")
                for cue in cue_rows:
                    require(cue["command_id"] not in display and bool(cue["cue"]), "duplicate/empty display cue")
                    display[cue["command_id"]] = check_text(cue["cue"])
            def render(value):
                return PATTERN.sub(lambda m: display[MENTIONS[m.group(0)]], check_text(value))
            prose_pack = localized("cue-prose-")
            supplemental_pack = localized("guide-supplement-")
            for pack in (prose_pack, supplemental_pack):
                require(pack["source_commit"] == source and pack["guide_sha256"] == receipt[GUIDES] and pack["source_locale"] == "en-US", "prose source mismatch")
            prose = rows_by_id(prose_pack["commands"], "command_id")
            supplemental = rows_by_id(supplemental_pack["fields"], "address")
            require(set(prose) == set(canonical_commands), "incomplete localized command prose")
            categories = CATEGORIES[locale]
            preparation = PREPARATION[locale]
        require(set(categories) == set(english_categories), "category coverage mismatch")

        def field(address, value):
            if locale == "en-US": return check_text(value)
            pair = supplemental[address]
            require(pair["source"] == value, "localized guide source drift")
            return render(pair["translation"])

        functions = []
        for ident, row in index.items():
            g = guides[ident]
            base = f"/guides/{ident}"
            commands = []
            for cmd in g["commands"]:
                cid = cmd["command_id"]
                values = {k: cmd[k] for k in ("usage", "explanation") if cmd[k]}
                values.update({f"step_{i+1}": step for i, step in enumerate(cmd["steps"])})
                if locale == "en-US":
                    words = {k: check_text(v) for k, v in values.items()}
                else:
                    p = prose[cid]
                    require(p["function_id"] == ident and p["spoken_cue_do_not_translate"] == cmd["cue"] and p["status_do_not_change"] == cmd["status"] and set(p["text"]) == set(values), "command provenance mismatch")
                    words = {}
                    for key, value in values.items():
                        require(p["text"][key]["source"] == value, "cue procedure source mismatch")
                        words[key] = render(p["text"][key]["translation"])
                commands.append({"id": cid, "displayCue": display[cid], "spokenCue": cmd["cue"], "primary": cmd["primary"], "status": cmd["status"], "usage": words.get("usage", ""), "explanation": words.get("explanation", ""), "steps": [words[f"step_{i+1}"] for i in range(len(cmd["steps"]))]})
            functions.append({"id": ident, "category": row["primary_category"], "title": check_text(titles[ident]["title"]), "description": check_text(titles[ident]["description"]), "commands": commands, "tip": field(base + "/tip", g["tip"]) if g.get("tip") else "", "duration": [field(f"{base}/duration/{i}", v) for i, v in enumerate(g["duration"])], "related": [{"id": item["id"], "reason": field(f"{base}/related/{i}/reason", item["reason"])} for i, item in enumerate(g["related"])]})
        result[locale] = {"provisionalText": locale != "en-US", "preparation": check_text(preparation), "categories": [{"id": key, "title": val} for key, val in sorted(categories.items())], "functions": functions}
    return (json.dumps({"schema": 1, "source": source, "sourceHashes": receipt, "locales": result}, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n").encode()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    path = HERE / "Resources/Catalog.json"
    contents = project()
    if args.check:
        require(read(path) == contents, "stale or changed native public catalog")
    else:
        path.write_bytes(contents)


if __name__ == "__main__":
    main()
