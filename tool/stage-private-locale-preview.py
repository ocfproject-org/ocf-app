#!/usr/bin/env python3
"""Stage exact personal-script assets only in a disposable private App archive."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import tempfile
import re

HERE = Path(__file__).resolve().parent

def read_registry():
    data = json.loads((HERE / "private-locale-registry.json").read_text(encoding="utf-8"))
    if set(data) != {"schema", "app_revision", "core_revision", "main_sha256", "locales"} or data["schema"] != 1:
        raise ValueError("invalid private locale registry")
    if any(not re.fullmatch(r"[0-9a-f]{40}", data[key]) for key in ("app_revision", "core_revision")):
        raise ValueError("invalid source revision")
    if not re.fullmatch(r"[0-9a-f]{64}", data["main_sha256"]):
        raise ValueError("invalid App entry source digest")
    if not data["locales"]:
        raise ValueError("empty locale registry")
    choices = set()
    for tag, row in data["locales"].items():
        if (not re.fullmatch(r"[a-z]{2,3}(?:-[A-Z]{2})?", tag)
                or tag.split("-")[0] == "en"
                or set(row) != {"language", "prefix", "personal", "morning", "affirmations"}
                or not re.fullmatch(r"[a-z][A-Za-z]+", row["language"])
                or row["language"] in choices
                or not row["prefix"].isalpha()
                or any(not re.fullmatch(r"[0-9a-f]{64}", row[key]) for key in ("personal", "morning", "affirmations"))):
            raise ValueError("invalid or duplicated locale record: " + tag)
        choices.add(row["language"])
    return data

REGISTRY = read_registry()
LANGUAGES = dict(sorted(REGISTRY["locales"].items()))
CORE_REVISION = REGISTRY["core_revision"]
APP_REVISION = REGISTRY["app_revision"]

def dart_preface():
    # Deterministic projection of the same registry that validates staged bytes.
    src = ["import 'package:flutter/widgets.dart';", "import 'l10n/language_store.dart';",
           f"const privateAppRevision = '{APP_REVISION}';",
           f"const privateCoreRevision = '{CORE_REVISION}';",
           "const privateLocaleRegistry = {"]
    for tag, row in LANGUAGES.items():
        parts = ", ".join(repr(part) for part in tag.split("-"))
        src += [f"  '{tag}': (",
                f"    locale: Locale({parts}), language: OcfLanguage.{row['language']},",
                f"    prefix: '{row['prefix']}',",
                *[f"    {k}: '{row[k]}'," for k in ("personal", "morning", "affirmations")],
                "  ),"]
    return ("// Generated only by disposable private staging.\n" + "\n".join(src + ["};", ""])).encode()

ENGLISH_SHA = "fbd4553eab68d4988d7d77342c2fa47ef35e220cc15d05b6df0a26f624f7ce8c"
PUBSPEC_SHA = "27893e0fa1e4882a7f8c39cb7bb0e2214ecfe851fc7a28f37b20f31742cd56a9"
PRACTICE_ENGLISH_SHA = "e1f80fce248609e77c17176909b20f5ef4c70b6c53ea9aecf0495894373ffe9e"
PRACTICE_SOURCE_SHA = "b2a58a8002829a9e649ad4726bb7d763adf4399a2dae3425b7d620447d1a19c6"
PRACTICE_PINS = {tag: row["affirmations"] for tag, row in LANGUAGES.items()}
GUIDE_RENDERER_SHA = "e195fd4bc38e9c2fc9c7c9da51a162986e05d7018992b31996d769ad1b760726"
BROWSE_SHA = "446f3a0d17e702ba713a327c5f06bd5b513db2beabb3995439b652289a046256"
GUIDE_INDEX_SHA = "7792ab2a8c46cb315b14e2d04d599106639d8534d8445d601945ef7c90490cf0"
GUIDE_DETAIL_SHA = "8675dcd0a43b435409ce48067f0b31f234e8c326afe250bdda80914f14a4fa10"
GUIDE_PINS = {
    "es": "8f162e2412a13fc034c799ccfbc69ab958bc94f254c49ec916e60972b8a1b6f1",
    "cue-prose-es": "6fa5106d42beb3cd555a9b5dba83ae7ed40dad5a8c35dc181772a2b740e4aeb9",
    "guide-supplement-es": "72e872c62a964a134d831e08bcddeff731625fc3312ec51d9749fbecd657c344",
    "pt-BR": "77ffb70ab6dcd784dc8ecce0b473a4b83afa7dbf0b473f1a35594b134032b2ad",
    "cue-prose-pt-BR": "d8d26793b1e0367e298ecc6fbbacfb95ecfd1d8d80e77f6d3763fc78b11a1ac2",
    "guide-supplement-pt-BR": "5100dc7acc65ceec7b713dc9e6d6029353e2812cd6ed8168d9ff6ef367d28b79",
}
MAIN_SHA = REGISTRY["main_sha256"]
PINS = {tag: (CORE_REVISION, row["personal"]) for tag, row in LANGUAGES.items()}
STARTUP = "  runApp(const OcfPreview());\n  startLinuxStallPulse();"
EXPLICIT_STARTUP = """  if (const bool.fromEnvironment('OCF_PRIVATE_PROVISIONAL_LOCALES')) {
    WidgetsFlutterBinding.ensureInitialized();
    unawaited(resolvePrivateLocalePreview(enabled: true).then((preview) {
      if (preview.loader == null) {
        runApp(PrivateLocalePreviewUnavailable(
          onContinueInEnglish: () => runApp(const OcfPreview()),
        ));
      } else {
        runApp(OcfPreview(
          languageChoices: preview.choices,
          personalDraftLoader: preview.loader,
        ));
      }
      startLinuxStallPulse();
    }));
    return;
  }
