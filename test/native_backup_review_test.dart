// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/affirmation_track.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/imported_learning.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/native_backup_restore.dart';
import 'package:ocf_preview/native_backup_review.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/native_backup_snapshot.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  late Directory scratch, source, work, target;
  late PersonalTakeIndex targetTakes;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp(
      'ocf-semantic-backup-test-',
    );
    source = await Directory('${scratch.path}/source').create();
    work = await Directory('${scratch.path}/work').create();
    target = await Directory('${scratch.path}/target').create();
    targetTakes = PersonalTakeIndex(target);
  });
  tearDown(() => scratch.delete(recursive: true));

  Uint8List wav({int sample = 0}) {
    const size = 16000;
    final bytes = Uint8List(44 + size);
    final header = ByteData.sublistView(bytes);
    void four(int position, String name) =>
        bytes.setRange(position, position + 4, ascii.encode(name));
    void i32(int position, int number) =>
        header.setUint32(position, number, Endian.little);
    void i16(int position, int number) =>
        header.setUint16(position, number, Endian.little);
    four(0, 'RIFF');
    i32(4, 36 + size);
    four(8, 'WAVE');
    four(12, 'fmt ');
    i32(16, 16);
    i16(20, 1);
    i16(22, 1);
    i32(24, 8000);
    i32(28, 16000);
    i16(32, 2);
    i16(34, 16);
    four(36, 'data');
    i32(40, size);
    i16(44, sample);
    return bytes;
  }

  Future<LocalAudio> voice({
    Directory? root,
    int sample = 0,
    double duration = 1,
    MediaRole role = MediaRole.narration,
  }) async {
    final bytes = wav(sample: sample);
    final item = LocalAudio(
      sha256.convert(bytes).toString(),
      'wav',
      'Synthetic voice',
      role,
      duration,
    );
    final folder = await Directory('${(root ?? source).path}/media')
        .create(recursive: true);
    final file = await File('${folder.path}/${item.key}').writeAsBytes(bytes);
    await File('${file.path}.json').writeAsString(jsonEncode(item.toJson()));
    return item;
  }

  test(
    'backup checks identical audio only once but reviews every copy',
    () async {
      final original = await voice(sample: 1000);
      final package = Directory('${source.path}/session-packs/${'d' * 64}');
      final packaged = await voice(root: package, sample: 1000);
      expect(packaged.key, original.key);
      final mix = MixDraft()..files[0] = original.key;
      final recipe = PackRecipe(
        'Uses bundled audio',
        mix,
        [original],
        {original.key},
      );
      await File('${package.path}/session.json')
          .writeAsString(jsonEncode(recipe.encode()));
      var decodes = 0;
      final progress = <BackupExportProgress>[];
      final backup = await prepareNativeBackup(
        source: source,
        workParent: work,
        onProgress: progress.add,
        inspectAudio: (_) async {
          decodes++;
          return 1;
        },
      );
      expect(decodes, 1);
      expect(progress.last.completed, 2);
      expect(progress.last.total, 2);
      expect(backup.sessions, 1);
      final read = await NativeBackupArchive.read(
        archive: backup.file,
        workParent: work,
      );
      expect(
        read.inventory.entries['media/${original.key}'],
        read
            .inventory
            .entries['session-packs/${'d' * 64}/media/${original.key}'],
      );
      await read.stage.delete(recursive: true);
      await backup.dispose();

      await voice(root: package, sample: 1000, duration: 2);
      await expectLater(
        prepareNativeBackup(
          source: source,
          workParent: work,
          inspectAudio: (_) async => 1,
        ),
        throwsFormatException,
      );
      expect(await work.list().toList(), isEmpty);
    },
  );

  test('all categories restore a playable My Morning affirmation pin and its original WAV', () async {
    final clip = await voice(sample: 701, role: MediaRole.affirmation);
    final before = await File('${source.path}/media/${clip.key}').readAsBytes();
    final shelf = MorningSessionStore(ManagedLibrary(source));
    final saved = await shelf.saveTimeline(
      buildAffirmationTrack(title: 'Morning voice', voice: clip),
    );
    await shelf.pin(saved.id);
    final store = WebBackupStore(source);
    final id = await store.saveCustomAffirmation(
      text: 'My restored script',
      category: 'letting-go',
    );
    await store.saveRoutine([], [], affirmationDraft: [id]);
    final everything = BackupCategory.values.toSet();
    final backup = await prepareNativeBackup(
      source: source,
      workParent: work,
      categories: everything,
      inspectAudio: (_) async => 1,
    );
    final restored = await prepareSelectedNativeRestore(
      archive: backup.file,
      target: target,
      workParent: work,
      categories: everything,
      inspectAudio: (_) async => 1,
    );
    final newShelf = MorningSessionStore(ManagedLibrary(target));
    expect(await newShelf.pinned(), isEmpty);
    await restored.apply();
    final pin = (await newShelf.pinned()).single;
    expect(pin.id, saved.id);
    expect(pin.playable, isTrue);
    expect(pin.recipe!.timeline!.sources, {clip.key});
    expect(
      await File('${target.path}/media/${clip.key}').readAsBytes(),
      before,
    );
    final imported = await WebBackupStore(target).load();
    expect(nativeMorningAffirmations(imported), [id]);
    expect(nativePracticeConsent(imported), isNull);
    await restored.dispose();
    await backup.dispose();
  });

  test('session-only round trip carries its WAV but no unrelated reusable take or index', () async {
    final used = await voice(sample: 1000);
    final unrelated = await voice(sample: 2000);
    final keepIndex = PersonalTakeIndex(source);
    for (final (n, audio) in [(1, used), (2, unrelated)]) {
      await keepIndex.accept(
        personalPrompt(
          resource: 'hplus.shared.voice-${n}',
          locale: 'en-US',
          sourceRevision: 'a' * 64,
          wording: 'Synthetic recording ${n}',
        ),
        audio,
      );
    }
    final mix = MixDraft()..files[0] = used.key;
    final recipe = PackRecipe('Shares needed audio', mix, [used], {});
    final relative = 'session-packs/${'b' * 64}/session.json';
    final session = File('${source.path}/$relative');
    await session.parent.create(recursive: true);
    await session.writeAsString(jsonEncode(recipe.encode()));
    final probe = <String>[];
    final backup = await prepareNativeBackup(
      source: source,
      workParent: work,
      categories: {BackupCategory.sessions},
      maxStagedBytes: 24 * 1024,
      inspectAudio: (path) async {
        probe.add(File(path).uri.pathSegments.last);
        return 1;
      },
    );
    expect(probe, [used.key]);
    expect(backup.sessions, 1);
    expect(backup.reusableTakes, 0);
    expect(backup.unresolvedMedia, 0);
    final read = await NativeBackupArchive.read(
      archive: backup.file,
      workParent: work,
    );
    expect(
      read.inventory.entries.keys,
      unorderedEquals([
        relative,
        'media/${used.key}',
        'media/${used.key}.json',
      ]),
    );
    await read.stage.delete(recursive: true);
    final ready = await prepareSelectedNativeRestore(
      archive: backup.file,
      target: target,
      workParent: work,
      categories: {BackupCategory.sessions},
      inspectAudio: (_) async => 1,
    );
    expect(ready.sessions, 1);
    expect(ready.unresolvedMedia, 0);
    expect(await target.list().length, 0);
    await ready.apply();
    final bytes = await File('${target.path}/media/${used.key}').readAsBytes();
    expect(bytes, wav(sample: 1000));
    final moved = PackRecipe.decode(
      jsonDecode(await File('${target.path}/$relative').readAsString())
          as Map<String, Object?>,
    );
    expect(moved.media.single.key, used.key);
    expect(await targetTakes.read(), isEmpty);
    expect(
      await File('${target.path}/media/${unrelated.key}').exists(),
      isFalse,
    );
    expect(await keepIndex.read(), hasLength(2));
    await ready.dispose();
    await backup.dispose();
  });

  test(
    'reviews known settings/take and surfaces a reference-only session source',
    () async {
      final item = await voice();
      final prompt = personalPrompt(
        resource: 'hplus.shared.test-take',
        locale: 'en-US',
        sourceRevision: 'a' * 64,
        wording: 'Test only',
      );
      await PersonalTakeIndex(source).accept(prompt, item);
      await File('${source.path}/appearance-v1.txt').writeAsString('light\n');
      final missing = LocalAudio(
        'e' * 64,
        'mp3',
        'Not included',
        MediaRole.ambience,
        2,
      );
      final mix = MixDraft()..files[0] = missing.key;
      final pack = PackRecipe('Reference only', mix, [missing], {});
      final dir = await Directory('${source.path}/session-packs/${'b' * 64}')
          .create(recursive: true);
      await File('${dir.path}/session.json')
          .writeAsString(jsonEncode(pack.encode()));
      final captured = await NativeBackupSnapshot.capture(
        source: source,
        workParent: work,
      );
      final result = await reviewNativeBackup(
        stage: captured.stage,
        inventory: captured.inventory,
        destinationTakes: targetTakes,
        inspectAudio: (_) async => 1,
      );
      expect(result.sessions, 1);
      expect(result.takes.additions[prompt]?.audio, item.key);
      expect(result.unresolvedMedia, {missing.key});
      expect(await target.list().length, 0);
    },
  );

  test(
    'a valid checksum does not legitimize bad settings or duration',
    () async {
      final appearance = await File('${source.path}/appearance-v1.txt')
          .writeAsString('unknown');
      var captured = await NativeBackupSnapshot.capture(
        source: source,
        workParent: work,
      );
      await expectLater(
        reviewNativeBackup(
          stage: captured.stage,
          inventory: captured.inventory,
          destinationTakes: targetTakes,
          inspectAudio: (_) async => 1,
        ),
        throwsFormatException,
      );
      await appearance.writeAsString('dark\n');
      await voice(duration: 2);
      captured = await NativeBackupSnapshot.capture(
        source: source,
        workParent: work,
      );
      await expectLater(
        reviewNativeBackup(
          stage: captured.stage,
          inventory: captured.inventory,
          destinationTakes: targetTakes,
          inspectAudio: (_) async => 1,
        ),
        throwsFormatException,
      );
      expect(await target.list().length, 0);
    },
  );

  test('real native decoder checks a synthetic PCM WAV when enabled', () async {
    await voice();
    final captured = await NativeBackupSnapshot.capture(
      source: source,
      workParent: work,
    );
    final checked = await reviewNativeBackup(
      stage: captured.stage,
      inventory: captured.inventory,
      destinationTakes: targetTakes,
    );
    expect(checked.unresolvedMedia, isEmpty);
  }, skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1');
  TakePrompt cue(String suffix) => personalPrompt(
    resource: 'hplus.shared.$suffix',
    locale: 'en-US',
    sourceRevision: 'a' * 64,
    wording: 'Test only',
  );

  Future<void> webFixture(Directory root, String name) async {
    final backup = WebBackup.parse(
      await File('test/fixtures/web-migration/$name.json').readAsString(),
    );
    final store = WebBackupStore(root);
    await store.apply(await store.preview(backup));
  }

  Future<void> verifyRoundTrip(BackupAudioProbe probe) async {
    final item = await voice();
    final local = await voice(root: target, sample: 5);
    final unused = cue('unused-take');
    final shared = cue('second-use');
    final conflicting = cue('keep-local');
    final prefs = 'appearance-v1.txt';
    await PersonalTakeIndex(source).accept(unused, item);
    await PersonalTakeIndex(source).accept(shared, item);
    await PersonalTakeIndex(source).accept(conflicting, item);
    await targetTakes.accept(conflicting, local);
    await File('${source.path}/$prefs').writeAsString('light');
    await File('${target.path}/$prefs').writeAsString('dark');
    await webFixture(source, 'private-library-v5');
    await webFixture(target, 'site-preferences-v1');
    final recording = OfficialAudio.browse(
      await File('assets/catalog/catalog.json').readAsBytes(),
    ).first;
    final practices = WebBackupStore(source);
    await practices.setPracticeCounting(true);
    final consent = nativePracticeConsent(await practices.load())!;
    for (var i = 1; i <= 2; i++) {
      await practices.recordPracticeCompletion(
        recording,
        eventId: '$i'.padLeft(32, '0'),
        consent: consent,
      );
    }

    final nativeSite = (await WebBackupStore(target).load())['site'];
    final offer = await prepareNativeBackup(
      source: source,
      workParent: work,
      inspectAudio: probe,
    );
    expect(offer.reusableTakes, 3);
    final reopened = await NativeBackupArchive.read(
      archive: offer.file,
      workParent: work,
    );
    await offer.dispose();
    Future<NativeBackupRestore> prepare() => NativeBackupRestore.review(
      stage: reopened.stage,
      inventory: reopened.inventory,
      target: target,
      inspectAudio: probe,
    );
    final review = await prepare();
    expect(review.takes.conflicts.keys, [conflicting]);
    expect(review.takes.additions.keys, [unused, shared]);
    expect(await targetTakes.read(), {conflicting: local.key});
    expect(await File('${target.path}/media/${item.key}').exists(), isFalse);
    final result = await review.apply();
    expect(result.takes, 2);
    expect(result.files, 2);
    expect(await File('${target.path}/$prefs').readAsString(), 'dark');
    expect(await targetTakes.read(), {
      conflicting: local.key,
      unused: item.key,
      shared: item.key,
    });
    final installedWeb = await WebBackupStore(target).load();
    expect(
      installedWeb['records'],
      (await WebBackupStore(source).load())['records'],
    );
    expect(installedWeb['site'], nativeSite);
    expect(nativePracticeConsent(installedWeb), isNull);
    expect(ImportedLearning(installedWeb).completedPractices(recording), 2);

    expect(await File('${target.path}/media/${item.key}').readAsBytes(), wav());
    expect((await (await prepare()).apply()).files, 0);
    expect(
      ImportedLearning(await WebBackupStore(target).load())
          .completedPractices(recording),
      2,
    );

    expect(await Directory('${target.path}/media').list().length, 4);
  }

  test(
    'archive round trip restores reusable takes and website data without replacing local data',
    () => verifyRoundTrip((_) async => 1),
  );

  test(
    'archive round trip verifies reusable takes with the Linux decoder',
    () => verifyRoundTrip(probeBackupAudio),
    skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
  );

  test(
    'invalid local media cannot be linked by an accepted index change',
    () async {
      final item = await voice();
      await PersonalTakeIndex(source).accept(cue('not-linked'), item);
      final occupied = await voice(root: target, role: MediaRole.ambience);
      expect(occupied.key, item.key);
      await File('${source.path}/appearance-v1.txt').writeAsString('light');
      await webFixture(source, 'private-library-v5');
      final snapshot = await NativeBackupSnapshot.capture(
        source: source,
        workParent: work,
      );
      final review = await NativeBackupRestore.review(
        stage: snapshot.stage,
        inventory: snapshot.inventory,
        target: target,
        inspectAudio: (_) async => 1,
      );
      await expectLater(review.apply(), throwsFormatException);
      expect(await File('${target.path}/appearance-v1.txt').exists(), isFalse);
      expect(
        await File('${target.path}/website-library.json').exists(),
        isFalse,
      );
      expect(await targetTakes.read(), isEmpty);
      final local = await File('${target.path}/media/${item.key}.json')
          .readAsString();
      expect(
        LocalAudio.fromJson(jsonDecode(local) as Map<String, Object?>).role,
        MediaRole.ambience,
      );
    },
  );
}
