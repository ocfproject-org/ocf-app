// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/language_store.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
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

    late LocalAudio localBed;
    if (env['OCF_VERIFY_MORNING_PIN'] == '1') {
      await tester.runAsync(() async {
        final fixture = env['OCF_TEST_MORNING_BED']!;
        expect(fixture, startsWith('/tmp/ocf-real-morning.'));
        final library = await ManagedLibrary.open();
        localBed = await library.importFile(
          File(fixture),
          'Synthetic local bed.wav',
          MediaRole.signalBed,
        );
        final voice = env['OCF_TEST_MORNING_VOICE']!;
        expect(voice, startsWith('/tmp/ocf-real-morning.'));
        await library.importFile(
          File(voice),
          'Synthetic voice.wav',
          MediaRole.affirmation,
        );
      });
    }
    late NativeEngine appEngine;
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
        OcfPreview(
          languageChoices: OcfLanguage.values,
          welcome: const _DismissedWelcome(),
          createEngine: () => appEngine = NativeEngine(),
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
      if (lang.languageCode == 'es' && env['OCF_VERIFY_MORNING_PIN'] == '1') {
        Navigator.of(tester.element(page)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        final library = await tester.runAsync(ManagedLibrary.open);
        final shelf = MorningSessionStore(library!);
        final bed = localBed;
        late LocalAudio voice;
        await tester.runAsync(() async {
          voice = (await library.list()).singleWhere(
            (item) => item.role == MediaRole.affirmation,
          );
        });
        final selectors = find.byWidgetPredicate(
          (widget) => widget is DropdownButton<String>,
        );
        await waitUntil(
          () => selectors.evaluate().length == 2,
          'loaded voice and bed selectors',
        );
        final controls = tester
            .widgetList<DropdownButton<String>>(selectors)
            .toList();
        expect(
          controls.first.items!.map((item) => item.value),
          contains(voice.key),
        );
        expect(
          controls.last.items!.map((item) => item.value),
          contains(bed.key),
        );
        controls.first.onChanged!(voice.key);
        await tester.pump();
        controls.last.onChanged!(bed.key);
        await tester.pump();
        final title = find.byType(TextField).first;
        await tester.enterText(title, 'Unpinned synthetic track');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        final pinText = find.text('Pin this track to My Morning when saved');
        final pin = find.ancestor(
          of: pinText,
          matching: find.byType(CheckboxListTile),
        );
        expect(tester.widget<CheckboxListTile>(pin).value, isFalse);
        await tap<FilledButton>('Save affirmation track');
        await waitUntil(
          () => find.text('Track saved on this device.').evaluate().isNotEmpty,
          'saved without pin',
        );
        await tester.enterText(title, 'Pinned synthetic track');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        await tester.ensureVisible(pinText);
        await tester.pump();
        await tester.tap(pinText);
        await tester.pump();
        expect(tester.widget<CheckboxListTile>(pin).value, isTrue);
        await tap<FilledButton>('Save affirmation track');
        await waitUntil(
          () => find
              .text('Track saved and pinned to My Morning.')
              .evaluate()
              .isNotEmpty,
          'explicit pin saved',
        );
        await tester.runAsync(() async {
          final onlyPin = (await shelf.pinned()).single;
          expect(onlyPin.title, 'Pinned synthetic track');
          expect(onlyPin.recipe!.timeline!.sources, {voice.key, bed.key});
          expect(
            (await shelf.list()).map((entry) => entry.title),
            contains('Unpinned synthetic track'),
          );
        });
        Navigator.of(tester.element(find.text('Recorded affirmation track')))
            .pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
        final visiblePin = find.widgetWithText(
          ListTile,
          'Pinned synthetic track',
        );
        await waitUntil(
          () => visiblePin.evaluate().isNotEmpty,
          'pin visible on return',
        );
        expect(
          find.widgetWithText(ListTile, 'Unpinned synthetic track'),
          findsNothing,
        );
        expect(appEngine.state, PlaybackState.stopped);
        await tester.ensureVisible(visiblePin);
        await tester.pump();
        await tester.tap(visiblePin);
        await waitUntil(
          () => appEngine.state == PlaybackState.playing,
          'one-tap playback of pin',
        );
        await waitUntil(
          () => appEngine.timelineElapsed > 0.1,
          'saved track playback advances',
        );
        expect(appEngine.playbackDuration, closeTo(voice.seconds, 0.1));
        await waitUntil(
          () => appEngine.timelineElapsed > voice.seconds - 0.4,
          'saved timeline approaches duration',
        );
        await waitUntil(
          () => appEngine.state == PlaybackState.stopped,
          'saved timeline stops at EOF',
        );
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
  testWidgets('Morning pin plays after a separate offline process restarts', (
    tester,
  ) async {
    expect(env['PULSE_SERVER'], startsWith('unix:/tmp/ocf-real-morning.'));
    final dispatcher = tester.binding.platformDispatcher;
    dispatcher.localesTestValue = [const Locale('es', 'MX')];
    addTearDown(dispatcher.clearLocalesTestValue);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(480, 1180);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    late double duration;
    await tester.runAsync(() async {
      final library = await ManagedLibrary.open();
      final shelf = MorningSessionStore(library);
      final entries = await library.list();
      final voice = entries.singleWhere(
        (item) => item.role == MediaRole.affirmation,
      );
      final bed = entries.singleWhere(
        (item) => item.role == MediaRole.signalBed,
      );
      final pin = (await shelf.pinned()).single;
      expect(pin.title, 'Pinned synthetic track');
      expect(pin.recipe!.timeline!.sources, {voice.key, bed.key});
      expect(
        (await shelf.list()).map((entry) => entry.title),
        unorderedEquals(['Pinned synthetic track', 'Unpinned synthetic track']),
      );
      duration = voice.seconds;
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

    late NativeEngine engine;
    final copy = await AppLocalizations.delegate.load(const Locale('es'));
    await tester.pumpWidget(
      OcfPreview(
        languageChoices: OcfLanguage.values,
        welcome: const _DismissedWelcome(),
        createEngine: () => engine = NativeEngine(),
      ),
    );
    final morning = find.ancestor(
      of: find.text(copy.myMorning),
      matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
    );
    await waitUntil(
      () =>
          morning.evaluate().length == 1 &&
          tester.widget<OutlinedButton>(morning).onPressed != null,
      'My Morning action ready',
    );
    await tester.ensureVisible(morning);
    await tester.pump();
    await tester.tap(morning);
    final pin = find.widgetWithText(ListTile, 'Pinned synthetic track');
    await waitUntil(() => pin.evaluate().length == 1, 'restored pin visible');
    expect(
      find.widgetWithText(ListTile, 'Unpinned synthetic track'),
      findsNothing,
    );
    expect(engine.state, PlaybackState.stopped);
    await tester.ensureVisible(pin);
    await tester.pump();
    await tester.tap(pin);
    await waitUntil(
      () => engine.state == PlaybackState.playing,
      'play after one tap',
    );
    await waitUntil(
      () => engine.timelineElapsed > 0.1,
      'native playback advanced',
    );
    expect(engine.playbackDuration, closeTo(duration, 0.1));
    await waitUntil(
      () => engine.timelineElapsed > duration - 0.4,
      'native playback approached the end',
    );
    await waitUntil(
      () => engine.state == PlaybackState.stopped,
      'native playback stopped at EOF',
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 450));
    expect(tester.takeException(), isNull);
  }, skip: !isolated || env['OCF_VERIFY_MORNING_REOPEN'] != '1');
}
