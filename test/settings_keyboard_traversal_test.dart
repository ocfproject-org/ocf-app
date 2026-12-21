// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_audio_preference.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';

const locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

bool focusedWithin<T>() {
  final focusContext = FocusManager.instance.primaryFocus?.context;
  if (focusContext == null) return false;
  return focusContext.findAncestorWidgetOfExactType<DropdownButton<T>>() !=
      null;
}

void main() {
  for (final locale in locales) {
    testWidgets('Settings forward traversal and popup direction: $locale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(420, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-keyboard-source-');
      addTearDown(() => root.deleteSync(recursive: true));
      var mode = ThemeMode.dark;
      final copy = await AppLocalizations.delegate.load(locale);
      final semantics = tester.ensureSemantics();
      try {
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              supportedLocales: locales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              theme: ocfTheme(Brightness.dark),
              home: ListeningPage(
                themeMode: mode,
                onThemeChanged: (value) => mode = value!,
                language: OcfLanguage.device,
                onLanguageChanged: (_) {},
                languageChoices: const [
                  OcfLanguage.device,
                  OcfLanguage.english,
                  OcfLanguage.spanish,
                  OcfLanguage.brazilianPortuguese,
                ],
                welcome: LocalWelcomeStore(root: root),
                stereoPrompt: LocalStereoPromptStore(root: root),
                createEngine: () => throw StateError('no audio in this test'),
                openLibrary: () async => ManagedLibrary(root),
              ),
            ),
          );
          for (var i = 0; i < 20; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
        });
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.tabSettings).last);
        await tester.pumpAndSettle();

        final codec = find.byType(DropdownButton<OfficialRecordingFormat>);
        await tester.runAsync(() async {
          for (var i = 0; i < 100; i++) {
            if (codec.evaluate().isNotEmpty &&
                tester
                        .widget<DropdownButton<OfficialRecordingFormat>>(codec)
                        .onChanged !=
                    null)
              break;
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
        });
        var seenLanguage = false;
        var seenTheme = false;
        var seenCodec = false;
        for (var i = 0; i < 40; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
          seenLanguage |= focusedWithin<OcfLanguage>();
          seenTheme |= focusedWithin<ThemeMode>();
          if (focusedWithin<OfficialRecordingFormat>()) {
            seenCodec = true;
            break;
          }
        }
        expect((seenLanguage, seenTheme), (true, true));
        expect(
          seenCodec,
          isTrue,
          reason: 'Tab must reach the off-screen format selector without mouse scrolling',
        );
        expect(
          find.bySemanticsLabel(RegExp(copy.settingsCopyPreferredFormat)),
          findsWidgets,
        );
        expect(
          tester.widget<DropdownButton<OfficialRecordingFormat>>(codec).value,
          OfficialRecordingFormat.flac,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        final mp3 = find.text('MP3').last;
        expect(Focus.of(tester.element(mp3)).hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(
          await tester.runAsync(
            () => OfficialAudioPreferenceStore(root).load(),
          ),
          OfficialRecordingFormat.flac,
        );

        for (var i = 0; i < 12 && !focusedWithin<ThemeMode>(); i++) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();
        }
        expect(focusedWithin<ThemeMode>(), isTrue);
        expect(find.bySemanticsLabel(RegExp(copy.appTheme)), findsWidgets);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        final light = find.text(copy.lightTheme).last;
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pumpAndSettle();
        expect(Focus.of(tester.element(light)).hasFocus, isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
        await tester.pumpAndSettle();
        expect(Focus.of(tester.element(light)).hasFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(mode, ThemeMode.light);
      } finally {
        semantics.dispose();
      }
    }, variant: const TargetPlatformVariant({TargetPlatform.windows}));
  }
}
