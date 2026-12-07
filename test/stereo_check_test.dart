// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/stereo_check.dart';

class _Audio implements StereoCheckAudio {
  final started = <StereoChannel>[];
  Completer<void>? ready;
  bool stopped = false;
  bool disposed = false;

  @override
  Future<bool> play(
    StereoChannel side, {
    required bool Function() canStart,
  }) async {
    await ready?.future;
    if (disposed || !canStart()) return false;
    started.add(side);
    return true;
  }

  @override
  void stop() => stopped = true;
  @override
  void dispose() => disposed = true;
}

Future<void> _open(
  WidgetTester tester,
  _Audio audio, {
  required bool Function() canPlay,
  ValueChanged<StereoChannel>? onToneStarted,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => StereoCheckPage(
                  audio: audio,
                  canPlay: canPlay,
                  onToneStarted: onToneStarted,
                ),
              ),
            ),
            child: const Text('Open the stereo check'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open the stereo check'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('optional offline check plays only the chosen side', (
    tester,
  ) async {
    final audio = _Audio();
    final recorded = <StereoChannel>[];
    await _open(
      tester,
      audio,
      canPlay: () => true,
      onToneStarted: recorded.add,
    );
    expect(recorded, isEmpty);
    expect(audio.started, isEmpty);
    final left = find.text('Play left tone');
    final right = find.text('Play right tone');
    await tester.ensureVisible(left);
    await tester.tap(left);
    await tester.pumpAndSettle();
    expect(audio.started, [StereoChannel.left]);
    expect(find.textContaining('only on the left'), findsOneWidget);
    await tester.ensureVisible(right);
    await tester.tap(right);
    await tester.pumpAndSettle();
    expect(audio.started, [StereoChannel.left, StereoChannel.right]);
    expect(recorded, [StereoChannel.left, StereoChannel.right]);
    expect(find.textContaining('only on the right'), findsOneWidget);
    final stop = find.text('Stop test');
    await tester.ensureVisible(stop);
    await tester.tap(stop);
    await tester.pumpAndSettle();
    expect(audio.stopped, isTrue);
    expect(find.text('Stereo test stopped.'), findsOneWidget);
    await tester.tap(find.byTooltip('Back from stereo check'));
    await tester.pumpAndSettle();
    expect(audio.disposed, isTrue);
  });

  testWidgets('does not replace an active session or play after Back', (
    tester,
  ) async {
    final audio = _Audio();
    var idle = false;
    final recorded = <StereoChannel>[];
    await _open(
      tester,
      audio,
      canPlay: () => idle,
      onToneStarted: recorded.add,
    );
    final left = find.text('Play left tone');
    await tester.ensureVisible(left);
    await tester.tap(left);
    await tester.pumpAndSettle();
    expect(audio.started, isEmpty);
    expect(find.textContaining('Stop the current session'), findsOneWidget);

    idle = true;
    audio.ready = Completer<void>();
    await tester.tap(left);
    await tester.pump();
    await tester.tap(find.byTooltip('Back from stereo check'));
    await tester.pumpAndSettle();
    audio.ready!.complete();
    await tester.pumpAndSettle();
    expect(audio.started, isEmpty);
    expect(audio.disposed, isTrue);
    expect(recorded, isEmpty);
  });
}
