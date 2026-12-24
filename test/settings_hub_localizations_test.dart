// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/app_identity.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_audio_preference.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

void main() {
  for (final locale in _locales) {
    testWidgets(
      'localized Settings controls preserve clipboard and stored codec: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(420, 850));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync(
          'ocf-settings-locales-',
        );
        addTearDown(() => root.deleteSync(recursive: true));
        final copy = await AppLocalizations.delegate.load(locale);
        const info = AppBuildInfo(version: '0.1.0-fixture', number: '987');
        String? clipboard;
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (
          call,
        ) async {
          if (call.method == 'Clipboard.setData')
            clipboard = (call.arguments as Map)['text'] as String?;
          return null;
        });
        addTearDown(
          () =>
              messenger.setMockMethodCallHandler(SystemChannels.platform, null),
        );
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              theme: ocfTheme(
                locale.languageCode == 'en'
                    ? Brightness.light
                    : Brightness.dark,
              ),
              supportedLocales: _locales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: Scaffold(
                body: ListView(
                  children: [
                    AppBuildInfoCard(load: () async => info),
                    OfficialAudioPreferenceSetting(root: root),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
        });
        await tester.pumpAndSettle();
        expect(find.text(copy.settingsCopyAbout), findsOneWidget);
        expect(
          find.text(copy.settingsCopyBuildVersion('0.1.0-fixture')),
          findsOneWidget,
        );
        expect(find.text(copy.settingsCopyBuildNumber('987')), findsOneWidget);
        expect(
          find.text(copy.settingsCopyBuildDate(copy.settingsCopyBuildMissing)),
          findsOneWidget,
        );
        final copyBuild = find.text(copy.settingsCopyBuildCopy);
        await tester.ensureVisible(copyBuild);
        await tester.tap(copyBuild);
        await tester.pumpAndSettle();
        expect(find.text(copy.settingsCopyBuildCopied), findsOneWidget);
        // The copied support text follows the admitted app language, while
        // exact build values and the fallback for missing dates are preserved.
        expect(clipboard, switch (locale.languageCode) {
          'es' => '$ocfAppName\nVersión: 0.1.0-fixture\nNúmero de compilación: 987\nFecha de compilación (UTC): No consta',
          'pt' => '$ocfAppName\nVersão: 0.1.0-fixture\nNúmero da compilação: 987\nData da compilação (UTC): Não registrado',
          _ => info.copyText,
        });

        final selector = find.byType(DropdownButton<OfficialRecordingFormat>);
        if (selector.evaluate().isEmpty) {
          await tester.scrollUntilVisible(selector, 150);
        }
        await tester.ensureVisible(selector);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          for (
            var i = 0;
            i < 200 &&
                tester
                        .widget<DropdownButton<OfficialRecordingFormat>>(
                          selector,
                        )
                        .value ==
                    null;
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
        });
        expect(find.text(copy.settingsCopyFormatTitle), findsOneWidget);
        expect(
          tester
              .widget<DropdownButton<OfficialRecordingFormat>>(selector)
              .value,
          OfficialRecordingFormat.flac,
        );
        await tester.tap(selector);
        await tester.pumpAndSettle();
        final dark = locale.languageCode != 'en';
        final flacRow = find.ancestor(
          of: find.text('FLAC').last,
          matching: find.byType(DropdownMenuItem<OfficialRecordingFormat>),
        );
        expect(
          find.descendant(of: flacRow, matching: find.byIcon(Icons.check)),
          dark ? findsOneWidget : findsNothing,
        );

        await tester.runAsync(() async {
          await tester.tap(find.text('MP3').last);
          for (
            var i = 0;
            i < 200 &&
                tester
                        .widget<DropdownButton<OfficialRecordingFormat>>(
                          selector,
                        )
                        .value !=
                    OfficialRecordingFormat.mp3;
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 20));
          }
        });
        await tester.pumpAndSettle();
        expect(
          await tester.runAsync(OfficialAudioPreferenceStore(root).load),
          OfficialRecordingFormat.mp3,
        );
        expect(
          File('${root.path}/official-audio-format-v1.txt').readAsStringSync(),
          'mp3\n',
        );
        await tester.tap(selector);
        await tester.pumpAndSettle();
        final mp3Row = find.ancestor(
          of: find.text('MP3').last,
          matching: find.byType(DropdownMenuItem<OfficialRecordingFormat>),
        );
        expect(
          find.descendant(of: mp3Row, matching: find.byIcon(Icons.check)),
          dark ? findsOneWidget : findsNothing,
        );
        expect(Directory('${root.path}/media').existsSync(), isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
