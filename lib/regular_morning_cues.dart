// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'historical_morning_display.dart';
import 'morning_cue_catalog.dart';
import 'regular_locale_pins.dart';
import 'web_backup.dart';

const morningEnglishPath = 'assets/practice/morning-cues.json';
final morningEnglishSha = regularEnglishAssets[morningEnglishPath]!;
const _guideSource = '22e65458a575e0a876a46f5d76b779521f758dc4';
String _sha(String value) => sha256.convert(utf8.encode(value)).toString();
Never _reject() => throw const FormatException('Unexpected regular Morning Cue source');

List<MorningCueChoice> projectRegularMorningCues(
  String english,
  String draft,
  String locale,
  JsonObject saved,
) {
  final pin = regularLocalizedAssets['assets/practice/morning-cues-$locale.json'];
  final prefix = const {'es': 'Activa', 'pt-BR': 'Ative', 'fr': 'Active', 'zh-Hans':'启动'}[locale];
  if (pin == null || prefix == null || _sha(english) != morningEnglishSha || _sha(draft) != pin) _reject();
  final baseline = jsonDecode(english) as JsonObject;
  final pack = jsonDecode(draft) as JsonObject;
  if (pack['schema'] != 'ocf-private-morning-cue-preview/v1' ||
      pack['status'] != 'provisional' || pack['locale'] != locale ||
      pack['app_revision'] != regularLocaleProvenance['app_canonical'] || pack['core_revision'] != regularLocaleCoreRevision(locale) ||
      pack['canonical_guide_source'] != _guideSource ||
      pack['english_asset_sha256'] != morningEnglishSha ||
      pack['official_originals_localized'] != false) _reject();
  final eligible = {
    for (final choice in parseMorningCues(english, const {}))
      if (choice.row['kind'] == 'function')
        (choice.row['subject'], choice.row['command']):
          ((choice.row['guide'] as JsonObject)['snapshot'] as JsonObject)['fields']
            as JsonObject,
  };
  final subjects = <String, Object?>{};
  for (final entry in (pack['subjects'] as List).cast<JsonObject>()) {
    final id = entry['function_id'] as String;
    final title = entry['title'] as String;
    if (subjects.containsKey(id) || title.trim().isEmpty) _reject();
    final fields = <String, Object?>{};
    for (final row in (entry['commands'] as List).cast<JsonObject>()) {
      final command = row['command_id'] as String;
      final stem = 'command.$command';
      final canonical = eligible.remove((id, command));
      final spoken = row['spoken_cue'] as String;
      final display = row['display_cue'] as String;
      if (canonical == null || canonical['$stem.role'] != row['role'] ||
          !(locale == 'zh-Hans' ? spoken.startsWith(prefix) && spoken.length > prefix.length : spoken.toLowerCase().startsWith('${prefix.toLowerCase()} ')) ||
          display.trim().isEmpty) _reject();
      fields['$stem.role'] = row['role'];
      fields['$stem.spoken_cue'] = spoken;
      fields['$stem.display_cue'] = display;
    }
    final snapshot = {'schema': 1, 'fields': fields};
    subjects[id] = {
      'title': title,
      'guide': {
        'commit': regularLocaleCoreRevision(locale),
        'locale': locale,
        'snapshot': snapshot,
        'fingerprint': backupDigest(snapshot),
      },
    };
  }
  if (subjects.length != 59 || eligible.isNotEmpty ||
      (baseline['originals'] as List).length != 65) _reject();
  final choices = parseMorningCues(jsonEncode({...baseline, 'subjects': subjects}), saved);
  String group(String source) => switch ((locale, source)) {
    ('es', 'OCF · current guide') => 'OCF · guía actual',
    ('es', 'OCF · learned guide') => 'OCF · guía aprendida',
    ('es', 'OCF · favorite function') => 'OCF · función favorita',
    ('pt-BR', 'OCF · current guide') => 'OCF · guia atual',
    ('pt-BR', 'OCF · learned guide') => 'OCF · guia aprendido',
    ('pt-BR', 'OCF · favorite function') => 'OCF · função favorita',
    ('es', 'Original Human Plus · Project-recorded') => 'Human Plus original · Grabado por el proyecto · Inglés',
    ('es', 'Original Human Plus · Archive command corroborated') => 'Human Plus original · Comando corroborado en el archivo · Inglés',
    ('pt-BR', 'Original Human Plus · Project-recorded') => 'Human Plus original · Gravado pelo projeto · Inglês',
    ('pt-BR', 'Original Human Plus · Archive command corroborated') => 'Human Plus original · Comando confirmado no arquivo · Inglês',
    ('fr', 'OCF · current guide') => 'OCF · guide actuel',
    ('fr', 'OCF · learned guide') => 'OCF · guide appris',
    ('fr', 'OCF · favorite function') => 'OCF · fonction favorite',
    ('fr', 'Original Human Plus · Project-recorded') => 'Human Plus original · Consigné par le projet · Anglais',
    ('fr', 'Original Human Plus · Archive command corroborated') => 'Human Plus original · Commande corroborée par les archives · Anglais',
    ('zh-Hans', "OCF · current guide") => "OCF · 当前指南",
    ('zh-Hans', "OCF · learned guide") => "OCF · 已掌握的指南",
    ('zh-Hans', "OCF · favorite function") => "OCF · 收藏的功能",
    ('zh-Hans', "Original Human Plus · Project-recorded") => "原始 Human Plus · 项目记录 · 英语",
    ('zh-Hans', "Original Human Plus · Archive command corroborated") => "原始 Human Plus · 归档佐证的指令 · 英语",
    _ => source,
  };
  return [
    for (final choice in choices)
      (title: choice.title, text: choice.text, group: group(choice.group), row: choice.row),
  ];
}

