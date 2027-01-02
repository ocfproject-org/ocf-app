// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/stillwater_labs.dart';
import 'package:ocf_preview/energy_ball_cycle.dart';
import 'package:ocf_preview/visual_scene_cues.dart';

void main() {
  test('Stillwater default/appearance round-trip strict allowlist; ordinary build marker off', () async {
    expect(stillwaterLabsBuild, isFalse);
    expect(await installedStillwaterLabs(), isFalse);
    const a = StillwaterAppearance(
      pose: 'supine',
      field: 'sphere',
      expansion: .42,
      chakra: 'chakra-heart',
      system: 'combined',
      labels: true,
      overlay: true,
      clockwise: true,
      speed: .75,
      tint: 'lilac',
      quality: 'balanced',
      region: 'body-heart',
    );
    expect(
      StillwaterAppearance.decode(jsonEncode(a.toJson())).toJson(),
      a.toJson(),
    );
    for (final invalid in [
      {...a.toJson(), 'url': 'https://invalid'},
      {...a.toJson(), 'pose': 'bogus'},
      {...a.toJson(), 'expansion': 1.1},
      {...a.toJson(), 'speed': 3},
      {...a.toJson(), 'region': 'body-unknown'},
      {...a.toJson(), 'chakra': 'eval()'},
    ])
      expect(
        () => StillwaterAppearance.decode(jsonEncode(invalid)),
        throwsFormatException,
      );
    final root = await Directory.systemTemp.createTemp('stillwater-prefs-');
    addTearDown(() => root.delete(recursive: true));
    final prior = File('${root.path}/visual-practice-labs-v1.json');
    await prior.writeAsString('prior-appearance');
    final store = LocalStillwaterAppearance(root);
    await store.save(a);
    expect((await store.load()).toJson(), a.toJson());
    expect(await prior.readAsString(), 'prior-appearance');
    final file = File('${root.path}/stillwater-appearance-v1.json');
    await file.delete();
    await Link(file.path).create(prior.path);
    expect(
      (await store.load()).toJson(),
      const StillwaterAppearance().toJson(),
    );
    await expectLater(store.save(a), throwsA(isA<FileSystemException>()));
  });
  test('typed guide supports all actual modes, expansion and independent center state', () {
    final track = VisualCueTrack.decode(stillwaterSampleCueScript);
    expect(
      VisualCueTrack.decode(jsonEncode(track.toJson())).toJson(),
      track.toJson(),
    );
    final a = stillwaterFrame(track.frameAt(5500));
    expect(a['field'], 'sphere');
    expect(a['expansion'], closeTo(.5, 1e-8));
    expect(a['overlay'], isFalse);
    expect(stillwaterFrame(track.frameAt(7500))['expansion'], 1);
    expect(
      stillwaterFrame(track.frameAt(9000))['expansion'],
      closeTo(.5, 1e-8),
    );
    for (final pair in [
      (10000, 'nerves'),
      (12000, 'circulation'),
      (14000, 'muscles-bones'),
      (16000, 'organs-glands'),
      (18000, 'combined'),
    ]) {
      expect(stillwaterFrame(track.frameAt(pair.$1))['system'], pair.$2);
    }
    expect(stillwaterFrame(track.frameAt(20500))['region'], 'body-heart');
    final z = stillwaterFrame(track.frameAt(23000));
    expect(z['pose'], 'supine');
    expect(z['overlay'], isTrue);
    expect(z['selected'], 'chakra-crown');
    expect((z['centers'] as List).length, 7);
    expect(z.keys, isNot(contains('audio')));
    expect(
      stillwaterFrame(
        track.frameAt(23000),
        reducedMotion: true,
      )['reducedMotion'],
      isTrue,
    );
    expect(
      stillwaterFrame(track.frameAt(23000), reducedMotion: true)['centers'],
      everyElement(containsPair('elapsed_ms', 0)),
    );
    expect(stillwaterFrame(track.frameAt(23000)), z);
  });
  test('dedicated cycles drive sphere expansion and contraction without demo cues', () {
    for (final guide in [StillwaterGuide.energyBall, StillwaterGuide.rebal]) {
      final track = stillwaterPracticeTrack(guide);
      expect(track.durationMs, EnergyBallCycle.durationMs);
      for (final fraction in [0.0, .12, .27, .42, .60, .82, .90, .98, 1.0]) {
        final ms = EnergyBallCycle.positionMs(fraction, 1);
        final s = EnergyBallCycle.atPosition(ms);
        final frame = stillwaterFrame(track.frameAt(ms));
        expect(frame['field'], 'sphere');
        expect(frame['expansion'], closeTo(s.expansion, 1e-9));
        expect(frame['overlay'], guide == StillwaterGuide.rebal && s.rebalOverlay);
        expect(frame['system'], 'off');
        expect(frame['labels'], isFalse);
        expect(frame['pose'], 'seated');
        expect(stillwaterFrame(track.frameAt(ms), reducedMotion: true)['expansion'],
            s.expansion >= .5 ? 1 : 0);
      }
      expect(track.frameAt(0).expansion, 0);
      expect(track.frameAt(EnergyBallCycle.positionMs(.27, 1)).expansion, closeTo(.5, 1e-9));
      expect(track.frameAt(EnergyBallCycle.positionMs(.9, 1)).expansion, closeTo(.5, 1e-9));
      expect(track.frameAt(track.durationMs).expansion, 0);
    }
    expect(
      stillwaterPracticeTrack(StillwaterGuide.demonstration).toJson(),
      VisualCueTrack.decode(stillwaterSampleCueScript).toJson(),
    );
  });

  testWidgets('ordinary viewer requires choosing a practice before play controls appear', (tester) async {
    final root=(await tester.runAsync(() => Directory.systemTemp.createTemp('stillwater-chooser-')))!;
    addTearDown(() => root.delete(recursive:true));
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    MethodChannel? channel;
    messenger.setMockMethodCallHandler(SystemChannels.platform_views,(call) async {
      if (call.method=='create') {
        channel=MethodChannel('org.ocfproject.ocf.labs/stillwater/${(call.arguments as Map)['id']}');
        messenger.setMockMethodCallHandler(channel!, (call) async => true);
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform_views,null);
      if (channel!=null) messenger.setMockMethodCallHandler(channel!,null);
    });
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home:StillwaterLabsPage(root:root)));
      await Future<void>.delayed(const Duration(milliseconds:60));
    });
    await tester.pump(); await tester.pump();
    final play=find.byKey(const Key('stillwater-guide-play'));
    expect(play,findsNothing);
    final toggle=find.byKey(const Key('stillwater-guide-toggle'));
    await tester.ensureVisible(toggle); await tester.tap(toggle); await tester.pump();
    await tester.pump(const Duration(milliseconds:350));
    final practice=find.byKey(const ValueKey('stillwater-practice-energyBall'));
    expect(practice,findsOneWidget);
    expect(play,findsNothing);
    await tester.ensureVisible(practice); await tester.tap(practice);
    await tester.pumpAndSettle();
    expect(play,findsOneWidget);
    expect(tester.widget<FilledButton>(play).onPressed,isNotNull);
    await tester.ensureVisible(play); await tester.tap(play); await tester.pump();
    expect(find.text('Pause visuals'),findsOneWidget);
    await tester.tap(play); await tester.pump();
    expect(find.text('Play visuals'),findsOneWidget);
    await tester.pumpWidget(const SizedBox()); await tester.pump();
    expect(tester.takeException(),isNull);
  });
  testWidgets('direct guided entry plays Energy Ball without REBAL, then REBAL on selection', (tester) async {
    final root = (await tester.runAsync(() => Directory.systemTemp.createTemp('stillwater-guided-')))!;
    addTearDown(() => root.delete(recursive: true));
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    MethodChannel? channel;
    final frames = <Map<String, dynamic>>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (call) async {
      if (call.method == 'create') {
        final id = (call.arguments as Map)['id'];
        channel = MethodChannel('org.ocfproject.ocf.labs/stillwater/$id');
        messenger.setMockMethodCallHandler(channel!, (call) async {
          if (call.method == 'frame') {
            frames.add(jsonDecode(call.arguments as String) as Map<String, dynamic>);
          }
          return true;
        });
        return null;
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
      if (channel != null) messenger.setMockMethodCallHandler(channel!, null);
    });
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: StillwaterLabsPage(
        root: root,
        initialGuide: StillwaterGuide.energyBall,
      )));
      await Future<void>.delayed(const Duration(milliseconds: 60));
    });
    await tester.pump();
    await tester.pump();
    final semantics = tester.ensureSemantics();
    for (final label in ['Save appearance', 'Hide imagery', 'Lightweight views', 'Full screen']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
      expect(find.byTooltip(label), findsOneWidget);
    }
    semantics.dispose();
    expect(find.text('Energy Ball · Self-paced'), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Energy Ball')), findsOneWidget);
    expect(find.textContaining('Stillwater'), findsNothing);
    expect(find.byKey(const Key('stillwater-guide-play')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('stillwater-guide-play')));
    await tester.tap(find.byKey(const Key('stillwater-guide-play')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(seconds: 160));
    await tester.pump();
    final canvas = find.byType(PlatformViewLink);
    final original = tester.element(canvas);
    final fullscreen = find.byTooltip('Full screen');
    final exitFullscreen = find.byTooltip('Exit full screen');
    await tester.tap(fullscreen);
    await tester.pump();
    final fullRect = tester.getRect(canvas);
    expect(fullRect, Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 260));
    expect(tester.getRect(canvas), fullRect);
    expect(tester.element(canvas), same(original));
    expect(exitFullscreen.hitTestable(), findsNothing);
    expect(find.byKey(const Key('stillwater-guide-play')).hitTestable(), findsNothing);
    await tester.tapAt(fullRect.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(exitFullscreen.hitTestable(), findsOneWidget);
    expect(tester.element(canvas), same(original));
    await tester.tap(exitFullscreen);
    await tester.pump();
    expect(fullscreen, findsOneWidget);
    expect(tester.getRect(canvas), isNot(fullRect));
    expect(frames.any((f) => f['field'] == 'sphere' && f['overlay'] == false && (f['expansion'] as num) > 0), isTrue);
    expect(find.text('Expand around the body'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('stillwater-change-practice')));
    await tester.tap(find.byKey(const Key('stillwater-change-practice')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.textContaining('Recording sync is not available yet'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('stillwater-practice-rebal')));
    await tester.pumpAndSettle();
    expect(find.text('REBAL · Self-paced'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('stillwater-guide-play')));
    await tester.tap(find.byKey(const Key('stillwater-guide-play')));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(seconds: 300));
    await tester.pump();
    expect(frames.any((f) => f['field'] == 'sphere' && f['overlay'] == true && f['playing'] == true && (f['motion_ms'] as num) > 200000), isTrue);
    expect(find.text('Let the field circulate'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
  test('new cue commands fail closed on unknown or executable content', () {
    final base = {
      'schema': 1,
      'scene': 'energy-practice-v1',
      'duration_ms': 1000,
    };
    for (final cue in [
      {'at_ms': 0, 'action': 'field', 'field': 'file:/secret'},
      {'at_ms': 0, 'action': 'expansion', 'fraction': 2, 'duration_ms': 100},
      {'at_ms': 0, 'action': 'expansion', 'fraction': .2, 'duration_ms': 2000},
      {'at_ms': 0, 'action': 'bodyMap', 'system': 'untrusted'},
      {'at_ms': 0, 'action': 'region', 'region': 'body-unknown'},
      {
        'at_ms': 0,
        'action': 'labels',
        'enabled': true,
        'url': 'https://invalid',
      },
    ]) {
      expect(
        () => VisualCueTrack.decode(
          jsonEncode({
            ...base,
            'cues': [cue],
          }),
        ),
        throwsFormatException,
      );
    }
  });
}
