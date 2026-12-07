// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/export_filename.dart';

void main() {
  test('FLAC filename preserves a safe session title', () {
    expect(timelineFlacFilename('Café: focus'), 'Café_ focus.flac');
    expect(timelineFlacFilename('CON'), 'OCF CON.flac');
  });

  test(
    'background export saves verified data and releases cancellation token',
    () async {
      final dir = await Directory.systemTemp.createTemp('ocf-worker-test-');
      addTearDown(() => dir.delete(recursive: true));
      final source = File('assets/starter/stereo-reference.wav').absolute.path;
      final art = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
      );
      Future<bool> export(
        NativeFlacExport job,
        String path,
        int frames,
        void Function(int, int) progress,
      ) {
        final NativeTimelineBlock block = (
          bed: source,
          frames: frames,
          voices: const [],
          bedRepeat: true,
          bedGain: .75,
          bedOffset: 0,
          bedWindowStart: 0,
          bedOriginalFrames: 0,
        );
        return job.render(
          blocks: [block],
          sweeps: const [],
          waking: null,
          stop: 0,
          fade: 0,
          path: path,
          title: 'Café Focus',
          cover: art,
          onProgress: progress,
        );
      }

      final staged = File('${dir.path}/staged.flac');
      final target = File('${dir.path}/Café Focus.flac');
      final progress = <(int, int)>[];
      final completed = NativeFlacExport();
      expect(
        await export(
          completed,
          staged.path,
          24001,
          (p, t) => progress.add((p, t)),
        ),
        isTrue,
      );
      expect(progress.first, (0, 24001));
      expect(progress.last, (24001, 24001));
      final data = await staged.readAsBytes();
      expect(ascii.decode(data.take(4).toList()), 'fLaC');
      await target.writeAsString('an old file');
      expect(
        () => NativeFlacExport.publishFile(staged.path, target.path),
        throwsFormatException,
      );
      expect(await target.readAsString(), 'an old file');
      await target.delete();
      NativeFlacExport.publishFile(staged.path, target.path);
      expect(await target.readAsBytes(), orderedEquals(data));
      completed.cancel(); // Safe even after the native token has been freed.

      final early = NativeFlacExport()..cancel();
      final earlyPath = '${dir.path}/early.flac';
      expect(await export(early, earlyPath, 48000, (_, _) {}), isFalse);
      expect(await File(earlyPath).exists(), isFalse);
      final job = NativeFlacExport();
      final canceled = '${dir.path}/cancelled.flac';
      var received = false;
      expect(
        await export(job, canceled, 48000 * 600, (p, t) {
          received = true;
          job.cancel();
        }),
        isFalse,
      );
      expect(received, isTrue);
      expect(await File(canceled).exists(), isFalse);
    },
    skip: Platform.environment['OCF_TEST_NATIVE_FLAC'] != '1',
  );
}
