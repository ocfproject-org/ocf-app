// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

// This opt-in smoke check intentionally uses an actual public asset with a
// real client, not the HTTP stub used by Flutter's widget tests.
class _RealClient extends HttpOverrides {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final live = Platform.environment['OCF_TEST_LIVE_FOCUS_BED'] == '1';
  test(
    'published Focus 15 downloads, reopens, loops and compacts from managed Library',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-focus-release-');
      addTearDown(() => root.delete(recursive: true));
      final library = ManagedLibrary(Directory('${root.path}/library'));
      final catalog = OfficialFocusBed.decode(
        await File('assets/focus/official-beds.json').readAsString(),
      );
      expect(
        catalog.map((bed) => bed.level),
        containsAll([10, 11, 12, 15, 21]),
      );
      final bed = catalog.singleWhere((entry) => entry.level == 15);
      final group = OfflineEditionFocusBeds(library, [bed]);
      expect(await group.missing(), [bed]);
      final received = await HttpOverrides.runWithHttpOverrides(() async {
        final download = OfficialTransfer();
        try {
          var bytes = 0;
          final result = await group.install(
            bed,
            download,
            (count, _) => bytes = count,
          );
          expect(bytes, bed.bytes);
          return result;
        } finally {
          download.close();
        }
      }, _RealClient());
      expect(received.key, bed.key);
      expect(received.seconds, bed.seconds);
      expect(received.role, MediaRole.signalBed);
      expect(await group.missing(), isEmpty);

      // The explicit reuse path can succeed without any network access.
      final offline = OfficialTransfer();
      addTearDown(offline.close);
      final reopened = ManagedLibrary(library.root);
      final reopenedGroup = OfflineEditionFocusBeds(reopened, [bed]);
      expect(await reopenedGroup.missing(), isEmpty);
      final source = await reopenedGroup.install(
        bed,
        offline,
        (_, _) => fail('unexpected network transfer'),
      );
      expect(source.key, bed.key);
      final wrap = SessionTimeline(
        title: 'Focus release loop proof',
        blocks: [
          SessionSegment(
            title: 'Cross the wrap',
            bedKey: source.key,
            focusLevel: bed.level,
            bedOffsetFrames: (bed.seconds - 2) * timelineRate,
            voices: const [],
            fixedFrames: 6 * timelineRate,
            loopBed: true,
          ),
        ],
      );
      final plan = await buildNativeTimelinePlan(wrap, reopened, [source]);
      expect(plan.blocks.single.bedRepeat, isTrue);
      final rendered = File('${root.path}/wrap.flac');
      final export = NativeFlacExport();
      expect(
        await export.render(
          blocks: plan.blocks,
          sweeps: plan.sweeps,
          waking: null,
          wakingWindows: plan.waking,
          stop: plan.stop,
          fade: plan.fade,
          path: rendered.path,
          title: 'Focus loop',
          cover: base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
          ),
          onProgress: (_, _) {},
        ),
        isTrue,
      );
      expect(NativeEngine.fileDuration(rendered.path, inspect: true), 6);
      final view = await NativeEngine.clipViewInBackground(
        rendered.path,
        0,
        6,
        48,
        0,
      );
      expect(view.length, 96);
      expect(view.every((value) => value > .0001), isTrue);

      // Crop a short, non-wrapping recipe to a smaller file without changing
      // the immutable release bed or the original asset identity.
      final short = SessionTimeline(
        title: 'Compact section',
        blocks: [
          SessionSegment(
            title: 'Four seconds',
            bedKey: source.key,
            voices: const [],
            fixedFrames: 4 * timelineRate,
            bedOffsetFrames: 30 * timelineRate,
          ),
        ],
      );
      final archive = File('${root.path}/section.zip');
      final compact = await SessionPack.export(
        archive,
        PackRecipe(
          short.title,
          MixDraft()..noise = null,
          [source],
          short.sources,
          {},
          short,
        ),
        reopened,
        zip: true,
        preferCompact: true,
      );
      expect(compact.compact, isTrue);
      expect(compact.bytes, lessThan(bed.bytes ~/ 10));
      final receiver = ManagedLibrary(Directory('${root.path}/receiver'));
      final preview = await SessionPack.preview(archive, receiver, zip: true);
      expect(preview.missing, isEmpty);
      expect(preview.recipe.timeline!.blocks.single.bedOriginalKey, bed.key);
      await preview.install(receiver);
      final installed = (await receiver.list()).single;
      expect(installed.seconds, closeTo(4, .015));
    },
    timeout: const Timeout(Duration(minutes: 4)),
    skip: live ? false : 'Set OCF_TEST_LIVE_FOCUS_BED=1 and expose the native engine to test the published asset.',
  );
}
