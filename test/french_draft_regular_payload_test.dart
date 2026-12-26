// SPDX-License-Identifier: Apache-2.0
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/regular_locale_admission.dart';
import 'package:ocf_preview/regular_locale_pins.dart';

class Fixture extends CachingAssetBundle {
  Fixture(this.files);
  final Map<String, Uint8List> files;
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(files[key]!);
}

Object? sorted(Object? x) {
  if (x is Map<String, Object?>)
    return SplayTreeMap.of(x.map((k, v) => MapEntry(k, sorted(v))));
  if (x is List) return x.map(sorted).toList();
  return x;
}

String sha(List<int> raw) => sha256.convert(raw).toString();

void main() {
  test('private exact three-locale fixture resolves and rejects missing French bytes', () async {
    final path = Platform.environment['OCF_FRENCH_RUNTIME_FIXTURE']!;
    final files = <String, Uint8List>{
      for (final name in regularEnglishAssets.keys)
        name: File(name).readAsBytesSync(),
      for (final name in regularLocalizedAssets.keys)
        name: File('$path/$name').readAsBytesSync(),
    };
    const revision = 'ae98066d23b273a841223ca1f882956f60494270';
    final receipt = {
      'schema': 1,
      'channel': 'github-preview',
      'package': 'org.ocfproject.ocf.preview',
      'status': 'provisional-text',
      'official_localized_audio_available': false,
      'locales': regularLocaleTags,
      'app_revision': revision,
      'version_name': '0.1.0-alpha.283',
      'version_code': 2283,
      'provenance': regularLocaleProvenance,
      'english': regularEnglishAssets,
      'localized': regularLocalizedAssets,
    };
    final raw = Uint8List.fromList(
      utf8.encode('${jsonEncode(sorted(receipt))}\n'),
    );
    files[regularLocaleReceiptPath] = raw;
    Future<Map<String, String>?> native() async => {
      'channel': 'github-preview',
      'package': 'org.ocfproject.ocf.preview',
      'appRevision': revision,
      'versionName': '0.1.0-alpha.283',
      'versionCode': '2283',
      'receiptSha256': sha(raw),
    };
    Future<RegularLocaleContent?> resolve(Map<String, Uint8List> data) =>
        resolveInstalledRegularLocales(
          enabled: true,
          platform: TargetPlatform.android,
          isWeb: false,
          expectedChannel: 'github-preview',
          bundle: Fixture(data),
          readNative: native,
        );
    final content = await resolve(files);
    expect(
      content,
      isNotNull,
      reason: 'All current readers must accept the exact private French data before any release build.',
    );
    final a = content!;
    expect(a.languageChoices, contains(OcfLanguage.french));
    final en = await a.practice(const Locale('en'));
    final fr = await a.practice(const Locale('fr'));
    expect(fr.lines.length, 783);
    expect(fr.lines.map((x) => x['id']), en.lines.map((x) => x['id']));
    final choices = await a.morning({}, const Locale('fr'));
    expect(choices.where((c) => c.row['kind'] == 'hplus'), hasLength(65));
    final historical = choices.firstWhere((c) => c.row['kind'] == 'hplus');
    final presenter = await a.presentation(const Locale('fr'));
    expect(presenter(historical.row)!.text, startsWith('Active : '));
    expect(a.guides.guide('OCF-EXP-007', 'fr')!.title, 'Boule d’énergie');
    expect(a.guides.preparation('fr')!.transcript, isNotEmpty);
    final broken = Map<String, Uint8List>.from(files)
      ..remove('assets/practice/affirmations-fr.json');
    expect(await resolve(broken), isNull);
  }, skip: Platform.environment['OCF_FRENCH_RUNTIME_FIXTURE'] == null);
}
