// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/practice_reader.dart';
import 'package:ocf_preview/recording.dart';
import 'package:ocf_preview/web_backup_store.dart';
import 'package:ocf_preview/welcome.dart';

class _DismissedWelcome implements WelcomeStore {
  const _DismissedWelcome();
  @override
  Future<bool> isDismissed() async => true;
  @override
  Future<void> dismiss() async {}
}

void main() {
  final env = Platform.environment;
  final isolated =
      Platform.isLinux &&
      env['OCF_VERIFY_NATIVE_MORNING_ROUTE'] == '1' &&
      (env['XDG_DATA_HOME'] ?? '').startsWith('/tmp/ocf-real-morning.') &&
      (env['XDG_CONFIG_HOME'] ?? '').startsWith('/tmp/ocf-real-morning.');
  testWidgets('Morning opens the active language script in the recorder', (
    tester,
  ) async {
    final dispatcher = tester.binding.platformDispatcher;
    addTearDown(dispatcher.clearLocalesTestValue);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 1180);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const public = 'public:p-a2a3910c16a75dee57f4';
    const personalLine = 'Personal wording: á / ç';
    late WebBackupStore store;
    final expectedByLocale = <Locale, String>{};
    await tester.runAsync(() async {
      store = WebBackupStore((await ManagedLibrary.open()).root);
      final catalog = await loadPracticeCatalog();
      final archived =
          catalog.lines.firstWhere((row) => row['archived'] == true)['id']
              as String;
      final personal = await store.saveCustomAffirmation(
        text: personalLine,
        category: 'calm',
      );
      await store.saveRoutine(
        [],
        [],
        affirmationDraft: [personal, archived, public],
      );
      final saved = await store.load();
      for (final locale in [
        const Locale('es'),
        const Locale('pt', 'BR'),
        const Locale('en'),
      ]) {
        expectedByLocale[locale] = morningAffirmationScript(
          saved,
          await loadPracticeCatalog(locale: locale),
        )!;
      }
    });
    Future<void> waitUntil(bool Function() done, String step) async {
      for (var i = 0; i < 120 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 30));
      }
      expect(done(), isTrue, reason: step);
    }

    Future<void> tap<T extends ButtonStyleButton>(String label) async {
      final f = find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((widget) => widget is T),
      );
      await waitUntil(
        () => f.evaluate().length == 1 && tester.widget<T>(f).onPressed != null,
        label,
      );
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));
    }

    final prompts = <String>[];
    for (final locale in [
      const Locale('es', 'MX'),
      const Locale('pt', 'BR'),
      const Locale('en'),
    ]) {
      final lang = locale.languageCode == 'es' ? const Locale('es') : locale;
      final copy = await AppLocalizations.delegate.load(lang);
      dispatcher.localesTestValue = [locale];
      await tester.pumpWidget(
        const OcfPreview(
          languageChoices: OcfLanguage.values,
          welcome: _DismissedWelcome(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 450));
      await tap<OutlinedButton>(copy.myMorning);
      final expected = expectedByLocale[lang]!;
      await tap<OutlinedButton>('Record an affirmation track');
      await tap<FilledButton>('Record your voice');
      final page = find.byType(RecordingPage);
      await waitUntil(() => page.evaluate().length == 1, 'native recorder');
      expect(tester.widget<RecordingPage>(page).readingPrompt, expected);
      expect(expected.startsWith('$personalLine\n\n'), isTrue);
      if (lang.languageCode == 'es' &&
          env['OCF_VERIFY_NATIVE_MORNING_CAPTURE'] == '1') {
        expect(env['PULSE_SERVER'], startsWith('unix:/tmp/ocf-real-morning.'));
        expect(env['PULSE_SOURCE'], 'ocf_mic.monitor');
        final recorder = tester.widget<RecordingPage>(page);
        await tap<ButtonStyleButton>(copy.recRecord);
        await waitUntil(
          () => find.text(copy.recRecordingLive).evaluate().isNotEmpty,
          'native recording indicator',
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 900)),
        );
        await tap<ButtonStyleButton>(copy.recStop);
        await tap<ButtonStyleButton>(copy.recAudition);
        await waitUntil(
          () => recorder.engine.state == PlaybackState.playing,
          'native audition started',
        );
        await waitUntil(
          () => recorder.engine.trackElapsed > 0.1,
          'native audition clock advanced',
        );
        await waitUntil(
          () => recorder.engine.trackCompleted,
          'native audition reached EOF',
        );
        await tap<ButtonStyleButton>(copy.recSave);
        try {
          await waitUntil(
            () => page.evaluate().isEmpty,
            'returned to affirmation track',
          );
        } catch (_) {
          print(
            find
                .byType(Text)
                .evaluate()
                .map((element) => (element.widget as Text).data)
                .whereType<String>()
                .join(' | '),
          );
          rethrow;
        }
        await tester.runAsync(() async {
          final saved = (await recorder.library.list()).singleWhere(
            (item) => item.role == MediaRole.affirmation,
          );
          expect(saved.seconds, greaterThan(0.5));
          expect(saved.sha256, hasLength(64));
        });
      }
      prompts.add(expected);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.takeException(), isNull);
    }
    expect(prompts.toSet(), hasLength(3));
    expect(
      prompts.first,
      contains('Soy la pareja perfecta para mi pareja perfecta.'),
    );
  }, skip: !isolated);
}
