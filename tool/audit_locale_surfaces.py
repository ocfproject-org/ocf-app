#!/usr/bin/env python3
"""Inventory localization review sites without running or altering the app."""

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
LOCALES = ("en", "es", "pt-BR")
ALL_PLATFORMS = ("android", "ios", "linux", "macos", "windows")
SOURCE_DECISIONS = {
    "localized",
    "approved-proper-name",
    "user-content-or-filename",
    "english-audio-explicitly-labeled",
    "system-owned-copy",
    "unchanged-english",
}

# Preserve positions while ignoring comments, Dart strings, native constants and
# examples. Interpolated expressions are reviewed manually, not reparsed here.
LITERALS = re.compile(
    r"""/\*[\s\S]*?\*/|//[^\n]*|(?:""" + "'''" + r"""|\x22{3})[\s\S]*?(?:""" +
    "'''" + r"""|\x22{3})|'(?:\\.|[^'\\\n])*'|"(?:\\.|[^"\\\n])*" """
    .strip()
)
CALLS = {
    "route": r"(?:MaterialPageRoute|CupertinoPageRoute|PageRouteBuilder|NavigationDestination|NavigationRailDestination|NavigationDrawerDestination|TabBar|Tab|AppBar|Scaffold|showLicensePage)",
    "dialog": r"(?:showDialog|showGeneralDialog|showAdaptiveDialog|AlertDialog|SimpleDialog|showTimePicker|showDatePicker|showDateRangePicker|showModalBottomSheet|showBottomSheet|BottomSheet|fullscreenDialog)",
    "menu": r"(?:PopupMenuButton|PopupMenuItem|PopupMenuDivider|showMenu|MenuAnchor|MenuItemButton|SubmenuButton|DropdownButton|DropdownButtonFormField|DropdownMenu|DropdownMenuEntry|SegmentedButton|ButtonSegment)",
    "feedback": r"(?:SnackBar|showSnackBar|MaterialBanner|showMaterialBanner|Tooltip|Semantics|ErrorWidget|FutureBuilder|StreamBuilder|CircularProgressIndicator|LinearProgressIndicator)",
    "input": r"(?:TextField|TextFormField|InputDecoration|FormField|Autocomplete|SearchBar|SearchAnchor)",
    "literal": r"(?:Text(?:\.rich)?|TextSpan|SelectableText|RichText|label|title|subtitle|caption|message|tooltip|helperText|hintText|errorText|semanticLabel|emptyMessage)",
    "native": r"(?:setContentTitle|setContentText|setSubText|setTicker|NotificationChannel|NotificationCompat\.Action|addAction|setTitle|NSAlert|NSOpenPanel|NSSavePanel|MessageBoxW|gtk_window_set_title|gtk_message_dialog_new|ACTION_OPEN_DOCUMENT|ACTION_CREATE_DOCUMENT)",
}
CALL_RE = re.compile(
    r"\b(?P<call>" + "|".join(f"(?P<{kind}>{expr})" for kind, expr in CALLS.items()) +
    r")\s*(?:<[^;(){}\n]{1,180}>\s*)?(?P<separator>\(|:)"
)
CLASS = re.compile(r"\b(?:class|enum|extension)\s+(\w+)")
PAGE_CLASS = re.compile(r"\bclass\s+(\w+(?:Page|Dialog|Sheet))\s+extends\s+(?!State\b)")
NATIVE_XML = re.compile(r'<string\s+name="([^"]+)"|<key>(NS\w+UsageDescription)</key>|android:(label|description)\s*=|VALUE\s+"(FileDescription|ProductName)"')
EN = re.compile(r"[A-Za-z]{2}")

