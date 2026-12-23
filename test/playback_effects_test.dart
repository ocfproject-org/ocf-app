// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/playback_effects.dart';

void main() {
  testWidgets('nothing detected means no prompt and immediate play', (
    tester,
  ) async {
    var starts = 0;
    final guard = PlaybackEffectsGuard(() async => null);
    await tester.pumpWidget(_harness(guard, () => starts++));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(starts, 1);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('detected effect waits for consent and rechecks the next route', (
    tester,
  ) async {
    var starts = 0;
    PlaybackEffects state = (route: 'one', spatial: true, mono: false);
    final guard = PlaybackEffectsGuard(() async => state);
    await tester.pumpWidget(_harness(guard, () => starts++));
    Future<void> tap(String label) async {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Start');
    expect(find.text('Audio effect detected'), findsOneWidget);
    expect(find.textContaining('Spatial Audio is on'), findsOneWidget);
    expect(starts, 0);
    await tap('Cancel');
    expect(starts, 0);
    await tap('Start');
    await tap('Play anyway');
    expect(starts, 1);
    await tap('Start');
    expect(starts, 2);
    expect(find.byType(AlertDialog), findsNothing);

    state = (route: 'two', spatial: false, mono: true);
    await tap('Start');
    expect(starts, 2);
    expect(find.textContaining('Mono Audio is on'), findsOneWidget);
  });

  testWidgets('changing detected output while the dialog is open asks again', (
    tester,
  ) async {
    var starts = 0;
    PlaybackEffects state = (route: 'one', spatial: true, mono: false);
    final guard = PlaybackEffectsGuard(() async => state);
    await tester.pumpWidget(_harness(guard, () => starts++));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Spatial Audio is on'), findsOneWidget);
    state = (route: 'two', spatial: false, mono: true);
    await tester.tap(find.text('Play anyway'));
    await tester.pumpAndSettle();
    expect(starts, 0);
    expect(find.textContaining('Mono Audio is on'), findsOneWidget);
    await tester.tap(find.text('Play anyway'));
    await tester.pumpAndSettle();
    expect(starts, 1);
    expect(find.byType(AlertDialog), findsNothing);
  });

  for (final cancel in [false, true]) {
    testWidgets(
      'effect becoming unknown while dialog is open (cancel: $cancel)',
      (tester) async {
        var starts = 0;
        PlaybackEffects? state = (route: 'one', spatial: true, mono: false);
        final guard = PlaybackEffectsGuard(() async => state);
        await tester.pumpWidget(_harness(guard, () => starts++));
        await tester.tap(find.text('Start'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        state = null;
        await tester.tap(find.text(cancel ? 'Cancel' : 'Play anyway'));
        await tester.pumpAndSettle();
        expect(starts, cancel ? 0 : 1);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );
  }

  testWidgets('an unavailable probe never warns or blocks playback', (
    tester,
  ) async {
    var starts = 0;
    final guard = PlaybackEffectsGuard(() async => throw StateError('unknown'));
    await tester.pumpWidget(_harness(guard, () => starts++));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(starts, 1);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('unknown route never reuses prior consent', (tester) async {
    var starts = 0;
    final guard = PlaybackEffectsGuard(
      () async => (route: '', spatial: true, mono: false),
    );
    await tester.pumpWidget(_harness(guard, () => starts++));
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play anyway'));
    await tester.pumpAndSettle();
    expect(starts, 1);
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(starts, 1);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });
}

Widget _harness(PlaybackEffectsGuard guard, void Function() play) =>
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              if (await guard.allow(context)) play();
            },
            child: const Text('Start'),
          ),
        ),
      ),
    );
