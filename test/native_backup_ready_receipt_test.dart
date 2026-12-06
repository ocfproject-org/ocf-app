// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/native_backup_inventory.dart';
import 'package:ocf_preview/native_backup_preparation.dart';
import 'package:ocf_preview/native_backup_ready_receipt.dart';

void main() {
  late Directory root, stage;
  late NativeBackupInventory inventory;
  late File marker, setting;

  setUp(() async {
    final temporary = await Directory.systemTemp.createTemp('restore-ready-');
    root = Directory(await temporary.resolveSymbolicLinks());
    stage = await root.createTemp('ocf-backup-read-');
    marker = File('${root.path}/restore-review-ready-v1.json');
    final bytes = utf8.encode('dark\n');
    setting = await File('${stage.path}/appearance-v1.txt').writeAsBytes(bytes);
    inventory = NativeBackupInventory.decode(
      utf8.encode(
        jsonEncode({
          'format': 'ocf-native-backup',
          'version': 1,
          'files': [
            {
              'path': 'appearance-v1.txt',
              'bytes': bytes.length,
              'sha256': sha256.convert(bytes).toString(),
            },
          ],
        }),
      ),
    );
  });
  tearDown(() => root.delete(recursive: true));

  test(
    'new process can load only the exact private stage plus inventory',
    () async {
      final receipt = NativeBackupReadyReceipt(root);
      expect(await receipt.read(), isNull);
      await receipt.publish(stage: stage, inventory: inventory);
      final reopened = (await NativeBackupReadyReceipt(root).read())!;
      expect(reopened.stage.path, stage.path);
      expect(reopened.inventory.entries, inventory.entries);
      await reopened.inventory.verifyStage(reopened.stage);
      await expectLater(
        receipt.publish(stage: stage, inventory: inventory),
        throwsFormatException,
      );
      await setting.writeAsString('pink\n');
      await expectLater(
        reopened.inventory.verifyStage(reopened.stage),
        throwsFormatException,
      );
      expect(await root.list().length, 2);
    },
  );

  test('reopened review is explicit, fresh, and safely retired', () async {
    final receipt = NativeBackupReadyReceipt(root);
    final target = await Directory('${root.path}/target').create();
    final installed = File('${target.path}/appearance-v1.txt');
    expect(await reopenNativeRestore(receipt: receipt, target: target), isNull);
    final offer = await prepareNativeBackup(source: stage, workParent: root);
    final prepared = await prepareNativeRestore(
      archive: offer.file,
      target: target,
      workParent: root,
    );
    await offer.dispose();
    await prepared.retainForReopen(receipt);
    final saved = (await receipt.read())!;
    await prepared.release();
    await expectLater(prepared.apply(), throwsFormatException);
    final other = await root.createTemp('ocf-backup-read-');
    await expectLater(receipt.retire(stage: other), throwsFormatException);
    expect(await other.exists(), isTrue);
    expect(await installed.exists(), isFalse);

    final staged = File('${saved.stage.path}/appearance-v1.txt');
    final original = await staged.readAsBytes();
    await staged.writeAsString('light');
    await expectLater(
      reopenNativeRestore(receipt: receipt, target: target),
      throwsFormatException,
    );
    expect(await staged.exists(), isTrue);
    expect(await marker.exists(), isTrue);
    expect(await installed.exists(), isFalse);

    await staged.writeAsBytes(original);
    // Initial review, inventory start, entry, then the streamed file chunk.
    var checks = 0;
    await expectLater(
      reopenNativeRestore(
        receipt: receipt,
        target: target,
        cancelled: () => ++checks >= 4,
      ),
      throwsA(isA<NativeBackupCancelled>()),
    );
    expect(checks, 4);
    expect(await marker.exists(), isTrue);
    expect(await staged.exists(), isTrue);
    expect(await installed.exists(), isFalse);
    await installed.writeAsString('light');
    final reopened = (await reopenNativeRestore(
      receipt: receipt,
      target: target,
    ))!;
    expect(await installed.readAsString(), 'light');
    final result = await reopened.apply();
    expect(result.files, 0);
    expect(await installed.readAsString(), 'light');
    await reopened.dispose();
    expect(await receipt.read(), isNull);
    expect(await saved.stage.exists(), isFalse);
    expect(await other.exists(), isTrue);
    expect(await setting.readAsString(), 'dark\n');
  });

  test('interrupted intake cleans only its own partial stage', () async {
    final receipt = NativeBackupReadyReceipt(root);
    final unrelated = await root.createTemp('ocf-backup-read-');
    await receipt.beginIntake(stage);
    expect(await receipt.recoverInterruptedIntake(), isTrue);
    expect(await stage.exists(), isFalse);
    expect(await unrelated.exists(), isTrue);
    expect(await receipt.read(), isNull);
    expect(await receipt.recoverInterruptedIntake(), isFalse);
  });

  test(
    'a completed marker protects its stage after an interrupted handoff',
    () async {
      final receipt = NativeBackupReadyReceipt(root);
      await receipt.beginIntake(stage);
      await receipt.publish(stage: stage, inventory: inventory);
      expect(await receipt.recoverInterruptedIntake(), isTrue);
      final ready = (await receipt.read())!;
      await ready.inventory.verifyStage(ready.stage);
      expect(await setting.readAsString(), 'dark\n');
    },
  );

  test(
    'interrupted intake refuses traversal and never follows linked stages',
    () async {
      final receipt = NativeBackupReadyReceipt(root);
      final outside = await Directory('${root.path}/outside').create();
      final intake = File('${root.path}/restore-intake-v1.txt');
      await intake.writeAsString('../outside');
      expect(await receipt.recoverInterruptedIntake(), isTrue);
      final link = await Link('${root.path}/ocf-backup-read-TEST')
          .create(outside.path);
      await intake.writeAsString('ocf-backup-read-TEST');
      expect(await receipt.recoverInterruptedIntake(), isTrue);
      expect(await link.exists(), isTrue);
      expect(await outside.exists(), isTrue);
    },
  );

  test(
    'cold coordinator reports an interruption and allows a clean retry',
    () async {
      final target = await Directory('${root.path}/target').create();
      final local = await File('${target.path}/appearance-v1.txt')
          .writeAsString('light');
      final original = await prepareNativeBackup(
        source: stage,
        workParent: root,
      );
      final receipt = NativeBackupReadyReceipt(root);
      await receipt.beginIntake(stage);
      final job = NativeBackupPreparation(target: target, retainReady: true);
      addTearDown(job.close);

      await expectLater(job.reopen(() async => root), throwsFormatException);
      expect(job.failure, contains('No changes were restored'));
      expect(job.review, isNull);
      expect(job.pending, isFalse);
      expect(await stage.exists(), isFalse);
      expect(await local.readAsString(), 'light');

      final input = await original.file.open();
      try {
        await job.prepareForward(
          readNext: input.read,
          workParent: () async => root,
        );
      } finally {
        await input.close();
      }
      expect(job.review, isNotNull);
      expect(await local.readAsString(), 'light');
      expect(await receipt.hasPending(), isTrue);
      await job.discardReview();
      expect(await receipt.hasPending(), isFalse);
      expect(await original.file.exists(), isTrue);
      await original.dispose();
    },
  );

  test('discarding an unreadable marker cannot delete unowned data', () async {
    final receipt = NativeBackupReadyReceipt(root);
    final unrelated = await Directory('${root.path}/outside').create();
    await marker.writeAsString(
      jsonEncode({
        'format': 'ocf-restore-ready',
        'stage': 'outside',
        'inventory': <String, Object?>{},
      }),
    );
    expect(await receipt.hasPending(), isTrue);
    await receipt.discardPending();
    expect(await receipt.hasPending(), isFalse);
    expect(await unrelated.exists(), isTrue);
    expect(await setting.readAsString(), 'dark\n');
  });

  test('rejects malformed metadata, traversal, and linked stages', () async {
    final receipt = NativeBackupReadyReceipt(root);
    await receipt.publish(stage: stage, inventory: inventory);
    final original =
        jsonDecode(await marker.readAsString()) as Map<String, dynamic>;
    await marker.writeAsString(jsonEncode({...original, 'stage': '../other'}));
    await expectLater(receipt.read(), throwsFormatException);
    await marker.writeAsString('{');
    await expectLater(receipt.read(), throwsFormatException);

    final outside = await Directory('${root.path}/outside').create();
    final linked = await Link('${root.path}/ocf-backup-read-LINK')
        .create(outside.path);
    await marker.writeAsString(
      jsonEncode({...original, 'stage': 'ocf-backup-read-LINK'}),
    );
    await expectLater(receipt.read(), throwsFormatException);
    expect(await linked.exists(), isTrue);
    expect(await outside.exists(), isTrue);
    expect(await setting.readAsString(), 'dark\n');
  });
}