# Human-reviewed route families. All exact source owners and potential entry
# points appear in the generated report. Dynamic and shared routes remain
# source-review-required until the evidence manifest names a real UI route.
ROUTES = {
    "main.dart": "App launch > Play / Create / Library / Practice / Settings",
    "adaptive_shell.dart": "App shell > mobile destinations / desktop rail",
    "welcome.dart": "First launch or Help > Quick tour",
    "official_page.dart": "Play > Browse official recordings > recording/details",
    "official_function_guide.dart": "Play > Browse official recordings > guide/sequences > function",
    "official_transcript.dart": "Official recording details > Transcript",
    "offline_editions_page.dart": "Play > Browse official recordings > Offline editions",
    "quick_play.dart": "Play > Quick Play > audio source / preset / timer",
    "smart_page.dart": "Official recording details > Smart Play",
    "now_playing.dart": "Start playback > Now Playing",
    "mini_player.dart": "Start playback > return to app shell > mini-player",
    "timeline_page.dart": "Create > Timeline, or Library > saved session > edit",
    "personal_function_page.dart": "Create > Personal Function > template > recording steps",
    "accepted_voice_takes_page.dart": "Personal Function editor > Accepted takes",
    "shared_voice_setup.dart": "Personal Function editor > Shared voice setup",
    "recording.dart": "Create > Record audio",
    "affirmation_track.dart": "Practice > My Morning > Record affirmations",
    "app_changelog_page.dart": "Settings > App version > Changelog",
    "listening_help.dart": "App information button / Settings > Built-in help > article/search",
    "practice_reader.dart": "Practice > Affirmations / reading",
    "historical_morning_display.dart": "Play > My Morning > saved historical cue / Edit routine > guide cue picker",
    "morning_cue_picker.dart": "Play > My Morning > Edit routine > guide cue picker > OCF / Human Plus original",
    "morning_playback.dart": "Play > My Morning > pinned sessions > add / start a saved session",
    "privacy_policy_page.dart": "Settings > Privacy policy",
    "project_links.dart": "Settings > Project links",
    "diagnostics_page.dart": "Settings > Diagnostics > Review report",
    "native_backup_page.dart": "Settings > Backup and restore > Prepare / review / restore",
    "web_backup_page.dart": "Settings > Import website backup",
    "reminder_settings_page.dart": "Settings > Reminders / Reality checks",
    "storage_page.dart": "Settings > Storage",
    "stereo_check.dart": "Settings > Stereo Check or first playback > stereo tip",
    "saved_sessions_page.dart": "Create > Saved sessions, or Library > saved sessions",
    "session_page.dart": "Library > select a session",
    "clip_page.dart": "Library > select a clip",
    "audio_replacement_page.dart": "Library > select recording > Replace audio",
    "saved_bed_replacement_page.dart": "Saved session editor > Replace background audio",
    "audio_references_dialog.dart": "Library > try deleting a recording in use",
}

def masked(raw):
    return LITERALS.sub(lambda m: re.sub(r"[^\n]", " ", m[0]), raw)

def read(path):
    return path.read_text(encoding="utf-8")

def files(root):
    for pat in (
        "lib/**/*.dart", "android/app/src/main/**/*.kt", "android/app/src/main/res/values*/**/*.xml",
        "android/app/src/main/AndroidManifest.xml", "ios/Runner/*.swift", "ios/Runner/Info.plist",
        "macos/Runner/*.swift", "macos/Runner/Info.plist", "linux/runner/*.cc",
        "windows/runner/*.cpp", "windows/runner/*.rc",
    ):
        for path in sorted(root.glob(pat)):
            if not path.name.startswith("app_localizations"):
                yield path

def platform_for(path):
    return list(ALL_PLATFORMS) if path.startswith("lib/") else [path.split("/")[0]]

