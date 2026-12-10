// SPDX-License-Identifier: Apache-2.0
import 'dart:ui' show SemanticsAction;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/listening_help.dart';

void main() {
  const titles = {
    AppHelpTopic.listen: 'Start here in the app',
    AppHelpTopic.player: 'Playback and timers',
    AppHelpTopic.smartPlay: 'Use Smart Play in the app',
    AppHelpTopic.offline: 'Keep a recording for offline listening',
    AppHelpTopic.stereo: 'Check your headphones',
    AppHelpTopic.library: 'Manage your Library',
    AppHelpTopic.trim: 'Trim audio without editing the original',
    AppHelpTopic.create: 'Make a custom session',
    AppHelpTopic.voices: 'Record and reuse spoken audio',
    AppHelpTopic.practice: 'Use Affirmations and My Morning',
    AppHelpTopic.reminders: 'Set up practice reminders',
    AppHelpTopic.reality: 'Practice a reality check',
    AppHelpTopic.sessionFiles: 'Choose the right session export',
    AppHelpTopic.appBackup: 'Back up or restore app data',
    AppHelpTopic.websiteBackup: 'Bring your website settings into the app',
  };
  testWidgets('all contextual links open the matching offline article', (
    tester,
  ) async {
    expect(titles.keys.toSet(), AppHelpTopic.values.toSet());
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final semantics = tester.ensureSemantics();
    try {
      for (final entry in titles.entries) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              appBar: AppBar(
                title: const Text('App screen'),
                actions: [AppHelpButton(entry.key)],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final label = 'Help: ${entry.key.label}';
        expect(
          tester
              .getSemantics(find.bySemanticsLabel(label))
              .getSemanticsData()
              .hasAction(SemanticsAction.tap),
          isTrue,
        );
        await tester.tap(find.byTooltip(label));
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget);
        expect(find.text('Open original on the OCF website'), findsNothing);
        await tester.tap(find.byTooltip('Back to previous help page'));
        await tester.pumpAndSettle();
        expect(find.text('App screen'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('disabled help stays on the originating screen', (tester) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            actions: [
              AppHelpButton(
                AppHelpTopic.trim,
                enabled: false,
                beforeOpen: () => opened = true,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Help: trimming audio'));
    await tester.pumpAndSettle();
    expect(opened, isFalse);
    expect(find.text(titles[AppHelpTopic.trim]!), findsNothing);
  });
}
