// SPDX-License-Identifier: Apache-2.0
import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'l10n/language_store.dart';
import 'morning_cue_catalog.dart';
import 'personal_draft_catalog.dart';
import 'personal_plan.dart';
import 'practice_reader.dart';
import 'regular_guide_preview.dart';
import 'regular_locale_pins.dart';
import 'regular_morning_cues.dart';
import 'web_backup.dart';

const _channel = MethodChannel('org.ocfproject.ocf.preview/files');
const _desktopChannel = MethodChannel('org.ocfproject.ocf/desktop-locale');
const _appleChannel = MethodChannel('org.ocfproject.ocf/apple-locale');
const regularLocaleReceiptPath = 'assets/locale-package/receipt.json';
const _versionLimit = 2100000000;
const _historicalSourceSha =
    '27e7d4bc369e98f9f9d7cc3c3be5db8cee52463c3c7966921ee53e2e3e1dc0fb';
final _shaFormat = RegExp(r'^[a-f0-9]{64}$');
final _revisionFormat = RegExp(r'^[a-f0-9]{40}$');
final _labsVersionFormat = RegExp(r'^0\.1\.0-labs\.[1-9][0-9]{0,8}$');
final _versionFormat = RegExp(r'^0\.1\.0-alpha\.[1-9][0-9]{0,8}(?:\.[1-9][0-9]{0,8})?$');

Future<Map<String, String>?> _readInstalledEvidence() async {
  final nativeChannel = switch (defaultTargetPlatform) {
    TargetPlatform.android => _channel,
    TargetPlatform.macOS || TargetPlatform.iOS => _appleChannel,
    _ => _desktopChannel,
  };
  final evidence = await nativeChannel
      .invokeMapMethod<String, String>('regularLocaleEvidence')
      .timeout(const Duration(seconds: 2));
  if (defaultTargetPlatform != TargetPlatform.android &&
      (evidence?['versionName'] != const String.fromEnvironment('OCF_APP_VERSION') ||
       evidence?['versionCode'] != const String.fromEnvironment('OCF_APP_BUILD'))) {
    return null;
  }
  return evidence;
}

Never _invalid() => throw const FormatException('Invalid regular locale admission.');

Object? _sorted(Object? value) {
  if (value is Map<String, Object?>) {
    return SplayTreeMap<String, Object?>.from(
      value.map((key, item) => MapEntry(key, _sorted(item))),
    );
  }
  if (value is List<Object?>) return value.map(_sorted).toList(growable: false);
  return value;
}

String _hash(List<int> value) => sha256.convert(value).toString();

