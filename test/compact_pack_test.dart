// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/custom_presentation.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fixtures = Platform.environment['OCF_COMPACT_FIXTURES'];
  final basic = Platform.environment['OCF_MEDIA_FIXTURES'];
  int frames(double seconds) => timelineFramesForSeconds(seconds);

  SessionSegment block(
    LocalAudio bed,
    double start,
    double length, {
    List<SegmentVoice> voices = const [],
    bool loop = false,
  }) => SessionSegment(
    title: 'Block at ${start.round()} seconds',
    bedKey: bed.key,
    bedOffsetFrames: frames(start),
    loopBed: loop,
    voices: voices,
    fixedFrames: frames(length),
  );

  PackRecipe recipe(SessionTimeline timeline, List<LocalAudio> media) =>
      PackRecipe(
        timeline.title,
        MixDraft()..noise = null,
        media,
        timeline.sources,
        {},
        timeline,
      );

  test(
    'compact ZIP preserves two ranges, a repeated block, cue and cap offline',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-compact-pack-');
      addTearDown(() => root.delete(recursive: true));
      final sender = ManagedLibrary(Directory('${root.path}/sending'));
      final receiver = ManagedLibrary(Directory('${root.path}/receiving'));
      final bed = await sender.importFile(
        File('$fixtures/demo.flac'),
        'Synthetic stereo bed.flac',
        MediaRole.signalBed,
      );
      final cue = await sender.importFile(
        File('$basic/test.wav'),
        'Synthetic cue.wav',
        MediaRole.narration,
      );
      final selected = block(bed, 5, 3);
      final assembly = SessionTimeline(
        title: 'Compact source windows',
        blocks: [
          selected,
          block(bed, 6, 3, voices: [SegmentVoice(cue.key, frames(1), .4)]),
          block(bed, 15, 3),
          selected,
        ],
        limitFrames: frames(11),
      );
      final media = [bed, cue];
      final reference = recipe(assembly, media);
      final cover = await CustomPresentation.fromTimeline(
        assembly,
        assembly.resolveDurations({for (final item in media) item.key: item}),
      ).makeCover();
      final normal = await SessionPack.export(
        File('${root.path}/regular.zip'),
        reference,
        sender,
        zip: true,
        artwork: cover,
      );
      final zip = File('${root.path}/compact.zip');
      final smaller = await SessionPack.export(
        zip,
        reference,
        sender,
        zip: true,
        preferCompact: true,
        artwork: cover,
      );
      expect(smaller.compact, isTrue);
      expect(smaller.fullBytes, normal.bytes);
      expect(await zip.length(), smaller.bytes);
      expect(smaller.bytes, lessThan(normal.bytes));
      final source = File(sender.pathOf(bed));
      expect(
        (await sha256.bind(source.openRead()).first).toString(),
        bed.sha256,
      );
      final demo = Platform.environment['OCF_COMPACT_DEMO'];
      if (demo != null) await zip.copy(demo);
      await sender.root.delete(recursive: true);

      final imported = await SessionPack.preview(zip, receiver, zip: true);
      expect(imported.included, 3);
      expect(imported.missing, isEmpty);
      expect(imported.artwork, cover);
      expect(imported.recipe.included, contains(cue.key));
      expect(imported.recipe.included, isNot(contains(bed.key)));
      final t = imported.recipe.timeline!;
      expect(t.limitFrames, frames(11));
      expect(t.blocks.map((b) => b.bedOffsetFrames), [0, frames(1), 0, 0]);
      expect(
        t.blocks.map((b) => b.bedWindowStart),
        [5, 5, 15, 5].map((v) => frames(v.toDouble())),
      );
      expect(t.blocks.every((b) => b.bedOriginalKey == bed.key), isTrue);
      expect(t.blocks[0].bedKey, t.blocks[1].bedKey);
      expect(t.blocks[0].bedKey, t.blocks[3].bedKey);
      expect(t.blocks[0].bedKey, isNot(t.blocks[2].bedKey));
      expect(
        t.blocks[1].voices.single.toJson(),
        assembly.blocks[1].voices.single.toJson(),
      );
      final manifest = imported.recipe.encode();
      expect(
        () => PackRecipe.decode({
          ...manifest,
          'requiredCapabilities': ['ocf.timeline.v1'],
        }),
        throwsFormatException,
      );
      await imported.install(receiver);
      final installed = await receiver.list();
      expect(
        t.resolveDurations({for (final item in installed) item.key: item}),
        List.filled(4, frames(3)),
      );
      final retry = File('${root.path}/retry.zip');
      await SessionPack.export(
        retry,
        recipe(t, installed),
        receiver,
        zip: true,
        artwork: imported.artwork,
        preferCompact: true,
      );
      final reopened = await SessionPack.preview(retry, receiver, zip: true);
      expect(reopened.recipe.timeline!.toJson(), t.toJson());
      await reopened.cancel();
      // Keep this receipt for the synthetic transfer, not a private asset.
      // ignore: avoid_print
      print('Compact transfer demo: ${normal.bytes} -> ${smaller.bytes} bytes');
    },
    skip: fixtures == null || basic == null,
  );

  test(
    'five minutes from a one-hour FLAC creates one smaller source window',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-compact-hour-');
      addTearDown(() => root.delete(recursive: true));
      final sender = ManagedLibrary(Directory('${root.path}/sending'));
      final bed = await sender.importFile(
        File('$fixtures/hour.flac'),
        'Synthetic one-hour FLAC.flac',
        MediaRole.signalBed,
      );
      expect(bed.seconds, 3600);
      final t = SessionTimeline(
        title: 'Five from one hour',
        blocks: [block(bed, 35 * 60, 5 * 60)],
      );
      final zip = File('${root.path}/clip.zip');
      final watch = Stopwatch()..start();
      final result = await SessionPack.export(
        zip,
        recipe(t, [bed]),
        sender,
        zip: true,
        preferCompact: true,
      );
      expect(result.compact, isTrue);
      expect(result.bytes, lessThan(result.fullBytes! ~/ 2));
      final receiver = ManagedLibrary(Directory('${root.path}/receiving'));
      final preview = await SessionPack.preview(zip, receiver, zip: true);
      expect(preview.missing, isEmpty);
      expect(preview.recipe.media.single.seconds, 300);
      expect(
        preview.recipe.timeline!.blocks.single.bedWindowStart,
        frames(35 * 60),
      );
      await preview.cancel();
      // ignore: avoid_print
      print(
        '1h FLAC, five-minute export: ${result.fullBytes} -> ${result.bytes} bytes; ${watch.elapsedMilliseconds}ms including verified import',
      );
    },
    skip:
        fixtures == null ||
        Platform.environment['OCF_TEST_LONG_COMPACT'] != '1',
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test(
    'compressed, non-native-rate and reached wraps keep original bytes',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-compact-fallback-',
      );
      addTearDown(() => root.delete(recursive: true));
      final lib = ManagedLibrary(Directory('${root.path}/library'));
      for (final (index, filename) in [
        'tiny.flac',
        'resampled.wav',
        'demo.flac',
      ].indexed) {
        final bed = await lib.importFile(
          File('$fixtures/$filename'),
          filename,
          MediaRole.signalBed,
        );
        final t = SessionTimeline(
          title: 'Fallback',
          blocks: [
            index == 2 ? block(bed, 18, 3, loop: true) : block(bed, 1, 2),
          ],
        );
        final zip = File('${root.path}/fallback-$index.zip');
        final result = await SessionPack.export(
          zip,
          recipe(t, [bed]),
          lib,
          zip: true,
          preferCompact: true,
        );
        expect(result.compact, isFalse);
        expect(result.bytes, result.fullBytes);
        final read = await SessionPack.preview(zip, lib, zip: true);
        expect(read.recipe.media.single.key, bed.key);
        await read.cancel();
      }
    },
    skip: fixtures == null,
  );
}
