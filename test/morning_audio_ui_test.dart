// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/affirmation_track.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_playback.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  final voice = LocalAudio(
    'a' * 64,
    'wav',
    'My voice',
    MediaRole.affirmation,
    12,
  );
  final bed = LocalAudio(
    'b' * 64,
    'wav',
    'Soft stereo bed',
    MediaRole.signalBed,
    5,
  );

  test('a recorded track works dry and ends with the voice when layered', () {
    final dry = buildAffirmationTrack(title: 'Dry', voice: voice);
    expect(dry.sources, {voice.key});
    expect(dry.blocks.single.bedKey, isNull);
    expect(dry.resolveDurations({voice.key: voice}), [12 * timelineRate]);
    final wet = buildAffirmationTrack(title: 'Layered', voice: voice, bed: bed);
    expect(wet.sources, {voice.key, bed.key});
    expect(wet.blocks.single.loopBed, isTrue);
    expect(wet.resolveDurations({voice.key: voice, bed.key: bed}), [
      12 * timelineRate,
    ]);
    expect(wet.blocks.single.voices.single.gain, .85);
  });

  testWidgets('record, choose optional bed, and save only the selected pin', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 790));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final media = <LocalAudio>[bed];
    final saved = <(SessionTimeline, bool)>[];
    await tester.pumpWidget(
      MaterialApp(
        home: AffirmationTrackPage(
          loadMedia: () async => media.toList(),
          recordVoice: () async {
            media.add(voice);
            return voice;
          },
          importBed: () async => null,
          preview: (_) async => throw StateError('No implicit playback.'),
          save: (track, pin) async => saved.add((track, pin)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record your voice'));
    await tester.pumpAndSettle();
    expect(find.text('My voice'), findsOneWidget);
    final bedField = find.widgetWithText(InputDecorator, 'Background bed');
    await tester.ensureVisible(bedField);
    await tester.tap(bedField);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Soft stereo bed').last);
    await tester.pumpAndSettle();
    final pin = find.widgetWithText(
      CheckboxListTile,
      'Pin this track to My Morning when saved',
    );
    await tester.scrollUntilVisible(
      pin,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<CheckboxListTile>(pin).value, isFalse);
    await tester.tap(pin);
    await tester.pumpAndSettle();
    final save = find.text('Save affirmation track');
    await tester.scrollUntilVisible(
      save,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(saved.single.$1.sources, {bed.key, voice.key});
    expect(saved.single.$2, isTrue);
    expect(find.text('Track saved and pinned to My Morning.'), findsOneWidget);
  });

  testWidgets('only picked sessions play, and removing a pin does not delete', (
    tester,
  ) async {
    const first = (
      id: 'one',
      title: 'Recorded affirmations',
      kind: 'Custom timeline',
      unavailable: null,
    );
    const other = (
      id: 'two',
      title: 'Evening mix',
      kind: 'Custom mix',
      unavailable: null,
    );
    final shelf = <MorningTrackCard>[first, other];
    final pins = <String>[];
    final plays = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              MorningPlayback(
                loadPinned: () async =>
                    shelf.where((track) => pins.contains(track.id)).toList(),
                loadAvailable: () async => shelf.toList(),
                pin: (id) async => pins.add(id),
                unpin: (id) async => pins.remove(id),
                play: (id) async => plays.add(id),
                createAffirmation: () async {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Recorded affirmations'), findsNothing);
    expect(plays, isEmpty);
    await tester.tap(find.text('Add a saved session'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Recorded affirmations'));
    await tester.pumpAndSettle();
    expect(pins, ['one']);
    expect(find.text('Evening mix'), findsNothing);
    await tester.tap(find.text('Recorded affirmations'));
    await tester.pumpAndSettle();
    expect(plays, ['one']);
    await tester.tap(
      find.byTooltip('Remove Recorded affirmations from My Morning'),
    );
    await tester.pumpAndSettle();
    expect(pins, isEmpty);
    expect(shelf, hasLength(2));
  });

  testWidgets('an unavailable session exposes Remove separately from Play', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    const missing = (
      id: 'missing',
      title: 'Saved waking session',
      kind: 'Custom timeline',
      unavailable: 'Local recording missing',
    );
    const ready = (
      id: 'ready',
      title: 'Saved affirmation',
      kind: 'Custom timeline',
      unavailable: null,
    );
    final pinned = <MorningTrackCard>[missing, ready];
    final removed = <String>[];
    final played = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MorningPlayback(
            loadPinned: () async => [...pinned],
            loadAvailable: () async => [],
            pin: (_) async {},
            unpin: (id) async {
              removed.add(id);
              pinned.removeWhere((row) => row.id == id);
            },
            play: (id) async => played.add(id),
            createAffirmation: () async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final action = find.bySemanticsLabel(
      RegExp(r'Play session.*Saved affirmation', dotAll: true),
    );
    expect(action, findsOneWidget);
    expect(
      tester
          .getSemantics(action)
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    final unpin = find.bySemanticsLabel(
      'Remove Saved waking session from My Morning',
    );
    expect(unpin, findsOneWidget);
    expect(
      tester
          .getSemantics(unpin)
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isTrue,
    );
    expect(
      tester
          .widget<ListTile>(find.widgetWithText(ListTile, missing.title))
          .onTap,
      isNull,
    );
    await tester.tap(
      find.byTooltip('Remove Saved waking session from My Morning'),
    );
    await tester.pumpAndSettle();
    expect(removed, ['missing']);
    expect(played, isEmpty);
    expect(pinned, [ready]);
    semantics.dispose();
  });
}