Uint8List _bytes(ByteData data, int limit) {
  if (data.lengthInBytes == 0 || data.lengthInBytes > limit) _invalid();
  return Uint8List.fromList(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
}

bool _sameKeys(Map<String, Object?> a, Map<String, Object?> b) =>
    a.length == b.length && a.keys.every(b.containsKey);

/// One immutable copy of admitted bytes, so subsequent model loads cannot
/// accidentally fall back to an unverified resource or a transport download.
class _VerifiedBundle extends CachingAssetBundle {
  _VerifiedBundle(this._assets);
  final Map<String, Uint8List> _assets;

  @override
  Future<ByteData> load(String key) async {
    final bytes = _assets[key];
    if (bytes == null) _invalid();
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }
}

/// Verify the complete data pair against an actual native build receipt.
/// Test-only pin injection may replace digests, never the required paths.
/// The normal startup path always uses the committed projection.
@visibleForTesting
Future<AssetBundle?> verifyRegularLocaleAssets({
  required bool enabled,
  required TargetPlatform platform,
  required bool isWeb,
  required String expectedChannel,
  required AssetBundle bundle,
  required Future<Map<String, String>?> Function() readNative,
  Map<String, String> english = regularEnglishAssets,
  Map<String, String> localized = regularLocalizedAssets,
}) async {
  if (!enabled || isWeb) return null;
  // Each platform has its own native release marker; no Android evidence
  // can open a desktop pack (or the reverse).
  final package = switch ((platform, expectedChannel)) {
    (TargetPlatform.android, 'github-preview') => 'org.ocfproject.ocf.preview',
    (TargetPlatform.android, 'play') => 'org.ocfproject.ocf',
    (TargetPlatform.android, 'private-labs') => 'org.ocfproject.ocf.labs',
    (TargetPlatform.linux, 'github-linux-deb') => 'ocf-preview',
    (TargetPlatform.windows, 'github-windows-preview') => 'ocf_preview.exe',
    (TargetPlatform.macOS, 'apple-macos-preview') => 'org.ocfproject.ocfPreview',
    (TargetPlatform.iOS, 'apple-ios-preview') => 'org.ocfproject.ocfPreview',
    (TargetPlatform.iOS, 'apple-ios-production') => 'org.ocfproject.ocf',
    (TargetPlatform.macOS, 'apple-macos-production') => 'org.ocfproject.ocf',
    _ => null,
  };
  if (package == null) return null;
  try {
    if (!_sameKeys(english, regularEnglishAssets) ||
        !_sameKeys(localized, regularLocalizedAssets) ||
        ![...english.values, ...localized.values].every(_shaFormat.hasMatch)) {
      return null;
    }
    final native = await readNative();
    const required = {
      'channel', 'package', 'appRevision', 'versionName',
      'versionCode', 'receiptSha256',
    };
    if (native == null || native.length != required.length ||
        !native.keys.every(required.contains) || native['channel'] != expectedChannel) {
      return null;
    }
    if (native['package'] != package) return null;
    final revision = native['appRevision']!;
    final version = native['versionName']!;
    final rawCode = native['versionCode']!;
    final code = int.tryParse(rawCode);
    final receiptSha = native['receiptSha256']!;
    if (!_revisionFormat.hasMatch(revision) ||
        !(expectedChannel == 'private-labs' ? _labsVersionFormat : _versionFormat).hasMatch(version) ||
        code == null || code.toString() != rawCode || code <= 0 ||
        code > _versionLimit || !_shaFormat.hasMatch(receiptSha)) return null;
    if (expectedChannel == 'private-labs' &&
        code != 5000 + int.parse(version.split('.').last)) return null;
    if (expectedChannel == 'github-preview' &&
        ('.'.allMatches(version).length != 3 ||
         code != 2000 + int.parse(version.split('.').last))) return null;
    if (platform != TargetPlatform.android &&
        ('.'.allMatches(version).length != 3 ||
         (platform == TargetPlatform.windows && code > 65535))) return null;
    if ((platform == TargetPlatform.macOS || platform == TargetPlatform.iOS) &&
        (code > 9999 || code != int.parse(version.split('.').last))) return null;
    final expected = {
      'schema': 1,
      'channel': expectedChannel,
      'package': package,
      'status': 'provisional-text',
      'official_localized_audio_available': false,
      'locales': regularLocaleTags,
      'app_revision': revision,
      'version_name': version,
      'version_code': code,
      'provenance': regularLocaleProvenance,
      'english': english,
      'localized': localized,
    };
    final bytes = _bytes(await bundle.load(regularLocaleReceiptPath), 16 * 1024);
    final canonical = utf8.encode('${jsonEncode(_sorted(expected))}\n');
    if (_hash(bytes) != receiptSha || !listEquals(bytes, canonical)) return null;
    final verified = <String, Uint8List>{};
    for (final entry in {...english, ...localized}.entries) {
      final raw = _bytes(await bundle.load(entry.key), 8 * 1024 * 1024);
      if (_hash(raw) != entry.value) return null;
      verified[entry.key] = raw;
    }
    return _VerifiedBundle(Map.unmodifiable(verified));
  } catch (_) {
    // Absence or fault never enables only one regional locale.
    return null;
  }
}

/// A successful admission supplies all existing model readers from the same
/// verified asset bytes. This is never a new recording identity or data migration.
class RegularLocaleContent {
  RegularLocaleContent._(
    this._bundle, this.personal, this.guides, this._englishMorning,
    this._presentations,
  );

  final AssetBundle _bundle;
  final PersonalDraftLoader personal;
  final RegularGuidePreview guides;
  final String _englishMorning;
  final Map<String, MorningCuePresentation? Function(JsonObject)> _presentations;

  List<OcfLanguage> get languageChoices => const [
    OcfLanguage.device, OcfLanguage.english,
    OcfLanguage.spanish, OcfLanguage.brazilianPortuguese, OcfLanguage.french,
  ];

  Future<PracticeCatalog> practice(Locale locale) =>
      loadPracticeCatalog(locale: locale, bundle: _bundle);

  Future<List<MorningCueChoice>> morning(JsonObject saved, Locale locale) =>
      regularLocaleTags.contains(locale.toLanguageTag())
      ? loadRegularMorningCues(saved, locale, bundle: _bundle)
      : Future.value(parseMorningCues(_englishMorning, saved));

  Future<MorningCuePresentation? Function(JsonObject)> presentation(Locale locale) async =>
      _presentations[locale.toLanguageTag()] ?? ((JsonObject _) => null);

  Future<PersonalDraftCatalog> transcript(String locale) => personal.load(locale);

  static Future<RegularLocaleContent?> _fromVerified(AssetBundle bundle) async {
    try {
      final english = await bundle.loadString('assets/personal/en-US.json');
      final timing = PersonalFunctionCatalog.decode(english);
      final personal = PersonalDraftLoader(
        bundle: bundle,
        receipts: {
          for (final tag in regularLocaleTags)
            tag: (
              sha256: regularLocalizedAssets['assets/personal/provisional/$tag.json']!,
              coreRevision: regularLocaleCoreRevision(tag),
            ),
        },
      );
      final canonical = await loadPracticeCatalog(bundle: bundle);
      if (canonical.lines.length != 783) return null;
      final guideDetail = await bundle.loadString('assets/catalog/function-guides.json');
      final guides = await RegularGuidePreview.load(bundle, guideDetail);
      final englishMorning = await bundle.loadString(morningEnglishPath);
      final historical = await bundle.loadString('assets/practice/historical-morning-cues.json');
      final presentations = <String, MorningCuePresentation? Function(JsonObject)>{};
      for (final locale in const [Locale('es'), Locale('pt', 'BR'), Locale('fr')]) {
        final tag = locale.toLanguageTag();
        final affirmations = await loadPracticeCatalog(locale: locale, bundle: bundle);
        if (affirmations.lines.length != canonical.lines.length) return null;
        for (var i = 0; i < canonical.lines.length; i++) {
          final source = canonical.lines[i];
          final localized = affirmations.lines[i];
          if (source.length != localized.length ||
              source.keys.where((key) => key != 'text').any(
                (key) => source[key] != localized[key])) return null;
        }
        final regional = await personal.load(tag);
        final localized = regional.matchTiming(timing);
        if (regional.unavailable.isNotEmpty ||
            localized.functions.length != 59 ||
            localized.prompts.length != 235 ||
            localized.functions.expand((plan) => plan.narratedEvents).length != 2556 ||
            guides.preparation(tag) == null) return null;
        final choices = await loadRegularMorningCues(const {}, locale, bundle: bundle);
        if (choices.where((choice) => choice.row['kind'] == 'function').length != 62 ||
            choices.where((choice) => choice.row['kind'] == 'hplus').length != 65) return null;
        final resolve = await loadRegularMorningPresentation(
          locale, bundle: bundle,
          historicalDraft: (
            raw: historical,
            sha256: regularLocalizedAssets['assets/practice/historical-morning-cues.json']!,
            originalCatalogSha256: _historicalSourceSha,
          ),
        );
        if (choices.any((choice) => resolve(choice.row) == null)) return null;
        presentations[tag] = resolve;
      }
      return RegularLocaleContent._(
        bundle, personal, guides, englishMorning,
        Map.unmodifiable(presentations),
      );
    } catch (_) {
      return null;
    }
  }
}

Future<RegularLocaleContent?> resolveInstalledRegularLocales({
  required bool enabled,
  required TargetPlatform platform,
  required bool isWeb,
  required String expectedChannel,
  AssetBundle? bundle,
  Future<Map<String, String>?> Function() readNative = _readInstalledEvidence,
}) async {
  final verified = await verifyRegularLocaleAssets(
    enabled: enabled,
    platform: platform,
    isWeb: isWeb,
    expectedChannel: expectedChannel,
    bundle: bundle ?? rootBundle,
    readNative: readNative,
  );
  if (verified == null) return null;
  return RegularLocaleContent._fromVerified(verified);
}
