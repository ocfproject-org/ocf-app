// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_replacement.dart';
import 'package:ocf_preview/audio_swap_journal.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_store.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/recording_removal.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/web_backup_store.dart';

import 'saved_bed_replacement_test.dart' show seedBedReplacementAudio;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late ManagedLibrary library;
  late LocalAudio old, next;
  late MorningSessionStore shelf;
  late MixDraft open;
  late ReplaceAudioReferences swap;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-audio-replace-test-');
    addTearDown(() => root.delete(recursive: true));
    library = ManagedLibrary(root);
    shelf = MorningSessionStore(library);
    old = await seedBedReplacementAudio(root, 'Focus 11 old', 20);
    next = await seedBedReplacementAudio(root, 'Focus 11 replacement', 25);
    open = MixDraft()..files[1] = old.key;
    swap = ReplaceAudioReferences(library);
  });

  SessionSegment block(String name, LocalAudio audio, {int duration = 8}) =>
      SessionSegment(
        title: name,
        bedKey: audio.key,
        bedGain: .37,
        bedOffsetFrames: timelineRate,
        fixedFrames: duration * timelineRate,
        voices: [],
      );

  Future<void> apply(AudioSwapPlan plan, {bool isIdle = true}) => swap.apply(
    plan,
    openMix: () => open,
    isIdle: () => isIdle,
    updateOpenMix: (oldKey, nextKey) {
      for (final (index, key) in open.files.indexed) {
        if (key == oldKey) open.files[index] = nextKey;
      }
    },
  );

  test(
    'reviewed global background replacement leaves blocks and timing unchanged',
    () async {
      final timeline = SessionTimeline(
        title: 'Global background',
        blocks: [
          SessionSegment(
            title: 'Hold',
            voices: [],
            fixedFrames: timelineRate * 4,
          ),
        ],
        backgroundAudioKey: old.key,
      );
      await TimelineStore(root).write(timeline, []);
      await shelf.saveTimeline(timeline);
      final plan = await swap.prepare(old, next, open);
      expect(plan.workingBackground, isTrue);
      expect(plan.workingBlocks, 0);
      expect(plan.canDelete, isTrue);
      await apply(plan);
      final reopened = (await TimelineStore(root).read()).timeline;
      expect(
        reopened.toJson(),
        timeline.replaceBackgroundAudio(next.key).toJson(),
      );
      expect(await findAudioReferences(root, {old.key}, openMix: {}), isNull);
    },
  );

  test('editable journey references cannot be silently rewritten or deleted by global replacement', () async {
    final draft = FocusJourneyDraft(
      title: 'Journey',
      preparation: PreparationPlan([
        for (final part in PreparationPart.values)
          PreparationStep(
            part: part,
            option: PreparationOption.off,
            mode: PreparationMode.omitted,
          ),
      ]),
      holds: [
        FocusJourneyHold(
          level: 18,
          durationFrames: timelineRate * 4,
          bed: JourneyBedReference(
            audioKey: old.key,
            origin: JourneyBedOrigin.local,
          ),
        ),
      ],
      backgroundAudioKey: old.key,
    );
    final store = FocusJourneyStore(root);
    final saved = await store.save(draft);
    final plan = await swap.prepare(old, next, open);
    expect(plan.canDelete, isFalse);
    expect(plan.leftBehind, greaterThan(0));
    await apply(plan);
    expect(open.files[1], next.key);
    expect((await store.load(saved.id)).draft.encode(), draft.encode());
    await expectLater(
      RecordingRemoval(library).remove(old),
      throwsA(isA<AudioInUse>()),
    );
  });

  test('one review replaces saved/open mix plus all editable blocks and keeps pins', () async {
    final saved = MixDraft()..files[1] = old.key;
    saved.gains[1] = .31;
    saved.repeats[1] = true;
    saved.master = .29;
    await saved.save(root);
    open.files[0] = next.key;
    open.gains[1] = .81;
    final previousBlock = block('Focus block', old);
    final timeline = SessionTimeline(
      title: 'Night',
      blocks: [previousBlock],
      personalFunctionId: 'OCF-EMG-002',
    );
    await TimelineStore(root).write(timeline, [previousBlock]);
    final savedTimeline = await shelf.saveTimeline(timeline);
    final named = await shelf.saveMix('Monitored mix', saved);
    final untouched = await shelf.saveMix('Unchanged', open..files[1] = null);
    open.files[1] = old.key;
    await shelf.pin(savedTimeline.id);
    await shelf.pin(untouched.id);
    await shelf.pin(named.id);

    final plan = await swap.prepare(old, next, open);
    expect(plan.canDelete, isTrue);
    expect(plan.sessions.toSet(), {'Night', 'Monitored mix'});
    expect(plan.savedMix, isTrue);
    expect(plan.openMixLanes, 1);
    expect(plan.workingBlocks, 1);
    expect(plan.presets, 1);
    expect((await MixDraft.load(root))!.files[1], old.key);
    await apply(plan);
    final savedAfter = (await MixDraft.load(root))!;
    expect(savedAfter.files[1], next.key);
    expect(savedAfter.gains[1], .31);
    expect(savedAfter.repeats[1], isTrue);
    expect(savedAfter.master, .29);
    expect(open.files, [next.key, next.key, null]);
    expect(open.gains[1], .81);
    final draft = await TimelineStore(root).read();
    expect(draft.timeline.personalFunctionId, 'OCF-EMG-002');
    expect(draft.timeline.blocks.single.toJson(), {
      ...previousBlock.toJson(),
      'bed': next.key,
    });
    expect(
      draft.presets.single.toJson(),
      draft.timeline.blocks.single.toJson(),
    );
    final pinned = await WebBackupStore(root).morningPins();
    expect(pinned.length, 3);
    expect(pinned[1], untouched.id);
    expect(pinned, isNot(contains(savedTimeline.id)));
    expect(pinned, isNot(contains(named.id)));
    expect(
      (await shelf.load(pinned[0])).recipe!.timeline!.blocks.single.bedKey,
      next.key,
    );
    expect(
      (await shelf.load(pinned[0])).recipe!.timeline!.personalFunctionId,
      'OCF-EMG-002',
    );
    expect((await shelf.load(pinned[2])).recipe!.mix.files[1], next.key);
    expect(
      await findAudioReferences(root, {
        old.key,
      }, openMix: open.files.whereType<String>().toSet()),
      isNull,
    );
    expect(File(library.pathOf(old)).existsSync(), isTrue);
    await RecordingRemoval(library)
        .remove(old, openMix: open.files.whereType<String>().toSet());
    expect(File(library.pathOf(old)).existsSync(), isFalse);
    expect(File(library.pathOf(next)).existsSync(), isTrue);
  });

  test(
    'too-short bed leaves the exact block and original but swaps a plain mix',
    () async {
      final short = await seedBedReplacementAudio(root, 'Too short', 2);
      final prior = block('Needs the rest', old);
      await TimelineStore(root)
          .write(SessionTimeline(title: 'Keep', blocks: [prior]), []);
      final plan = await swap.prepare(old, short, open);
      expect(plan.workingBlocks, 0);
      expect(plan.openMixLanes, 1);
      expect(plan.canDelete, isFalse);
      await apply(plan);
      expect(open.files[1], short.key);
      expect(
        (await TimelineStore(root).read()).timeline.blocks.single.toJson(),
        prior.toJson(),
      );
      await expectLater(
        RecordingRemoval(library).remove(old),
        throwsA(isA<AudioInUse>()),
      );
    },
  );

  test('new mixer changes or active playback make the review stale', () async {
    final saved = MixDraft()..files[1] = old.key;
    await saved.save(root);
    final plan = await swap.prepare(old, next, open);
    await expectLater(
      apply(plan, isIdle: false),
      throwsA(isA<AudioSwapStale>()),
    );
    open.gains[1] = .09;
    await expectLater(apply(plan), throwsA(isA<AudioSwapStale>()));
    expect((await MixDraft.load(root))!.files[1], old.key);
    expect(File(library.pathOf(old)).existsSync(), isTrue);
  });

  test(
    'journal rolls back a partially committed file set without removing audio',
    () async {
      final journal = AudioSwapJournal(root);
      final initial = MixDraft()..files[1] = old.key;
      final edited = MixDraft()..files[1] = next.key;
      await initial.save(root);
      final before = (await journal.read('saved-mix.json'))!['']!;
      final after = Uint8List.fromList(
        utf8.encode(jsonEncode(edited.encode())),
      );
      final dir = await Directory('${root.path}/.audio-swap-v1').create();
      await File('${dir.path}/0-before').writeAsBytes(before);
      await File('${dir.path}/0-after').writeAsBytes(after);
      await File('${dir.path}/prepared.json').writeAsString(
        jsonEncode([
          {
            'path': 'saved-mix.json',
            'before': AudioSwapJournal.digest({'': before}),
            'after': AudioSwapJournal.digest({'': after}),
          },
        ]),
      );
      await File('${root.path}/saved-mix.json').writeAsBytes(after);
      await AudioSwapJournal.recoverStartup(root);
      expect((await MixDraft.load(root))!.files[1], old.key);
      expect(File(library.pathOf(old)).existsSync(), isTrue);
      expect(dir.existsSync(), isFalse);
    },
  );

  test(
    'startup rolls back both sides of an interrupted named-session move',
    () async {
      final original = await shelf.saveMix('Pinned mix', open);
      await shelf.pin(original.id);
      final journal = AudioSwapJournal(root);
      final oldPath = 'session-packs/${original.id}';
      final before = (await journal.read(oldPath))!;
      final editedMix = MixDraft()..files[1] = next.key;
      final recipe = await shelf.saveMix('Replacement fixture', editedMix);
      final newPath = 'session-packs/${recipe.id}';
      final after = (await journal.read(newPath))!;
      final dir = await Directory('${root.path}/.audio-swap-v1').create();
      final images = [('1-before', before)];
      for (final (name, image) in images) {
        final folder = await Directory('${dir.path}/$name').create();
        for (final row in image.entries) {
          final file = File('${folder.path}/${row.key}');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(row.value);
        }
      }
      await File('${dir.path}/prepared.json').writeAsString(
        jsonEncode([
          {
            'path': newPath,
            'before': null,
            'after': AudioSwapJournal.digest(after),
          },
          {
            'path': oldPath,
            'before': AudioSwapJournal.digest(before),
            'after': null,
          },
        ]),
      );
      await Directory('${root.path}/$oldPath').rename('${dir.path}/retired-1');
      await AudioSwapJournal.recoverStartup(root);
      expect(
        (await journal.read(oldPath))!['session.json'],
        before['session.json'],
      );
      expect(await journal.read(newPath), isNull);
      expect(await WebBackupStore(root).morningPins(), [original.id]);
      expect(File(library.pathOf(old)).existsSync(), isTrue);
      expect(dir.existsSync(), isFalse);
    },
  );

  test(
    'a protected imported copy remains untouched and blocks source deletion',
    () async {
      final saved = await shelf.saveMix('Portable copy', open);
      final raw = jsonDecode(
        await File('${root.path}/session-packs/${saved.id}/session.json')
            .readAsString(),
      ) as Map<String, Object?>;
      raw['includedMedia'] = [old.key];
      final json = jsonEncode(raw);
      final id = '0' * 64;
      final imported = await Directory('${root.path}/session-packs/$id')
          .create();
      await File('${imported.path}/session.json').writeAsString(json);
      final plan = await swap.prepare(old, next, open);
      expect(plan.sessions, ['Portable copy']);
      expect(plan.canDelete, isFalse);
      await apply(plan);
      expect(await File('${imported.path}/session.json').readAsString(), json);
      expect(File(library.pathOf(old)).existsSync(), isTrue);
      await expectLater(
        RecordingRemoval(library).remove(old),
        throwsA(isA<AudioInUse>()),
      );
    },
  );
}
