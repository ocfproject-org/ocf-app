// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/recording_removal.dart';
import 'package:ocf_preview/session_artwork.dart';
import 'package:ocf_preview/saved_sessions_page.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory scratch, source, installed;
  late ManagedLibrary library;
  late MorningSessionStore shelf;
  late File clip;
  late LocalAudio metadata;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-morning-shelf-');
    source = await Directory('${scratch.path}/source').create();
    installed = await Directory('${scratch.path}/installed').create();
    library = ManagedLibrary(source);
    shelf = MorningSessionStore(library);
    final media = await Directory('${source.path}/media').create();
    final bytes = utf8.encode('synthetic audio bytes');
    metadata = LocalAudio(
      sha256.convert(bytes).toString(),
      'wav',
      'Fixture audio',
      MediaRole.narration,
      8,
    );
    clip = await File('${media.path}/${metadata.key}').writeAsBytes(bytes);
    await File('${clip.path}.json')
        .writeAsString(jsonEncode(metadata.toJson()));
  });
  tearDown(() async => scratch.delete(recursive: true));

  SessionTimeline timeline(String title) => SessionTimeline(
    title: title,
    blocks: [
      SessionSegment(
        title: 'Recall',
        bedKey: metadata.key,
        voices: const [],
        fixedFrames: timelineRate,
      ),
    ],
  );

  testWidgets('a reopened shelf can play a named timeline without pinning', (
    tester,
  ) async {
    final saved = await tester.runAsync(
      () => shelf.saveTimeline(timeline('My Comfort')),
    );
    final reopened = MorningSessionStore(ManagedLibrary(source));
    final entries = await tester.runAsync(reopened.list);
    final plays = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SavedSessionsPage(
          load: () async => entries!,
          play: (id) async => plays.add(id),
          canEdit: (_) async => false,
          canDelete: (_) async => false,
          edit: (_) async => fail('This test only plays a session.'),
          delete: (_) async => fail('This test only plays a session.'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Comfort'));
    await tester.pumpAndSettle();
    expect(plays, [saved!.id]);
    expect(await tester.runAsync(reopened.pinned), isEmpty);
  });

  test('pin moves serialize and change only the pin order', () async {
    final store = WebBackupStore(source);
    final website = WebBackup.parse(
      await File('test/fixtures/web-migration/site-backup-browser-v1.json')
          .readAsString(),
    );
    await store.apply(await store.preview(website));
    final imported = await store.load();
    final routine = (imported['routine'] as List).cast<JsonObject>();
    await store.saveRoutine(
      routine,
      routine,
      affirmationDraft: [
        'public:practice-line',
        (imported['favorites'] as List).single as String,
      ],
    );
    final first = await shelf.saveTimeline(timeline('First'));
    final second = await shelf.saveTimeline(timeline('Second'));
    final third = await shelf.saveTimeline(timeline('Third'));
    final ids = [first.id, second.id, third.id];
    for (final id in ids) {
      await shelf.pin(id);
    }
    final before = await store.load();
    final audio = await clip.readAsBytes();
    final reopened = MorningSessionStore(ManagedLibrary(source));
    final moves = await Future.wait([
      shelf.movePin(ids, second.id, earlier: true),
      reopened.movePin(ids, third.id, earlier: true),
    ]);
    expect(moves.where((success) => success), hasLength(1));
    final expected = moves.first
        ? [second.id, first.id, third.id]
        : [first.id, third.id, second.id];
    expect(await store.load(), {...before, 'nativeMorningPins': expected});
    expect((await reopened.pinned()).map((s) => s.id), expected);
    await reopened.unpin(third.id);
    expect(await shelf.movePin(expected, first.id, earlier: false), isFalse);
    expect(await store.morningPins(), expected.where((id) => id != third.id));
    expect((await reopened.list()).map((s) => s.id), ids);
    expect(await clip.readAsBytes(), audio);
  });

  test(
    'recipes are stable, ordered pins are opt-in, and unpin does not delete',
    () async {
      final first = await shelf.saveTimeline(timeline('First'));
      final second = await shelf.saveTimeline(timeline('Second'));
      expect(first.recipe!.included, isEmpty);
      expect(first.recipe!.media.single.key, metadata.key);
      expect((await shelf.saveTimeline(timeline('First'))).id, first.id);
      expect(await shelf.pinned(), isEmpty);
      await shelf.pin(second.id);
      await shelf.pin(first.id);
      await shelf.pin(second.id);
      final reopened = MorningSessionStore(ManagedLibrary(source));
      expect((await reopened.pinned()).map((s) => s.id), [second.id, first.id]);
      await reopened.unpin(second.id);
      expect((await reopened.pinned()).map((s) => s.id), [first.id]);
      expect((await reopened.list()).map((s) => s.id), [first.id, second.id]);
      expect(await Directory('${source.path}/media').list().length, 2);
      final files = await Directory('${source.path}/session-packs')
          .list(recursive: true)
          .where((f) => f is File)
          .toList();
      expect(files, hasLength(2));
      expect(
        files,
        everyElement(
          isA<File>().having((f) => f.path, 'path', endsWith('/session.json')),
        ),
      );
    },
  );

  test('delete unpins only the chosen recipe and keeps shared audio and draft', () async {
    final original = await shelf.saveTimeline(timeline('Remove me'));
    final keep = await shelf.saveTimeline(timeline('Keep me'));
    await shelf.pin(original.id);
    await shelf.pin(keep.id);
    await TimelineStore(source).write(timeline('Independent draft'), []);
    final draft = File('${source.path}/session-timeline.json');
    final before = await draft.readAsBytes();
    expect(await shelf.canDeleteLocalSession(original.id), isTrue);
    await shelf.deleteLocalSession(original.id);
    expect((await shelf.list()).map((entry) => entry.id), [keep.id]);
    expect((await shelf.pinned()).map((entry) => entry.id), [keep.id]);
    expect(await draft.readAsBytes(), before);
    expect(await clip.readAsString(), 'synthetic audio bytes');
    expect(await File('${clip.path}.json').exists(), isTrue);
  });

  test('delete refuses to remove unrecognized files from a session', () async {
    final session = await shelf.saveTimeline(timeline('Keep protected data'));
    await shelf.pin(session.id);
    final unknown = await File('${source.path}/session-packs/${session.id}/notes.txt')
        .writeAsString('independent file');
    expect(await shelf.canDeleteLocalSession(session.id), isFalse);
    await expectLater(shelf.deleteLocalSession(session.id), throwsFormatException);
    expect(await unknown.readAsString(), 'independent file');
    expect((await shelf.pinned()).map((entry) => entry.id), [session.id]);
  });

  test('replacing a named timeline keeps pins and frees its old bed', () async {
    final first = await shelf.saveTimeline(timeline('First'));
    await shelf.pin(first.id);
    expect(await shelf.canEditNamedTimeline(first.id), isTrue);
    final secondBytes = utf8.encode('different synthetic bed');
    final secondBed = LocalAudio(
      sha256.convert(secondBytes).toString(), 'wav', 'New bed',
      MediaRole.narration, 8,
    );
    final replacementFile = await File('${source.path}/media/${secondBed.key}')
        .writeAsBytes(secondBytes);
    await File('${replacementFile.path}.json')
        .writeAsString(jsonEncode(secondBed.toJson()));
    final current = await shelf.replaceNamedTimeline(
      first.id,
      SessionTimeline(title: 'First', blocks: [
        SessionSegment(title: 'Quiet', bedKey: secondBed.key,
            fixedFrames: timelineRate, voices: const []),
      ]),
    );
    expect(current.id, isNot(first.id));
    expect((await shelf.list()).map((value) => value.id), [current.id]);
    expect((await shelf.pinned()).map((value) => value.id), [current.id]);
    final restored = await shelf.replaceNamedTimeline(current.id, timeline('First'));
    expect(restored.id, first.id);
    expect(await shelf.canEditNamedTimeline(restored.id), isTrue);
    final revised = await shelf.replaceNamedTimeline(
      restored.id,
      SessionTimeline(title: 'First, revised', blocks: [
        SessionSegment(title: 'Quiet', bedKey: secondBed.key,
            fixedFrames: timelineRate, voices: const []),
      ]),
    );
    expect((await shelf.list()).map((value) => value.id), [revised.id]);
    expect((await shelf.pinned()).map((value) => value.id), [revised.id]);
    expect(await clip.exists(), isTrue);
    await RecordingRemoval(library).remove((await library.list()).singleWhere((a) => a.key == metadata.key));
    expect(await clip.exists(), isFalse);
    expect(await replacementFile.exists(), isTrue);
  });

  test('mix replacement releases the old source but keeps pins, draft and media', () async {
    final working = MixDraft()..master = .31;
    await working.save(source);
    final workingFile = File('${source.path}/saved-mix.json');
    final beforeBytes = await workingFile.readAsBytes();
    final draft = MixDraft()
      ..files[2] = metadata.key
      ..offset = 3
      ..timer = 10
      ..master = .73;
    final unrelated = await shelf.saveMix('Unrelated', MixDraft());
    final original = await shelf.saveMix('Old mix', draft);
    final other = await shelf.saveMix('Other', MixDraft());
    for (final session in [unrelated, original, other]) {
      await shelf.pin(session.id);
    }
    final item = (await library.list()).single;
    await expectLater(
      RecordingRemoval(library).remove(item),
      throwsA(isA<AudioInUse>().having(
        (failure) => failure.sessions,
        'sessions',
        [(id: original.id, title: 'Old mix', imported: false)],
      )),
    );
    final updated = MixDraft.decode(draft.encode())
      ..files[2] = null
      ..timer = 900
      ..fade = true;
    await expectLater(
      shelf.replaceNamedMix(original.id, 'Other', MixDraft()),
      throwsFormatException,
    );
    final changed = await shelf.replaceNamedMix(original.id, 'New mix', updated);
    expect(await clip.exists(), isTrue);
    expect(await workingFile.readAsBytes(), beforeBytes);
    expect((await shelf.pinned()).map((s) => s.id), [
      unrelated.id,
      changed.id,
      other.id,
    ]);
    expect(await shelf.canDeleteLocalSession(original.id), isFalse);
    await expectLater(shelf.pin(original.id), throwsFormatException);
    await expectLater(
      shelf.replaceNamedMix(original.id, 'Stale', draft),
      throwsA(anyOf(isA<FormatException>(), isA<FileSystemException>())),
    );
    final saved = await shelf.load(changed.id);
    expect(saved.recipe!.title, 'New mix');
    expect(saved.recipe!.timeline, isNull);
    expect(saved.recipe!.mix.encode(), updated.encode());
    await RecordingRemoval(library).remove(item);
    expect(await clip.exists(), isFalse);
    expect((await shelf.pinned()).every((s) => s.playable), isTrue);
    expect(await workingFile.readAsBytes(), beforeBytes);
  });

  test('pinning a mix during replacement cannot leave an obsolete shortcut', () async {
    final original = await shelf.saveMix('Original', MixDraft());
    final result = shelf.replaceNamedMix(original.id, 'New', MixDraft()..timer = 60);
    final attemptedPin = shelf.pin(original.id).then((_) => true).onError<FormatException>((_, _) => false);
    final updated = await result;
    final pinnedOriginalBeforeReplace = await attemptedPin;
    expect(
      (await shelf.pinned()).map((session) => session.id),
      pinnedOriginalBeforeReplace ? [updated.id] : isEmpty,
    );
  });

  test('mix edits refuse externally named and wrong-recipe targets', () async {
    final local = await shelf.saveMix('Imported-looking copy', MixDraft());
    final dir = Directory('${source.path}/session-packs/${local.id}');
    final foreignId = 'f' * 64;
    final imported = await dir.rename('${dir.parent.path}/$foreignId');
    final file = File('${imported.path}/session.json');
    final before = await file.readAsBytes();
    await expectLater(shelf.replaceNamedMix(foreignId, 'Overwrite', MixDraft()),
        throwsFormatException);
    final named = await shelf.saveTimeline(timeline('Local timeline'));
    await expectLater(shelf.replaceNamedMix(named.id, 'Convert', MixDraft()),
        throwsFormatException);
    expect(await file.readAsBytes(), before);
    expect((await shelf.load(named.id)).recipe!.timeline, isNotNull);
  });

  test(
    'missing source or recipe returns an unavailable pin without losing it',
    () async {
      final first = await shelf.saveTimeline(timeline('First'));
      await shelf.pin(first.id);
      await clip.delete();
      final stale = (await shelf.pinned()).single;
      expect(stale.title, 'First');
      expect(stale.playable, isFalse);
      expect(stale.missingKeys, {metadata.key});
      await expectLater(
        shelf.saveTimeline(timeline('Second')),
        throwsFormatException,
      );
      await File('${source.path}/session-packs/${first.id}/session.json')
          .delete();
      expect((await shelf.pinned()).single.recipe, isNull);
      expect((await shelf.load(first.id)).playable, isFalse);
      await shelf.unpin(first.id);
      expect(await shelf.pinned(), isEmpty);
    },
  );

  test(
    'an unsaved draft cannot bypass managed presence or delete a saved source',
    () async {
      await expectLater(
        shelf.saveTimeline(timeline('First'), media: []),
        throwsFormatException,
      );
      final item = (await library.list()).single;
      final first = await shelf.saveTimeline(timeline('First'));
      final second = await shelf.saveTimeline(timeline('Second'));
      await expectLater(
        RecordingRemoval(library).remove(item),
        throwsA(
          isA<AudioInUse>()
              .having((e) => e.message, 'message', contains('a saved session “First”'))
              .having(
                (e) => e.sessions,
                'all blocking named sessions',
                [
                  (id: first.id, title: 'First', imported: false),
                  (id: second.id, title: 'Second', imported: false),
                ],
              ),
        ),
      );
      await File('${source.path}/session-packs/${first.id}/session.json')
          .writeAsString('{');
      await expectLater(
        RecordingRemoval(library).remove(item),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('Could not verify saved sessions'),
          ),
        ),
      );
      expect(await clip.exists(), isTrue);
    },
  );

  test(
    'preserves exact mix playback fields and validates cover round trip',
    () async {
      final canvas = ui.PictureRecorder();
      ui.Canvas(canvas)
          .drawPaint(ui.Paint()..color = const ui.Color(0xff664488));
      final picture = canvas.endRecording();
      final image = await picture.toImage(2, 2);
      final raw = (await image.toByteData(format: ui.ImageByteFormat.png))!;
      final cover = portablePngFromEncodedPixels(raw);
      image.dispose();
      picture.dispose();
      final draft = MixDraft()
        ..files[2] = metadata.key
        ..gains[2] = .87
        ..offset = 3
        ..timer = 10;
      final saved = await shelf.saveMix(
        ' My recorded lines ',
        draft,
        artwork: cover,
      );
      expect(saved.title, 'My recorded lines');
      expect(saved.artwork, cover);
      expect((await shelf.list()).single.artwork, isNull);
      final loaded = await shelf.load(saved.id);
      expect(loaded.artwork, cover);
      expect(loaded.recipe!.mix.encode(), draft.encode());
      expect(loaded.recipe!.included, isEmpty);
      final replacement = await shelf.replaceNamedMix(saved.id, 'New name', draft);
      expect((await shelf.load(replacement.id)).artwork, cover);
      await File('${source.path}/session-packs/${replacement.id}/artwork/cover.png')
          .writeAsBytes([1]);
      expect((await shelf.load(replacement.id)).artwork, isNull);
      expect((await shelf.load(replacement.id)).playable, isTrue);
    },
  );

  test(
    'portable native backup restores recipes and exact chosen pin order',
    () async {
      final first = await shelf.saveTimeline(timeline('First'));
      final second = await shelf.saveTimeline(timeline('Second'));
      final third = await shelf.saveTimeline(timeline('Unpinned'));
      await shelf.pin(second.id);
      await shelf.pin(first.id);
      expect(
        await shelf.movePin([second.id, first.id], first.id, earlier: true),
        isTrue,
      );
      Future<double> inspect(String path) async => 8;
      final backup = await prepareNativeBackup(
        source: source,
        workParent: scratch,
        inspectAudio: inspect,
      );
      addTearDown(backup.dispose);
      final restore = await prepareNativeRestore(
        archive: backup.file,
        target: installed,
        workParent: scratch,
        inspectAudio: inspect,
      );
      addTearDown(restore.dispose);
      await restore.apply();
      final restoredShelf = MorningSessionStore(ManagedLibrary(installed));
      final pinned = await restoredShelf.pinned();
      expect(pinned.map((s) => s.id), [first.id, second.id]);
      expect(pinned.every((s) => s.playable), isTrue);
      expect((await restoredShelf.list()).map((s) => s.id), contains(third.id));
      expect(await Directory('${installed.path}/media').list().length, 2);

      // Appends only incoming pins unknown locally; keeps the local pin order.
      await restoredShelf.unpin(second.id);
      await restoredShelf.pin(third.id);
      final targetRecords = WebBackupStore(installed);
      final review = await targetRecords.reviewNativeRestore(
        await WebBackupStore(source).load(),
      );
      await targetRecords.applyNativeRestore(review);
      expect((await restoredShelf.pinned()).map((s) => s.id), [
        first.id,
        third.id,
        second.id,
      ]);
      expect(
        () => WebBackup.parse(
          jsonEncode({
            'schema': 2,
            'records': <Object?>[],
            'flags': <Object?>[],
            'nativeMorningPins': [first.id],
          }),
        ),
        throwsFormatException,
      );
    },
  );
}
