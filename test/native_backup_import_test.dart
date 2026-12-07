// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/morning_cue_catalog.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/portable_store_access.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  late Directory scratch, source, target, work;
  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-backup-open-');
    source = await Directory('${scratch.path}/source').create();
    target = await Directory('${scratch.path}/target').create();
    work = await Directory('${scratch.path}/work').create();
    await File('${source.path}/appearance-v1.txt').writeAsString('dark\n');
  });
  tearDown(() => scratch.delete(recursive: true));

  test(
    'portable archive keeps mixed cue order and origin without learning',
    () async {
      final catalog = File('assets/practice/morning-cues.json')
          .readAsStringSync();
      final choices = parseMorningCues(catalog, {});
      final originals = choices.where(
        (choice) => choice.row['kind'] == 'hplus',
      );
      final routine = [
        newMorningCue(
          originals.singleWhere((choice) => choice.text == 'Plus Focus'),
        ),
        newMorningCue(
          choices.firstWhere((choice) => choice.row['kind'] == 'function'),
        ),
        for (final choice in originals.where(
          (choice) => choice.text == 'Plus Recall',
        ))
          newMorningCue(choice),
      ];
      final origin = WebBackupStore(source);
      await origin.saveRoutine([], routine);
      final made = await prepareNativeBackup(
        source: source,
        workParent: scratch,
      );
      addTearDown(made.dispose);
      final review = await prepareNativeRestore(
        archive: made.file,
        target: target,
        workParent: work,
      );
      expect((await WebBackupStore(target).load())['routine'], isEmpty);
      await review.apply();
      await review.dispose();
      final relocated = await WebBackupStore(target).load();
      expect(relocated['routine'], routine);
      expect(relocated['records'], isEmpty);
      expect(relocated['flags'], isEmpty);
      final file = File('${target.path}/website-library.json');
      final bytes = await file.readAsBytes();
      final again = await prepareNativeRestore(
        archive: made.file,
        target: target,
        workParent: work,
      );
      await again.apply();
      await again.dispose();
      expect(await file.readAsBytes(), bytes);
    },
  );

  test(
    'cancel review, then reopen and explicitly apply to a fresh root',
    () async {
      final made = await prepareNativeBackup(
        source: source,
        workParent: scratch,
      );
      final picked = await made.file.copy('${scratch.path}/picked.ocfbackup');
      final bytes = await picked.readAsBytes();
      await made.dispose();
      Future<PreparedNativeRestore> open() => prepareNativeRestore(
        archive: picked,
        target: target,
        workParent: work,
      );
      final first = await open();
      expect(first.groups, hasLength(1));
      expect(await target.list().isEmpty, isTrue);
      await first.dispose();
      expect(await work.list().isEmpty, isTrue);
      expect(await target.list().isEmpty, isTrue);
      await expectLater(first.apply(), throwsFormatException);
      final accepted = await open();
      expect(await target.list().isEmpty, isTrue);
      await expectLater(
        accepted.apply(cancelled: () => true),
        throwsA(isA<NativeBackupCancelled>()),
      );
      expect(await target.list().isEmpty, isTrue);
      final operation = accepted.apply();
      await expectLater(accepted.dispose(), throwsA(isA<PortableStoreBusy>()));
      expect((await operation).files, 1);
      await expectLater(accepted.apply(), throwsFormatException);
      await accepted.dispose();
      expect(await work.list().isEmpty, isTrue);
      expect(
        await File('${target.path}/appearance-v1.txt').readAsString(),
        'dark\n',
      );
      expect(await picked.readAsBytes(), bytes);
    },
  );

  test(
    'invalid input or a changed destination never overwrites existing data',
    () async {
      final made = await prepareNativeBackup(
        source: source,
        workParent: scratch,
      );
      final corrupt = await File('${scratch.path}/bad.ocfbackup')
          .writeAsString('bad');
      Future<PreparedNativeRestore> open(File file) =>
          prepareNativeRestore(archive: file, target: target, workParent: work);
      await expectLater(open(corrupt), throwsFormatException);
      expect(await work.list().isEmpty, isTrue);
      final prepared = await open(made.file);
      final setting = await File('${target.path}/appearance-v1.txt')
          .writeAsString('light\n');
      await expectLater(prepared.apply(), throwsFormatException);
      expect(await setting.readAsString(), 'light\n');
      await prepared.dispose();
      expect(await work.list().isEmpty, isTrue);
      expect(await corrupt.readAsString(), 'bad');
    },
  );
}
