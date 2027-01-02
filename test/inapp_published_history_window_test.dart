// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/app_changelog_page.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';

String chapter(int n, [String kind = 'public prerelease']) =>
    '## 0.1.0-alpha.$n — $kind\n\nTest release.\n\n- Note $n.\n';

String history(int count) => [
  '## Unreleased\n\n- Unpublished.\n',
  ...List.generate(count, (i) => chapter(i + 1)).reversed,
  chapter(1001, 'private preview'),
  chapter(1002, 'prepared Android bundle'),
  '## 0.1.0-alpha.1003\n\n- Bare tag.\n',
].join('\n');

void main() {
  for (final count in [0, 99, 100, 101, 201]) {
    test('public display window boundary $count', () {
      final parsed = parseReleaseNotes(history(count));
      final result = publicReleaseHistoryWindow(parsed);
      expect(result.notes.length, count > 100 ? 100 : count);
      expect(result.hasOlderPublished, count > 100);
      if (count > 0) expect(result.notes.first.version, '0.1.0-alpha.$count');
      if (count > 100)
        expect(result.notes.last.version, '0.1.0-alpha.${count - 99}');
      expect(parsed.length, count + 3); // full source unchanged
    });
  }
  test('numeric newest-first ordering, late-publication and duplicate checks', () {
    final result = publicReleaseHistoryWindow(
      parseReleaseNotes(
        '${chapter(99)}\n${chapter(101)}\n${chapter(100)}\n${chapter(8, 'GitHub Linux prerelease')}',
      ),
    );
    expect(
      result.notes.map((n) => n.version),
      [101, 100, 99, 8].map((n) => '0.1.0-alpha.$n'),
    );
    expect(
      () => publicReleaseHistoryWindow(
        parseReleaseNotes('${chapter(99)}\n${chapter(99)}'),
      ),
      throwsFormatException,
    );
  });
  testWidgets('same public page and archive action after locale changes', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final source = '${chapter(101)}\n${history(100)}';
    final parsed = parseReleaseNotes(source);
    final exact = parsed.first;
    final fingerprint = sha256
        .convert(utf8.encode(jsonEncode([exact.title, ...exact.blocks])))
        .toString();
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = const StringCodec().decodeMessage(message);
      if (path == 'CHANGELOG.md')
        return const StringCodec().encodeMessage(source);
      final match = RegExp(r'^assets/help/release-notes-(.+)\.json$')
          .firstMatch(path ?? '');
      if (match != null) {
        final tag = match.group(1)!;
        final pack = {
          'schema': 1,
          'locale': tag,
          'notes': {
            exact.version: {
              'title': '${exact.version} — $tag',
              'blocks': ['Test $tag', '• Latest $tag'],
              'source_sha256': fingerprint,
            },
          },
        };
        return ByteData.sublistView(
          Uint8List.fromList(utf8.encode(jsonEncode(pack))),
        );
      }
      return null;
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    Uri? opened;
    for (final locale in const [
      Locale('en'),
      Locale('es'),
      Locale('pt', 'BR'),
      Locale('fr'),
      Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
    ]) {
      final copy = lookupAppLocalizations(locale);
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: AppChangelogPage(
            installedVersion: '0.1.0-alpha.101',
            openReleaseArchive: (uri) async {
              opened = uri;
              return true;
            },
          ),
        ),
      );
      await tester.runAsync(() async {
        for (
          var i = 0;
          i < 120 && find.text(copy.clLatest).evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      expect(find.text(copy.clLatest), findsOneWidget);
      final link = find.text('${copy.clOlder} · GitHub');
      expect(link, findsOneWidget);
      final tag = locale.toLanguageTag();
      expect(
        find.textContaining(
          locale.languageCode == 'en' ? 'Note 101.' : 'Latest $tag',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('0.1.0-alpha.1001'), findsNothing);
      await tester.tap(link);
      await tester.pumpAndSettle();
      expect(
        opened?.toString(),
        'https://github.com/ocfproject-org/ocf-app/releases',
      );
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets('exact installed older or legacy note stays readable offline', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String source = '${chapter(101)}\n${history(100)}';
    messenger.setMockMessageHandler('flutter/assets', (message) async {
      final path = const StringCodec().decodeMessage(message);
      if (path == 'CHANGELOG.md') {
        return const StringCodec().encodeMessage(source);
      }
      if (path == 'assets/help/release-notes-es.json') {
        final entries = <String, Object>{};
        for (final note in parseReleaseNotes(source)) {
          entries[note.version] = {
            'title': '${note.version} — es',
            'blocks': note.blocks.map((block) => 'es $block').toList(),
            'source_sha256': sha256
                .convert(utf8.encode(jsonEncode([note.title, ...note.blocks])))
                .toString(),
          };
        }
        return ByteData.sublistView(
          Uint8List.fromList(
            utf8.encode(
              jsonEncode({'schema': 1, 'locale': 'es', 'notes': entries}),
            ),
          ),
        );
      }
      return null;
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));

    Future<void> open(String version, int latest) async {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(version),
          locale: const Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: AppChangelogPage(installedVersion: version),
        ),
      );
      await tester.runAsync(() async {
        for (
          var i = 0;
          i < 120 && find.text('0.1.0-alpha.$latest — es').evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
    }

    await open('0.1.0-alpha.1', 101);
    expect(find.text('0.1.0-alpha.101 — es'), findsOneWidget);
    expect(find.text('0.1.0-alpha.1 — es'), findsOneWidget);
    expect(find.text('es • Note 1.'), findsOneWidget);
    expect(find.text('0.1.0-alpha.1001 — es'), findsNothing);
    expect(
      publicReleaseHistoryWindow(parseReleaseNotes(source)).notes.length,
      100,
    );

    source =
        '${chapter(7, 'private preview')}\n${chapter(6, 'private preview')}';
    await open('0.1.0-alpha.7', 7);
    expect(find.text('0.1.0-alpha.7 — es'), findsOneWidget);
    expect(find.text('es • Note 7.'), findsOneWidget);
    expect(find.text('0.1.0-alpha.6 — es'), findsNothing);
    expect(find.textContaining('GitHub'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
