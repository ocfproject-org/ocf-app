// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/affirmation_track.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_playback.dart';
import 'package:ocf_preview/practice_reader.dart';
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
          loadMorningScript: () async => null,
          recordVoice: (_) async {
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
    final bedChooser = find.byWidgetPredicate(
      (w) => w is AudioSourceChooser<String> && w.label == 'Background bed',
    );
    final bedField = find.descendant(
      of: bedChooser,
      matching: find.widgetWithText(OutlinedButton, 'Library'),
    );
    await tester.scrollUntilVisible(
      bedField,
      175,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(bedField);
    await tester.pumpAndSettle();
    await tester.tap(bedField);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Soft stereo bed'),
      ),
    );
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

  testWidgets(
    'restored narration can be picked and pinned without recording again',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 820));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final restored = LocalAudio(
        'c' * 64,
        'wav',
        'Restored Morning voice',
        MediaRole.narration,
        12,
      );
      final saved = <(SessionTimeline, bool)>[];
      await tester.pumpWidget(
        MaterialApp(
          home: AffirmationTrackPage(
            loadMedia: () async => [restored, bed],
            loadMorningScript: () async => null,
            useMorningByDefault: true,
            recordVoice: (_) async =>
                fail('A restored recording must not open the microphone'),
            importBed: () async => null,
            preview: (_) async => fail('No implicit playback'),
            save: (track, pin) async => saved.add((track, pin)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final voiceChooser = find.byWidgetPredicate(
        (w) =>
            w is AudioSourceChooser<String> &&
            w.label == 'Affirmation recording',
      );
      final selector = find.descendant(
        of: voiceChooser,
        matching: find.widgetWithText(OutlinedButton, 'Library'),
      );
      await tester.ensureVisible(selector);
      await tester.tap(selector);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Soft stereo bed'),
        ),
        findsNothing,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Restored Morning voice'),
        ),
      );
      await tester.pumpAndSettle();
      final pin = find.widgetWithText(
        CheckboxListTile,
        'Pin this track to My Morning when saved',
      );
      await tester.scrollUntilVisible(
        pin,
        175,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<CheckboxListTile>(pin).value, isTrue);
      final save = find.text('Save affirmation track');
      await tester.scrollUntilVisible(
        save,
        175,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(saved.single.$1.sources, {restored.key});
      expect(saved.single.$2, isTrue);
    },
  );

  test(
    'morning recording script uses only selected, resolvable lines in order',
    () {
      final catalog = (
        categories: <String, String>{},
        lines: <Map<String, Object?>>[
          {'id': 'public:first', 'text': 'Public first'},
          {'id': 'public:second', 'text': 'Public second'},
        ],
      );
      expect(
        morningAffirmationScript({
          'nativeMorningAffirmations': [
            'public:second',
            'public:absent',
            'custom:12345678-1234-1234-1234-123456789abc',
            'public:first',
          ],
          'favorites': ['public:first'],
          'custom': [
            {
              'id': 'custom:12345678-1234-1234-1234-123456789abc',
              'text': 'My own words',
            },
          ],
        }, catalog),
        'Public second\n\nMy own words\n\nPublic first',
      );
      expect(
        morningAffirmationScript({
          'nativeMorningAffirmations': <String>[],
          'favorites': ['public:first'],
        }, catalog),
        isNull,
      );
    },
  );

  testWidgets(
    'choose the current My Morning script, custom text, or no script',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 790));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final launched = <String?>[];
      String? current = 'Second line\n\nFirst line';
      await tester.pumpWidget(
        MaterialApp(
          home: AffirmationTrackPage(
            loadMedia: () async => [],
            recordVoice: (script) async {
              launched.add(script);
              return null;
            },
            loadMorningScript: () async => current,
            useMorningByDefault: true,
            importBed: () async => null,
            preview: (_) async {},
            save: (_, _) async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      final record = find.text('Record your voice');
      await tester.ensureVisible(record);
      await tester.tap(record);
      await tester.pumpAndSettle();
      expect(launched, ['Second line\n\nFirst line']);
      current = null;
      await tester.tap(record);
      await tester.pumpAndSettle();
      expect(launched, hasLength(1));
      expect(
        find.textContaining('No affirmations are available'),
        findsOneWidget,
      );
      Future<void> select(String from, String to) async {
        await tester.ensureVisible(find.text(from));
        await tester.tap(find.text(from));
        await tester.pumpAndSettle();
        await tester.tap(find.text(to).last);
        await tester.pumpAndSettle();
      }

      await select('My Morning affirmations', 'Custom text');
      await tester.enterText(
        find.widgetWithText(TextField, 'Text to read while recording'),
        'Custom words',
      );
      await tester.ensureVisible(record);
      await tester.tap(record);
      await tester.pumpAndSettle();
      expect(launched.last, 'Custom words');
      await select('Custom text', 'No script');
      await tester.ensureVisible(record);
      await tester.tap(record);
      await tester.pumpAndSettle();
      expect(launched, ['Second line\n\nFirst line', 'Custom words', null]);
    },
  );

  testWidgets('only picked sessions play, and removing a pin does not delete', (
    tester,
  ) async {
    const first = (
      id: 'one',
      title: 'Recorded affirmations',
      kind: MorningTrackKind.timeline,
      unavailable: null,
    );
    const other = (
      id: 'two',
      title: 'Evening mix',
      kind: MorningTrackKind.mix,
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
                movePin: (_, _, {required earlier}) async => false,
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
      kind: MorningTrackKind.timeline,
      unavailable: 'Local recording missing',
    );
    const ready = (
      id: 'ready',
      title: 'Saved affirmation',
      kind: MorningTrackKind.timeline,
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
            movePin: (_, _, {required earlier}) async => false,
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
