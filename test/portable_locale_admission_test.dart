// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/l10n/portable_locale_admission.dart';

void main() {
  const marker = 'assets/locale-release/portable-receipt.json';
  const version = '0.1.0-alpha.240';
  final appSha = '1' * 40;
  const linux = (
    platform: 'linux',
    architecture: 'x64',
    channel: 'linux-direct',
  );
  const windows = (
    platform: 'windows',
    architecture: 'x64',
    channel: 'windows-direct',
  );
  const macos = (
    platform: 'macos',
    architecture: 'arm64',
    channel: 'macos-direct',
  );
  const ios = (
    platform: 'ios',
    architecture: 'arm64',
    channel: 'ios-personal-signing',
  );
  final names = {
    'CHANGELOG.md',
    'assets/legal/android-privacy.md',
    'assets/help/listening-help.json',
    'assets/catalog/catalog.json',
    'assets/catalog/documentation-index.json',
    'assets/catalog/function-guides.json',
    'assets/personal/en-US.json',
    'assets/practice/affirmations.json',
    'assets/practice/morning-cues.json',
    for (final tag in ['es', 'pt-BR']) ...[
      'assets/personal/provisional/$tag.json',
      'assets/practice/affirmations-$tag.json',
      'assets/practice/morning-cues-$tag.json',
      'assets/catalog/preparation-locales-draft/$tag.json',
      for (final start in [
        '',
        'browse-cues-',
        'cue-prose-',
        'guide-supplement-',
      ])
        'assets/catalog/function-locales-draft/$start$tag.json',
      'assets/help/listening-help-$tag.json',
      'assets/help/release-notes-$tag.json',
      'assets/legal/android-privacy-$tag.md',
    ],
  };
  Uint8List bytes(String text) => Uint8List.fromList(utf8.encode(text));
  final fixtures = {for (final name in names) name: bytes('fixture $name')};
  Future<PortableLocaleAdmission?> verify(
    PortableLocaleTarget declared,
    PortableLocaleTarget requested, {
    String? altered,
    String? missing,
    String? receiptSha,
    String? commit,
    List<String> locales = const ['es', 'pt-BR'],
  }) {
    final receipt = bytes(
      jsonEncode({
        'channel': 'portable-locale-direct',
        'schema': 1,
        'status': 'provisional',
        'plan_sha256': 'a' * 64,
        'registry_sha256': 'b' * 64,
        'inventory_sha256': 'c' * 64,
        'locales': locales,
        'version': version,
        'target': {
          'platform': declared.platform,
          'architecture': declared.architecture,
          'channel': declared.channel,
        },
        'revisions': {
          'app': appSha,
          'core': '2' * 40,
          'audio': '3' * 40,
          'website': '4' * 40,
        },
        'assets': fixtures.map(
          (k, v) => MapEntry(k, sha256.convert(v).toString()),
        ),
      }),
    );
    return verifyPortableLocaleAdmission(
      expected: requested,
      receiptSha: receiptSha ?? sha256.convert(receipt).toString(),
      appCommit: commit ?? appSha,
      version: version,
      load: (key) async {
        if (key == marker) return receipt;
        if (key == altered) return bytes('wrong asset');
        if (key == missing) throw StateError('missing test asset');
        return fixtures[key]!;
      },
    );
  }

  test('ordinary launch stays English; verified target yields existing registry choices', () async {
    expect(OcfLanguage.approvedChoices, [
      OcfLanguage.device,
      OcfLanguage.english,
    ]);
    expect(await readPortableLocaleAdmission(), isNull);
    for (final target in [linux, windows, macos, ios]) {
      final admitted = await verify(target, target);
      expect(admitted?.target, target);
      expect(admitted?.choices, [
        OcfLanguage.device,
        OcfLanguage.english,
        OcfLanguage.spanish,
        OcfLanguage.brazilianPortuguese,
      ]);
    }
  });

  test(
    'device defaults do not substitute pt-BR for pt-PT or generic Portuguese',
    () async {
      final result = await verify(linux, linux);
      final supported = result!.choices
          .map((choice) => choice.locale)
          .whereType<Locale>()
          .toList();
      expect(
        OcfLanguage.resolveLocale(const [Locale('pt', 'PT')], supported),
        const Locale('en'),
      );
      expect(
        OcfLanguage.resolveLocale(const [Locale('pt')], supported),
        const Locale('en'),
      );
      expect(
        OcfLanguage.resolveLocale(const [Locale('pt', 'BR')], supported),
        const Locale('pt', 'BR'),
      );
      expect(
        OcfLanguage.resolveLocale(const [Locale('es', 'MX')], supported),
        const Locale('es'),
      );
    },
  );

  test('cross-target copy, stale revision and changed localized or English assets fail closed', () async {
    expect(await verify(linux, windows), isNull);
    expect(await verify(linux, linux, commit: '9' * 40), isNull);
    expect(await verify(linux, linux, receiptSha: '0' * 64), isNull);
    expect(
      await verify(
        linux,
        linux,
        altered: 'assets/practice/affirmations-es.json',
      ),
      isNull,
    );
    expect(
      await verify(linux, linux, altered: 'assets/catalog/catalog.json'),
      isNull,
    );
    expect(
      await verify(
        linux,
        linux,
        missing: 'assets/help/listening-help-pt-BR.json',
      ),
      isNull,
    );
    expect(await verify(linux, linux, locales: ['es', 'pt-PT']), isNull);
    const appStore = (
      platform: 'macos',
      architecture: 'arm64',
      channel: 'app-store',
    );
    expect(await verify(appStore, appStore), isNull);
    const android = (
      platform: 'android',
      architecture: 'arm64',
      channel: 'android-preview-locale',
    );
    expect(await verify(android, android), isNull);
    const simulator = (
      platform: 'ios',
      architecture: 'x64',
      channel: 'ios-personal-signing',
    );
    expect(await verify(simulator, simulator), isNull);
  });
}
