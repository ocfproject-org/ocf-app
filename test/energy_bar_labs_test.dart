// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:ocf_preview/energy_bar_audio.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/stillwater_labs.dart';
import 'package:ocf_preview/visual_scene_cues.dart';
import 'package:ocf_preview/visual_energy_scene_settings.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/energy_bar_labs.dart';

void main() {
  test('Exact original caption/timing data and complete localized cues', () {
    final lesson = EnergyBarLesson();
    expect(
      jsonDecode(energyBarLessonJson),
      jsonDecode(
        File('docs/third-party/energy-bar/lesson.json').readAsStringSync(),
      ),
    );
    expect(
      jsonDecode(energyBarTranslationsJson),
      jsonDecode(
        File('docs/third-party/energy-bar/translations.json')
            .readAsStringSync(),
      ),
    );
    expect(lesson.duration, 80);
    expect(lesson.cues.length, 16);
    for (final lang in ['en', 'es', 'pt', 'fr']) {
      for (var i = 0; i < 16; i++) {
        expect(lesson.caption(i, lang, 0), isNotEmpty);
        expect(lesson.caption(i, lang, 1), isNotEmpty);
        expect(lesson.cueIndex(lesson.step(i)), i);
      }
    }
    for (final c in lesson.cues.where((c) => c['color'] != null)) {
      expect(
        lesson.color((c['start'] as num).toDouble() + 1).toARGB32(),
        int.parse('ff' + (c['color'] as String).substring(1), radix: 16),
      );
      expect(
        lesson.color((c['reset'] as num).toDouble()).toARGB32(),
        0xffd0edff,
      );
    }
    expect(lesson.cues.where((c) => c['color'] != null).map((c) => c['id']), [
      'orange',
      'yellow',
      'green',
      'blue',
      'red',
    ]);
  });

  const bed = LocalAudio(
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    'wav',
    'Synthetic bed',
    MediaRole.signalBed,
    3,
  );
  const narration = LocalAudio(
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
    'wav',
    'Synthetic voice',
    MediaRole.narration,
    2,
  );
  const other = LocalAudio(
    'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
    'wav',
    'Wrong role',
    MediaRole.ambience,
    3,
  );
  test('Role-aware audio choices, managed key persistence, separate gains, and plan duration', () async {
    final settings = EnergyBarAudioPreferences(
      bedKey: bed.key,
      narrationKey: narration.key,
      bedGain: .37,
      narrationGain: .91,
    );
    final root = await Directory.systemTemp.createTemp('energy-bar-settings-');
    addTearDown(() => root.delete(recursive: true));
    final store = EnergyBarAudioStore(root);
    expect((await store.load()).hasAudio, false);
    await store.save(settings);
    expect((await store.load()).toJson(), settings.toJson());
    final selected = resolveEnergyBarAudio(settings, [
      bed,
      narration,
      other,
    ], {});
    expect(selected.bed, bed);
    expect(selected.narration, narration);
    expect(
      () => resolveEnergyBarAudio(
        EnergyBarAudioPreferences(bedKey: other.key),
        [other],
        {},
      ),
      throwsFormatException,
    );
    expect(
      () => resolveEnergyBarAudio(settings, [bed, narration], {narration.key}),
      throwsFormatException,
    );
    expect(
      () => EnergyBarAudioPreferences.decode(
        jsonEncode({...settings.toJson(), 'bed': '/user/path.wav'}),
      ),
      throwsFormatException,
    );
    expect(
      () => EnergyBarAudioPreferences.decode(
        jsonEncode({...settings.toJson(), 'bedGain': 2}),
      ),
      throwsFormatException,
    );
    final plan = energyBarAudioBlock(
      settings: settings,
      duration: 80,
      bedPath: 'fixture-bed.wav',
      narrationPath: 'fixture-voice.wav',
    );
    expect(plan.frames, 80 * timelineRate);
    expect(plan.bedRepeat, true);
    expect(plan.bedGain, .37);
    expect(plan.voices.single.gain, .91);
    expect(plan.voices.single.startFrame, 0);
    expect(energyBarDuration(narration), 80);
    final lesson = EnergyBarLesson();
    lesson.retime(160);
    expect(lesson.cueIndex(52), 6);
    expect(lesson.color(53).toARGB32(), 0xffd0edff);
  });

  test('Previously downloaded pinned Focus bed with legacy ambience role is reusable, unrelated or stale audio is not', () async {
    final root = await Directory.systemTemp.createTemp(
      'visual-official-cache-',
    );
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    // Metadata/identity fixture, intentionally not a media decoder fixture.
    final bytes = [0x66, 0x4c, 0x61, 0x43, 1, 2, 3, 4];
    final hash = sha256.convert(bytes).toString();
    final official = OfficialFocusBed.decode(
      jsonEncode({
        'schema': 1,
        'beds': [
          {
            'level': 10,
            'tag': 'focus-beds-0.0.0',
            'bytes': bytes.length,
            'sha256': hash,
            'seconds': 3,
          },
        ],
      }),
    ).single;
    final cached = LocalAudio(
      hash,
      'flac',
      'Synthetic cached Focus bed',
      MediaRole.ambience,
      3,
    );
    final path = File(library.pathOf(cached));
    await path.parent.create(recursive: true);
    await path.writeAsBytes(bytes);
    await File('${path.path}.json').writeAsString(jsonEncode(cached.toJson()));
    final settings = EnergyBarAudioPreferences(bedKey: cached.key);
    final items = await library.list();
    expect(await findInstalledOfficialFocusBed(library, official), isNotNull);
    // The former Labs resolver rejected even this official-picker-approved row.
    expect(
      () => resolveEnergyBarAudio(settings, items, {}),
      throwsFormatException,
    );
    expect(
      resolveEnergyBarAudio(
        settings,
        items,
        {},
        officialBedKeys: {official.key},
      ).bed?.key,
      cached.key,
    );
    expect(
      (await resolveVisualAudioForPlayback(settings, library, items, {}, [
        official,
      ])).bed?.key,
      cached.key,
    );
    expect(
      () => resolveEnergyBarAudio(
        settings,
        items,
        {cached.key},
        officialBedKeys: {official.key},
      ),
      throwsFormatException,
    );
    expect(
      () => resolveEnergyBarAudio(
        EnergyBarAudioPreferences(bedKey: other.key),
        [other],
        {},
        officialBedKeys: {official.key},
      ),
      throwsFormatException,
    );
    // Same length but changed bytes must be rejected for the legacy role.
    await path.writeAsBytes([0, ...bytes.skip(1)]);
    await expectLater(
      resolveVisualAudioForPlayback(settings, library, items, {}, [official]),
      throwsFormatException,
    );
    await path.writeAsBytes([1]);
    await expectLater(
      resolveVisualAudioForPlayback(settings, library, items, {}, [official]),
      throwsFormatException,
    );
    await path.writeAsBytes([]);
    await expectLater(
      resolveVisualAudioForPlayback(settings, library, items, {}, [official]),
      throwsFormatException,
    );
    await path.delete();
    await expectLater(
      resolveVisualAudioForPlayback(
        settings,
        library,
        await library.list(),
        {},
        [official],
      ),
      throwsFormatException,
    );
    // Signal-bed sources in an imported session pack used to work even when
    // the same immutable source was a pinned official asset. Do not narrow
    // that admission while adding the legacy ambience exception.
    final packPath = File(
      '${root.path}/session-packs/${'d' * 64}/media/${cached.key}',
    );
    await packPath.parent.create(recursive: true);
    await packPath.writeAsBytes(bytes);
    final packedSignal = LocalAudio(
      hash,
      'flac',
      'Packed signal',
      MediaRole.signalBed,
      3,
    );
    await File('${packPath.path}.json')
        .writeAsString(jsonEncode(packedSignal.toJson()));
    final packedItems = await library.list();
    expect(library.isStandalone(packedItems.single), false);
    expect(
      (await resolveVisualAudioForPlayback(settings, library, packedItems, {}, [
        official,
      ])).bed?.managedPath,
      packPath.path,
    );
    final packedAmbience = cached.atPath(packPath.path);
    await expectLater(
      resolveVisualAudioForPlayback(
        settings,
        library,
        [packedAmbience],
        {},
        [official],
      ),
      throwsFormatException,
    );
  });

  test('Duplicate file choices retain original role and reject mismatched or scripted sources', () {
    expect(isVisualAudioChoice(bed, MediaRole.signalBed, {}, {}), true);
    expect(isVisualAudioChoice(narration, MediaRole.narration, {}, {}), true);
    expect(isVisualAudioChoice(narration, MediaRole.signalBed, {}, {}), false);
    expect(isVisualAudioChoice(bed, MediaRole.narration, {}, {}), false);
    expect(isVisualAudioChoice(other, MediaRole.signalBed, {}, {}), false);
    expect(
      isVisualAudioChoice(other, MediaRole.signalBed, {}, {other.key}),
      true,
    );
    expect(
      isVisualAudioChoice(other, MediaRole.signalBed, {other.key}, {other.key}),
      false,
    );
  });

  test('Stillwater general settings share role-aware plan and isolate preferences; guide never wraps', () async {
    final root = await Directory.systemTemp.createTemp(
      'stillwater-independent-audio-',
    );
    addTearDown(() => root.delete(recursive: true));
    final appearance = LocalStillwaterAppearance(root);
    const prior = StillwaterAppearance(
      pose: 'standing',
      field: 'sphere',
      tint: 'gold',
    );
    await appearance.save(prior);
    final lessonStore = EnergyBarAudioStore(root);
    final generalStore = EnergyBarAudioStore(
      root,
      scene: VisualAudioScene.stillwater,
    );
    final general = EnergyBarAudioPreferences(
      bedKey: bed.key,
      narrationKey: narration.key,
      bedGain: .4,
      narrationGain: .72,
      durationSeconds: 60,
    );
    await generalStore.save(general);
    expect((await lessonStore.load()).hasAudio, false);
    expect((await generalStore.load()).toJson(), general.toJson());
    expect((await appearance.load()).toJson(), prior.toJson());
    expect(stillwaterAudioDuration(general, narration), 60);
    final plan = energyBarAudioBlock(
      settings: general,
      duration: 60,
      bedPath: 'fixture-bed.wav',
      narrationPath: 'fixture-voice.wav',
      scene: VisualAudioScene.stillwater,
    );
    expect(plan.frames, 60 * timelineRate);
    expect(plan.bedRepeat, true);
    expect(plan.bedGain, .4);
    expect(plan.voices.single.gain, .72);
    expect(stillwaterGuidePosition(7.25, 26000), 7250);
    expect(stillwaterGuidePosition(32.25, 26000), 26000);
    expect(stillwaterGuidePosition(13, 26000), 13000);
    final playback = VisualCuePlayback(
      VisualCueTrack.decode(stillwaterSampleCueScript),
    );
    applyStillwaterAudioPosition(playback, 39.2, playing: false);
    expect(playback.positionMs, 26000);
    expect(playback.frame!.pose, HumanoidPose.supine);
    expect(playback.playing, false);
    applyStillwaterAudioPosition(playback, 6.5, playing: false);
    expect(playback.positionMs, 6500);
    expect(playback.frame!.field, CueField.sphere);
    expect(playback.playing, false);
    applyStillwaterAudioPosition(playback, 7.3, playing: true);
    expect(playback.positionMs, 7300);
    expect(playback.playing, true);
  });

  test('Optional audio combinations retain only selected sources and repeat only a real bed', () {
    for (final scene in VisualAudioScene.values) {
      for (final includeBed in [false, true]) {
        for (final includeNarration in [false, true]) {
          final settings = EnergyBarAudioPreferences(
            bedKey: includeBed ? bed.key : null,
            narrationKey: includeNarration ? narration.key : null,
            bedGain: .37,
            narrationGain: .91,
          );
          final plan = energyBarAudioBlock(
            settings: settings,
            duration: 80,
            bedPath: includeBed ? 'fixture-bed.wav' : null,
            narrationPath: includeNarration ? 'fixture-voice.wav' : null,
            scene: scene,
          );
          expect(settings.hasAudio, includeBed || includeNarration);
          expect(plan.bed != null, includeBed);
          expect(plan.bedRepeat, includeBed);
          expect(plan.voices.length, includeNarration ? 1 : 0);
          expect(plan.frames, 80 * timelineRate);
          expect(plan.bedGain, .37);
          if (includeNarration) {
            expect(plan.voices.single.gain, .91);
            expect(plan.voices.single.startFrame, 0);
          }
        }
      }
    }
  });

  test(
    'Paced-null native timeline starts every optional audio combination in both visual scenes',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'visual-optional-audio-',
      );
      addTearDown(() => root.delete(recursive: true));
      final bedPath = await _testWav(root, 'bed', 3);
      final voicePath = await _testWav(root, 'voice', 2);
      for (final scene in VisualAudioScene.values) {
        for (final (includeBed, includeNarration) in [
          (false, true),
          (true, false),
          (true, true),
        ]) {
          final engine = NativeEngine(independent: true);
          try {
            final settings = EnergyBarAudioPreferences(
              bedKey: includeBed ? bed.key : null,
              narrationKey: includeNarration ? narration.key : null,
            );
            final plan = energyBarAudioBlock(
              settings: settings,
              duration: 80,
              bedPath: includeBed ? bedPath : null,
              narrationPath: includeNarration ? voicePath : null,
              scene: scene,
            );
            engine.playTimeline([plan], 0, 0);
            await _wait(() => engine.timelineElapsed > .2);
            expect(engine.state, PlaybackState.playing);
            expect(engine.playbackDuration, closeTo(80, .01));
            engine.stop();
          } finally {
            engine.dispose();
          }
        }
      }
    },
    skip: Platform.environment['OCF_EBT_PACED_NULL'] != '1',
    timeout: const Timeout(Duration(seconds: 30)),
  );

  test(
    'Paced-null native timeline stays absolute beyond looping bed and short narration; pause/seek/resume',
    () async {
      final root = await Directory.systemTemp.createTemp('energy-bar-native-');
      addTearDown(() => root.delete(recursive: true));
      final bedPath = await _testWav(root, 'bed', 3);
      final voicePath = await _testWav(root, 'voice', 2);
      final engine = NativeEngine(independent: true);
      addTearDown(engine.dispose);
      final settings = EnergyBarAudioPreferences(
        bedKey: bed.key,
        narrationKey: narration.key,
        bedGain: .37,
        narrationGain: .91,
      );
      final plan = energyBarAudioBlock(
        settings: settings,
        duration: 80,
        bedPath: bedPath,
        narrationPath: voicePath,
      );
      engine.playTimeline([plan], 0, 0);
      await _wait(() => engine.timelineElapsed >= 6.25);
      expect(engine.state, PlaybackState.playing);
      expect(engine.playbackDuration, closeTo(80, .01));
      expect(engine.timelineElapsed, greaterThan(6));
      engine.pause();
      final paused = engine.timelineElapsed;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(engine.timelineElapsed, closeTo(paused, .05));
      engine.seekTo(31.8);
      await _wait(() => (engine.timelineElapsed - 31.8).abs() < .05);
      engine.seekTo(26.8);
      await _wait(() => (engine.timelineElapsed - 26.8).abs() < .05);
      final lesson = EnergyBarLesson();
      expect(
        lesson.caption(lesson.cueIndex(engine.timelineElapsed), 'en', 0),
        'Orange',
      );
      expect(lesson.color(engine.timelineElapsed).toARGB32(), 0xffd0edff);
      expect(engine.state, PlaybackState.paused);
      engine.resume();
      await _wait(() => engine.timelineElapsed > 27.1);
      expect(engine.state, PlaybackState.playing);
      expect(engine.timelineElapsed, lessThan(28));
      engine.stop();
    },
    skip: Platform.environment['OCF_EBT_PACED_NULL'] != '1',
    timeout: const Timeout(Duration(seconds: 30)),
  );
}

