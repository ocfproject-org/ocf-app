// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/now_playing.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

void main() {
  for (final (locale, elapsed, total) in const [
    (
      Locale('en'),
      'Elapsed time: 1 second',
      'Total duration: 1 hour 2 minutes 3 seconds',
    ),
    (
      Locale('es'),
      'Tiempo transcurrido: 1 segundo',
      'Duración total: 1 hora 2 minutos 3 segundos',
    ),
    (
      Locale('pt', 'BR'),
      'Tempo decorrido: 1 segundo',
      'Duração total: 1 hora 2 minutos 3 segundos',
    ),
  ]) {
    testWidgets(
      'actual expanded transport uses $locale without rewriting session or commands',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.binding.setSurfaceSize(const Size(390, 845));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          const title = 'Fixture… Ω';
          const detail = 'Portable note: Resumir Ω';
          final copy = await AppLocalizations.delegate.load(locale);
          var advancing = false;
          var toggles = 0, stops = 0, newSessions = 0;
          final seeks = <double>[], gains = <double>[];
          Widget app() => MaterialApp(
            locale: locale,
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
              body: NowPlayingPanel(
                title: title,
                mode: 'Raw source metadata Ω',
                paused: true,
                preparing: false,
                remaining: 90,
                position: 1,
                duration: 3723,
                seeking: advancing,
                onSeek: seeks.add,
                volume: .4,
                onVolume: gains.add,
                onToggle: () => toggles++,
                onStop: () => stops++,
                onNewSession: () => newSessions++,
                details: const [detail],
              ),
            ),
          );
          await tester.pumpWidget(app());
          await tester.pumpAndSettle();
          expect(find.text(title), findsOneWidget);
          expect(find.text('Raw source metadata Ω'), findsOneWidget);
          expect(find.text(copy.paused), findsOneWidget);
          expect(find.bySemanticsLabel(elapsed), findsOneWidget);
          expect(find.bySemanticsLabel(total), findsOneWidget);
          expect(find.text(copy.playerRemaining('1:30')), findsOneWidget);
          final seek = find.byType(Slider).first;
          final normal = tester.widget<Slider>(seek);
          expect(
            normal.semanticFormatterCallback!(1),
            copy.playerPositionValue('0:01', '1:02:03'),
          );
          normal.onChangeStart!(1);
          normal.onChanged!(99);
          normal.onChangeEnd!(99);
          expect(seeks, [99]);
          advancing = true;
          await tester.pumpWidget(app());
          await tester.pumpAndSettle();
          expect(find.text(copy.playerSeeking), findsOneWidget);
          final locked = tester.widget<Slider>(seek);
          locked.onChangeStart!(1);
          locked.onChanged!(120);
          locked.onChangeEnd!(120);
          expect(seeks, [99]);
          advancing = false;
          await tester.pumpWidget(app());
          await tester.pumpAndSettle();

          Future<void> tap(Finder control) async {
            await tester.ensureVisible(control);
            await tester.pumpAndSettle();
            expect(control.hitTestable(), findsOneWidget);
            await tester.tap(control);
            await tester.pumpAndSettle();
          }

          await tap(find.byTooltip(copy.playerResume));
          await tap(find.byTooltip(copy.stop));
          final volumeControl = find.bySemanticsLabel(copy.playerVolume);
          await tester.ensureVisible(volumeControl);
          await tester.pumpAndSettle();
          expect(volumeControl.hitTestable(), findsOneWidget);
          final volume = tester.getSemantics(volumeControl);
          expect(
            volume.getSemanticsData().hasAction(SemanticsAction.increase),
            isTrue,
          );
          volume.owner!.performAction(volume.id, SemanticsAction.increase);
          await tester.pumpAndSettle();
          expect(gains.single, closeTo(.45, 1e-12));
          await tap(find.text(copy.playerDetails));
          expect(find.text(detail), findsOneWidget);
          await tap(find.text(copy.playerRestart));
          expect((toggles, stops, newSessions), (1, 1, 1));
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  }
}
