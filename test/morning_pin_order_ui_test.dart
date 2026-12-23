// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/morning_playback.dart';
import 'package:ocf_preview/practice_reader.dart';

void main() {
  for (final (locale, timeline, mix) in const [
    (Locale('en'), 'Custom timeline', 'Custom mix'),
    (Locale('es'), 'Secuencia personalizada', 'Mezcla personalizada'),
    (Locale('pt', 'BR'), 'Sequência personalizada', 'Mixagem personalizada'),
  ]) {
    testWidgets(
      'Morning pin and picker translate type, not saved title in $locale',
      (tester) async {
        const pinned = (
          id: 'legacy-title',
          title: 'My affirmations',
          kind: MorningTrackKind.timeline,
          unavailable: null,
        );
        const available = (
          id: 'my-mix',
          title: 'Personal mix Ω',
          kind: MorningTrackKind.mix,
          unavailable: null,
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: const [
              Locale('en'),
              Locale('es'),
              Locale('pt', 'BR'),
            ],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: Scaffold(
              body: MorningPlayback(
                loadPinned: () async => [pinned],
                loadAvailable: () async => [pinned, available],
                pin: (_) async => fail('This test only inspects the picker'),
                unpin: (_) async {},
                movePin: (_, _, {required bool earlier}) async => false,
                play: (_) async {},
                createAffirmation: () async {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('My affirmations'), findsOneWidget);
        expect(find.text(timeline), findsOneWidget);
        final copy = await AppLocalizations.delegate.load(locale);
        await tester.tap(find.text(copy.mpAddSession));
        await tester.pumpAndSettle();
        expect(find.text('Personal mix Ω\n$mix'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'My Morning exposes pin reordering at 200% and reloads stale order',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final semantics = tester.ensureSemantics();
      try {
        final state = <MorningTrackCard>[
          (
            id: 'a',
            title: 'A morning session',
            kind: MorningTrackKind.timeline,
            unavailable: null,
          ),
          (
            id: 'b',
            title: 'B morning session',
            kind: MorningTrackKind.mix,
            unavailable: null,
          ),
        ];
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: PracticeReader(
              destination: PracticeReaderDestination.morning,
              loadLibrary: () async => {},
              loadCatalog: () async => (
                categories: <String, String>{},
                lines: <Map<String, Object?>>[],
              ),
              loadCueChoices: (_) async => [],
              importBackup: () async {},
              morningPlayback: MorningPlayback(
                loadPinned: () async => [...state],
                loadAvailable: () async => [],
                pin: (_) async => fail('Reordering must not add a pin'),
                unpin: (_) async => fail('Reordering must not remove a pin'),
                movePin: (expected, id, {required earlier}) async {
                  if (state.length != expected.length) return false;
                  expect(expected, ['a', 'b']);
                  expect(id, 'b');
                  expect(earlier, isTrue);
                  state.insert(0, state.removeLast());
                  return true;
                },
                play: (_) async => fail('Reordering must not start playback'),
                createAffirmation: () async {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Future<void> reveal(Finder finder) async {
          await tester.scrollUntilVisible(
            finder,
            180,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
        }

        final earlier = find.byTooltip('Move B morning session earlier');
        await reveal(earlier);
        expect(
          tester
              .getSemantics(earlier)
              .getSemanticsData()
              .hasAction(SemanticsAction.tap),
          isTrue,
        );
        final disabled = find.byWidgetPredicate(
          (widget) =>
              widget is IconButton &&
              widget.tooltip == 'Move B morning session later' &&
              widget.onPressed == null,
        );
        expect(disabled, findsOneWidget);
        await tester.tap(earlier);
        await tester.pumpAndSettle();
        expect(
          tester.getTopLeft(find.text('B morning session')).dy,
          lessThan(tester.getTopLeft(find.text('A morning session')).dy),
        );
        expect(
          find.text('B morning session moved to position 1.'),
          findsOneWidget,
        );
        final later = find.byTooltip('Move B morning session later');
        await reveal(later);
        // Simulate an unpin from another entry with the old widget still visible.
        state.removeLast();
        await tester.tap(later);
        await tester.pumpAndSettle();
        expect(find.text('A morning session'), findsNothing);
        expect(
          find.text(
            'My Morning shortcuts changed. Check the current order and try again.',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );
}
