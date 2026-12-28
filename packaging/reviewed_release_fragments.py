"""Strict append-only authored release copy, with exact localized text."""
import hashlib
import json
from pathlib import Path
import re
import unicodedata

REVIEW_PATH = "release-notes/localized-fragments.json"
FRAGMENTS = "release-notes/fragments/"
NAME = re.compile(r"(feature|fix|locale|install)-[a-z0-9]+(?:-[a-z0-9]+)*\.txt")
LOCALES = ("es", "pt-BR", "fr", "zh-Hans")
GROUPS = ("New features", "Fixes", "Language updates", "Installation and updates")
PLAIN = re.compile(r"(?:\b[a-z][a-z0-9+.-]*://|\bwww\.)", re.I)
VAGUE = re.compile(r"^(?:maintenance(?: release)?[.!]?|no (?:user-facing |visible |app )?changes[.!]?|bug fixes(?: and (?:performance )?improvements)?[.!]?|various (?:fixes|improvements)[.!]?|minor (?:fixes|changes|updates)[.!]?|(?:internal|general) (?:updates|changes|improvements)[.!]?)$", re.I)
LABELS = {
    "es": ("— prelanzamiento público", "Versión de prueba.", "Novedades", "Correcciones", "Actualizaciones de idioma", "Instalación y actualizaciones"),
    "pt-BR": ("— pré-lançamento público", "Versão de teste.", "Novidades", "Correções", "Atualizações de idioma", "Instalação e atualizações"),
    "fr": ("— préversion publique", "Version de test.", "Nouveautés", "Corrections", "Mises à jour linguistiques", "Installation et mises à jour"),
    "zh-Hans": ("— 公开预发行版", "测试版本。", "新增功能", "修复", "语言更新", "安装与更新"),
}

def unique(pairs):
    result = {}
    for k,v in pairs:
        if k in result:
            raise ValueError("Duplicate reviewed release-fragment key: " + k)
        result[k] = v
    return result


def specific(text, limit):
    if (not isinstance(text, str) or not text or text != text.strip()
            or len(text) > limit or len(text) < 12 or "**" in text or PLAIN.search(text)
            or any(unicodedata.category(c).startswith("C") or c in "\u2028\u2029" for c in text)):
        return False
    # Reject the conventional fallback and other empty boilerplate. This is a
    # structural gate, not a substitute for human semantic review.
    return not VAGUE.fullmatch(text) and "no user-facing app changes" not in text.lower()


def parse(raw):
    data = json.loads(raw, object_pairs_hook=unique)
    if not isinstance(data, dict) or set(data) != {"schema", "fragments"} or type(data["schema"]) is not int or data["schema"] != 1 or not isinstance(data["fragments"], dict):
        raise ValueError("Invalid reviewed localized fragments manifest")
    result = data["fragments"]
    if not result:
        raise ValueError("Empty reviewed localized fragments manifest")
    seen = set()
    for name, record in result.items():
        if (not NAME.fullmatch(name) or not isinstance(record, dict)
                or set(record) != {"source_sha256", "text", "locales"} or not specific(record["text"], 280)
                or record["text"] in seen
                or not isinstance(record["locales"], dict) or set(record["locales"]) != set(LOCALES)
                or not all(specific(t, 498) for t in record["locales"].values())):
            raise ValueError("Invalid, vague or duplicate reviewed release fragment: " + name)
        # Verify canonical source bytes (one terminal LF). The Git/blob or
        # archive copy is checked against these exact bytes separately.
        if record["source_sha256"] != hashlib.sha256((record["text"] + "\n").encode()).hexdigest():
            raise ValueError("Reviewed release fragment digest mismatch: " + name)
        seen.add(record["text"])
    return result


def check_bytes(records, read):
    for name, record in records.items():
        if read(FRAGMENTS + name) != (record["text"] + "\n").encode():
            raise ValueError("Actual release fragment differs from reviewed text: " + name)
    return records


def load(root):
    path = root / REVIEW_PATH
    if path.is_symlink() or path.parent.is_symlink():
        raise ValueError("Refusing symlinked release review manifest")
    if not path.exists():
        return {}
    if not path.is_file() or not 0 < path.stat().st_size <= 4*1024*1024:
        raise ValueError("Invalid release review manifest file")
    def read(relative):
        p = root / relative
        if p.is_symlink() or p.parent.is_symlink() or not p.is_file():
            raise ValueError("Missing or unsafe release fragment: " + relative)
        return p.read_bytes()
    return check_bytes(parse(path.read_bytes()), read)


def translate(blocks, reviewed, locale, legacy_chapters=()):
    """Only exact reviewed bullet text + fixed headings; no guessed translations."""
    labels = LABELS[locale]
    translated = {"Test release.":labels[1], **dict(zip(GROUPS, labels[2:]))}
    bullets = {"• " + item["text"]: "• " + item["locales"][locale]
               for item in reviewed.values()}
    # Existing exact whole-chapter reviews can cover an older fragment in a
    # mixed range after publication races. Reuse only unambiguous literal
    # bullet pairs (not arbitrary paragraphs or approximate translation).
    conflicts = set()
    for chapter in legacy_chapters:
        for en, translated_bullet in zip(chapter["blocks"], chapter["locales"][locale]["blocks"]):
            if not en.startswith("• ") or not translated_bullet.startswith("• "):
                continue
            if en in bullets and bullets[en] != translated_bullet:
                conflicts.add(en)
            else:
                bullets[en] = translated_bullet
    for en in conflicts:
        bullets.pop(en, None)
    if not blocks or blocks[0] != "Test release.":
        return None
    for block in blocks:
        if block not in translated and block not in bullets:
            return None
    if not any(b in bullets for b in blocks):
        return None
    return {"title_suffix": labels[0], "blocks": [translated[b] if b in translated else bullets[b] for b in blocks]}


def validate_delta(base_records, source_records, fragment_changes):
    """Each actual publishable change has newly authored, exact translated notes."""
    if any(source_records.get(k) != v for k,v in base_records.items()):
        raise ValueError("Existing reviewed release fragment records cannot be edited or removed")
    added = set(source_records) - set(base_records)
    expected = set()
    for status, path in fragment_changes:
        if status != "A" or not path.startswith(FRAGMENTS) or not NAME.fullmatch(path[len(FRAGMENTS):]):
            raise ValueError("Reviewed release fragments may only be added once")
        expected.add(path[len(FRAGMENTS):])
    if not expected or expected != added:
        raise ValueError("This release needs a new specific reviewed note and all four translations; add a fragment and matching record")
