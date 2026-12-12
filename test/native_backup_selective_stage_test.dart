// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/native_backup_selective_stage.dart';

void main() {
  late Directory scratch, source, work;
  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-selective-stage-');
    source = await Directory('${scratch.path}/data').create();
    work = await Directory('${scratch.path}/work').create();
  });
  tearDown(() => scratch.delete(recursive: true));

  Future<String> media(String title, int size) async {
    final bytes = Uint8List.fromList(List.generate(size, (i) => i % 251));
    final hash = sha256.convert(bytes).toString();
    final key = '$hash.wav';
    final file = File('${source.path}/media/$key');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes);
    await File('${file.path}.json').writeAsString(
      jsonEncode({
        'sha256': hash,
        'format': 'wav',
        'title': title,
        'role': 'narration',
        'seconds': 1.0,
        'origin': 'templateTake',
      }),
    );
    return key;
  }

  Future<void> take(String key) async {
    await File('${source.path}/personal-accepted-takes.json').writeAsString(
      jsonEncode({
        'schemaVersion': 1,
        'takes': [
          {
            'resource': 'hplus.shared.test-voice',
            'locale': 'en-US',
            'sourceRevision': 'a' * 64,
            'wordingRevision': 'b' * 64,
            'audio': key,
          },
        ],
      }),
    );
  }

  Future<PreparedNativeBackup> write() => prepareNativeBackup(
    source: source,
    workParent: work,
    // The bytes exercise archival selection, not playback/decoding.
    inspectAudio: (_) async => 1.0,
  );

  test(
    'legacy take index can select earlier media under the scratch limit',
    () async {
      final chosen = await media('Selected take', 256);
      final unrelated = await media('Unused recording', 1 << 20);
      await take(chosen);
      final archive = await write();
      expect(archive.bytes, greaterThan(1 << 20));
      final staged = await stageSelectedBackupFile(
        archive: archive.file,
        workParent: work,
        categories: {BackupCategory.voice},
        maxStagedBytes: 4096,
      );
      expect(staged.inventory.entries.keys, [
        'media/$chosen',
        'media/$chosen.json',
        'personal-accepted-takes.json',
      ]);
      expect(await File('${staged.stage.path}/media/$chosen').length(), 256);
      expect(
        await File('${staged.stage.path}/media/$unrelated').exists(),
        isFalse,
      );
      await staged.inventory.verifyStage(staged.stage);
      expect(
        await work
            .list()
            .where((f) => f is Directory && f.path.contains('ocf-backup-read-'))
            .length,
        1,
      );
    },
  );

  test(
    'a different valid second archive cannot change the reviewed selection',
    () async {
      final first = await media('First take', 256);
      final second = await media('Second take', 512);
      await take(first);
      final a = await write();
      await take(second);
      final b = await write();
      final input = _ReopenedFile(a.file, b.file);
      await expectLater(
        stageSelectedBackupFile(
          archive: input,
          workParent: work,
          categories: {BackupCategory.voice},
          maxStagedBytes: 4096,
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('changed between reads'),
          ),
        ),
      );
      expect(
        await work
            .list()
            .where((f) => f is Directory && f.path.contains('ocf-backup-read-'))
            .length,
        0,
      );
      expect(await source.list().length, 2);
    },
  );
}

/// The path itself stays valid but every open can get a different payload.
class _ReopenedFile implements File {
  _ReopenedFile(this.first, this.second);
  final File first, second;
  int opens = 0;

  @override
  String get path => first.path;

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) =>
      (++opens == 1 ? first : second).open(mode: mode);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