# Declarative state and content not discoverable reliably from call sites.
# These rows are gates for runtime traversal and data-level assertions; they
# do not replace maintaining the generated inventory.
MANUAL = {
    "first-run": "Fresh launch > language from device > welcome > decline/accept and permissions",
    "language-persistence": "Settings > Language > switch/relaunch, unsupported locale and English fallback",
    "playback-states": "Playback > play/pause/stop/finish > interruption, route change, timer, repeat and Visualizer",
    "download-states": "Official Recording / Quick Play / Offline Editions > queued/missing/paused/resumed/complete/error",
    "backup-states": "Settings > Backup > selection, preview, matching/replace, recovery, failure, and restored result",
    "storage-states": "Library/System storage > empty/loading/permission/overwrite/in-use/failure states",
    "missing-availability": "Play / Create / Settings > OS- or channel-disabled controls and explanatory copy",
    "settings-dialogs": "Settings > every dropdown, restore/default/cancel, accessibility and appearance",
    "recording-review": "Create > Personal Function > microphone permission, preview, accept/reject, save/reopen",
    "timeline-runtime-copy": "Create > Timeline > every editor/menu/dialog, error, export and success state",
    "browse-assets": "Official recordings > every catalog entry, guide, chain, transcript and named cues",
    "preparation-learning": "Official recordings > Preparation Learning > title, details and full transcript",
    "help-assets": "Settings / contextual info > every embedded Help article, search and results navigation",
    "affirmation-assets": "Practice > affirmation categories, all canonical lines, favorites and custom recordings",
    "personal-assets": "Create > every function opener/body/closer and shared recording section",
    "info-docs": "Settings > About, project links, privacy policy, license and changelog",
    "native-system": "Platform-owned sheet/picker/permissions versus app-owned title and helper copy",
    "morning-id-parity": "My Morning > old saved command IDs / historical cues / repeated distinct affirmation IDs / new-recording title / existing user title",
}

def inventory(root):
    records = [{
        "id": "manual::" + key, "kind": "manual", "symbol": key,
        "entry": entry, "platforms": list(ALL_PLATFORMS), "line": 0,
    } for key, entry in MANUAL.items()]
    for absolute in files(root):
        path = absolute.relative_to(root).as_posix()
        raw = read(absolute)
        code = masked(raw)
        classes = list(CLASS.finditer(code))
        records_for_file = []
        nearest = "top-level"
        class_index = 0
        if path.startswith("lib/"):
            events = [(m.start(), "page", m[1], "") for m in PAGE_CLASS.finditer(code)]
            for m in CALL_RE.finditer(code):
                kind = next(k for k in CALLS if m[k])
                if kind == "native":
                    continue
                sample = ""
                if kind == "literal":
                    # Audit obvious direct display literals. Dynamic values and
                    # pre-resolved prose are still an explicit manual obligation.
                    literal = re.match(r"""\s*(?:r)?(['"])([^\n]{2,145}?)\1""", raw[m.end():])
                    if not literal or not EN.search(literal[2]):
                        continue
                    sample = literal[2]
                events.append((m.start(), kind, m["call"], sample))
        elif absolute.suffix in {".xml", ".plist", ".rc"}:
            events = [(m.start(), "native-resource", next(g for g in m.groups() if g), "") for m in NATIVE_XML.finditer(raw)]
        else:
            events = [(m.start(), "native", m["call"], "") for m in CALL_RE.finditer(code) if m["native"]]
        counts = Counter()
        for index, kind, symbol, sample in sorted(events):
            while class_index < len(classes) and classes[class_index].start() <= index:
                nearest = classes[class_index][1]
                class_index += 1
            token = f"{path}::{nearest}::{kind}::{symbol}"
            counts[token] += 1
            line = raw.count("\n", 0, index) + 1
            entry = ROUTES.get(absolute.name, "Review callers and record the real visible entry point")
            records_for_file.append({
                "id": f"{token}::{counts[token]}", "kind": kind, "symbol": symbol,
                "entry": entry, "platforms": platform_for(path), "line": line,
                **({"source_literal": sample} if sample else {}),
            })
        records.extend(records_for_file)
    return sorted(records, key=lambda row: row["id"])

def fingerprint(records):
    # Exclude line numbers: unrelated edits don't invalidate the inventory;
    # changing a direct string does, even when the constructor count is fixed.
    stable = [{k: v for k, v in row.items() if k != "line"} for row in records]
    return hashlib.sha256(json.dumps(stable, sort_keys=True, ensure_ascii=False).encode()).hexdigest()

def snapshot(records):
    counts = Counter(row["kind"] for row in records)
    return {"schema": 1, "sha256": fingerprint(records), "counts": dict(sorted(counts.items())),
            "sites": [row["id"] for row in records]}

def _unique_object(items):
    unique = {}
    for key, value in items:
        if key in unique:
            raise ValueError(f"Duplicate JSON key: {key}")
        unique[key] = value
    return unique

def read_json(path):
    return json.loads(read(path), object_pairs_hook=_unique_object)