Future<List<MorningCueChoice>> loadRegularMorningCues(
  JsonObject saved,
  Locale locale, {
  AssetBundle? bundle,
}) async {
  final assets = bundle ?? rootBundle;
  final tag = locale.toLanguageTag();
  final english = await assets.loadString(morningEnglishPath);
  if (!regularLocaleTags.contains(tag)) return parseMorningCues(english, saved);
  return projectRegularMorningCues(
    english,
    await assets.loadString('assets/practice/morning-cues-$tag.json'),
    tag,
    saved,
  );
}

typedef RegularMorningAdmission = ({
  List<MorningCueChoice> choices,
  MorningCuePresentation? Function(JsonObject) presentation,
});

/// Validate each pinned locale projection once for ordinary all-locale admission.
/// Every historical/official presentation is still constructed and checked.
Future<Map<String, RegularMorningAdmission>> loadRegularMorningAdmissions({
  AssetBundle? bundle,
  required ({String raw, String sha256, String originalCatalogSha256}) historicalDraft,
}) => _loadRegularMorningAdmissions(regularLocaleTags, bundle ?? rootBundle, historicalDraft);

/// Display equivalent official cues matched against the pinned language
/// packs. Keep the saved cue, full guide, learned facts and recordings intact.
Future<MorningCuePresentation? Function(JsonObject)> loadRegularMorningPresentation(
  Locale locale, {
  AssetBundle? bundle,
  ({String raw, String sha256, String originalCatalogSha256})? historicalDraft,
}) async {
  final tag = locale.toLanguageTag();
  if (!regularLocaleTags.contains(tag)) return (_) => null;
  final admitted = await _loadRegularMorningAdmissions([tag], bundle ?? rootBundle, historicalDraft);
  return admitted[tag]!.presentation;
}

Future<Map<String, RegularMorningAdmission>> _loadRegularMorningAdmissions(
  List<String> requested, AssetBundle assets,
  ({String raw, String sha256, String originalCatalogSha256})? historicalDraft,
) async {
  final english = await assets.loadString(morningEnglishPath);
  final regional = await Future.wait([
    for (final source in regularLocaleTags)
      assets.loadString('assets/practice/morning-cues-$source.json').then(
        (raw) => (source, projectRegularMorningCues(english, raw, source, const {})),
      ),
  ]);
  final originals = parseMorningCues(english, const {});
  final sourceRows = [
    ...originals,
    for (final (_, rows) in regional) ...rows,
  ];
  // Historical display is a required part of ordinary paired admission.
  if (historicalDraft == null) _reject();
  final result = <String, RegularMorningAdmission>{};
  for (final tag in requested) {
    final choices = regional.singleWhere((pair) => pair.$1 == tag).$2;
    final official = morningCuePresentation(sourceRows, choices);
    final historical = historicalMorningDisplay(
      historicalDraft.raw,
      locale: tag,
      payloadSha256: historicalDraft.sha256,
      originalCatalogSha256: historicalDraft.originalCatalogSha256,
      originals: originals,
    );
    result[tag] = (choices: choices, presentation: (JsonObject row) => historical(row) ?? official(row));
  }
  return Map.unmodifiable(result);
}