""" + STARTUP
PRACTICE_LINE = "    - assets/practice/affirmations.json\n"
ASSET_LINE = "    - assets/personal/en-US.json\n"
IMPORT_LINE = "import 'personal_draft_catalog.dart';\n"


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def read_regular(path: Path, limit: int) -> bytes:
    if path.is_symlink() or not path.is_file():
        raise ValueError(f"expected regular file: {path.name}")
    with path.open("rb") as handle:
        data = handle.read(limit + 1)
    if len(data) > limit:
        raise ValueError(f"file exceeds size guard: {path.name}")
    return data


def once(data: str, old: str, new: str) -> str:
    if data.count(old) != 1:
        raise ValueError("exact staging anchor changed")
    return data.replace(old, new, 1)



def render_private_guide_source(raw: str) -> str:
    """Add a separate draft renderer only to the staged scratch source."""
    changes = [
        ("import 'official_transcript.dart';", "import 'official_transcript.dart';\nimport 'official_guides.dart';\nimport 'private_guide_preview.dart';"),
        ("    this.supplementLocales,\n  );", "    this.supplementLocales,\n    this.privateGuides,\n  );"),
        ("  final GuideSupplementLocales? supplementLocales;", """  final GuideSupplementLocales? supplementLocales;
  final PrivateGuidePreview? privateGuides;

  OfficialGuide? privateGuide(String id, String locale, {String? sourceSnapshotSha}) =>
      sourceSnapshotSha != null && sourceSnapshotSha != privateGuideIndexSha
          ? null : privateGuides?.guide(id, locale);"""),
        ("""    return OfficialFunctionGuides.read(
      raw,
      locales: locales,""", """    final PrivateGuidePreview? privateGuides =
        const bool.fromEnvironment('OCF_PRIVATE_PROVISIONAL_LOCALES')
            ? await PrivateGuidePreview.load(rootBundle, raw)
            : null;
    return OfficialFunctionGuides.read(
      raw,
      privateGuides: privateGuides,
      locales: locales,"""),
        ("    GuideSupplementLocales? supplementLocales,\n", "    GuideSupplementLocales? supplementLocales,\n    PrivateGuidePreview? privateGuides,\n"),
        ("      supplementLocales?.matches(raw) == true ? supplementLocales : null,",
         "      supplementLocales?.matches(raw) == true ? supplementLocales : null,\n      privateGuides,"),
        ("  String _title(BuildContext context, String id) =>\n      content", """  String _title(BuildContext context, String id) =>
      content.privateGuide(id, Localizations.localeOf(context).toLanguageTag())?.title ??
      content"""),
        ("    final commands = [\n      if (stackCue", """    final privateGuide = id == null ? null : content.privateGuide(id!, uiTag);
    final privateBadge = content.privateGuides?.badge(uiTag);
    final commands = [
      if (stackCue"""),
        ("        command: content.cueLocales?.resolve(command.id, uiTag),",
         "        command: content.privateGuides?.prose(command.id, uiTag) ?? content.cueLocales?.resolve(command.id, uiTag),"),
        ("        content.supplementLocales?.resolve(uiTag) ?? const <String, String>{};",
         "        content.privateGuides?.supplemental(uiTag) ?? content.supplementLocales?.resolve(uiTag) ?? const <String, String>{};"),
        ("    final anyLocalized =\n        localized", "    final anyLocalized =\n        privateGuide != null ||\n        localized"),
        ("      appBar: AppBar(\n", """      appBar: AppBar(
        bottom: privateBadge == null ? null : PreferredSize(
          preferredSize: const Size.fromHeight(24),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 4),
              child: Text(privateBadge, style: styles.labelSmall),
            ),
          ),
        ),
"""),
        ("                Text(localized?.guide.description ?? guide.description),",
         "                Text(privateGuide?.description ?? localized?.guide.description ?? guide.description),"),
    ]
    for old, new in changes:
        raw = once(raw, old, new)
    return raw


def render_private_browse_source(raw: str) -> str:
    return once(raw, """        snapshot == null ||
        full.locales?.sourceSha256 != snapshot.sha256Hex)
      return null;
    return full.translated(offer.functionId, locale)?.guide;""", """        snapshot == null)
      return null;
    final privateGuide = full.privateGuide(
      offer.functionId, locale, sourceSnapshotSha: snapshot.sha256Hex,
    );
    if (privateGuide != null) return privateGuide;
    if (full.locales?.sourceSha256 != snapshot.sha256Hex) return null;
    return full.translated(offer.functionId, locale)?.guide;""")


MORNING_SHA = "ff23a290c950895b69ddcb046586f14339ba9256222ae233ec8e1a0235894935"
MORNING_PINS = {tag: row["morning"] for tag, row in LANGUAGES.items()}

def stage(archive: Path, receipts: Path, practice_receipts: Path, morning_receipts: Path) -> None:
    if archive.is_symlink() or receipts.is_symlink() or practice_receipts.is_symlink() or morning_receipts.is_symlink():
        raise ValueError("archive and receipt directory must not be symlinks")
    root = archive.resolve(strict=True)
    tmp = Path(tempfile.gettempdir()).resolve()
    if (root.parent != tmp or not root.name.startswith("ocf-private-locale.")
            or not root.is_dir() or any((p / ".git").exists() for p in (root, *root.parents))):
        raise ValueError("use a freshly extracted git archive in mktemp -d /tmp/ocf-private-locale.XXXXXXXX")
    assets = root / "assets/personal"
    lib = root / "lib"
    practice = root / "assets/practice"
    catalog = root / "assets/catalog"
    drafts = catalog / "function-locales-draft"
    if any(p.is_symlink() for p in (root / "assets", assets, practice, catalog, drafts, lib)):
        raise ValueError("refusing symlinked project paths")
    private = assets / "provisional"
    helper = lib / "private_locale_preview_gate.dart"
    preview_guides = lib / "private_guide_preview.dart"
    practice_paths = {loc: practice / f"affirmations-{loc}.json" for loc in PRACTICE_PINS}
    morning_paths = {loc: practice / f"morning-cues-{loc}.json" for loc in MORNING_PINS}
    morning_helper = lib / "private_morning_cues.dart"
    generated_registry = lib / "private_locale_registry.dart"
    if any(os.path.lexists(path) for path in [morning_helper, generated_registry, *morning_paths.values()]):
        raise ValueError("expected unmodified Morning Cue staging targets")
    if sha256(read_regular(practice / "morning-cues.json", 512 << 10)) != MORNING_SHA:
        raise ValueError("canonical English Morning Cues differ from pinned source")
    morning_prepared = {}
    for loc, digest in MORNING_PINS.items():
        raw = read_regular(morning_receipts / f"morning-cues-{loc}.json", 512 << 10)
        if sha256(raw) != digest:
            raise ValueError(f"{loc} Morning Cues do not match verified receipts")
        morning_prepared[loc] = raw
    morning_source = read_regular(HERE / "private_morning_cues.dart.in", 64 << 10)
    if os.path.lexists(private) or os.path.lexists(helper) or os.path.lexists(preview_guides) or any(map(os.path.lexists, practice_paths.values())):
        raise ValueError("expected unmodified private staging targets")
    english = read_regular(assets / "en-US.json", 4 << 20)
    english_practice = read_regular(practice / "affirmations.json", 4 << 20)
    rendered_guide = read_regular(lib / "official_function_guide.dart", 128 << 10)
    browse = read_regular(lib / "official_page.dart", 256 << 10)
    official_index = read_regular(catalog / "documentation-index.json", 512 << 10)
    official_detail = read_regular(catalog / "function-guides.json", 1024 << 10)
    pubspec = read_regular(root / "pubspec.yaml", 64 << 10)
    main = read_regular(lib / "main.dart", 256 << 10)
    for data, digest, label in ((english, ENGLISH_SHA, "English asset"),
                                (english_practice, PRACTICE_ENGLISH_SHA, "English affirmations"),
                                (pubspec, PUBSPEC_SHA, "public pubspec"),
                                (main, MAIN_SHA, "app main"),
                                (rendered_guide, GUIDE_RENDERER_SHA, "guide renderer"),
                                (browse, BROWSE_SHA, "official Browse renderer"),
                                (official_index, GUIDE_INDEX_SHA, "English guides index"),
                                (official_detail, GUIDE_DETAIL_SHA, "English guide details")):
        if sha256(data) != digest:
            raise ValueError(f"{label} differs from pinned source")
    prepared = {}
    for locale, (core, digest) in PINS.items():
        raw = read_regular(receipts / f"{locale}.json", 4 << 20)
        if sha256(raw) != digest:
            raise ValueError(f"{locale} receipt bytes do not match the validated bundle")
        pack = json.loads(raw)
        if (pack.get("locale") != locale or pack.get("core_revision") != core
                or pack.get("status") != "provisional"
                or pack.get("production_authorized") is not False
                or pack.get("official_audio_available") is not False
                or len(pack.get("functions", ())) != 59):
            raise ValueError(f"{locale} receipt metadata is invalid")
        prepared[locale] = raw
    practice_prepared = {}
    canonical_practice = json.loads(english_practice)
    ids = [row["id"] for row in canonical_practice["lines"]]
    if len(ids) != 783 or len(set(ids)) != 783 or canonical_practice["sourceSha256"] != PRACTICE_SOURCE_SHA:
        raise ValueError("unexpected canonical affirmation catalog")
    for locale, digest in PRACTICE_PINS.items():
        raw = read_regular(practice_receipts / f"packed-{locale}.json", 4 << 20)
        if sha256(raw) != digest:
            raise ValueError(f"{locale} affirmations do not match verified receipts")
        pack = json.loads(raw)
        if (pack.get("schema") != 1 or pack.get("locale") != locale
                or pack.get("sourceSha256") != PRACTICE_SOURCE_SHA
                or set(pack.get("entries", {})) != set(ids)
                or any(not isinstance(text, str) or not text.strip() for text in pack["entries"].values())):
            raise ValueError(f"{locale} affirmation receipt metadata is invalid")
        practice_prepared[locale] = raw
    for basename, digest in GUIDE_PINS.items():
        source = read_regular(drafts / f"{basename}.json", 1024 << 10)
        if sha256(source) != digest or json.loads(source).get("status") != "translation-draft":
            raise ValueError("unverified guide draft: " + basename)
    guide_preview_template = read_regular(HERE / "private_guide_preview.dart.in", 64 << 10)
    new_renderer = render_private_guide_source(rendered_guide.decode())
    new_browse = render_private_browse_source(browse.decode())
    data = read_regular(HERE / "private_locale_preview_gate.dart.in", 64 << 10)
    new_main = once(main.decode(), IMPORT_LINE, IMPORT_LINE + "import 'private_locale_preview_gate.dart';\n")
    new_main = once(new_main, STARTUP, EXPLICIT_STARTUP)
    new_main = once(new_main, "import 'private_locale_preview_gate.dart';",
                    "import 'private_locale_preview_gate.dart';\nimport 'private_morning_cues.dart';")
    route_anchor = "      builder: (routeContext) => PracticeReader(\n        destination: destination,\n        loadLibrary: store.load,"
    new_main = once(new_main, route_anchor,
        "      builder: (routeContext) => PracticeReader(\n"
        "        destination: destination,\n"
        "        loadLibrary: store.load,\n"
        "        loadCueChoices: (saved) => loadPrivateMorningCues(saved, Localizations.localeOf(routeContext)),")
    declarations = "".join(f"    - assets/personal/provisional/{loc}.json\n" for loc in PINS)
    new_pubspec = once(pubspec.decode(), ASSET_LINE, ASSET_LINE + declarations)
    practice_declarations = "".join(f"    - assets/practice/affirmations-{loc}.json\n" for loc in PRACTICE_PINS)
    new_pubspec = once(new_pubspec, PRACTICE_LINE, PRACTICE_LINE + practice_declarations)
    guide_declarations = "".join(f"    - assets/catalog/function-locales-draft/{name}.json\n" for name in GUIDE_PINS)
    new_pubspec = once(new_pubspec, "    - assets/catalog/function-guides.json\n",
                       "    - assets/catalog/function-guides.json\n" + guide_declarations)
    morning_line = "    - assets/practice/morning-cues.json\n"
    morning_declarations = "".join(f"    - assets/practice/morning-cues-{loc}.json\n" for loc in MORNING_PINS)
    new_pubspec = once(new_pubspec, morning_line, morning_line + morning_declarations)
    private.mkdir(mode=0o700)
    for loc, raw in morning_prepared.items():
        with morning_paths[loc].open("xb") as dst:
            dst.write(raw)
    with generated_registry.open("xb") as dst:
        dst.write(dart_preface())
    with morning_helper.open("xb") as dst:
        dst.write(morning_source)
    for locale, raw in prepared.items():
        with (private / f"{locale}.json").open("xb") as dst:
            dst.write(raw)
    for locale, raw in practice_prepared.items():
        with practice_paths[locale].open("xb") as dst:
            dst.write(raw)
    with helper.open("xb") as dst:
        dst.write(data)
    with preview_guides.open("xb") as dst:
        dst.write(guide_preview_template)
    (lib / "official_function_guide.dart").write_text(new_renderer, encoding="utf-8")
    (lib / "official_page.dart").write_text(new_browse, encoding="utf-8")
    (lib / "main.dart").write_text(new_main, encoding="utf-8")
    (root / "pubspec.yaml").write_text(new_pubspec, encoding="utf-8")
    print("Private Personal Function, affirmation and guide stage ready (es, pt-BR); standard Settings remain English without the explicit Dart flag.")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--private-provisional", required=True, action="store_true")
    p.add_argument("archive", type=Path)
    p.add_argument("receipt_directory", type=Path)
    p.add_argument("affirmation_receipt_directory", type=Path)
    p.add_argument("morning_receipt_directory", type=Path)
    args = p.parse_args()
    try:
        stage(args.archive, args.receipt_directory, args.affirmation_receipt_directory, args.morning_receipt_directory)
    except (OSError, ValueError) as exc:
        p.error(str(exc))


if __name__ == "__main__":
    main()
