"""Build a non-runnable App script fixture from exact Core private previews."""
import argparse
import hashlib
import json
from pathlib import Path
import re


HELD = {
    "hplus.optional.affirmation.gateway",
    "hplus.optional.affirmation.synccreation",
}


def _remember_prompt(prompts, key, identity, text, revision):
    """Match the reader's one exact text and source revision per prompt key."""
    first_id, first_text, first_revision = prompts.setdefault(
        key, (identity, text, revision)
    )
    if (first_text, first_revision) != (text, revision):
        # The key and IDs have already passed the catalogue identity checks.
        # Do not include unpublished narration in diagnostics.
        raise ValueError(f"Conflicting shared prompt {key}: {first_id}, {identity}")


def project(manifest, inputs):
    locale = manifest["locale"]
    revision = manifest["core_revision"]
    if not re.fullmatch(r"[a-z]{2,3}(?:-[A-Z][a-z]{3})?(?:-[A-Z]{2})?", locale):
        raise ValueError("Exact locale tag required")
    if locale.split("-")[0] == "en" or not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ValueError("Pinned non-English source required")
    functions = []
    seen = set()
    prompts = {}
    for row in sorted(manifest["functions"], key=lambda row: row["id"]):
        identity = row["id"]
        if identity in seen or not re.fullmatch(r"OCF-[A-Z]{3}-[0-9]{3}", identity):
            raise ValueError("Invalid or duplicate function identity")
        seen.add(identity)
        if row.get("status") == "gated-external-cue":
            command = row["command_id"]
            if not re.fullmatch(r"OCF-CMD-[A-Z]{3}-[0-9]{3}-[A-Z0-9-]{1,65}", command):
                raise ValueError("Invalid blocked command identity")
            functions.append({"id": identity, "status": row["status"], "command_id": command})
            continue
        path = inputs / f"{identity}.json"
        with path.open("rb") as source:
            raw = source.read(1024 * 1024 + 1)
        if len(raw) > 1024 * 1024 or hashlib.sha256(raw).hexdigest() != row["sha256"]:
            raise ValueError(f"{identity}: source preview receipt mismatch")
        core = json.loads(raw)
        if (core.get("schema") != "ocf-complete-session-text-preview/v1"
                or core.get("status") != "provisional"
                or core.get("scope") != "default-narration-text-only"
                or core.get("locale") != locale
                or core.get("function_id") != identity
                or core.get("template", {}).get("id") != "OCF-TPL-SESSION-HPLUS-LOCKED-008"
                or core.get("template", {}).get("revision") != "OCF-SHARED-SESSION-003"
                or core.get("production_authorized") is not False
                or core.get("official_audio_available") is not False):
            raise ValueError(f"{identity}: exact private text preview required")
        events = []
        ids = set()
        for event in core["events"]:
            key, text = event["key"], event["text"]
            if (not isinstance(key, str) or len(key) > 160
                    or not re.fullmatch(r"hplus\.[a-z0-9]+(?:[.-][a-z0-9]+)+", key)):
                raise ValueError(f"{identity}: invalid prompt key")
            if key in HELD or event["id"] in ids or not text.strip() or "{{" in text or "}}" in text:
                raise ValueError(f"{identity}: held, ambiguous, or unresolved narration")
            digest = hashlib.sha256(text.encode("utf-8")).hexdigest()
            _remember_prompt(prompts, key, identity, text, digest)
            ids.add(event["id"])
            events.append({"event": event["id"], "section": event["section"], "key": key,
                           "locale": locale, "text": text,
                           "revision": digest})
        if not events or len(events) > 128 or not row["title"].strip():
            raise ValueError(f"{identity}: bounded text and title required")
        functions.append({"id": identity, "title": row["title"],
                          "status": "ready-for-text-preview", "events": events})
    if not functions or len(functions) > 256:
        raise ValueError("Missing or oversized catalog")
    result = {"schema": "ocf-app-personal-script-draft/v1", "locale": locale,
              "core_revision": revision, "status": "provisional",
              "production_authorized": False, "official_audio_available": False,
              "functions": functions}
    payload = (json.dumps(result, ensure_ascii=False, sort_keys=True, indent=2) + "\n").encode()
    if len(payload) > 4 * 1024 * 1024:
        raise ValueError("Catalog exceeds app intake limit")
    return payload


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("inputs", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    manifest = json.loads(args.manifest.read_bytes())
    payload = project(manifest, args.inputs)
    with args.output.open("xb") as output:
        output.write(payload)
    print(json.dumps({"locale": manifest["locale"], "coreRevision": manifest["core_revision"],
                      "sha256": hashlib.sha256(payload).hexdigest()}, sort_keys=True))


if __name__ == "__main__":
    main()
