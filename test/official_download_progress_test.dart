// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_page.dart';

final class _PausedDownload extends OfficialTransfer {
  final finish = Completer<File>();
  bool started = false;

  Future<File> _pause(
    OfficialRecordingFormat format,
    void Function(int, int)? progress,
  ) {
    expect(format, OfficialRecordingFormat.flac);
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
  for (final keep in [false, true]) {
    testWidgets(
      'Recording progress and cancel stay visible at 200% for ${keep ? 'Keep' : 'Play'}',
      (tester) async {
        final root = Directory.systemTemp.createTempSync('ocf-progress-ui-');
        final engine = NativeEngine(independent: true);
        final transfer = _PausedDownload();
        addTearDown(engine.dispose);
        addTearDown(() => root.deleteSync(recursive: true));
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(420, 560);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        Future<void> until(bool Function() ready) => tester.runAsync(() async {
          for (var i = 0; i < 100 && !ready(); ++i) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            await tester.pump(const Duration(milliseconds: 30));
          }
          expect(ready(), isTrue);
        });

        await tester.pumpWidget(
          MaterialApp(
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
          keep ? 'Keep FLAC offline' : 'Play',
        );
        await until(() => action.evaluate().isNotEmpty);
        await tapVisible(
          find.descendant(
            of: action,
            matching: find.text(keep ? 'Keep FLAC offline' : 'Play'),
          ),
        );
        final progress = find.byType(LinearProgressIndicator);
        await until(() => transfer.started && progress.evaluate().isNotEmpty);
        expect(tester.widget<LinearProgressIndicator>(progress).value, .31);
        final top = tester.getTopLeft(progress).dy;
        await tester.drag(find.byType(ListView), const Offset(0, 260));
        await tester.pump(const Duration(milliseconds: 250));
        expect(tester.getTopLeft(progress).dy, top);
        final cancel = find.widgetWithText(TextButton, 'Cancel').hitTestable();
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
