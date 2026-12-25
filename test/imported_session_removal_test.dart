// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/imported_session_removal.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/portable_store_access.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/session_zip.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory scratch, root;
  late ManagedLibrary library;
  late MorningSessionStore shelf;
  late ImportedSessionRemoval remover;
  late LocalAudio voice;
  late File raw;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-remove-pack-test-');
    root = await Directory('${scratch.path}/managed').create();
    library = ManagedLibrary(root);
    shelf = MorningSessionStore(library);
    remover = ImportedSessionRemoval(library);
    raw = await File('${scratch.path}/source.wav').writeAsBytes(_wav());
    voice = LocalAudio(
      (await sha256.bind(raw.openRead()).first).toString(),
      'wav',
      'Private spoken take',
      MediaRole.narration,
      1,
    );
  });
  tearDown(() => scratch.delete(recursive: true));

  Future<String> importCopy(
    String title, {
    bool useImporter = false,
    bool asTimeline = false,
  }) async {
    final document = PackRecipe(
      title,
      asTimeline
          ? (MixDraft()..noise = null)
          : (MixDraft()..files[2] = voice.key),
      [voice],
      {voice.key},
      {},
      asTimeline
          ? SessionTimeline(
              title: title,
              blocks: [
                SessionSegment(
                  title: 'Synthetic voice',
                  voices: [SegmentVoice(voice.key, 0, .8)],
                  fixedFrames: timelineRate,
                ),
              ],
            )
          : null,
    );
    final manifest = await File('${scratch.path}/$title.json')
        .writeAsString(jsonEncode(document.encode()));
    final zip = File('${scratch.path}/$title.zip');
    SessionZip.write(zip, {
      'session.json': manifest,
      'media/${voice.key}': raw,
    }, verifyMediaHashes: true);
    final id = (await sha256.bind(zip.openRead()).first).toString();
    if (useImporter) {
      final preview = await SessionPack.preview(zip, library, zip: true);
      await preview.install(library);
    } else {
      // The portable importer also generates the sidecar after independently
      // decoding each file. The native-backed case below exercises that path.
      final managed = await Directory('${root.path}/session-packs/$id')
          .create(recursive: true);
      SessionZip.extract(zip, managed);
      await File('${managed.path}/media/${voice.key}.json')
          .writeAsString(jsonEncode(voice.toJson()));
    }
    return id;
  }

  test(
    'removing an imported timeline clears only its favorite and pin references',
    () async {
      final id = await importCopy('Imported timeline', asTimeline: true);
      await shelf.favorite(id, true);
      await shelf.pin(id);
      final other = await shelf.saveTimeline(
        SessionTimeline(
          title: 'Other',
          blocks: [
            SessionSegment(
              title: 'Silent',
              voices: const [],
              fixedFrames: timelineRate,
            ),
          ],
        ),
      );
      await shelf.favorite(other.id, true);
      await shelf.pin(other.id);
      final original = File('${scratch.path}/Imported timeline.zip');
      final bytes = await original.readAsBytes();
      await remover.remove(id, openMix: {});
      expect(await shelf.favoriteIds(), {other.id});
      expect(await shelf.pinnedIds(), {other.id});
      expect(await original.readAsBytes(), bytes);
      expect((await shelf.list()).single.id, other.id);
    },
  );

  test(
    'whole copy, not original or another pin, with actual app importer',
    () async {
      final id = await importCopy('External original', useImporter: true);
      final alternate = await shelf.saveMix('Other shortcut', MixDraft());
      await shelf.pin(alternate.id);
      await shelf.pin(id);
      final external = File('${scratch.path}/External original.zip');
      final bytes = await external.readAsBytes();
      expect(await remover.canRemove(id), isTrue);
      await remover.remove(id, openMix: {});
      expect(await external.readAsBytes(), bytes);
      expect(await WebBackupStore(root).morningPins(), [alternate.id]);
      expect(await library.list(), isEmpty);
      expect(await shelf.load(id).then((value) => value.playable), isFalse);
      // The original ZIP is still a complete, reimportable file.
      final preview = await SessionPack.preview(external, library, zip: true);
      await preview.install(library);
      expect((await shelf.load(id)).playable, isTrue);
    },
    skip: Platform.environment['OCF_TEST_IMPORTED_PACK'] != '1',
  );

  test(
    'blocks every exact reference and changes no working data or pins',
    () async {
      final id = await importCopy('Private pack');
      await shelf.pin(id);
      final owned = await shelf.saveMix(
        'Named mix',
        MixDraft()..files[2] = voice.key,
      );
      final segment = SessionSegment(
        title: 'Read aloud',
        voices: [SegmentVoice(voice.key, 0, .8)],
        fixedFrames: timelineRate,
      );
      final timeline = TimelineStore(root);
      await timeline.write(
        SessionTimeline(title: 'Today’s draft', blocks: [segment]),
        [segment],
      );
      final mix = MixDraft()..files[2] = voice.key;
      await mix.save(root);
      final key = personalPrompt(
        resource: 'hplus.test.voice',
        locale: 'en-US',
        sourceRevision: 'a' * 64,
        wording: 'A take',
      );
      await PersonalTakeIndex(root).accept(key, voice);
      final before = await File('${root.path}/session-timeline.json')
          .readAsBytes();
      final packAudio = File(
        '${root.path}/session-packs/$id/media/${voice.key}',
      );
      final bytes = await packAudio.readAsBytes();
      await expectLater(
        remover.remove(id, openMix: {voice.key}),
        throwsA(
          isA<ImportedCopyInUse>()
              .having((e) => e.references.other, 'mixes and takes', {
                'the saved mix',
                'the open mix',
                'an accepted template take',
              })
              .having(
                (e) => e.references.sessions.single.id,
                'exact saved session',
                owned.id,
              )
              .having(
                (e) => e.references.blocks
                    .map((block) => (block.timelineTitle, block.blockTitle))
                    .toList(),
                'working and preset matches',
                [('Today’s draft', 'Read aloud'), (null, 'Read aloud')],
              ),
        ),
      );
      expect(await WebBackupStore(root).morningPins(), [id]);
      expect(
        await File('${root.path}/session-timeline.json').readAsBytes(),
        before,
      );
      expect(await packAudio.readAsBytes(), bytes);
      expect((await MixDraft.load(root))!.encode(), mix.encode());
      expect((await PersonalTakeIndex(root).read())[key], voice.key);
    },
  );

  test('does not trust a corrupt preferred alias; verified alias protects references', () async {
    final id = await importCopy('Selected copy');
    final alternate = await importCopy('Shared alias');
    final snapshot = await shelf.saveMix(
      'Depends on shared media',
      MixDraft()..files[2] = voice.key,
    );
    await shelf.pin(id);
    await shelf.pin(snapshot.id);
    final media = await Directory('${root.path}/media').create();
    final alias = await File('${media.path}/${voice.key}')
        .writeAsString('wrong bytes');
    await File('${alias.path}.json').writeAsString(jsonEncode(voice.toJson()));
    await expectLater(
      remover.remove(id, openMix: {}),
      throwsA(isA<ImportedCopyInUse>()),
    );
    expect(await alias.readAsString(), 'wrong bytes');
    await alias.delete(); // Fixture only: leave the valid imported alias.
    await remover.remove(id, openMix: {voice.key});
    expect(await WebBackupStore(root).morningPins(), [snapshot.id]);
    expect((await shelf.load(snapshot.id)).playable, isTrue);
    expect((await shelf.load(alternate)).playable, isTrue);
    expect(
      await File('${root.path}/session-packs/$alternate/media/${voice.key}')
          .readAsBytes(),
      await raw.readAsBytes(),
    );
  });

  test(
    'rolls back the copy if its pin transaction cannot be written',
    () async {
      final id = await importCopy('Recoverable');
      final pack = Directory('${root.path}/session-packs/$id');
      final libraryFile = await File('${root.path}/website-library.json')
          .writeAsString('{');
      await expectLater(remover.remove(id, openMix: {}), throwsFormatException);
      expect(await libraryFile.readAsString(), '{');
      expect(await pack.exists(), isTrue);
      expect((await shelf.load(id)).playable, isTrue);
    },
  );

  test(
    'refuses unmanaged files, local recipes, and an active store lease',
    () async {
      final id = await importCopy('Unexpected files');
      final other = await shelf.saveMix('Local mix', MixDraft());
      expect(await remover.canRemove(other.id), isFalse);
      final owner = Completer<void>();
      final qualified = Completer<void>();
      final inProgress = PortableStoreAccess.write(root, () async {
        qualified.complete();
        await owner.future;
      });
      await qualified.future;
      try {
        await expectLater(
          remover.remove(id, openMix: {}),
          throwsA(isA<PortableStoreBusy>()),
        );
      } finally {
        owner.complete();
        await inProgress;
      }
      final pack = Directory('${root.path}/session-packs/$id');
      final extra = await File('${pack.path}/do-not-touch.txt')
          .writeAsString('external data');
      expect(await remover.canRemove(id), isFalse);
      await expectLater(remover.remove(id, openMix: {}), throwsFormatException);
      expect(await extra.readAsString(), 'external data');
      expect(await pack.exists(), isTrue);
      expect((await shelf.load(other.id)).playable, isTrue);
    },
  );
}

Uint8List _wav() {
  const frames = 48000;
  final data = ByteData(44 + frames * 2);
  void tag(int offset, String value) =>
      data.buffer.asUint8List(offset, 4).setAll(0, ascii.encode(value));
  tag(0, 'RIFF');
  data.setUint32(4, data.lengthInBytes - 8, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, frames, Endian.little);
  data.setUint32(28, frames * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, frames * 2, Endian.little);
  return data.buffer.asUint8List();
}
