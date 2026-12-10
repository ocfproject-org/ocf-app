// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_desktop_io.dart';
import 'package:ocf_preview/native_backup_export.dart';

void main() {
  late Directory scratch, destination;
  late PreparedNativeBackup backup;
  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-backup-desktop-');
    final source = await Directory('${scratch.path}/source').create();
    destination = await Directory('${scratch.path}/外部').create();
    await File('${source.path}/appearance-v1.txt').writeAsString('dark\n');
    backup = await prepareNativeBackup(source: source, workParent: scratch);
  });
  tearDown(() => scratch.delete(recursive: true));

  test(
    'refuses an existing name and a name occupied during publication',
    () async {
      final file = await File('${destination.path}/occupied.ocfbackup')
          .writeAsString('prior');
      await expectLater(
        saveNativeBackupDesktop(backup: backup, destination: file),
        throwsFormatException,
      );
      expect(await file.readAsString(), 'prior');

      final raced = File('${destination.path}/raced.ocfbackup');
      await expectLater(
        saveNativeBackupDesktop(
          backup: backup,
          destination: raced,
          publish: (_, target) {
            File(target).writeAsStringSync('other writer');
            return -8;
          },
        ),
        throwsFormatException,
      );
      expect(await raced.readAsString(), 'other writer');
      expect(await destination.list().length, 2);
    },
  );

  test('cancel and failed copy clean only the staged sibling', () async {
    final existing = await File('${destination.path}/existing.ocfbackup')
        .writeAsString('old backup');
    final fresh = File('${destination.path}/new.ocfbackup');
    var checks = 0;
    await expectLater(
      saveNativeBackupDesktop(
        backup: backup,
        destination: fresh,
        cancelled: () => ++checks == 2,
      ),
      throwsA(isA<NativeBackupCancelled>()),
    );
    await expectLater(
      saveNativeBackupDesktop(
        backup: backup,
        destination: fresh,
        publish: (_, _) => -1,
      ),
      throwsFormatException,
    );
    expect(await existing.readAsString(), 'old backup');
    expect(await destination.list().map((e) => e.path).toList(), [
      existing.path,
    ]);
  });

  test('rejects a published file that fails read-back verification', () async {
    final fresh = File('${destination.path}/new.ocfbackup');
    await expectLater(
      saveNativeBackupDesktop(
        backup: backup,
        destination: fresh,
        publish: (_, target) {
          File(target).writeAsStringSync('truncated by test provider');
          return 0;
        },
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('could not be verified'),
        ),
      ),
    );
    expect(await fresh.readAsString(), 'truncated by test provider');
    expect(await destination.list().length, 1);
  });

  test(
    'native publish reopens the verified archive at a Unicode destination',
    () async {
      final result = await saveNativeBackupDesktop(
        backup: backup,
        destination: File('${destination.path}/贮存'),
      );
      expect(result.path, endsWith('/贮存.ocfbackup'));
      await backup.dispose();
      final reopened = await NativeBackupArchive.read(
        archive: result,
        workParent: scratch,
      );
      expect(
        await File('${reopened.stage.path}/appearance-v1.txt').readAsString(),
        'dark\n',
      );
      expect(await destination.list().length, 1);
    },
    skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
  );
}
