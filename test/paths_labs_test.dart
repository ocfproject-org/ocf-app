// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/paths_model.dart';
import 'package:ocf_preview/paths_copy.dart';
import 'package:ocf_preview/paths_labs.dart';
import 'package:ocf_preview/paths_foreground.dart';
import 'package:ocf_preview/paths_recording_cues.dart';
import 'package:ocf_preview/paths_surface.dart';
import 'package:ocf_preview/energy_bar_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'dedicated bounded Paths SAF channel transfers only the map string',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final initial = PathsMap(last: 'prep', duration: 1800).assign(
        'part.preparation',
        const PathsRecipe(scene: PathsScene.falls, light: 'rainbow'),
      );
      String? exported;
      messenger.setMockMethodCallHandler(PathsMapFiles.channel, (call) async {
        if (call.method == 'import') return initial.encode();
        if (call.method == 'export') {
          exported = call.arguments as String;
          return true;
        }
        throw PlatformException(code: 'unexpected');
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(PathsMapFiles.channel, null),
      );
      expect((await const PathsMapFiles().pick())!.encode(), initial.encode());
      expect(await const PathsMapFiles().export(initial), isTrue);
      expect(exported, initial.encode());
    },
  );

  test(
    'transient inactive keeps Paths view and audio; real background pauses',
    () {
      expect(pathsGenuineBackground(AppLifecycleState.inactive), isFalse);
      expect(pathsGenuineBackground(AppLifecycleState.resumed), isFalse);
      for (final state in [
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.detached,
      ]) {
        expect(pathsGenuineBackground(state), isTrue);
      }
    },
  );

  test('authored eight scenes; six prep slots default to shared surf; Focus mappings have no audio', () {
    expect(PathsScene.values.length, 8);
    expect(pathsPrepSlots.length, 6);
    expect(pathsFocusSlots.length, 49);
    expect(pathsColorHex.length, 11);
    final defaults = PathsMap();
    for (final slot in pathsPrepSlots) {
      expect(defaults.view(slot).scene, PathsScene.surf);
      expect(defaults.foregroundChoice(slot), 'off');
    }
    expect(defaults.view('focus.20').scene, PathsScene.falls);
    expect(defaults.view('focus.20').light, 'follow');
    expect(defaults.kitJson().containsKey('audio'), isFalse);
  });
  test(
    'per-slot map, Off, pin and restoration preserve individual choices',
    () {
      var map = PathsMap().assign(
        'part.preparation',
        const PathsRecipe(scene: PathsScene.cave),
      );
      map = map.assign('focus.21', const PathsRecipe(scene: PathsScene.aurora));
      map = map.changed(
        prepPin: const PathsRecipe(
          scene: PathsScene.beach,
          speed: 0,
          flow: 1.25,
        ),
      );
      for (final slot in pathsPrepSlots) {
        expect(map.view(slot).scene, PathsScene.beach);
        expect(map.view(slot).speed, 0);
      }
      map = map.changed(clearPrep: true);
      expect(map.view('part.preparation').scene, PathsScene.cave);
      map = map.setOff('part.preparation');
      expect(map.off('part.preparation'), isTrue);
      map = map.resetSlot('part.preparation');
      expect(map.off('part.preparation'), isFalse);
      expect(map.view('part.preparation').scene, PathsScene.surf);
      map = map.changed(
        focusPin: const PathsRecipe(scene: PathsScene.passage, light: 'follow'),
      );
      expect(map.view('focus.21').scene, PathsScene.passage);
      map = map.changed(clearFocus: true);
      expect(map.view('focus.21').scene, PathsScene.aurora);
      map = map.setForeground('focus.21', 'saved');
      expect(
        map.forForeground('focus.21')!.view('focus.21').scene,
        PathsScene.aurora,
      );
      map = map.setForeground('focus.21', 'forest');
      expect(
        map.forForeground('focus.21')!.view('focus.21').scene,
        PathsScene.forest,
      );
      expect(map.view('focus.21').scene, PathsScene.aurora);
      expect(
        PathsMap.decode(map.encode()).foregroundChoice('focus.21'),
        'forest',
      );
    },
  );
  test(
    'strict closed versioned schema; original raw map imported without extras',
    () {
      final map = PathsMap().assign(
        'focus.21',
        const PathsRecipe(
          scene: PathsScene.cave,
          speed: 0,
          flow: .75,
          light: 'custom',
          hex: '#aabbcc',
        ),
      );
      expect(
        PathsMap.decode(jsonEncode(map.kitJson())).view('focus.21').hex,
        '#aabbcc',
      );
      final raw = Map<String, Object?>.from(map.kitJson());
      for (final bad in [
        {...raw, 'network': 'https://example.invalid'},
        {...raw, 'duration': 0},
        {
          ...raw,
          'views': {'focus.99': map.view('focus.21').toJson()},
        },
        {
          ...raw,
          'views': {
            'free': {...map.view('focus.21').toJson(), 'speed': 5},
          },
        },
        {
          ...raw,
          'views': {
            'free': {
              ...map.view('focus.21').toJson(),
              'id': 'forest',
              'light': 'rainbow',
            },
          },
        },
        {
          ...raw,
          'views': {
            'free': {
              ...map.view('focus.21').toJson(),
              'hex': 'url(https://bad.invalid)',
            },
          },
        },
      ]) {
        expect(() => PathsMap.decode(jsonEncode(bad)), throwsFormatException);
      }
      expect(() => PathsMap.decode('x' * 65537), throwsFormatException);
    },
  );
  test('long duration, pin continuity across loop, exact nonloop endpoint and seek', () {
    final map = PathsMap(
      last: 'prep',
      duration: 1800,
      prepPin: const PathsRecipe(scene: PathsScene.beach),
    );
    final c = PathsClock(map);
    c.play();
    c.advance(1800 + 12);
    expect(c.cumulative, 1812);
    expect(c.position, 12);
    expect(c.slot(), 'part.body-comfort');
    c.seek(900);
    expect(c.slot(), 'part.relaxation');
    c.change(map.changed(last: 'journey', loop: false));
    c.seek(1799);
    c.play();
    c.advance(2);
    expect(c.running, isFalse);
    expect(c.position, 1800);
    expect(c.slot(), 'focus.21');
    c.pause();
    c.advance(300);
    expect(c.position, 1800);
    c.play();
    expect(c.position, 0);
    expect(c.slot(), 'focus.15');
  });
  test(
    'private map persists exact choices and does not replace audio settings',
    () async {
      final dir = await Directory.systemTemp.createTemp('paths-model-test-');
      addTearDown(() => dir.delete(recursive: true));
      final store = PathsMapStore(dir);
      final map = PathsMap(duration: 1800)
          .assign(
            'part.energy-ball',
            const PathsRecipe(scene: PathsScene.falls, light: 'rainbow'),
          )
          .setForeground('part.energy-ball', 'saved');
      await store.save(map);
      expect((await PathsMapStore(dir).load()).encode(), map.encode());
      await EnergyBarAudioStore(
        dir,
        scene: VisualAudioScene.paths,
      ).save(const EnergyBarAudioPreferences(durationSeconds: 120));
      expect(
        (await EnergyBarAudioStore(
          dir,
          scene: VisualAudioScene.paths,
        ).load()).durationSeconds,
        120,
      );
      expect(
        (await EnergyBarAudioStore(
          dir,
          scene: VisualAudioScene.stillwater,
        ).load()).durationSeconds,
        300,
      );
    },
  );
  test('linked recording adapter accepts only reviewed exact identity and gaps do not guess', () {
    final id = 'asset-${'a' * 64}';
    final testTrack = VerifiedPathsRecordingTrack.decodeReviewed(
      jsonEncode({
        'schema': 1,
        'assetId': id,
        'assetSha': 'b' * 64,
        'publicationManifestSha': 'c' * 64,
        'sourceCueReceiptSha': 'd' * 64,
        'durationMs': 120000,
        'cues': [
          {'slot': 'part.body-comfort', 'startMs': 0, 'endMs': 20000},
          {'slot': 'focus.15', 'startMs': 25000, 'endMs': 40000},
        ],
      }),
    );
    expect(
      testTrack.matches(
        exactAssetId: id,
        exactAssetSha: 'b' * 64,
        manifestSha: 'c' * 64,
        exactDurationMs: 120000,
      ),
      isTrue,
    );
    expect(
      testTrack.matches(
        exactAssetId: id,
        exactAssetSha: 'e' * 64,
        manifestSha: 'c' * 64,
        exactDurationMs: 120000,
      ),
      isFalse,
    );
    expect(testTrack.frame(22000, playing: true), isNull);
    expect(testTrack.frame(26000, playing: false), (
      slot: 'focus.15',
      absoluteSeconds: 26.0,
      running: false,
    ));
    expect(reviewedPathsRecordingTracks, isEmpty);
  });
  testWidgets(
    'Fallback page keeps transport and explicit background controls at rotated 200% text',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('paths-widget-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final size in [const Size(320, 600), const Size(600, 320)]) {
        tester.view.physicalSize = size;
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              builder: (c, child) => MediaQuery(
                data: MediaQuery.of(c)
                    .copyWith(textScaler: TextScaler.linear(2)),
                child: child!,
              ),
              home: PathsLabsPage(root: root, forceLightweight: true),
            ),
          );
          await Future<void>.delayed(const Duration(milliseconds: 100));
        });
        await tester.pump();
        expect(find.byKey(const Key('paths-lightweight')), findsOneWidget);
        expect(find.byKey(const Key('paths-play')), findsOneWidget);
        expect(find.byKey(const Key('paths-background')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const Key('paths-fullscreen')));
        await tester.pump();
        final stage = find.byKey(const Key('paths-native-stage'));
        expect(tester.getRect(stage), Offset.zero & size);
        await tester.pump(const Duration(seconds: 4));
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.getRect(stage), Offset.zero & size);
        expect(find.byKey(const Key('paths-fullscreen')).hitTestable(), findsNothing);
        await tester.tapAt(tester.getRect(stage).center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 260));
        expect(find.byKey(const Key('paths-fullscreen')).hitTestable(), findsOneWidget);
        await tester.tap(find.byKey(const Key('paths-fullscreen')));
        await tester.pump();
        expect(find.byTooltip('Full screen'), findsOneWidget);
        expect(tester.getRect(stage), isNot(Offset.zero & size));
        expect(find.byKey(const Key('paths-play')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      }
    },
  );
  testWidgets(
    'foreground Off unchanged; explicit saved background composites real painter slot',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('paths-overlay-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      await tester.runAsync(() async {
        await PathsMapStore(root).save(
          PathsMap()
              .assign(
                'part.energy-ball',
                const PathsRecipe(scene: PathsScene.forest),
              )
              .setForeground('part.energy-ball', 'saved'),
        );
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 300,
                height: 300,
                child: PathsForegroundFrame(
                  root: root,
                  slot: 'part.energy-ball',
                  running: false,
                  forceControls: true,
                  builder: (transparent) => Text(
                    transparent
                        ? 'REAL TRANSPARENT FOREGROUND'
                        : 'REAL OPAQUE FOREGROUND',
                  ),
                ),
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(find.text('REAL TRANSPARENT FOREGROUND'), findsOneWidget);
      expect(find.byKey(const Key('paths-lightweight')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('settings separates self-paced sequence, assignment and advanced controls', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: PathsSettingsSheet(
        initial: PathsMap(last: 'journey'),
        slot: 'focus.15',
      )),
    ));
    final list = find.byType(ListView);
    expect(find.text('Practice sequence'), findsOneWidget);
    expect(find.text('Self-paced visual practice'), findsOneWidget);
    expect(find.textContaining('Recording sync is not available yet'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Practice sequence')).dy, greaterThan(50));
    await tester.scrollUntilVisible(find.byKey(const ValueKey('paths-duration-30')), 150, scrollable: find.descendant(of: list, matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.byKey(const ValueKey('paths-duration-30')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('paths-duration-30')));
    await tester.pump();
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('paths-duration-30'))).selected, isTrue);
    await tester.scrollUntilVisible(find.byKey(const Key('paths-practice-tab')), -180, scrollable: find.descendant(of: list, matching: find.byType(Scrollable)).first);
    await tester.ensureVisible(find.byKey(const Key('paths-backgrounds-tab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paths-backgrounds-tab')));
    await tester.pump();
    expect(find.text('Self-paced visual practice'), findsNothing);
    await tester.scrollUntilVisible(find.byKey(const Key('paths-motion-lighting')), 180, scrollable: find.descendant(of: list, matching: find.byType(Scrollable)).first);
    expect(find.text('Motion and lighting'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test('all known stable locale keys contain five nonempty entries', () {
    for (final entry in pathsWords.entries) {
      expect(
        [
          entry.value.$1,
          entry.value.$2,
          entry.value.$3,
          entry.value.$4,
          entry.value.$5,
        ].every((s) => s.isNotEmpty),
        isTrue,
      );
    }
    for (final slot in pathsPrepSlots) {
      expect(pathsWords.containsKey(slot), isTrue);
      expect(pathsWords.containsKey('cue.$slot'), isTrue);
    }
    for (final scene in PathsScene.values) {
      expect(pathsWords.containsKey(scene.name), isTrue);
      expect(pathsWords.containsKey('hint.${scene.name}'), isTrue);
    }
  });
}
