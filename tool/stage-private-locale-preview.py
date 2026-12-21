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
import runpy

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

def dart_preface(locales, *, is_canary):
    # Deterministic projection of the same registry that validates staged bytes.
    src = ["import 'package:flutter/widgets.dart';", "import 'l10n/language_store.dart';",
           f"const privateAppRevision = '{APP_REVISION}';",
           f"const privateCoreRevision = '{CORE_REVISION}';",
           "const privateLocaleRegistry = {"]
    for tag, row in LANGUAGES.items():
        if tag not in locales:
            continue
        parts = ", ".join(repr(part) for part in tag.split("-"))
        src += [f"  '{tag}': (",
                f"    locale: Locale({parts}), language: OcfLanguage.{row['language']},",
                f"    prefix: '{row['prefix']}',",
                *[f"    {k}: '{row[k]}'," for k in ("personal", "morning", "affirmations")],
                "  ),"]
    availability = (
        "bool _androidCanaryVerified = false;\n"
        "bool get privateProvisionalLocalesAvailable => _androidCanaryVerified;\n"
        "void activateVerifiedAndroidProvisionalLocales() {\n"
        "  _androidCanaryVerified = true;\n}\n"
        if is_canary else
        "const privateProvisionalLocalesAvailable = "
        "bool.fromEnvironment('OCF_PRIVATE_PROVISIONAL_LOCALES');\n"
    )
    return ("// Generated only by disposable private staging.\n"
            + "\n".join(src + ["};", availability])).encode()

ENGLISH_SHA = "fbd4553eab68d4988d7d77342c2fa47ef35e220cc15d05b6df0a26f624f7ce8c"
PUBSPEC_SHA = "1148a09281aa6d57712feba2b360cfd5dab39e112da4fe1280fbd1afc1b6dc4f"
PRACTICE_ENGLISH_SHA = "e1f80fce248609e77c17176909b20f5ef4c70b6c53ea9aecf0495894373ffe9e"
PRACTICE_SOURCE_SHA = "b2a58a8002829a9e649ad4726bb7d763adf4399a2dae3425b7d620447d1a19c6"
PRACTICE_PINS = {tag: row["affirmations"] for tag, row in LANGUAGES.items()}
CANARY_ARB_MAX_BYTES = 256 << 10
GUIDE_RENDERER_SHA = "e195fd4bc38e9c2fc9c7c9da51a162986e05d7018992b31996d769ad1b760726"
BROWSE_SHA = "446f3a0d17e702ba713a327c5f06bd5b513db2beabb3995439b652289a046256"
GUIDE_INDEX_SHA = "7792ab2a8c46cb315b14e2d04d599106639d8534d8445d601945ef7c90490cf0"
GUIDE_DETAIL_SHA = "8675dcd0a43b435409ce48067f0b31f234e8c326afe250bdda80914f14a4fa10"
GUIDE_PINS = {
    "es": "8f162e2412a13fc034c799ccfbc69ab958bc94f254c49ec916e60972b8a1b6f1",
    "browse-cues-es": "2296bdb31e760245a561336146cce6816da40d19fc49f5ec24abf48629c85857",
    "cue-prose-es": "6fa5106d42beb3cd555a9b5dba83ae7ed40dad5a8c35dc181772a2b740e4aeb9",
    "guide-supplement-es": "72e872c62a964a134d831e08bcddeff731625fc3312ec51d9749fbecd657c344",
    "pt-BR": "77ffb70ab6dcd784dc8ecce0b473a4b83afa7dbf0b473f1a35594b134032b2ad",
    "browse-cues-pt-BR": "75d1972b992c35b9d82d448bd0b77878bd2e977ca8620392f7366c12b34daba2",
    "cue-prose-pt-BR": "d8d26793b1e0367e298ecc6fbbacfb95ecfd1d8d80e77f6d3763fc78b11a1ac2",
    "guide-supplement-pt-BR": "5100dc7acc65ceec7b713dc9e6d6029353e2812cd6ed8168d9ff6ef367d28b79",
}
PREPARATION_ASSET_DIRECTORY = "assets/catalog/preparation-locales-draft"
PREPARATION_PINS = {
    "es": "d57de72d0e5fd91bf8004ad7bbea98f98b9cb1fb4548685931cf475cdf327ee7",
    "pt-BR": "09e66d2b329b2ea9466546ba5bb4bf700425a646eacf10efaff0c21658507b8e",
}


