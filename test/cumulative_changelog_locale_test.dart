// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/app_changelog_page.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';

Future<AppBuildInfo> _installedBuild() async =>
    const AppBuildInfo(version: version);

const version = '0.1.0-alpha.247';
const english = 'Maintenance release. No user-facing app changes.';
const heading = '$version — public prerelease';

void main() {
  // Exercise the actual archive and conditional candidate note, not merely
  // a synthetic single historical record. An extra draft pack entry cannot
  // become visible until the exact English source version is present.
  final published = jsonDecode(File('release-notes/aggregate-alpha.284-evidence.json')
      .readAsStringSync()) as Map<String, dynamic>;
  final next = jsonDecode(File('release-notes/conditional-aggregate-locale-draft.json')
      .readAsStringSync()) as Map<String, dynamic>;
  String englishEntry(Map<String, dynamic> manifest) {
    final version = manifest['conditional_candidate_version'];
    final records = manifest['fragments'] as Map<String, dynamic>;
    final buffer = StringBuffer('## $version — public prerelease\n\nTest release.\n');
    for (final group in const {
      'feature': 'New features',
      'fix': 'Fixes',
      'locale': 'Language updates',
      'install': 'Installation and updates',
    }.entries) {
      final names = (manifest['ordered_fragments'] as List).cast<String>()
          .where((name) => name.startsWith('${group.key}-'));
      if (names.isEmpty) continue;
      buffer.writeln('\n${group.value}\n');
      for (final name in names) {
        buffer.writeln('- ${records[name]['english']}');
      }
    }
    return buffer.toString();
  }
  for (final locale in const [Locale('es'), Locale('pt','BR'), Locale('fr')]) {
    for (final includeNext in [false, true]) {
      testWidgets('Exact published and conditional changelog $locale next=$includeNext', (tester) async {
        final tag = locale.toLanguageTag();
        final copy = lookupAppLocalizations(locale);
        final pack = File('assets/help/release-notes-$tag.json').readAsBytesSync();
        final pubVersion = published['conditional_candidate_version'] as String;
        final nextVersion = next['conditional_candidate_version'] as String;
        final source = (includeNext ? '${englishEntry(next)}\n' : '') + englishEntry(published);
        final active = includeNext ? next : published;
        final firstName = (active['ordered_fragments'] as List).first;
        final translated = active['fragments'][firstName]['translations'][tag] as String;
        final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMessageHandler('flutter/assets', (message) async {
          final path = const StringCodec().decodeMessage(message);
          if (path == 'CHANGELOG.md') return const StringCodec().encodeMessage(source);
          if (path == 'assets/help/release-notes-$tag.json') {
            return ByteData.sublistView(Uint8List.fromList(pack));
          }
          return null;
        });
        addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
        await tester.pumpWidget(MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          home: AppChangelogPage(installedVersion: includeNext ? nextVersion : pubVersion),
        ));
        await tester.runAsync(() async {
          for (var i=0; i<160 && find.text(copy.clLatest).evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 15));
            await tester.pump(const Duration(milliseconds: 25));
          }
        });
        await tester.pumpAndSettle();
        expect(find.textContaining(translated), findsOneWidget);
        expect(find.textContaining(nextVersion), includeNext ? findsWidgets : findsNothing);
        expect(find.text(copy.clEnglishNotes), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final (locale, localized) in const [
    (Locale('en'), english),
    (Locale('es'), 'Versión de mantenimiento. No hay cambios visibles para los usuarios.'),
    (Locale('pt', 'BR'), 'Versão de manutenção. Não há mudanças visíveis para os usuários.'),
    (Locale('fr'), 'Version de maintenance. Aucun changement visible dans l’application.'),
  ]) {
    for (final state in ['exact', if (locale.languageCode != 'en') ...[
      'stale', 'malformed', 'missing',
    ]]) {
      testWidgets('Changelog $locale binds published notes with $state data', (
        tester,
      ) async {
        final tag = locale.toLanguageTag();
        final strings = lookupAppLocalizations(locale);
        final original = state == 'stale'
            ? 'Source changed after translation.'
            : english;
        final notesPath = 'assets/help/release-notes-$tag.json';
        final notes = locale.languageCode != 'en' && state != 'missing'
            ? state == 'malformed'
                ? utf8.encode('{')
                : File(notesPath).readAsBytesSync()
            : null;
        final aboutRoute = state == 'exact' && locale.languageCode != 'en';
        if (aboutRoute) {
          expect(notes!.length, greaterThanOrEqualTo(50 * 1024));
        }
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        var requestedTranslation = false;
        messenger.setMockMessageHandler('flutter/assets', (message) async {
          final path = const StringCodec().decodeMessage(message);
          if (path == 'CHANGELOG.md') {
            return const StringCodec().encodeMessage(
              '## $heading\n\nTest release.\n\n- $original\n',
            );
          }
          if (path == notesPath) {
            requestedTranslation = true;
            if (notes != null) {
              return ByteData.sublistView(Uint8List.fromList(notes));
            }
          }
          return null;
        });
        addTearDown(
          () => messenger.setMockMessageHandler('flutter/assets', null),
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: const [
              Locale('en'),
              Locale('es'),
              Locale('pt', 'BR'),
              Locale('fr'),
            ],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: aboutRoute
                ? Scaffold(
                    body: SingleChildScrollView(
                      child: AppBuildInfoCard(load: _installedBuild),
                    ),
                  )
                : const AppChangelogPage(installedVersion: version),
          ),
        );
        if (aboutRoute) {
          await tester.pumpAndSettle();
          final changelog = find.text(strings.settingsCopyChangelog);
          await tester.ensureVisible(changelog);
          await tester.tap(changelog);
        }
        await tester.runAsync(() async {
          final ready = find.text(strings.clLatest);
          for (var i = 0; i < 160 && ready.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            await tester.pump(const Duration(milliseconds: 35));
            if (aboutRoute) expect(find.text(strings.clNoNotes), findsNothing);
          }
          expect(ready, findsOneWidget);
        });
        await tester.pumpAndSettle();
        expect(requestedTranslation, locale.languageCode != 'en');
        expect(find.textContaining(state == 'exact' ? localized : original), findsOneWidget);
        expect(
          find.text(strings.clEnglishNotes),
          state == 'exact' ? findsNothing : findsOneWidget,
        );
        if (state != 'exact') expect(find.textContaining(localized), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
