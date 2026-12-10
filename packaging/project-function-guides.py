#!/usr/bin/env python3
"""Project native guide data from the same pinned exporter as the public website."""
import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("website", type=Path, help="Pinned public audio website Git checkout")
parser.add_argument("source", type=Path, help="Complete canonical Git checkout matching site/source.json")
parser.add_argument("output", type=Path)
options = parser.parse_args()
website, source = options.website.resolve(), options.source.resolve()
sys.path[:0] = [str(website / "scripts"), str(source / "scripts")]
from build_public_site import (  # noqa: E402
    PREPARATION_FIRST_GUIDANCE, _catalog_sessions, _commands_for_display, _public_description,
    _spoken_cue_references, _source_histories,
)
from ocf_tools.public_site_export import export_data  # noqa: E402

def rev(root):
    return subprocess.check_output(
        ["git", "--no-replace-objects", "-C", root, "rev-parse", "HEAD"], text=True
    ).strip()

pin = json.loads((website / "site/source.json").read_text())
if rev(source) != pin["source_commit"]:
    raise SystemExit("Source checkout must match the website's canonical source pin")
# Do not read unpublished changes from the checked-in source inputs.
for root in (source, website):
    subprocess.run(["git", "-C", root, "diff", "--quiet", "HEAD", "--"], check=True)
functions = export_data(root=source, source_commit=pin["source_commit"])["functions"]
histories = _source_histories(source, pin["source_commit"], functions)
guides = {}
for function in functions:
    fid = function["function_id"]
    commands = []
    for command in _commands_for_display(function["commands"]):
        usage = (command.get("usage") or {}).get("text", "")
        if usage == "Use only when you choose to activate the documented function.":
            usage = ""
        elif usage == "Deliberately follow the ordered procedure; proposed exercise instructions, not software execution.":
            usage = "Follow the steps below."
        usage = _spoken_cue_references(usage, function["commands"])
        explanation = (command.get("explanation") or {}).get("text", "")
        if explanation in ("This is the primary command for the function.", _public_description(function)):
            explanation = ""
        steps = []
        latest = None
        if command["procedure_status"] == "documented":
            for step in command["procedure_steps"]:
                current = step["operation"], step["instruction"]
                if current != latest:
                    steps.append(step["instruction"])
                    latest = current
        commands.append({
            "command_id": command["command_id"],
            "primary":        commands.append({
            "primary": command["designation"] == "primary",
            "cue": command["spoken_cue"],
            "usage": usage,
            "explanation": explanation,
            "status": command["procedure_status"],
            "steps": steps,
        })
    lifecycle = function["lifecycle"]
    duration = []
    if lifecycle["activation"] or lifecycle["persistence"]:
        duration.append(
            f"Activation: {lifecycle['activation'] or 'not specified'}. "
            f"Persistence: {lifecycle['persistence'] or 'not specified'}."
        )
    for scope in lifecycle["scopes"]:
        description = f": {scope['description']}" if scope.get("description") else ""
        duration.append(f"{scope['label']} — {scope['persistence']}{description}")
    if lifecycle["trigger_conditions"]:
        duration.append("Declared trigger conditions: " + "; ".join(lifecycle["trigger_conditions"]))
    guides[fid] = {
        "title": function["title"]["text"],
        "description": _public_description(function),
        "commands": commands,
        "duration": duration,
        "related": [{"id": link["function_id"], "reason": link["description"]}
                    for link in function["related_functions"]],
        "history": histories[fid],
    }
    if fid == "OCF-EXP-007":
        # The website publishes this optional recommendation separately from
        # canonical relationships; do not treat those relationships as prerequisites.
        guides[fid]["prior"] = "OCF-FND-001"
        guides[fid]["tip"] = (
            "Think of the Energy Ball as spinning so fast it’s invisible. No picture needed. "
            "Anchor the idea to the feeling of being energized or powered up, if that helps."
        )
markdown = (website / "docs/website/function-chains.md").read_text()
chains = []
for section in re.split(r"(?m)^## ", markdown)[1:]:
    title, body = section.split("\n", 1)
    if title in {"Preparation first", "Keep exploring"}:
        continue
    steps = [{"id": target, "reason": reason} for target, reason in re.findall(
        r"(?m)^\d+\. \[[^\]]+\]\(\.\./functions/(OCF-[A-Z]{3}-\d{3})/\) — (.+)$", body
    )]
    extra = []
    for line in body.strip().splitlines():
        match = re.fullmatch(
            r"Optional variation: add \[[^\]]+\]\(\.\./functions/(OCF-[A-Z]{3}-\d{3})/\) (.+)",
            line,
        )
        if match:
            extra.append({"id": match[1], "reason": "Optional variation: " + match[2]})
    if not steps or any(step["id"] not in guides for step in steps + extra):
        raise ValueError(f"Unknown or missing chain steps: {title}")
    # An explicit mode is necessary when the stack needs an alternative
    # command rather than the function's normal primary cue.
    if title == "Weight management":
        steps_with_mode = [step for step in steps if step["id"] == "OCF-BOD-010"]
        cue = "Plus Food Less"
        if len(steps_with_mode) != 1 or sum(
            command["cue"] == cue for command in guides["OCF-BOD-010"]["commands"]
        ) != 1:
            raise ValueError("Weight management must select Nutricia's Food Less mode")
        steps_with_mode[0].update(cue=cue, reason="Use the Food Less mode for this sequence.")
    chains.append({"title": title, "steps": steps, "variations": extra})
if len(chains) != 17:
    raise ValueError("Unexpected function chain count: check the canonical Markdown projection")
# The same checked-in public catalog used by the app's offline browser.
catalog = json.loads((options.output.parent / "catalog.json").read_text())
by_function, preparation = _catalog_sessions(catalog)
editions = {}
for row in [*preparation, *(row for rows in by_function.values() for row in rows)]:
    release, session = row["release"], row["session"]
    if release["channel"] != "stable":
        continue
    companion = row["companions"].get("txt")
    for audio in row["audio_assets"]:
        if audio["format"] != "mp3":
            continue
        aid = audio["asset_id"]
        if aid in editions:
            raise ValueError(f"Duplicate MP3 identity: {aid}")
        editions[aid] = {
            "sha": audio["sha256"], "tag": release["tag"],
            "edition": session["edition"], "locale": session["locale"],
            "voice": session["voice_name"],
            "notes": release.get("changelog", []),
            "transcript": {key: companion[key] for key in ("asset_id", "size_bytes", "sha256")}
                if companion else None,
        }
options.output.write_text(json.dumps({
    "schema": 1, "source": pin["source_commit"], "website": rev(website),
    "preparation": PREPARATION_FIRST_GUIDANCE, "guides": guides, "chains": chains, "editions": editions,
}, ensure_ascii=False, sort_keys=True, indent=2) + "\n")
