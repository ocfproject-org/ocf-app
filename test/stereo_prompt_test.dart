// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/stereo_check.dart';
import 'package:ocf_preview/stereo_prompt.dart';

void main() {
  test(
    'a fresh local check is not done until distinct channels have launched',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-stereo-prompt-');
      addTearDown(() => root.delete(recursive: true));
      final first = LocalStereoPromptStore(root: root);
      expect(await first.isDismissed(), isFalse);
      expect(await root.list().toList(), isEmpty);
      expect(await first.recordPlayed(StereoChannel.left), isFalse);
      expect(await first.recordPlayed(StereoChannel.left), isFalse);
      final reopened = LocalStereoPromptStore(root: root);
      expect(await reopened.isDismissed(), isFalse);
      expect(await reopened.recordPlayed(StereoChannel.right), isTrue);
      expect(await first.isDismissed(), isTrue);
    },
  );

  test(
    'explicit local dismissal works without changing stereo playback state',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-stereo-prompt-');
      addTearDown(() => root.delete(recursive: true));
      await LocalStereoPromptStore(root: root).dismiss();
      final restored = LocalStereoPromptStore(root: root);
      expect(await restored.isDismissed(), isTrue);
      expect(await root.list().map((e) => e.uri.pathSegments.last).toList(), [
        'stereo-prompt-v1-hidden',
      ]);
    },
  );

  testWidgets(
    'Play tip is dismissible but Settings and built-in Help keep stereo check',
    (tester) async {
      tester.view.physicalSize = const Size(500, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final prompt = _Prompt();
      Widget home() => MaterialApp(
        home: ListeningPage(
          createEngine: () => throw StateError('no audio'),
          themeMode: ThemeMode.system,
          onThemeChanged: null,
          stereoPrompt: prompt,
        ),
      );
      await tester.pumpWidget(home());
      await tester.pumpAndSettle();
      expect(find.text('Check left and right audio'), findsOneWidget);
      expect(prompt.events, isEmpty);
      await tester.tap(find.text('Hide stereo tip'));
      await tester.pumpAndSettle();
      expect(find.text('Check left and right audio'), findsNothing);
      expect(prompt.events, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(home());
      await tester.pumpAndSettle();
      expect(find.text('Check left and right audio'), findsNothing);
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Stereo check'), 250);
      expect(find.widgetWithText(OutlinedButton, 'Stereo check'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Listening help'), -250);
      await tester.tap(find.text('Listening help'));
      await tester.pumpAndSettle();
      expect(find.text('Listening help'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class _Prompt implements StereoPromptStore {
  bool dismissed = false;
  final events = <StereoChannel>[];

  @override
  Future<void> dismiss() async => dismissed = true;

  @override
  Future<bool> isDismissed() async => dismissed;

  @override
  Future<bool> recordPlayed(StereoChannel channel) async {
    events.add(channel);
    return false;
  }
}
