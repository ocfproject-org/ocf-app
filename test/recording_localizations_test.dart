// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/recording.dart';

void main() {
  test('recording titles seed once in each locale, preserving typed and guided names', () {
    const locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];
    const defaults = ['My affirmations', 'Mis afirmaciones', 'Minhas afirmações'];
    for (final (index, locale) in locales.indexed) {
      final copy = lookupAppLocalizations(locale);
      final next = lookupAppLocalizations(locales[(index + 1) % locales.length]);
      final draft = RecordingTitleDraft();
      addTearDown(draft.dispose);
      draft.initialize(copy, affirmationTrack: true);
      expect(draft.text, defaults[index]);
      draft.text = 'My edited title Ω';
      draft.initialize(next, affirmationTrack: true);
      expect(draft.text, 'My edited title Ω');
      final guided = RecordingTitleDraft();
      addTearDown(guided.dispose);
      guided.initialize(copy, affirmationTrack: true, guidedName: 'Original title Ω');
      guided.initialize(next, affirmationTrack: true, guidedName: 'Other title');
      expect(guided.text, 'Original title Ω');
      final plain = RecordingTitleDraft();
      addTearDown(plain.dispose);
      plain.initialize(copy, affirmationTrack: false);
      expect(plain.text, isEmpty);
      plain.text = 'Personal recording';
      plain.initialize(next, affirmationTrack: false);
      expect(plain.text, 'Personal recording');
    }
  });

  testWidgets(
    'real recorder keeps the chosen script and reports a failed start without touching the microphone',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 620));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-recorder-locales-');
      addTearDown(() => root.deleteSync(recursive: true));
      const contents =
          'synthetic file prevents staging before microphone access';
      final barrier = File('${root.path}/recording-drafts')
        ..writeAsStringSync(contents);
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      const modes = [Locale('en'), Locale('es'), Locale('pt', 'BR')];
      final guided = (
        name: 'Synthetic take Ω',
        wording: 'Exact original script Ω — do not translate.',
        prompt: personalPrompt(
          resource: 'hplus.testing.locale-take',
          locale: 'en-US',
          sourceRevision: 'f' * 64,
          wording: 'Exact original script Ω — do not translate.',
        ),
      );
      for (final locale in modes) {
        final copy = await AppLocalizations.delegate.load(locale);
        for (final mode in ['guided', 'affirmation', 'plain']) {
          await tester.runAsync(() async {
            await tester.pumpWidget(
              MaterialApp(
                key: ValueKey((locale, mode)),
                locale: locale,
                supportedLocales: modes,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  ...GlobalMaterialLocalizations.delegates,
                ],
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(2)),
                  child: child!,
                ),
                home: RecordingPage(
                  library: ManagedLibrary(root),
                  engine: engine,
                  guided: mode == 'guided' ? guided : null,
                  affirmationTrack: mode == 'affirmation',
                  readingPrompt: mode == 'affirmation' ? guided.wording : null,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              find.widgetWithText(AppBar, switch (mode) {
                'guided' => guided.name,
                'affirmation' => copy.recAffirmations,
                _ => copy.recordClip,
              }),
              findsOneWidget,
            );
            if (mode != 'plain') {
              expect(find.text(guided.wording), findsOneWidget);
              expect(find.text(copy.recReadAloud), findsOneWidget);
              expect(find.byTooltip(copy.recSmaller), findsOneWidget);
              final larger = find.byTooltip(copy.recLarger);
              expect(larger, findsOneWidget);
              await tester.tap(larger);
              await tester.pumpAndSettle();
              expect(find.text(guided.wording), findsOneWidget);
            }
            final record = find.widgetWithText(FilledButton, copy.recRecord);
            expect(record.hitTestable(), findsOneWidget);
            await tester.tap(record);
            for (var attempts = 0; attempts < 80; attempts++) {
              await Future<void>.delayed(const Duration(milliseconds: 5));
              await tester.pump();
              if (tester.widget<FilledButton>(record).onPressed != null) break;
            }
            final failure = find.text(copy.recStartFailed);
            if (mode == 'plain' && failure.evaluate().isEmpty) {
              await tester.scrollUntilVisible(
                failure,
                96,
                scrollable: find.byType(Scrollable).first,
              );
            }
            expect(failure, findsOneWidget, reason: '$locale/$mode');
            expect(find.text(copy.recRecordingLive), findsNothing);
            expect(find.text(copy.recAccept), findsNothing);
            expect(barrier.readAsStringSync(), contents);
            expect(root.listSync().length, 1);
            expect(tester.takeException(), isNull);
          });
          expect(tester.takeException(), isNull);
        }
      }
    },
    skip: Platform.environment['OCF_TEST_RECORDING_LOCALES'] != '1',
  );
}
