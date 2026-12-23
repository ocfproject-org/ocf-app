// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_export.dart';

void main() {
  late Directory scratch, source, work;
  late File original, independent;
  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-export-flow-');
    source = await Directory('${scratch.path}/data').create();
    work = await Directory('${scratch.path}/work').create();
    original = await File('${source.path}/appearance-v1.txt')
        .writeAsString('dark\n');
    independent = await File('${work.path}/previous.ocfbackup')
        .writeAsString('untouched fixture');
  });
  tearDown(() => scratch.delete(recursive: true));

  test('suggested name distinguishes same-day backups without forbidden characters', () {
    final time = DateTime(2026, 12, 20, 15, 34, 9);
    expect(
      nativeBackupFilename(time, selective: false),
      'OCF-backup-2026-12-20_15-34-09.ocfbackup',
    );
    expect(
      nativeBackupFilename(time, selective: true),
      'OCF-selected-backup-2026-12-20_15-34-09.ocfbackup',
    );
    expect(
      nativeBackupFilename(
        time.add(const Duration(seconds: 1)),
        selective: false,
      ),
      isNot(nativeBackupFilename(time, selective: false)),
    );
  });

  test('returns only a checked private archive and can release it', () async {
    final phases = <BackupExportPhase>[];
    final progress = <BackupExportProgress>[];
    final export = await prepareNativeBackup(
      source: source,
      workParent: work,
      onPhase: phases.add,
      onProgress: progress.add,
    );
    expect(phases, BackupExportPhase.values);
    expect(progress.map((event) => event.phase).toSet(), phases.toSet());
    for (final phase in [
      BackupExportPhase.capturing,
      BackupExportPhase.writing,
      BackupExportPhase.verifying,
    ]) {
      final events = progress.where((event) => event.phase == phase).toList();
      expect(events.first.completed, 0);
      expect(events.last.completed, events.last.total);
      expect(events.last.total, 5);
    }
    expect(export.settings, {BackupPortableSetting.appearance});
    expect(export.file.path, endsWith('/OCF-backup.ocfbackup'));
    expect(await export.file.length(), export.bytes);
    expect(export.sessions, 0);
    expect(export.reusableTakes, 0);
    expect(export.unresolvedMedia, 0);
    expect(await export.file.parent.parent.list().length, 1);
    final read = await NativeBackupArchive.read(
      archive: export.file,
      workParent: scratch,
    );
    expect(
      await File('${read.stage.path}/appearance-v1.txt').readAsString(),
      'dark\n',
    );
    await export.dispose();
    await export.dispose();
    expect(await work.list().map((e) => e.path).toList(), [independent.path]);
    expect(await original.readAsString(), 'dark\n');
  });

  test(
    'semantically invalid local data never yields a saveable backup',
    () async {
      await original.writeAsString('not a theme');
      await expectLater(
        prepareNativeBackup(source: source, workParent: work),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('backup appearance'),
          ),
        ),
      );
      expect(await work.list().map((e) => e.path).toList(), [independent.path]);
      expect(await original.readAsString(), 'not a theme');
      expect(await independent.readAsString(), 'untouched fixture');
    },
  );

  test(
    'cancel in any preparation phase preserves live and prior data',
    () async {
      for (final stopAt in BackupExportPhase.values) {
        var cancel = false;
        await expectLater(
          prepareNativeBackup(
            source: source,
            workParent: work,
            cancelled: () => cancel,
            onPhase: (phase) => cancel = phase == stopAt,
          ),
          throwsA(isA<NativeBackupCancelled>()),
        );
        expect(await work.list().map((e) => e.path).toList(), [
          independent.path,
        ]);
        expect(await original.readAsString(), 'dark\n');
        expect(await independent.readAsString(), 'untouched fixture');
      }
    },
  );
}