def read_preparation_packs(locales, source_root=HERE.parent):
    packs = {}
    source = source_root / PREPARATION_ASSET_DIRECTORY
    if source.is_symlink():
        raise ValueError("refusing symlinked Preparation source directory")
    for locale in locales:
        raw = read_regular(source / f"{locale}.json", 64 << 10)
        if sha256(raw) != PREPARATION_PINS[locale]:
            raise ValueError("unverified standalone Preparation draft: " + locale)
        packs[locale] = raw
    return packs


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
ANDROID_STARTUP = """  if (const bool.fromEnvironment('OCF_ANDROID_LOCALE_CANARY') &&
      kReleaseMode && !kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    WidgetsFlutterBinding.ensureInitialized();
    unawaited(() async {
      final locale = await readAndroidLocaleCanary(
        enabled: true, platform: defaultTargetPlatform, isWeb: kIsWeb, bundle: rootBundle,
      );
      if (locale != null) {
        final preview = await resolvePrivateLocalePreview(enabled: true);
        if (preview.loader != null) {
          activateVerifiedAndroidProvisionalLocales();
          runApp(OcfPreview(
            languageChoices: preview.choices,
            personalDraftLoader: preview.loader,
          ));
          startLinuxStallPulse();
          return;
        }
      }
      runApp(const OcfPreview());
      startLinuxStallPulse();
    }());
    return;
  }
"""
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
        ("import 'official_transcript.dart';", "import 'official_transcript.dart';\nimport 'official_guides.dart';\nimport 'private_guide_preview.dart';\nimport 'private_locale_registry.dart';\nimport 'private_translation_report.dart';"),
        ("    this.supplementLocales,\n  );", "    this.supplementLocales,\n    this.privateGuides,\n  );"),
        ("  final GuideSupplementLocales? supplementLocales;", """  final GuideSupplementLocales? supplementLocales;
  final PrivateGuidePreview? privateGuides;

  OfficialGuide? privateGuide(String id, String locale, {String? sourceSnapshotSha}) =>
      sourceSnapshotSha != null && sourceSnapshotSha != privateGuideIndexSha
          ? null : privateGuides?.guide(id, locale);"""),
        ("""    return OfficialFunctionGuides.read(
      raw,
      locales: locales,""", """    final PrivateGuidePreview? privateGuides =
        privateProvisionalLocalesAvailable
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
    final translationReport = TranslationReviewScope.forView(
      locale: uiTag, provisional: id == null ? privateBadge != null : privateGuide != null,
      contextId: id ?? 'function-guide-index',
    );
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
              child: Text(translationReport?.label ?? privateBadge, style: styles.labelSmall),
            ),
          ),
        ),
"""),
        ("""            children: [
              if (guide != null) ...[""", """            children: [
              if (translationReport != null)
                TranslationReportEntry(scope: translationReport, showLabel: false),
              if (guide != null) ...["""),
        ("                Text(localized?.guide.description ?? guide.description),",
         "                Text(privateGuide?.description ?? localized?.guide.description ?? guide.description),"),
    ]
    changes.extend([
        ("""    final cue = showCue
        ? link.cue ??
              content.guides[link.id]?.commands
                  .where((command) => command.primary)
                  .firstOrNull
                  ?.cue
        : null;""", """    final linkCommand = showCue
        ? content.guides[link.id]?.commands.where((command) =>
            link.cue == null ? command.primary : command.cue == link.cue).firstOrNull
        : null;
    final localCue = content.privateGuides?.displayCue(
      linkCommand?.id, Localizations.localeOf(context).toLanguageTag());
    final cue = showCue ? localCue ?? link.cue ?? linkCommand?.cue : null;"""),
        ("""        cue != null &&
        Localizations.localeOf(context).languageCode !=""",
         """        cue != null && localCue == null &&
        Localizations.localeOf(context).languageCode !="""),
        ("""    final styles = Theme.of(context).textTheme;""",
         """    final localPreparation = content.privateGuides?.preparationInstructions(uiTag);
    final closeCue = id == 'OCF-FND-001'
        ? content.privateGuides?.displayCue('OCF-CMD-FND-001-ACCESS-CLOSE', uiTag)
        : null;
    final styles = Theme.of(context).textTheme;"""),
        ("""                if (uiLanguage != 'en')
                  Text(""",
         """                if (uiLanguage != 'en' && privateGuide == null)
                  Text("""),
        ("""                    command.cue,
                    style: functionCueStyle(context, styles.titleSmall),
                    locale: uiLanguage == _spokenCueLocale.languageCode
                        ? null
                        : _spokenCueLocale,""",
         """                    content.privateGuides?.displayCue(command.id, uiTag) ?? command.cue,
                    style: functionCueStyle(context, styles.titleSmall),
                    locale: uiLanguage == _spokenCueLocale.languageCode
                        || content.privateGuides?.displayCue(command.id, uiTag) != null
                        ? null
                        : _spokenCueLocale,"""),
        ("""                if (guide.duration.isNotEmpty)""",
         """                if (closeCue != null) ...[
                  const SizedBox(height: 12),
                  Text(l10n.guideSecondaryCue, style: styles.titleMedium),
                  Text(closeCue, style: functionCueStyle(context, styles.titleSmall)),
                ],
                if (guide.duration.isNotEmpty)"""),
        ("""                  Text(content.preparation),""",
         """                  Text(localPreparation ?? content.preparation),"""),
    ])
    for old, new in changes:
        raw = once(raw, old, new)
    return raw


