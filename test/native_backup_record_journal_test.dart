// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_record_journal.dart';
import 'package:ocf_preview/native_backup_record_patch.dart';

void main() {
  late Directory root, work, target;
  const takes = NativeBackupRecord.acceptedTakes;
  const web = NativeBackupRecord.websiteLibrary;
  File live(NativeBackupRecord r) => File('${target.path}/${r.fileName}');
  NativeBackupRecordPatch patch(
    NativeBackupRecord r,
    String? before,
    String after,
  ) => NativeBackupRecordPatch(
    record: r,
    beforeBytes: before == null ? null : utf8.encode(before),
    afterBytes: utf8.encode(after),
  );
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-backup-record-journal-');
    work = await Directory('${root.path}/work').create();
    target = await Directory('${root.path}/data').create();
  });
  tearDown(() => root.delete(recursive: true));

  test(
    'rollback restores original bytes and absent records, then becomes inert',
    () async {
      final original = await live(takes).writeAsString('local\n');
      final journal = await NativeBackupRecordJournal.stage(work, [
        patch(takes, 'local\n', 'merged takes'),
        patch(web, null, 'merged library'),
      ]);
      expect(await original.readAsString(), 'local\n');
      expect(await live(web).exists(), isFalse);
      await journal.publish(target);
      expect(await original.readAsString(), 'merged takes');
      expect(await live(web).readAsString(), 'merged library');
      final reopened = await NativeBackupRecordJournal.open(
        work,
        journal.descriptor,
      );
      final rollback = await reopened.prepareRollback(target);
      await rollback();
      expect(await original.readAsString(), 'local\n');
      expect(await live(web).exists(), isFalse);
      await (await reopened.prepareRollback(target))();
      expect(await original.readAsString(), 'local\n');
    },
  );

  test(
    'one published record, one unpublished record, leaves exact originals',
    () async {
      await live(takes).writeAsString('take before');
      await live(web).writeAsString('web before');
      final journal = await NativeBackupRecordJournal.stage(work, [
        patch(takes, 'take before', 'take after'),
        patch(web, 'web before', 'web after'),
      ]);
      var count = 0;
      await expectLater(
        journal.publish(
          target,
          checkpoint: () {
            if (++count == 2) throw StateError('Stop after first publish');
          },
        ),
        throwsStateError,
      );
      expect(await live(takes).readAsString(), 'take after');
      expect(await live(web).readAsString(), 'web before');
      final reopened = await NativeBackupRecordJournal.open(
        work,
        journal.descriptor,
      );
      await (await reopened.prepareRollback(target))();
      expect(await live(takes).readAsString(), 'take before');
      expect(await live(web).readAsString(), 'web before');
    },
  );

  test(
    'unrecognized target or corrupt image refuses rollback before writes',
    () async {
      final journal = await NativeBackupRecordJournal.stage(work, [
        patch(takes, null, 'take after'),
        patch(web, null, 'web after'),
      ]);
      await journal.publish(target);
      await live(web).writeAsString('other edit');
      final reopened = await NativeBackupRecordJournal.open(
        work,
        journal.descriptor,
      );
      await expectLater(
        reopened.prepareRollback(target),
        throwsA(isA<FileSystemException>()),
      );
      expect(await live(takes).readAsString(), 'take after');
      expect(await live(web).readAsString(), 'other edit');
      await File('${work.path}/.restore-records/${takes.fileName}.after')
          .writeAsString('bad bytes!');
      await expectLater(
        NativeBackupRecordJournal.open(work, journal.descriptor),
        throwsA(isA<FileSystemException>()),
      );
      expect(await live(takes).readAsString(), 'take after');
    },
  );
}
