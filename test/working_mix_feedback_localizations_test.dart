// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/app_shell_issue.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/app_shell_issue_strings.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

void main() {
  for (final (locale, savedCopy, timingCopy, errorCopy) in [
    (
      const Locale('en'),
      'Mix saved on this device.',
      'Check the spoken clip timing before saving.',
      'Could not save the mix.',
    ),
    (
      const Locale('es'),
      'Mezcla guardada en este dispositivo.',
      'Revisa los tiempos del fragmento de voz antes de guardar.',
      'No se pudo guardar la mezcla.',
    ),
    (
      const Locale('pt', 'BR'),
      'Mixagem salva neste dispositivo.',
      'Confira os tempos do trecho de voz antes de salvar.',
      'Não foi possível salvar a mixagem.',
    ),
  ]) {
    test('Canonical working mix feedback in $locale', () {
      final copy = lookupAppLocalizations(locale);
      expect(copy.workingMixSaved, savedCopy);
      expect(copy.workingMixTimingInvalid, timingCopy);
      expect(copy.workingMixSaveFailed, errorCopy);
      expect(appShellFeedback(copy, const AppShellIssue(AppShellIssueKind.workingMixTimingInvalid)), timingCopy);
      expect(appShellFeedback(copy, const AppShellIssue(AppShellIssueKind.workingMixSaveFailed)), errorCopy);
    });
    testWidgets(
      'Create working mix saves and reports both failures in $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(410, 860));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync('ocf-working-mix-ui');
        addTearDown(() => root.deleteSync(recursive: true));
        final welcome = LocalWelcomeStore(root: root);
        final stereo = LocalStereoPromptStore(root: root);
        final copy = lookupAppLocalizations(locale);
        final activeLocale = ValueNotifier(locale);
        addTearDown(activeLocale.dispose);
        final saved = File('${root.path}/saved-mix.json');
        final original = await tester.runAsync(() async {
          final media = Directory('${root.path}/media')..createSync();
          final wav = File('assets/starter/stereo-reference.wav')
              .readAsBytesSync();
          final spoken = LocalAudio(
            sha256.convert(wav).toString(),
            'wav',
            'Synthetic spoken layer Ω',
            MediaRole.narration,
            5,
          );
          File('${media.path}/${spoken.key}').writeAsBytesSync(wav);
          File('${media.path}/${spoken.key}.json')
              .writeAsStringSync(jsonEncode(spoken.toJson()));
          final mix = MixDraft()
            ..files[2] = spoken.key
            ..offset = 11;
          await mix.save(root);
          await welcome.dismiss();
          await stereo.dismiss();
          return (spoken.key, saved.readAsStringSync());
        });
        await tester.runAsync(() async {
          await tester.pumpWidget(
            ValueListenableBuilder<Locale>(
              valueListenable: activeLocale,
              builder: (context, selectedLocale, _) => MaterialApp(
                locale: selectedLocale,
                supportedLocales: _locales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                home: ListeningPage(
                  openLibrary: () async => ManagedLibrary(root),
                  welcome: welcome,
                  stereoPrompt: stereo,
                  themeMode: ThemeMode.system,
                  onThemeChanged: null,
                ),
              ),
            ),
          );
          final ready = find.widgetWithText(FilledButton, copy.browseOfficial);
          for (var i = 0; i < 100; i++) {
            if (ready.evaluate().isNotEmpty &&
                tester.widget<FilledButton>(ready).onPressed != null) {
              break;
            }
            await Future<void>.delayed(const Duration(milliseconds: 15));
            await tester.pump();
          }
          expect(tester.widget<FilledButton>(ready).onPressed, isNotNull);
        });
        await tester.tap(find.text(copy.tabCreate).last);
        await tester.pumpAndSettle();

        Future<void> reveal(Finder target, [double delta = 270]) async {
          if (target.evaluate().isEmpty) {
            await tester.scrollUntilVisible(
              target,
              delta,
              scrollable: find.byType(Scrollable).first,
            );
          }
          await tester.ensureVisible(target.first);
          await tester.pumpAndSettle();
        }

        final open = find.widgetWithText(FilledButton, copy.buildMix);
        await reveal(open);
        await tester.tap(open);
        await tester.pumpAndSettle();
        final time = find.ancestor(
          of: find.text(copy.mixUiFirstClip),
          matching: find.byType(TextFormField),
        );
        final save = find.widgetWithText(OutlinedButton, copy.mixUiSaveDevice);
        await reveal(time);
        await tester.enterText(time, 'invalid');
        await reveal(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        await reveal(find.text(timingCopy));
        expect(find.text(timingCopy), findsWidgets);
        expect(find.text(savedCopy), findsNothing);
        expect(saved.readAsStringSync(), original!.$2);
        final alternateLocale = locale.languageCode == 'es'
            ? const Locale('pt', 'BR')
            : const Locale('es');
        final alternateCopy = lookupAppLocalizations(alternateLocale);
        activeLocale.value = alternateLocale;
        await tester.pumpAndSettle();
        await reveal(find.text(alternateCopy.workingMixTimingInvalid));
        expect(find.text(alternateCopy.workingMixTimingInvalid), findsWidgets);
        expect(find.text(timingCopy), findsNothing);
        expect(saved.readAsStringSync(), original.$2);
        activeLocale.value = locale;
        await tester.pumpAndSettle();
        await reveal(find.text(timingCopy));
        expect(find.text(timingCopy), findsWidgets);

        await reveal(time, -270);
        await tester.enterText(time, '37');
        await reveal(save);
        await tester.runAsync(() async {
          await tester.tap(save);
          for (var i = 0; i < 100; i++) {
            if (find.text(savedCopy).evaluate().isNotEmpty) break;
            await Future<void>.delayed(const Duration(milliseconds: 15));
            await tester.pump();
          }
          final persisted = await MixDraft.load(root);
          expect(persisted?.offset, 37);
          expect(persisted?.files[2], original.$1);
        });
        expect(find.text(savedCopy), findsOneWidget);
        ScaffoldMessenger.of(tester.element(save)).removeCurrentSnackBar();
        await tester.pumpAndSettle();

        // A real failure to replace this safe synthetic path. No permission
        // changes and no actual user's storage or playback are involved.
        saved.deleteSync();
        final obstruction = Directory(saved.path)..createSync();
        final sentinel = File('${obstruction.path}/retained');
        sentinel.writeAsStringSync('keep');
        await reveal(save, -270);
        await tester.runAsync(() async {
          await tester.tap(save);
          for (var i = 0; i < 50; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
            if (find.text(errorCopy).evaluate().isNotEmpty) break;
          }
        });
        await reveal(find.text(errorCopy));
        expect(find.text(errorCopy), findsWidgets);
        activeLocale.value = alternateLocale;
        await tester.pumpAndSettle();
        await reveal(find.text(alternateCopy.workingMixSaveFailed));
        expect(find.text(alternateCopy.workingMixSaveFailed), findsWidgets);
        expect(find.text(errorCopy), findsNothing);
        activeLocale.value = locale;
        await tester.pumpAndSettle();
        await reveal(find.text(errorCopy));
        expect(find.text(errorCopy), findsWidgets);
        expect(find.text(savedCopy), findsNothing);
        expect(find.textContaining(root.path), findsNothing);
        expect(sentinel.readAsStringSync(), 'keep');
        expect(
          root.listSync().where((f) => f.path.contains('/.mix-')),
          isEmpty,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
    );
  }
}