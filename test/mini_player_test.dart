// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/mini_player.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';

void main() {
  const locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];
  for (final locale in locales) {
    testWidgets(
      'transport commands are distinct at large text on a narrow window: $locale',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final copy = await AppLocalizations.delegate.load(locale);
        await tester.binding.setSurfaceSize(const Size(320, 450));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        var opens = 0;
        var toggles = 0;
        const title =
            'A very long official or custom session name for navigation';
        Widget app({required bool paused, bool preparing = false}) =>
            MaterialApp(
              locale: locale,
              supportedLocales: locales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: Scaffold(
                  bottomNavigationBar: MiniPlayer(
                    title: title,
                    status: preparing
                        ? copy.preparingPlayback
                        : paused
                        ? copy.paused
                        : copy.playing,
                    paused: paused,
                    open: () => opens++,
                    toggle: preparing ? null : () => toggles++,
                  ),
                ),
              ),
            );
        await tester.pumpWidget(app(paused: false));
        final open = find.byTooltip(copy.playerOpen);
        final pause = find.byTooltip(copy.clipPause);
        expect(find.bySemanticsLabel(copy.clipPause), findsOneWidget);
        expect(tester.getSize(pause).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(pause).width, greaterThanOrEqualTo(48));
        await tester.tap(pause);
        expect(toggles, 1);
        expect(opens, 0);
        await tester.tap(open);
        expect(opens, 1);
        expect(toggles, 1);
        await tester.pumpWidget(app(paused: true));
        expect(find.byTooltip(copy.playerResume), findsOneWidget);
        expect(find.bySemanticsLabel(copy.playerResume), findsOneWidget);
        expect(find.text(copy.paused), findsOneWidget);
        await tester.pumpWidget(app(paused: true, preparing: true));
        expect(
          tester.widget<IconButton>(find.byType(IconButton)).onPressed,
          isNull,
        );
        expect(tester.takeException(), isNull);
        semantics.dispose();
      },
    );
  }
}
