// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_page.dart';
import 'package:ocf_preview/official_audio_preference.dart';

final class _PausedDownload extends OfficialTransfer {
  _PausedDownload(this.expectedFormat);
  final OfficialRecordingFormat expectedFormat;
  final finish = Completer<File>();
  bool started = false;

  Future<File> _pause(
    OfficialRecordingFormat format,
    void Function(int, int)? progress,
  ) {
    expect(format, expectedFormat);
    started = true;
    progress?.call(31, 100);
    return finish.future;
  }

  @override
  Future<File> temporary(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
    void Function(int, int)? progress,
  }) => _pause(format, progress);

  @override
  Future<File> pin(
    Directory root,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
    void Function(int, int)? progress,
  }) => _pause(format, progress);

  @override
  void cancel() {
    super.cancel();
    if (started && !finish.isCompleted) {
      finish.completeError(const TransferCancelled());
    }
  }
}

void main() {
  for (final platform in [
    TargetPlatform.linux,
    TargetPlatform.windows,
    TargetPlatform.macOS,
  ]) {
    for (final keep in [false, true]) {
      testWidgets(
        '$platform progress stays beneath ${keep ? 'Save offline' : 'Play'} at 200%',
        (tester) async {
          final root = Directory.systemTemp.createTempSync('ocf-progress-ui-');
          final engine = NativeEngine(independent: true);
          final format = platform == TargetPlatform.windows
              ? OfficialRecordingFormat.mp3
              : OfficialRecordingFormat.flac;
          final transfer = _PausedDownload(format);
          await tester.runAsync(
            () => OfficialAudioPreferenceStore(root).save(format),
          );
          addTearDown(engine.dispose);
          addTearDown(() => root.deleteSync(recursive: true));
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(420, 450);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);

          Future<void> until(bool Function() ready) =>
              tester.runAsync(() async {
                for (var i = 0; i < 100 && !ready(); ++i) {
                  await Future<void>.delayed(const Duration(milliseconds: 25));
                  await tester.pump(const Duration(milliseconds: 30));
                }
                expect(ready(), isTrue);
              });

          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(platform: platform),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: OfficialPage(
                library: ManagedLibrary(root),
                engine: engine,
                createTransfer: () => transfer,
                onStarted: (_, _, {temporary, metadataToken}) {
                  fail('Cancelled playback must not start');
                },
              ),
            ),
          );
          final search = find.byType(TextFormField);
          await until(() => search.evaluate().isNotEmpty);
          await tester.enterText(search, 'OCF-FND-001');
          await tester.pumpAndSettle();
          Future<void> tapVisible(Finder label) async {
            for (
              var swipe = 0;
              swipe < 60 && label.hitTestable().evaluate().isEmpty;
              ++swipe
            ) {
              await tester.drag(find.byType(ListView), const Offset(0, -115));
              await tester.pumpAndSettle();
            }
            expect(label.hitTestable(), findsOneWidget);
            await tester.tap(label.hitTestable());
          }

          await tapVisible(find.text('Access to Energy'));
          final action = find.widgetWithText(
            keep ? OutlinedButton : FilledButton,
            keep ? 'Save offline' : 'Play',
          );
          await until(() =>
              action.evaluate().isNotEmpty &&
              tester.widget<ButtonStyleButton>(action).onPressed != null);
          await tapVisible(
            find.descendant(
              of: action,
              matching: find.text(keep ? 'Save offline' : 'Play'),
            ),
          );
          final progress = find.byType(LinearProgressIndicator);
          await until(() => transfer.started && progress.evaluate().isNotEmpty);
          expect(tester.widget<LinearProgressIndicator>(progress).value, .31);
          final top = tester.getTopLeft(progress).dy;
          expect(action.hitTestable(), findsOneWidget);
          final play = find.widgetWithText(FilledButton, 'Play');
          final keepOffline = find.widgetWithText(
            OutlinedButton,
            'Save offline',
          );
          expect(play.hitTestable(), findsOneWidget);
          expect(keepOffline.hitTestable(), findsOneWidget);
          double actionsBottom() {
            final playBottom = tester.getBottomLeft(play).dy;
            final keepBottom = tester.getBottomLeft(keepOffline).dy;
            return playBottom > keepBottom ? playBottom : keepBottom;
          }

          final actionBottom = actionsBottom();
          expect(top, greaterThan(actionBottom));
          expect(top - actionBottom, lessThan(45));
          expect(progress.hitTestable(), findsOneWidget);
          await tester.drag(find.byType(ListView), const Offset(0, 260));
          await tester.pump(const Duration(milliseconds: 250));
          expect(tester.getTopLeft(progress).dy, top);
          expect(actionsBottom(), actionBottom);
          final cancel = find
              .widgetWithText(TextButton, 'Cancel')
              .hitTestable();
          expect(cancel, findsOneWidget);
          await tester.tap(cancel);
          final cancelled = find.textContaining(
            keep
                ? 'Cancelled. Existing offline audio was kept.'
                : 'Playback download cancelled.',
          );
          await until(() => cancelled.hitTestable().evaluate().isNotEmpty);
          expect(progress, findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        },
        skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
      );
    }
  }
}
