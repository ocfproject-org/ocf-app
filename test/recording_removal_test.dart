// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/portable_store_access.dart';
import 'package:ocf_preview/recording_removal.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  late Directory root;
  late ManagedLibrary library;
  final clip = LocalAudio(
    'a' * 64,
    'wav',
    'QA narration',
    MediaRole.narration,
    1,
  );
  late File audio, metadata;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-removal-test-');
    library = ManagedLibrary(root);
    final media = await Directory('${root.path}/media').create();
    audio = await File('${media.path}/${clip.key}').writeAsBytes([1, 2, 3]);
    metadata = await File('${audio.path}.json')
        .writeAsString(jsonEncode(clip.toJson()));
  });
  tearDown(() async => root.delete(recursive: true));

  test('deletes only the selected managed copy and its metadata', () async {
    final original = await File('${root.path}/unmanaged-original.wav')
        .writeAsBytes([1, 2, 3]);
    await RecordingRemoval(library).remove((await library.list()).single);
    expect(await audio.exists(), isFalse);
    expect(await metadata.exists(), isFalse);
    expect(await original.readAsBytes(), [1, 2, 3]);
    expect(await library.list(), isEmpty);
  });

  test(
    'backup excludes audio mutations and repairs even inside its zone',
    () async {
      final draftFolder = await Directory('${root.path}/recording-drafts')
          .create();
      final draft = await File('${draftFolder.path}/take.wav')
          .writeAsBytes([4]);
      final marker = await metadata.rename('${metadata.path}.pending-delete');
      await PortableStoreAccess.exclusive(root, () async {
        final busy = throwsA(isA<PortableStoreBusy>());
        await expectLater(library.list(), busy);
        await expectLater(library.rename(clip, 'Replacement'), busy);
        await expectLater(RecordingRemoval(library).remove(clip), busy);
        await expectLater(
          library.saveRecording(draft, 'Pending', MediaRole.narration, null),
          busy,
        );
        expect(await marker.exists(), isTrue);
        expect(await metadata.exists(), isFalse);
        expect(await audio.readAsBytes(), [1, 2, 3]);
        expect(await draft.readAsBytes(), [4]);
      });
      expect((await library.list()).single.title, clip.title);
      expect(await marker.exists(), isFalse);
      expect((await library.rename(clip, 'Replacement')).title, 'Replacement');
    },
  );

  test('blocks saved mix and then accepted template take', () async {
    final mix = MixDraft()..files[2] = clip.key;
    await mix.save(root);
    Future<void> blockedBy(String reason) => expectLater(
      RecordingRemoval(library).remove(clip),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains(reason),
        ),
      ),
    );
    await blockedBy('saved mix');
    await MixDraft().save(root);
    final prompt = personalPrompt(
      resource: 'hplus.shared.practice',
      locale: 'en-US',
      sourceRevision: 'c' * 64,
      wording: 'Synthetic text',
    );
    await PersonalTakeIndex(root).accept(prompt, clip);
    await blockedBy('accepted template take');
    expect(await audio.exists(), isTrue);
    expect(await metadata.exists(), isTrue);
  });

  test('blocks building block, open mix and corrupt reference index', () async {
    final segment = SessionSegment(
      title: 'Block',
      bedKey: clip.key,
      voices: [],
      fixedFrames: 1000,
    );
    final timeline = SessionTimeline(title: 'Old session', blocks: []);
    await TimelineStore(root).write(timeline, [segment]);
    await expectLater(
      RecordingRemoval(library).remove(clip),
      throwsFormatException,
    );
    await TimelineStore(root).write(timeline, []);
    await expectLater(
      RecordingRemoval(library).remove(clip, openMix: {clip.key}),
      throwsFormatException,
    );
    await File('${root.path}/saved-mix.json').writeAsString('[]');
    await expectLater(
      RecordingRemoval(library).remove(clip),
      throwsFormatException,
    );
    expect(await metadata.exists(), isTrue);
  });

  test('blocks identical payload in an imported pack', () async {
    final pack = await Directory('${root.path}/session-packs/${'d' * 64}/media')
        .create(recursive: true);
    await File('${pack.path}/${clip.key}').writeAsBytes([1, 2, 3]);
    await expectLater(
      RecordingRemoval(library).remove(clip),
      throwsFormatException,
    );
    expect(await audio.exists(), isTrue);
  });

  test('recovers interrupted deletion without orphaning valid audio', () async {
    final pending = '${metadata.path}.pending-delete';
    await metadata.rename(pending);
    expect((await library.list()).single.key, clip.key);
    expect(await metadata.exists(), isTrue);
    await metadata.rename(pending);
    await audio.delete();
    expect(await library.list(), isEmpty);
    expect(await File(pending).exists(), isFalse);
  });
}