def render_private_help_source(raw: str) -> str:
    """Expose the general report only after the selected Help overlay loaded."""
    raw = once(raw, "import 'reality_practice.dart';",
               "import 'reality_practice.dart';\n"
               "import 'private_locale_registry.dart';\n"
               "import 'private_translation_report.dart';")
    raw = once(raw, "            final appGuides = appHelpGuides(l10n);",
               """            final appGuides = appHelpGuides(l10n);
            final translationReport = TranslationReviewScope.forHelpView(
              locale: _helpLocale(l10n),
              resolvedLocale: help.locale,
              provisional: privateProvisionalLocalesAvailable &&
                  privateLocaleRegistry.containsKey(_helpLocale(l10n)),
            );""")
    return once(raw, """                if (!searching) ...[
                  for (final article in appGuides)""",
                """                if (!searching) ...[
                  if (translationReport != null)
                    TranslationReportEntry(scope: translationReport),
                  for (final article in appGuides)""")


def render_private_browse_source(raw: str) -> str:
    localized = once(raw, """        snapshot == null ||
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


    changes = (
        ("    required this.onStarted,\n    this.parentLabel",
         "    required this.onStarted,\n    this.onLocalizedPlaybackTitle,\n    this.parentLabel"),
        ("  final OfficialPlaybackStarted onStarted;",
         "  final OfficialPlaybackStarted onStarted;\n  final void Function(OfficialAudio asset, String title)? onLocalizedPlaybackTitle;"),
        ("  Future<void> _playLeased(OfficialRecordingFormat format) async {", """  String? _localizedPlaybackTitle(OfficialAudio offer) {
    if (!mounted || offer.locale != 'en-US') return null;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final guides = _fullGuides?.privateGuides;
    if (guides?.badge(locale) == null) return null;
    if (offer.isPreparation) return guides?.preparation(locale)?.title;
    return _reviewedBrowseGuide(offer, locale)?.title;
  }

  void _handoffPlayback(OfficialAudio offer, String mode, {File? temporary, int? metadataToken}) {
    final title = _localizedPlaybackTitle(offer);
    if (title != null) widget.onLocalizedPlaybackTitle?.call(offer, title);
    widget.onStarted(offer, mode, temporary: temporary, metadataToken: metadataToken);
  }

  Future<void> _playLeased(OfficialRecordingFormat format) async {"""),
        ("    diagnosticsLog.record(DiagnosticEvent.officialPlaybackRequested);\n    final transfer",
         "    final localizedTitle = _localizedPlaybackTitle(offer);\n"
         "    final playbackTitle = localizedTitle ?? offer.title;\n"
         "    diagnosticsLog.record(DiagnosticEvent.officialPlaybackRequested);\n    final transfer"),
        ("'${offer.title}: ${l10n.officialStatusPreparing(format.label)}'", "'$playbackTitle: ${l10n.officialStatusPreparing(format.label)}'"),
        ("'title': offer.title,\n                'status': copy.officialStatusDownloadingTemporary",
         "'title': playbackTitle,\n                'status': copy.officialStatusDownloadingTemporary"),
        ("'${offer.title}: ${phase(l10n)}'", "'$playbackTitle: ${phase(l10n)}'"),
        ("title: offer.title,\n        subtitle: '${offer.voice} · ${format.label} original recording',",
         "title: playbackTitle,\n"
         "        subtitle: localizedTitle == null\n"
         "          ? '${offer.voice} · ${format.label} original recording'\n"
         "          : '${offer.voice} · ${format.label} · ${copy.playerOriginal}',"),
        ("      widget.onStarted(\n        offer,\n        'Original recording',",
         "      _handoffPlayback(\n        offer,\n        'Original recording',"),
        ("                                    onStarted: widget.onStarted,",
         "                                    onStarted: _handoffPlayback,\n"
         "                                    displayTitle: (_) => _localizedPlaybackTitle(offer) ?? offer.title,"),
        ("import 'official_transcript.dart';",
         "import 'official_transcript.dart';\nimport 'private_function_transcript.dart';\nimport 'private_translation_report.dart';"),
        ("label: Text(l10n.detailReadTranscript(offer.edition)),",
         """label: Text(localizedBrowse && offer.locale == 'en-US'
                            ? '${l10n.detailReadTranscript(offer.edition)} · ${locale == 'es' ? 'Inglés' : 'Inglês'}'
                            : l10n.detailReadTranscript(offer.edition)),"""),
        ("    final query = _query.trim().toLowerCase();",
         "    final preparation = _fullGuides?.privateGuides?.preparation(locale);\n"
         "    final query = _query.trim().toLowerCase();"),
        ("            row.title,",
         "            row.title,\n            if (row.isPreparation && preparation != null) ...[preparation.title, preparation.category],"),
        ("                    if (reading?.transcript case final transcript?)",
         """                    if (offer.isPreparation && preparation != null)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.article_outlined),
                        label: Text(locale == 'es' ? 'Leer el guion en español' : 'Ler o roteiro em português'),
                        onPressed: () => Navigator.push<void>(context, MaterialPageRoute(
                          builder: (context) => Scaffold(
                            appBar: AppBar(title: Text(preparation.title)),
                            body: ListView(
                              padding: const EdgeInsets.all(24),
                              children: [
                                Text(locale == 'es'
                                  ? 'Guion provisional. No es la transcripción sincronizada de la grabación oficial en inglés.'
                                  : 'Roteiro provisório. Não é a transcrição sincronizada da gravação oficial em inglês.'),
                                const SizedBox(height: 16),
                                SelectableText(preparation.transcript),
                              ],
                            ),
                          ),
                        )),
                      ),
                    if (!offer.isPreparation && offer.locale == 'en-US' &&
                        _fullGuides?.privateGuide(offer.functionId, locale,
                          sourceSnapshotSha: _guideSnapshot?.sha256Hex ?? '') != null)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.article_outlined),
                        label: Text(locale == 'es' ? 'Leer el guion completo en español' : 'Ler o roteiro completo em português'),
                        onPressed: () => Navigator.push<void>(context, MaterialPageRoute(
                          builder: (_) => PrivateFunctionTranscriptPage(
                            id: offer.functionId,
                            title: displayTitle(offer),
                            locale: locale,
                          ),
                        )),
                      ),
                    if (reading?.transcript case final transcript?)"""),
        ("    final offerCues = offer == null",
         "    String displayTitle(OfficialAudio row) => (row.isPreparation ? preparation?.title : reviewedFor(row)?.title) ?? row.title;\n"
         "    final localizedBrowse = _fullGuides?.privateGuides?.badge(locale) != null;\n"
         "    final translationReport = offer == null ? null : TranslationReviewScope.forView(\n"
         "      locale: locale, contextId: offer.functionId,\n"
         "      provisional: offer.isPreparation ? preparation != null :\n"
         "        _fullGuides?.privateGuide(offer.functionId, locale,\n"
         "          sourceSnapshotSha: _guideSnapshot?.sha256Hex ?? '') != null,\n"
         "    );\n"
         "    String learnedText(LearnedLabel label) => localizedBrowse\n"
         "        ? _localizedLearnedLabel(locale, label) : label.text;\n"
         "    final offerCues = offer == null"),
        ("title: Text(offer?.title ?? l10n.officialAudio)",
         "title: Text(offer == null ? l10n.officialAudio : displayTitle(offer))"),
        ("                    title: Text(\n                      first.title,",
         "                    title: Text(\n                      displayTitle(first),"),
        ("browsePlayEdition(first.title, first.edition)", "browsePlayEdition(displayTitle(first), first.edition)"),
        ("                                first.title,", "                                displayTitle(first),"),
        ("              [localized.title, localized.description].any(",
         "              [localized.title, localized.description, localized.category, ...localized.cues].any("),
        ("message: learned?.text ?? l10n.browseUnlearned,",
         "message: learned == null ? l10n.browseUnlearned : learnedText(learned),"),
        ("final summary = _summary(first, showLearned: false);",
         "final summary = _summary(first, showLearned: false, locale: localizedBrowse ? locale : null, categoryOverride: reviewed?.category);"),
        ("if (_summary(offer).isNotEmpty) Text(_summary(offer)),",
         "if (_summary(offer, locale: localizedBrowse ? locale : null, categoryOverride: reviewedFor(offer)?.category).isNotEmpty)\n"
         "                      Text(_summary(offer, locale: localizedBrowse ? locale : null, categoryOverride: reviewedFor(offer)?.category)),\n"
         "                    if (localizedBrowse && offer.locale == 'en-US')\n"
         "                      Text(locale == 'es' ? 'Grabación oficial en inglés' : 'Gravação oficial em inglês'),\n"
         "                    if (translationReport != null) TranslationReportEntry(scope: translationReport),"),
        ("String _summary(OfficialAudio offer, {bool showLearned = true}) {\n    final category = _guide(offer)?.category ?? '';",
         "String _summary(OfficialAudio offer, {bool showLearned = true, String? locale, String? categoryOverride}) {\n"
         "    final category = categoryOverride ?? _guide(offer)?.category ?? '';"),
        ("        'Introductory session'", "        locale == 'es' ? 'Sesión introductoria' : locale == 'pt-BR' ? 'Sessão introdutória' : 'Introductory session'"),
        ("if (_learnedLabels[offer.assetId] case final label?) label.text,",
         "if (_learnedLabels[offer.assetId] case final label?) _localizedLearnedLabel(locale, label),"),
        ("if (_practiceLabel(offer) case final label?) label,",
         "if (_practiceLabel(offer, locale: locale) case final label?) label,"),
        ("String? _practiceLabel(OfficialAudio offer) {",
         "String? _practiceLabel(OfficialAudio offer, {String? locale}) {"),
        ("    return switch (count) {\n      0 => null,",
         "    if (count > 0 && locale == 'es') return count == 1 ? '1 escucha completa' : '$count escuchas completas';\n"
         "    if (count > 0 && locale == 'pt-BR') return count == 1 ? '1 reprodução completa' : '$count reproduções completas';\n"
         "    return switch (count) {\n      0 => null,"),
        ("  int _learningRead = 0;", """  static String _localizedLearnedLabel(String? locale, LearnedLabel label) => switch (locale) {
    'es' => switch (label) {
      LearnedLabel.exactRecording => 'Grabación aprendida',
      LearnedLabel.personalFunction => 'Aprendida con tu función personal',
      LearnedLabel.anotherEdition => 'Otra edición en el historial de aprendizaje',
      LearnedLabel.guide => 'Guía en el historial de aprendizaje',
    },
    'pt-BR' => switch (label) {
      LearnedLabel.exactRecording => 'Gravação aprendida',
      LearnedLabel.personalFunction => 'Aprendida com sua função pessoal',
      LearnedLabel.anotherEdition => 'Outra edição no histórico de aprendizado',
      LearnedLabel.guide => 'Guia no histórico de aprendizado',
    },
    _ => label.text,
  };

  int _learningRead = 0;"""),
    )
    for old, new in changes:
        localized = once(localized, old, new)
    if localized.count("browsePlayLatest(first.title)") != 2:
        raise ValueError("expected exact official Browse accessible title call sites")
    return localized.replace("browsePlayLatest(first.title)", "browsePlayLatest(displayTitle(first))")

MORNING_SHA = "ff23a290c950895b69ddcb046586f14339ba9256222ae233ec8e1a0235894935"
MORNING_PINS = {tag: row["morning"] for tag, row in LANGUAGES.items()}

def stage(archive: Path, receipts: Path, practice_receipts: Path,
          morning_receipts: Path, canary_receipt: Path | None = None) -> None:
    if archive.is_symlink() or receipts.is_symlink() or practice_receipts.is_symlink() or morning_receipts.is_symlink():
        raise ValueError("archive and receipt directory must not be symlinks")
    root = archive.resolve(strict=True)
    tmp = Path(tempfile.gettempdir()).resolve()
    if (root.parent != tmp or not root.name.startswith("ocf-private-locale.")
            or not root.is_dir() or any((p / ".git").exists() for p in (root, *root.parents))):
        raise ValueError("use a freshly extracted git archive in mktemp -d /tmp/ocf-private-locale.XXXXXXXX")
    canary = None
    if canary_receipt is not None:
        gate = runpy.run_path(str(HERE.parent / "packaging/check-android-locale-canary.py"))
        canary = read_regular(canary_receipt, 16 << 10)
        proposal = json.loads(canary, object_pairs_hook=gate["unique_keys"])
        if not isinstance(proposal, dict):
            raise ValueError("expected a canary receipt object")
        if proposal.get("schema") == 2 and proposal.get("locales") == list(gate["PAIR"]):
            locales = gate["PAIR"]
        elif isinstance(proposal.get("locale"), str) and proposal["locale"] in LANGUAGES:
            locales = (proposal["locale"],)
        else:
            raise ValueError("expected one allowed locale or the exact Spanish/PT-BR pair")
        marker = ",".join(locales)
        app_revision, website_revision = (proposal.get(key) for key in ("app_revision", "website_revision"))
        version_name, version_code = (proposal.get(key) for key in ("version_name", "version_code"))
        if (not isinstance(app_revision, str) or not gate["HEX40"].fullmatch(app_revision)
                or not isinstance(website_revision, str) or not gate["HEX40"].fullmatch(website_revision)
                or not isinstance(version_name, str) or not re.fullmatch(r"0\.1\.0-alpha\.[1-9][0-9]*", version_name)
                or type(version_code) is not int or not 0 < version_code <= 2100000000
                or type(proposal.get("schema")) is not int
                or proposal != gate["expected_receipt"](marker, app_revision,
                                                        website_revision, version_name, version_code)):
            raise ValueError("canary receipt does not match exact staged asset pins")
    else:
        locales = tuple(LANGUAGES)
    guide_pins = {name: digest for name, digest in GUIDE_PINS.items()
                  if any(name == locale or name.endswith("-" + locale) for locale in locales)}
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
    practice_paths = {loc: practice / f"affirmations-{loc}.json" for loc in locales}
    morning_paths = {loc: practice / f"morning-cues-{loc}.json" for loc in locales}
    morning_helper = lib / "private_morning_cues.dart"
    generated_registry = lib / "private_locale_registry.dart"
    if any(os.path.lexists(path) for path in [morning_helper, generated_registry, *morning_paths.values()]):
        raise ValueError("expected unmodified Morning Cue staging targets")
    if sha256(read_regular(practice / "morning-cues.json", 512 << 10)) != MORNING_SHA:
        raise ValueError("canonical English Morning Cues differ from pinned source")
    morning_prepared = {}
    for loc in locales:
        digest = MORNING_PINS[loc]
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
    for locale in locales:
        core, digest = PINS[locale]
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
    for locale in locales:
        digest = PRACTICE_PINS[locale]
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
    browse_payloads = {}
    for basename, digest in guide_pins.items():
        source_path = (HERE.parent / "localization/browse-cue-drafts" if basename.startswith("browse-cues-") else drafts) / f"{basename}.json"
        source = read_regular(source_path, 1024 << 10)
        if basename.startswith("browse-cues-"):
            browse_payloads[basename] = source
        if sha256(source) != digest or json.loads(source).get("status") != "translation-draft":
            raise ValueError("unverified guide draft: " + basename)
    preparation_packs = read_preparation_packs(locales)
    preparation_target = root / PREPARATION_ASSET_DIRECTORY
    if preparation_target.is_symlink():
        raise ValueError("refusing symlinked Preparation target directory")
    for locale, raw in preparation_packs.items():
        path = preparation_target / f"{locale}.json"
        if os.path.lexists(path) and read_regular(path, 64 << 10) != raw:
            raise ValueError("stale standalone Preparation staging target: " + locale)
    guide_preview_template = read_regular(HERE / "private_guide_preview.dart.in", 64 << 10)
    translation_report_path = lib / "private_translation_report.dart"
    if os.path.lexists(translation_report_path):
        raise ValueError("expected unstaged translation reporting source")
    translation_report_source = read_regular(HERE / "private_translation_report.dart.in", 32 << 10)
    new_renderer = render_private_guide_source(rendered_guide.decode())
    new_browse = render_private_browse_source(browse.decode())
    help_path = lib / "listening_help.dart"
    new_help = render_private_help_source(read_regular(help_path, 128 << 10).decode())
    data = read_regular(HERE / "private_locale_preview_gate.dart.in", 64 << 10)
    new_main = once(main.decode(), IMPORT_LINE, IMPORT_LINE + "import 'private_locale_preview_gate.dart';\n")
    if canary is None:
        new_main = once(new_main, STARTUP, EXPLICIT_STARTUP)
    else:
        new_main = once(new_main, "        kReleaseMode;",
                        "        defaultTargetPlatform,\n        kIsWeb,\n        kReleaseMode;")
        new_main = once(new_main, IMPORT_LINE, IMPORT_LINE + "import 'android_locale_canary.dart';\n")
        new_main = once(new_main, STARTUP, ANDROID_STARTUP + STARTUP)
        new_main = once(new_main, "OcfLanguage.spanish => 'Español',",
                        "OcfLanguage.spanish => 'Español (provisional)',")
        new_main = once(new_main, "OcfLanguage.brazilianPortuguese => 'Português (Brasil)',",
                        "OcfLanguage.brazilianPortuguese => 'Português (Brasil, provisório)',")

    new_main = once(new_main, "import 'private_locale_preview_gate.dart';",
                    "import 'private_locale_preview_gate.dart';\nimport 'private_morning_cues.dart';"
                    + ("\nimport 'private_locale_registry.dart';" if canary is not None else ""))
    route_anchor = "      builder: (routeContext) => PracticeReader(\n        destination: destination,\n        loadLibrary: store.load,"
    new_main = once(new_main, route_anchor,
        "      builder: (routeContext) => PracticeReader(\n"
        "        destination: destination,\n"
        "        loadLibrary: store.load,\n"
        "        loadCueChoices: (saved) => loadPrivateMorningCues(saved, Localizations.localeOf(routeContext)),")
    new_main = once(new_main, "  String _playingTitle = 'Session';",
                    "  String _playingTitle = 'Session';\n"
                    "  ({String assetId, String title})? _officialDisplayTitle;")
    new_main = once(new_main, "    _temporaryOfficialAudio = temporary;\n    if (!mounted) return;",
                    "    final localized = _officialDisplayTitle;\n"
                    "    _officialDisplayTitle = null;\n"
                    "    _temporaryOfficialAudio = temporary;\n    if (!mounted) return;")
    new_main = once(new_main, "      _playingTitle = asset.title;",
                    "      _playingTitle = localized?.assetId == asset.assetId ? localized!.title : asset.title;")
    new_main = once(new_main, "        onStarted: _officialStarted,",
                    "        onStarted: _officialStarted,\n"
                    "        onLocalizedPlaybackTitle: (asset, title) {\n"
                    "          _officialDisplayTitle = (assetId: asset.assetId, title: title);\n"
                    "        },")
    declarations = "".join(f"    - assets/personal/provisional/{loc}.json\n" for loc in locales)
    new_pubspec = once(pubspec.decode(), ASSET_LINE, ASSET_LINE + declarations)
    practice_declarations = "".join(f"    - assets/practice/affirmations-{loc}.json\n" for loc in locales)
    new_pubspec = once(new_pubspec, PRACTICE_LINE, PRACTICE_LINE + practice_declarations)
    guide_declarations = "".join(f"    - assets/catalog/function-locales-draft/{name}.json\n" for name in guide_pins)
    new_pubspec = once(new_pubspec, "    - assets/catalog/function-guides.json\n",
                       "    - assets/catalog/function-guides.json\n" + guide_declarations)
    preparation_declarations = "".join(
        f"    - {PREPARATION_ASSET_DIRECTORY}/{locale}.json\n" for locale in preparation_packs
    )
    new_pubspec = once(new_pubspec, "    - assets/catalog/function-guides.json\n",
                       "    - assets/catalog/function-guides.json\n" + preparation_declarations)
    morning_line = "    - assets/practice/morning-cues.json\n"
    morning_declarations = "".join(f"    - assets/practice/morning-cues-{loc}.json\n" for loc in locales)
    new_pubspec = once(new_pubspec, morning_line, morning_line + morning_declarations)
    staged_language_help = {}
    if canary is not None:
        new_main = once(
            new_main, "          Text(l10n.languageHelp),",
            "          Text(widget.languageChoices.any((choice) => "
            "choice == OcfLanguage.spanish || choice == OcfLanguage.brazilianPortuguese)\n"
            "              ? l10n.previewLanguageHelp\n"
            "              : l10n.languageHelp),",
        )
        for loc in ("en", *locales):
            path = lib / "l10n" / f"app_{loc.replace('-', '_')}.arb"
            current = read_regular(path, CANARY_ARB_MAX_BYTES).decode()
            staged_language_help[path] = android_canary_help(loc, current)
        marker_dir = root / "assets/locale-canary"
        bridge = lib / "android_locale_canary.dart"
        if os.path.lexists(marker_dir) or os.path.lexists(bridge):
            raise ValueError("expected unmodified Android canary staging targets")
        bridge_source = read_regular(HERE / "android_locale_canary.dart.in", 64 << 10)
        new_pubspec = once(new_pubspec, ASSET_LINE,
                           ASSET_LINE + "    - assets/locale-canary/receipt.json\n")
        marker_dir.mkdir(mode=0o700)
        with (marker_dir / "receipt.json").open("xb") as dst:
            dst.write(canary)
        with bridge.open("xb") as dst:
            dst.write(bridge_source)
    for basename, payload in browse_payloads.items():
        with (drafts / f"{basename}.json").open("xb") as dst:
            dst.write(payload)
    for path, data_with_help in staged_language_help.items():
        path.write_text(data_with_help, encoding="utf-8")
    preparation_target.mkdir(mode=0o700, exist_ok=True)
    for locale, raw in preparation_packs.items():
        path = preparation_target / f"{locale}.json"
        if not path.exists():
            with path.open("xb") as dst:
                dst.write(raw)
    private.mkdir(mode=0o700)
    for loc, raw in morning_prepared.items():
        with morning_paths[loc].open("xb") as dst:
            dst.write(raw)
    with generated_registry.open("xb") as dst:
        dst.write(dart_preface(locales, is_canary=canary is not None))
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
    with translation_report_path.open("xb") as dst:
        dst.write(translation_report_source)
    with (lib / "private_function_transcript.dart").open("xb") as dst:
        dst.write(read_regular(HERE / "private_function_transcript.dart.in", 64 << 10))
    (lib / "official_function_guide.dart").write_text(new_renderer, encoding="utf-8")
    (lib / "official_page.dart").write_text(new_browse, encoding="utf-8")
    help_path.write_text(new_help, encoding="utf-8")
    (lib / "main.dart").write_text(new_main, encoding="utf-8")
    (root / "pubspec.yaml").write_text(new_pubspec, encoding="utf-8")
    print(f"Provisional locale assets staged: {', '.join(locales)}. Ordinary Settings stay English until the verified Preview admission path enables regional choices.")


def android_canary_help(locale: str, arb: str) -> str:
    """Add accurate help to exact staged ARBs without modifying ordinary copy."""
    messages = {
        "en": "The selected language is used for menus, displayed cues, and scripts. Official audio and its matching transcripts remain in English.",
        "es": "Los menús, las frases de activación que se muestran y los guiones usan el idioma elegido. El audio oficial y las transcripciones de esas grabaciones siguen en inglés.",
        "pt-BR": "Os menus, os comandos de ativação exibidos e os roteiros usam o idioma escolhido. O áudio oficial e as transcrições dessas gravações continuam em inglês.",
    }
    text = json.dumps(messages[locale], ensure_ascii=False)
    if "previewLanguageHelp" in json.loads(arb):
        raise ValueError("unexpected existing Preview language help")
    if locale == "pt-BR":
        return once(arb, '  "@@locale": "pt_BR",',
                    f'  "@@locale": "pt_BR",\n  "previewLanguageHelp": {text},')
    current = json.loads(arb)["languageHelp"]
    line = f'  "languageHelp": {json.dumps(current, ensure_ascii=False)},'
    return once(arb, line, f'{line}\n  "previewLanguageHelp": {text},')


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--private-provisional", action="store_true")
    mode.add_argument("--android-canary-receipt", type=Path)
    p.add_argument("archive", type=Path)
    p.add_argument("receipt_directory", type=Path)
    p.add_argument("affirmation_receipt_directory", type=Path)
    p.add_argument("morning_receipt_directory", type=Path)
    args = p.parse_args()
    try:
        stage(args.archive, args.receipt_directory, args.affirmation_receipt_directory,
              args.morning_receipt_directory, args.android_canary_receipt)
    except (OSError, ValueError) as exc:
        p.error(str(exc))


if __name__ == "__main__":
    main()
