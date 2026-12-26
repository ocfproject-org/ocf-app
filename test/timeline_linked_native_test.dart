// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/timeline_page.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';
import 'package:ocf_preview/timeline_reusable_blocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'managed stereo custom background is looped, portable, backed up and fail-closed',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-custom-background-native-',
      );
      addTearDown(() => root.delete(recursive: true));
      final source = ManagedLibrary(
        await Directory('${root.path}/source').create(),
      );
      final receiving = ManagedLibrary(
        await Directory('${root.path}/receiving').create(),
      );
      final restored = ManagedLibrary(
        await Directory('${root.path}/restored').create(),
      );
      final work = await Directory('${root.path}/work').create();
      // Deliberately distinct non-musical stereo DC fixture with a short period.
      const frames = timelineRate ~/ 2;
      final pcm = ByteData(44 + 4 * frames);
      void tag(int at, String value) {
        for (final (i, code) in value.codeUnits.indexed)
          pcm.setUint8(at + i, code);
      }

      tag(0, 'RIFF');
      pcm.setUint32(4, 36 + frames * 4, Endian.little);
      tag(8, 'WAVE');
      tag(12, 'fmt ');
      pcm.setUint32(16, 16, Endian.little);
      pcm.setUint16(20, 1, Endian.little);
      pcm.setUint16(22, 2, Endian.little);
      pcm.setUint32(24, timelineRate, Endian.little);
      pcm.setUint32(28, timelineRate * 4, Endian.little);
      pcm.setUint16(32, 4, Endian.little);
      pcm.setUint16(34, 16, Endian.little);
      tag(36, 'data');
      pcm.setUint32(40, frames * 4, Endian.little);
      for (var i = 0; i < frames; ++i) {
        pcm.setInt16(44 + i * 4, 4000, Endian.little);
        pcm.setInt16(46 + i * 4, -8000, Endian.little);
      }
      final wav = await File('${root.path}/synthetic.wav')
          .writeAsBytes(pcm.buffer.asUint8List());
      final audio = await source.importFile(
        wav,
        'Synthetic stereo.wav',
        MediaRole.ambience,
      );
      await wav.delete();
      expect(
        await File(source.pathOf(audio)).readAsBytes(),
        pcm.buffer.asUint8List(),
      );
      final hold = SessionSegment(
        title: 'Hold',
        voices: [],
        fixedFrames: timelineRate,
      );
      final custom = SessionTimeline(
        title: 'Synthetic',
        blocks: [hold, hold],
        backgroundAudioKey: audio.key,
      );
      final linked = SessionTimeline.fromArrangement(
        ReusableTimeline.fromLegacy(custom),
      );
      await TimelineStore(source.root).write(linked, []);
      final opened = (await TimelineStore(source.root).read()).timeline;
      final plan = await buildNativeTimelinePlan(
        opened,
        source,
        await source.list(),
      );
      expect(plan.ambiencePath, source.pathOf(audio));
      final engine = NativeEngine(independent: true);
      addTearDown(engine.dispose);
      engine.playTimeline(
        plan.blocks,
        0,
        0,
        sweeps: plan.sweeps,
        wakingWindows: plan.waking,
        bedTransitionFrames: plan.bedTransitionFrames,
        mixFlags: plan.mixFlags,
        ambiencePath: plan.ambiencePath,
        endFadeFrames: plan.endFadeFrames,
        joins: plan.joins,
      );
      for (var i = 0; i < 100 && engine.timelineElapsed <= 0; ++i) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(engine.timelineElapsed, greaterThan(0));
      for (var i = 0; i < 350 && engine.state == PlaybackState.playing; ++i) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(engine.takeWholeTimelineReceipt(), isTrue);
      final out = File('${root.path}/render.flac');
      final cover = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
      );
      expect(
        await NativeFlacExport().render(
          blocks: plan.blocks,
          sweeps: plan.sweeps,
          waking: null,
          wakingWindows: plan.waking,
          stop: plan.stop,
          fade: plan.fade,
          bedTransitionFrames: plan.bedTransitionFrames,
          mixFlags: plan.mixFlags,
          ambiencePath: plan.ambiencePath,
          endFadeFrames: plan.endFadeFrames,
          joins: plan.joins,
          path: out.path,
          title: 'Synthetic',
          cover: cover,
          onProgress: (_, _) {},
        ),
        isTrue,
      );
      final raw = File('${root.path}/render.pcm');
      final decode = await Process.run('flac', [
        '-d',
        '-f',
        '--force-raw-format',
        '--endian=little',
        '--sign=signed',
        '-o',
        raw.path,
        out.path,
      ]);
      expect(decode.exitCode, 0, reason: decode.stderr.toString());
      final rendered = ByteData.sublistView(await raw.readAsBytes());
      expect(rendered.lengthInBytes, 2 * timelineRate * 6);
      int sample24(int offset) =>
          rendered.getUint8(offset) |
          (rendered.getUint8(offset + 1) << 8) |
          (rendered.getInt8(offset + 2) << 16);
      for (final frame in [
        timelineRate ~/ 4,
        timelineRate * 3 ~/ 4,
        timelineRate * 5 ~/ 4,
        timelineRate * 7 ~/ 4,
      ]) {
        expect(sample24(frame * 6), greaterThan(0));
        expect(sample24(frame * 6 + 3), lessThan(0));
      }
      final archive = File('${root.path}/session.zip');
      final recipe = PackRecipe(
        opened.title,
        MixDraft()..noise = null,
        [audio],
        {audio.key},
        {},
        opened,
      );
      await SessionPack.export(
        archive,
        recipe,
        source,
        zip: true,
        preferCompact: true,
      );
      final preview = await SessionPack.preview(archive, receiving, zip: true);
      try {
        await preview.install(receiving);
        expect(preview.recipe.timeline!.toJson(), opened.toJson());
        final imported = (await receiving.list()).single;
        expect(imported.key, audio.key);
        expect(
          await File(receiving.pathOf(imported)).readAsBytes(),
          pcm.buffer.asUint8List(),
        );
      } finally {
        await preview.cancel();
      }
      // The same source used as several short block beds must never be
      // compacted/truncated because the continuous background needs its entirety.
      final short = SessionSegment(
        title: 'Short bed',
        bedKey: audio.key,
        voices: [],
        fixedFrames: timelineRate ~/ 8,
      );
      final repeated = SessionTimeline(
        title: 'Repeated bed and background',
        blocks: [short, short, short],
        backgroundAudioKey: audio.key,
      );
      final compactArchive = File('${root.path}/compact.zip');
      final packaged = await SessionPack.export(
        compactArchive,
        PackRecipe(
          repeated.title,
          MixDraft()..noise = null,
          [audio],
          {audio.key},
          {},
          repeated,
        ),
        source,
        zip: true,
        preferCompact: true,
      );
      expect(packaged.compact, isFalse);
      final compactPreview = await SessionPack.preview(
        compactArchive,
        receiving,
        zip: true,
      );
      try {
        expect(compactPreview.recipe.timeline!.toJson(), repeated.toJson());
        expect(compactPreview.recipe.media.single.key, audio.key);
        expect(compactPreview.recipe.media.single.seconds, audio.seconds);
        await compactPreview.install(receiving);
      } finally {
        await compactPreview.cancel();
      }
      final backup = await prepareNativeBackup(
        source: source.root,
        workParent: work,
      );
      try {
        final restore = await prepareNativeRestore(
          archive: backup.file,
          target: restored.root,
          workParent: work,
        );
        try {
          await restore.apply();
        } finally {
          await restore.dispose();
        }
        expect(
          (await TimelineStore(restored.root).read()).timeline.toJson(),
          opened.toJson(),
        );
        final restoredAudio = (await restored.list()).single;
        expect(restoredAudio.key, audio.key);
        expect(
          await File(restored.pathOf(restoredAudio)).readAsBytes(),
          pcm.buffer.asUint8List(),
        );
      } finally {
        await backup.dispose();
      }
      await File(source.pathOf(audio)).delete();
      await expectLater(
        buildNativeTimelinePlan(opened, source, await source.list()),
        throwsFormatException,
      );
    },
    skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1'
        ? 'Paced-null engine required.'
        : false,
  );

  testWidgets(
    'actual Linux timeline route imports background, bed and voice at host chooser boundary',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocf-timeline-host-picker-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(680, 1800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final library = ManagedLibrary(Directory('${root.path}/library'));
      final paths = <String>[];
      await tester.runAsync(() async {
        for (final (i, title) in [
          'Custom background',
          'Custom bed',
          'Custom narration',
        ].indexed) {
          const frames = timelineRate;
          final data = ByteData(44 + (4 * frames));
          void tag(int at, String value) {
            for (final (n, code) in value.codeUnits.indexed)
              data.setUint8(at + n, code);
          }

          tag(0, 'RIFF');
          data.setUint32(4, 36 + frames * 4, Endian.little);
          tag(8, 'WAVE');
          tag(12, 'fmt ');
          data.setUint32(16, 16, Endian.little);
          data.setUint16(20, 1, Endian.little);
          data.setUint16(22, 2, Endian.little);
          data.setUint32(24, timelineRate, Endian.little);
          data.setUint32(28, timelineRate * 4, Endian.little);
          data.setUint16(32, 4, Endian.little);
          data.setUint16(34, 16, Endian.little);
          tag(36, 'data');
          data.setUint32(40, frames * 4, Endian.little);
          for (var n = 0; n < frames; n++) {
            data.setInt16(44 + n * 4, 1000 + i * 100, Endian.little);
            data.setInt16(46 + n * 4, -2000, Endian.little);
          }
          final file = await File('${root.path}/$title.wav')
              .writeAsBytes(data.buffer.asUint8List());
          paths.add(file.path);
        }
        await File('${root.path}/invalid.wav')
            .writeAsString('invalid synthetic audio');
        await library.root.create(recursive: true);
        await TimelineStore(library.root).write(
          SessionTimeline(
            title: 'Host chooser',
            blocks: [
              SessionSegment(
                title: 'Hold',
                voices: [],
                fixedFrames: 2 * timelineRate,
              ),
            ],
          ),
          [],
        );
      });
      const channel =
          'dev.flutter.pigeon.file_selector_linux.FileSelectorApi.showFileChooser';
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final results = [
        [paths[0]],
        <String>[],
        ['${root.path}/invalid.wav'],
        [paths[1]],
        [paths[2]],
      ];
      var picks = 0;
      messenger.setMockMessageHandler(channel, (message) async {
        expect(message, isNotNull);
        return const StandardMessageCodec().encodeMessage([results[picks++]]);
      });
      addTearDown(() => messenger.setMockMessageHandler(channel, null));
      Future<void> waitFor(Finder finder) async {
        for (var i = 0; i < 160 && finder.evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(finder, findsWidgets, reason: 'host picker calls: $picks');
      }

      await tester.pumpWidget(
        MaterialApp(
          home: TimelinePage(
            library: library,
            media: [],
            loadFocusBeds: () async => [],
          ),
        ),
      );
      final ready = find.ancestor(
        of: find.text('New building block'),
        matching: find.byWidgetPredicate(
          (w) => w is OutlinedButton && w.onPressed != null,
        ),
      );
      await waitFor(ready);
      final optional = find.text('Optional timeline sounds');
      await waitFor(optional);
      await tester.ensureVisible(optional);
      await tester.tap(optional);
      await tester.pumpAndSettle();
      final global = find.byKey(const ValueKey('timeline-background'));
      final file = find.descendant(
        of: global,
        matching: find.text('Choose file'),
      );
      await tester.ensureVisible(file);
      await tester.tap(file.hitTestable());
      await waitFor(find.text('Custom background.wav'));
      await tester.tap(file.hitTestable());
      await tester.pumpAndSettle();
      expect(find.text('Custom background.wav'), findsOneWidget);
      await tester.tap(file.hitTestable());
      await waitFor(
        find.descendant(
          of: global,
          matching: find.text(
            'This audio is corrupt or uses a codec not supported on this device. Try WAV, FLAC or MP3.',
          ),
        ),
      );
      expect(find.text('Custom background.wav'), findsOneWidget);
      final create = find.text('New building block');
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'New sourced block');
      final bedFile = find.text('Choose file').first;
      await tester.tap(bedFile.hitTestable());
      await waitFor(find.text('Custom bed.wav'));
      final addVoice = find.text('Add voice clip');
      await waitFor(addVoice);
      await tester.ensureVisible(addVoice);
      await tester.tap(addVoice);
      await tester.pumpAndSettle();
      final voiceFile = find.text('Choose file').last;
      await tester.ensureVisible(voiceFile);
      await tester.tap(voiceFile.hitTestable());
      await waitFor(find.text('Custom narration.wav'));
      final keep = find.text('Keep block and add to play order');
      await tester.ensureVisible(keep);
      await tester.tap(keep);
      await tester.pumpAndSettle();
      final save = find.text('Save timeline');
      await tester.ensureVisible(save);
      await tester.runAsync(() => tester.tap(save));
      await waitFor(
        find.text('Timeline and reusable blocks saved on this device.'),
      );
      await tester.runAsync(() async {
        final media = await library.list();
        final saved = (await TimelineStore(library.root).read()).timeline;
        expect(media.length, 3);
        final byRole = {for (final a in media) a.role: a.key};
        expect(saved.backgroundAudioKey, byRole[MediaRole.ambience]);
        expect(saved.blocks.last.bedKey, byRole[MediaRole.signalBed]);
        expect(
          saved.blocks.last.voices.single.audioKey,
          byRole[MediaRole.narration],
        );
        expect(picks, 5);
        // Provider originals can disappear after import; all three references
        // remain managed, independently playable, and self-contained in ZIP.
        for (final path in paths) {
          await File(path).delete();
        }
        final archive = File('${root.path}/all-roles.zip');
        await SessionPack.export(
          archive,
          PackRecipe(
            saved.title,
            MixDraft()..noise = null,
            media,
            saved.sources,
            {},
            saved,
          ),
          library,
          zip: true,
        );
        final fresh = ManagedLibrary(Directory('${root.path}/fresh'));
        final preview = await SessionPack.preview(archive, fresh, zip: true);
        try {
          await preview.install(fresh);
          expect(preview.recipe.timeline!.toJson(), saved.toJson());
          expect((await fresh.list()).map((a) => a.key).toSet(), saved.sources);
          expect(saved.blocks.first.bedKey, isNull);
          expect(saved.blocks.first.voices, isEmpty);
        } finally {
          await preview.cancel();
        }
      });
      expect(tester.takeException(), isNull);
    },
    skip:
        !Platform.isLinux || Platform.environment['OCF_FADE_PACED_NULL'] != '1',
  );

  for (final background in [
    TimelineBackground.pink,
    TimelineBackground.sweepingPink,
    TimelineBackground.rainFieldV1,
    TimelineBackground.oceanFieldV1,
    TimelineBackground.seaFieldV1,
  ]) {
    test(
      'linked native plan dispatches v8 with ${background.name}, fade, playback and FLAC export',
      () async {
        final root = await Directory.systemTemp.createTemp(
          'ocf-linked-native-',
        );
        addTearDown(() => root.delete(recursive: true));
        final hold = SessionSegment(
          title: 'Silent hold',
          bedKey: null,
          voices: [],
          fixedFrames: 2 * timelineRate,
        );
        final arrangement = ReusableTimeline(
          settings: SessionTimeline(
            title: 'Synthetic',
            blocks: [],
            background: background,
            transitionCue: TimelineTransitionCue.gong,
            endFadeFrames: timelineRate,
          ),
          definitions: [ReusableBlockDefinition.fromSegment('hold', hold)],
          placements: [
            for (final id in ['first', 'middle', 'last'])
              TimelinePlacement(
                id: id,
                definitionId: 'hold',
                fixedFrames: 2 * timelineRate,
              ),
          ],
          joins: [
            TimelinePlacementJoin(
              fromId: 'first',
              toId: 'middle',
              cue: PlacementCue.chime,
              fade: PlacementFade.duration,
              fadeFrames: 2 * timelineRate,
            ),
            TimelinePlacementJoin(
              fromId: 'middle',
              toId: 'last',
              cue: PlacementCue.none,
              fade: PlacementFade.auto,
            ),
          ],
        );
        final timeline = arrangement.compile({});
        await TimelineStore(root).write(timeline, []);
        final reopened = (await TimelineStore(root).read()).timeline;
        expect(reopened.background, background);
        expect(reopened.endFadeFrames, timelineRate);
        final plan = await buildNativeTimelinePlan(
          reopened,
          ManagedLibrary(root),
          [],
        );
        expect(plan.joins, [
          (bedTransitionFrames: 2 * timelineRate, cue: 1),
          (bedTransitionFrames: 0, cue: 0),
        ]);
        final engine = NativeEngine(independent: true);
        addTearDown(engine.dispose);
        engine.playTimeline(
          plan.blocks,
          plan.stop / timelineRate,
          plan.fade / timelineRate,
          sweeps: plan.sweeps,
          wakingWindows: plan.waking,
          bedTransitionFrames: plan.bedTransitionFrames,
          mixFlags: plan.mixFlags,
          ambiencePath: plan.ambiencePath,
          endFadeFrames: plan.endFadeFrames,
          joins: plan.joins,
        );
        for (var i = 0; i < 100 && engine.timelineElapsed <= 0; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(engine.timelineElapsed, greaterThan(0));
        engine.pause();
        final paused = engine.timelineElapsed;
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(engine.timelineElapsed, paused);
        engine.resume();
        for (var i = 0; i < 900 && engine.state == PlaybackState.playing; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(engine.takeWholeTimelineReceipt(), isTrue);
        expect(engine.takeWholeTimelineReceipt(), isFalse);
        final cover = base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
        );
        Future<List<int>> render(
          String name,
          List<NativeTimelineJoin> joins,
        ) async {
          final file = File('${root.path}/$name.flac');
          final marks = <(int, int)>[];
          expect(
            await NativeFlacExport().render(
              blocks: plan.blocks,
              sweeps: plan.sweeps,
              waking: null,
              wakingWindows: plan.waking,
              stop: plan.stop,
              fade: plan.fade,
              bedTransitionFrames: plan.bedTransitionFrames,
              mixFlags: plan.mixFlags,
              ambiencePath: plan.ambiencePath,
              endFadeFrames: plan.endFadeFrames,
              joins: joins,
              path: file.path,
              title: 'Synthetic',
              cover: cover,
              onProgress: (done, total) => marks.add((done, total)),
            ),
            isTrue,
          );
          expect(marks.last, (6 * timelineRate, 6 * timelineRate));
          return file.readAsBytes();
        }

        final mixed = await render('mixed', plan.joins);
        final old = await render('legacy', []);
        expect(ascii.decode(mixed.take(4).toList()), 'fLaC');
        expect(mixed, isNot(old));
      },
      skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1'
          ? 'Paced-null engine required.'
          : false,
    );
  }
}