def release_artifacts(path, records, source_commit):
    manifest = read_json(path)
    if (
        not isinstance(manifest, dict)
        or set(manifest) != {"schema", "source_commit", "targets"}
        or type(manifest["schema"]) is not int or manifest["schema"] != 1
        or manifest["source_commit"] != source_commit
        or not isinstance(manifest["targets"], dict)
    ):
        raise ValueError("Artifact manifest must name the exact release commit and targets")
    platforms = {platform for site in records for platform in site["platforms"]}
    targets = {platform: {} for platform in platforms}
    for target, artifact in manifest["targets"].items():
        if (
            not re.fullmatch(r"[a-z0-9][a-z0-9._-]{0,79}", target)
            or not isinstance(artifact, dict)
            or set(artifact) != {"platform", "package_sha256"}
            or not isinstance(artifact["platform"], str)
            or artifact["platform"] not in targets
            or not isinstance(artifact["package_sha256"], str)
            or not re.fullmatch(r"[a-f0-9]{64}", artifact["package_sha256"])
        ):
            raise ValueError(f"Invalid release artifact target: {target}")
        targets[artifact["platform"]][target] = artifact["package_sha256"]
    missing = sorted(platform for platform, rows in targets.items() if not rows)
    if missing:
        raise ValueError(f"Artifact manifest omits inventoried platforms: {missing}")
    return targets

def _nonblank(value):
    return isinstance(value, str) and bool(value.strip())

def _installed_proof(proof, commit, expected_digest=None):
    return (
        isinstance(proof, dict)
        and isinstance(proof.get("package_sha256"), str)
        and re.fullmatch(r"[a-f0-9]{64}", proof["package_sha256"])
        and (expected_digest is None or proof["package_sha256"] == expected_digest)
        and proof.get("source_commit") == commit
        and _nonblank(proof.get("run"))
        and _nonblank(proof.get("device"))
        and (
            proof.get("result") == "passed"
            or (proof.get("result") == "not-available"
                and _nonblank(proof.get("availability_reason")))
        )
    )