Future<void> _wait(bool Function() condition) async {
  final clock = Stopwatch()..start();
  while (!condition()) {
    if (clock.elapsed > const Duration(seconds: 12))
      throw StateError('Native timeline timeout');
    await Future<void>.delayed(const Duration(milliseconds: 35));
  }
}

Future<String> _testWav(Directory root, String name, int seconds) async {
  // Locally generated non-musical test signal, no actual user audio.
  final bytes = ByteData(44 + seconds * 48000 * 4);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) bytes.setUint8(at + i, s.codeUnitAt(i));
  }

  void u32(int at, int x) => bytes.setUint32(at, x, Endian.little);
  void u16(int at, int x) => bytes.setUint16(at, x, Endian.little);
  ascii(0, 'RIFF');
  u32(4, bytes.lengthInBytes - 8);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  u32(16, 16);
  u16(20, 1);
  u16(22, 2);
  u32(24, 48000);
  u32(28, 192000);
  u16(32, 4);
  u16(34, 16);
  ascii(36, 'data');
  u32(40, bytes.lengthInBytes - 44);
  for (var i = 44; i < bytes.lengthInBytes; i += 4) {
    final x = (i ~/ 4) % 200 < 100 ? 100 : -100;
    bytes.setInt16(i, x, Endian.little);
    bytes.setInt16(i + 2, x, Endian.little);
  }
  final f = await File('${root.path}/$name.wav')
      .writeAsBytes(bytes.buffer.asUint8List());
  return f.path;
}
