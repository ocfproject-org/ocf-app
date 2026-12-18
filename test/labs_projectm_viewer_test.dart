// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/labs_projectm_viewer.dart';

void main() {
  Widget viewer(ValueNotifier<bool> playing, List<LabsVisualState> changes) =>
      LabsProjectMViewer(
        texture: const ColoredBox(
          key: ValueKey('native-renderer-placeholder'),
          color: Color(0xff112233),
        ),
        audioPlaying: playing,
        onStateChanged: changes.add,
        exitLabel: 'Exit full screen',
        pauseLabel: 'Pause visuals',
        resumeLabel: 'Resume visuals',
        reducedMotionLabel: 'Reduce motion is on',
      );

  testWidgets('full view does not start on its own or control playback', (
    tester,
  ) async {
    final playing = ValueNotifier(true);
    addTearDown(playing.dispose);
    final changes = <LabsVisualState>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => viewer(playing, changes),
                ),
              ),
              child: const Text('Open Eyes Open'),
            ),
          ),
        ),
      ),
    );
    expect(changes, isEmpty);
    await tester.tap(find.text('Open Eyes Open'));
    await tester.pumpAndSettle();
    expect(changes.last, (animate: true, keepScreenOn: true));
    expect(
      tester.getSize(find.byKey(const ValueKey('native-renderer-placeholder'))),
      tester.view.physicalSize / tester.view.devicePixelRatio,
    );
    await tester.tap(find.byTooltip('Pause visuals'));
    await tester.pump();
    expect(changes.last, (animate: false, keepScreenOn: true));
    expect(playing.value, true);
    await tester.tap(find.byTooltip('Resume visuals'));
    await tester.pump();
    expect(changes.last, (animate: true, keepScreenOn: true));
    playing.value = false;
    expect(changes.last, (animate: false, keepScreenOn: false));
    playing.value = true;
    expect(changes.last, (animate: true, keepScreenOn: true));
    await tester.tap(find.byTooltip('Exit full screen'));
    await tester.pumpAndSettle();
    expect(changes.last, (animate: false, keepScreenOn: false));
    expect(playing.value, true);
  });

  testWidgets(
    'reduced motion explains still view; leaving background releases screen',
    (tester) async {
      final playing = ValueNotifier(true);
      addTearDown(playing.dispose);
      final changes = <LabsVisualState>[];
      tester.view.physicalSize = const Size(320, 580);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: const TextScaler.linear(2),
            ),
            child: child!,
          ),
          home: viewer(playing, changes),
        ),
      );
      expect(find.text('Reduce motion is on'), findsOneWidget);
      expect(find.byTooltip('Exit full screen').hitTestable(), findsOneWidget);
      expect(find.byTooltip('Pause visuals'), findsNothing);
      expect(changes.last, (animate: false, keepScreenOn: true));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(changes.last, (animate: false, keepScreenOn: false));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      expect(changes.last, (animate: false, keepScreenOn: true));
      expect(tester.takeException(), isNull);
    },
  );
}