def evaluate(root, records, path, *, artifacts=None, source_commit=None):
    evidence = read_json(path)
    schema = 2 if artifacts is not None else 1
    if (not isinstance(evidence, dict) or type(evidence.get("schema")) is not int
            or evidence["schema"] != schema):
        raise ValueError(f"Audit requires evidence schema {schema}")
    if evidence.get("inventory_sha256") != fingerprint(records):
        raise ValueError("Evidence must match the current inventory digest")
    commit = evidence.get("source_commit")
    if not isinstance(commit, str) or not re.fullmatch(r"[a-f0-9]{40}", commit):
        raise ValueError("Evidence must name the exact tested source commit")
    if artifacts is not None and source_commit != commit:
        raise ValueError("Release evidence does not match --source-commit")
    targets = release_artifacts(artifacts, records, commit) if artifacts is not None else None
    rows = evidence.get("sites", {})
    if not isinstance(rows, dict):
        raise ValueError("Evidence sites must be an object")
    unexpected = rows.keys() - {row["id"] for row in records}
    if unexpected:
        raise ValueError(f"Unknown evidence sites: {sorted(unexpected)[:5]}")
    misses = Counter()
    exercised = set()
    for site in records:
        reviews = rows.get(site["id"], {})
        if not isinstance(reviews, dict) or (targets is not None and reviews.keys() - set(LOCALES)):
            raise ValueError(f"Invalid locale rows for site {site['id']}")
        for locale in LOCALES:
            entry = reviews.get(locale, {})
            if not isinstance(entry, dict):
                raise ValueError(f"Invalid evidence for {site['id']}/{locale}")
            notes = entry.get("observed_copy")
            decision = entry.get("source")
            if (
                not isinstance(decision, str) or decision not in SOURCE_DECISIONS or not _nonblank(notes)
                or (decision == "unchanged-english") != (locale == "en")
            ):
                misses[f"{locale}/source"] += 1
            if not _nonblank(entry.get("entry")):
                misses[f"{locale}/entry"] += 1
            if site["kind"] not in {"native", "native-resource"}:
                fixture = entry.get("widget", "")
                if not isinstance(fixture, str) or not fixture.startswith("test/") or not fixture.endswith(".dart") or ".." in Path(fixture).parts or not (root / fixture).is_file():
                    misses[f"{locale}/widget"] += 1
            installed = entry.get("installed", {})
            if not isinstance(installed, dict):
                raise ValueError(f"Invalid installed evidence for {site['id']}/{locale}")
            if targets is not None and installed.keys() - set(site["platforms"]):
                raise ValueError(f"Unexpected installed platform for {site['id']}/{locale}")
            for platform in site["platforms"]:
                proof = installed.get(platform, {})
                if targets is None:
                    if not _installed_proof(proof, commit):
                        misses[f"{locale}/{platform}"] += 1
                    continue
                expected = targets[platform]
                if not isinstance(proof, dict) or proof.keys() - expected.keys():
                    raise ValueError(f"Unexpected installed target for {site['id']}/{locale}/{platform}")
                for target, digest in expected.items():
                    checked = proof.get(target)
                    if not _installed_proof(checked, commit, digest):
                        misses[f"{locale}/{platform}/{target}"] += 1
                    elif checked["result"] == "passed":
                        exercised.add((locale, platform, target))
    if targets is not None:
        for locale in LOCALES:
            for platform, expected in targets.items():
                for target in expected:
                    if (locale, platform, target) not in exercised:
                        misses[f"{locale}/{platform}/{target}/no-passed-site"] += 1
    return misses

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("inventory", "snapshot", "check", "release"))
    parser.add_argument("--evidence", type=Path)
    parser.add_argument("--artifacts", type=Path, help="Independent manifest of exact expected release installers")
    parser.add_argument("--source-commit", help="Exact Git commit used to build release candidates")
    parser.add_argument("--baseline", type=Path,
                        help="Reviewed inventory snapshot for check/release, outside the checkout if desired")
    args = parser.parse_args()
    records = inventory(ROOT)
    current = snapshot(records)
    if args.command in {"inventory", "snapshot"}:
        print(json.dumps(
            {"inventory_sha256": current["sha256"], "sites": records} if args.command == "inventory" else current,
            ensure_ascii=False, indent=2,
        ))
        return 0
    if args.baseline is None:
        parser.error("check/release requires --baseline pointing to a separately reviewed snapshot")
    baseline = read_json(args.baseline)
    if current != baseline:
        old, new = set(baseline["sites"]), set(current["sites"])
        print(f"Localization inventory drift: +{len(new-old)}/-{len(old-new)}; direct copy or metadata may also have changed.", file=sys.stderr)
        for label, ids in (("ADD", new-old), ("REMOVE", old-new)):
            for item in sorted(ids)[:20]:
                print(label, item, file=sys.stderr)
        print("Review the inventory before regenerating the snapshot; a snapshot is not runtime proof.", file=sys.stderr)
        return 1
    print(f"Source inventory: {len(records)} sites across {len({r['id'].split('::')[0] for r in records})} files.")
    if args.command == "check":
        return 0
    if not args.evidence:
        parser.error("release requires --evidence; source coverage alone never admits a release")
    if not args.source_commit:
        parser.error("release requires --source-commit")
    if not args.artifacts:
        parser.error("release requires --artifacts independently of --evidence")
    missing = evaluate(ROOT, records, args.evidence, artifacts=args.artifacts,
                       source_commit=args.source_commit)
    resource = ROOT / "lib/l10n"
    def arb_keys(name):
        return {key for key in json.loads(read(resource / f"app_{name}.arb"))
                if not key.startswith("@")}
    en_keys = arb_keys("en")
    for name, keys in (("es", arb_keys("es")), ("pt-BR", arb_keys("pt") | arb_keys("pt_BR"))):
        if keys != en_keys:
            missing[f"{name}/arb-key-parity"] = len(keys ^ en_keys)
    if missing:
        print("Locale release evidence incomplete:", file=sys.stderr)
        for item, count in sorted(missing.items()):
            print(f"  {item}: {count} missing", file=sys.stderr)
        return 1
    print("Inventory evidence complete. Also review the manual inventory and artifact approvals.")
    return 0

if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (ValueError, OSError) as exc:
        raise SystemExit(f"Localization audit failed: {exc}") from exc
