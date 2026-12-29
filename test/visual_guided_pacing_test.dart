// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/visual_guided_pacing.dart';
import 'package:ocf_preview/visual_practice_labs.dart';
import 'package:ocf_preview/energy_bar_labs.dart';

void main() {
  test('per-scene timing is bounded, atomic, and independent of appearance and other scenes', () async {
    final root = await Directory.systemTemp.createTemp('paced-');
    addTearDown(() => root.delete(recursive: true));
    final energy = GuidedPracticePacingStore(root, GuidedPracticeScene.energyBall);
    final rebal = GuidedPracticePacingStore(root, GuidedPracticeScene.rebal);
    final appearance = LocalVisualPracticePreferences(root);
    await appearance.save(const VisualPracticePreferences(color: BallColor.lilac));
    expect((await energy.load()).seconds, 600);
    expect((await energy.load()).loop, true);
    await energy.save(const GuidedPracticePacing(seconds: 1800, loop: false));
    expect((await energy.load()).seconds, 1800);
    expect((await energy.load()).loop, false);
    expect((await rebal.load()).seconds, 600);
    expect((await appearance.load()).color, BallColor.lilac);
    expect(GuidedPracticePacing.decode('{"schema":1,"seconds":0,"loop":true}').seconds, 600);
    expect(GuidedPracticePacing.decode('{"schema":1,"seconds":3601,"loop":false}').seconds, 600);
    expect(GuidedPracticePacing.decode('{"schema":1,"seconds":60,"loop":false}').seconds, 60);
    expect(practiceClock(1800), '30:00');
    expect(visualCyclePosition(1830, const GuidedPracticePacing(seconds: 1800)), 30);
    expect(visualCyclePosition(1830, const GuidedPracticePacing(seconds: 1800, loop: false)), 1800);
  });

  test('Energy Bar actual phase starts, resets and step navigation stretch through 20 or 30 minutes', () {
    final lesson = EnergyBarLesson();
    for (final duration in [1200.0, 1800.0]) {
      lesson.retime(duration);
      expect(lesson.duration, duration);
      for (var i = 0; i < lesson.cues.length; i++) {
        expect(lesson.cueIndex(lesson.step(i)), i);
      }
      final scale = duration / 80;
      expect(lesson.cueIndex(23 * scale), 6);
      expect(lesson.color(24 * scale).toARGB32(), 0xffff7519);
      expect(lesson.color(26.4 * scale + .01).toARGB32(), 0xffd0edff);
      expect(lesson.cueIndex(duration - 1), 15);
      // no late cue compressed into an idle tail.
      expect(lesson.step(15), greaterThan(duration * .9));
    }
  });

  testWidgets('actual Energy Ball paced loop, one-pass finish, pause and fullscreen controls', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('paced-ball-')))!;
    addTearDown(() => root.delete(recursive: true));
    final store = GuidedPracticePacingStore(root, GuidedPracticeScene.energyBall);
    await tester.runAsync(() => store.save(const GuidedPracticePacing(seconds: 60)));
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: VisualPracticeLabsPage(store: LocalVisualPracticePreferences(root))));
      for (var i=0; i<40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
        final match=find.byKey(const Key('visual-play-pause'));
        if (match.evaluate().isNotEmpty && tester.widget<FilledButton>(match).onPressed != null) break;
      }
    });
    await tester.pumpAndSettle();
    final play=find.byKey(const Key('visual-play-pause'));
    await tester.tap(play);
    await tester.pump();
    await tester.pump(const Duration(seconds: 12));
    expect(find.text('Expanding around whole body'), findsOneWidget);
    await tester.tap(play);
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    expect(find.text('Expanding around whole body'), findsOneWidget);
    await tester.tap(play);
    await tester.pump();
    await tester.pump(const Duration(seconds: 49));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Small sun at heart center'), findsOneWidget);
    await tester.tap(play);
    await tester.pump();
    await tester.tap(find.byTooltip('Fullscreen / controls'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('practice-pacing')), findsNothing);
    expect(play, findsOneWidget);
    expect(find.byKey(const Key('visual-reset')), findsOneWidget);
    await tester.tap(find.byTooltip('Fullscreen / controls'));
    await tester.pumpAndSettle();
    final paceButton=find.byKey(const Key('practice-pacing'));
    await tester.tap(paceButton);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('practice-pacing-repeat')));
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('practice-pacing-save')));
      for (var i = 0; i < 40; i++) {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 10));
        if (!(await store.load()).loop) break;
      }
      await tester.pump();
    });
    await tester.pumpAndSettle();
    expect((await tester.runAsync(store.load))!.loop, false);
    await tester.tap(find.byKey(const Key('visual-reset')));
    await tester.pump();
    await tester.tap(play);
    await tester.pump();
    await tester.pump(const Duration(seconds: 60));
    expect(find.text('Finished — withdrawn'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Finished — withdrawn'), findsOneWidget);
    expect((await tester.runAsync(store.load))!.loop, false);
    expect(tester.takeException(), isNull);
  });
}
