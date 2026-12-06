// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/mini_player.dart';

void main() {
  testWidgets(
    'transport commands are distinct at large text on a narrow window',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.binding.setSurfaceSize(const Size(320, 450));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var opens = 0;
      var toggles = 0;
      const title =
          'A very long official or custom session name for navigation';
      Widget app({required bool paused, bool preparing = false}) => MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            bottomNavigationBar: MiniPlayer(
              title: title,
              status: preparing
                  ? 'Preparing playback'
                  : paused
                  ? 'Paused'
                  : 'Playing',
              paused: paused,
              open: () => opens++,
              toggle: preparing ? null : () => toggles++,
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(paused: false));
      final open = find.byTooltip('Open Now Playing');
      final pause = find.byTooltip('Pause');
      expect(find.bySemanticsLabel('Pause'), findsOneWidget);
      expect(tester.getSize(pause).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(pause).width, greaterThanOrEqualTo(48));
      await tester.tap(pause);
      expect(toggles, 1);
      expect(opens, 0);
      await tester.tap(open);
      expect(opens, 1);
      expect(toggles, 1);
      await tester.pumpWidget(app(paused: true));
      expect(find.byTooltip('Resume'), findsOneWidget);
      expect(find.bySemanticsLabel('Resume'), findsOneWidget);
      expect(find.text('Paused'), findsOneWidget);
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
