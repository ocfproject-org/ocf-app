// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/mix_panel.dart';

void main() {
  testWidgets(
    'draft and live layer changes are distinct, and mute preserves gain',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(330, 650));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(
        tester.binding.platformDispatcher.clearTextScaleFactorTestValue,
      );
      final draft = MixDraft();
      final writes = <(int, double)>[];
      Widget app(bool live) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: MixPanel(
              media: const [],
              draft: draft,
              active: live,
              onLiveGain: live ? (i, v) => writes.add((i, v)) : null,
              onSave: () async {},
            ),
          ),
        ),
      );
      Future<void> activate(String tooltip) async {
        final button = find.byTooltip(tooltip);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        expect(button.hitTestable(), findsOneWidget);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(app(false));
      expect(find.textContaining('next custom mix'), findsOneWidget);
      await activate('Mute Background sound');
      expect(draft.gain(3), 0);
      expect(draft.gains[3], .35);
      expect(writes, isEmpty);
      await tester.pumpWidget(app(true));
      expect(find.textContaining('playing mix and your draft'), findsOneWidget);
      await activate('Unmute Background sound');
      expect(draft.gain(3), .35);
      await activate('Mute Background sound');
      expect(writes, [(3, .35), (3, 0.0)]);
      expect(tester.takeException(), isNull);
    },
  );
}
