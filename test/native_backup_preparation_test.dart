// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_preparation.dart';
import 'package:ocf_preview/native_backup_ready_receipt.dart';
import 'package:ocf_preview/portable_store_access.dart';

void main() {
  test('full provider intake checks its index before staging bytes', () async {
    final root = Directory.systemTemp.createTempSync('ocf-job-budget-');
    addTearDown(() => root.deleteSync(recursive: true));
    final source = Directory(root.path + '/source')..createSync();
    final target = Directory(root.path + '/target')..createSync();
    final work = Directory(root.path + '/work')..createSync();
    const payload = 'light\n';
    File(source.path + '/appearance-v1.txt').writeAsStringSync(payload);
    final retained = File(target.path + '/welcome-v1-dismissed')
      ..writeAsStringSync('1\n');
    final backup = await prepareNativeBackup(source: source, workParent: root);
    final job = NativeBackupPreparation(target: target, retainReady: true);
    addTearDown(job.close);
    var alerts = 0;
    var bytesRead = 0;
    Future<void> openWith(int limit) async {
      final input = await backup.file.open();
      try {
        await job.prepareForward(
          readNext: (maximum) async {
            final bytes = await input.read(maximum);
            bytesRead += bytes.length;
            return bytes;
          },
          maxStagedBytes: limit,
          workParent: () async => work,
          notifyWhenReady: () async {
            alerts++;
          },
        );
      } finally {
        await input.close();
      }
    }

    await expectLater(
      openWith(payload.length - 1),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('Not enough free space'),
        ),
      ),
    );
    expect(bytesRead, backup.file.lengthSync() - payload.length);
    expect(job.failureKind, NativeBackupPreparationFailure.space);
    expect(job.review, isNull);
    expect(alerts, 0);
    expect(work.listSync(), isEmpty);
    expect(retained.readAsStringSync(), '1\n');

    await openWith(payload.length);
    expect(job.review, isNotNull);
    expect(alerts, 1);
    expect(File(target.path + '/appearance-v1.txt').existsSync(), isFalse);
    await job.discardReview();
    expect(work.listSync(), isEmpty);
  });

  test(
    'observers can reattach; review never restores until explicitly applied',
    () async {
      final root = Directory.systemTemp.createTempSync('ocf-job-test-');
      addTearDown(() => root.deleteSync(recursive: true));
      final source = Directory('${root.path}/source')..createSync();
      final target = Directory('${root.path}/target')..createSync();
      final work = Directory('${root.path}/work')..createSync();
      File('${source.path}/appearance-v1.txt').writeAsStringSync('light\n');
      final backup = await prepareNativeBackup(
        source: source,
        workParent: root,
      );
      final job = NativeBackupPreparation(target: target);
      addTearDown(job.close);

      final parent = Completer<Directory>();
      var firstObserverCalls = 0;
      void firstObserver() => firstObserverCalls++;
      job.addListener(firstObserver);
      final operation = job.prepare(
        archive: backup.file,
        workParent: () => parent.future,
      );
      expect(job.running, isTrue);
      expect(job.takeReview(), isNull);
      job.removeListener(firstObserver);
      await expectLater(
        job.prepare(archive: backup.file, workParent: () async => work),
        throwsA(isA<PortableStoreBusy>()),
      );
      var verified = false;
      job.addListener(() => verified |= job.progress?.verified ?? false);
      parent.complete(work);
      await operation;

      expect(firstObserverCalls, 1);
      expect(verified, isTrue);
      expect(job.review, isNotNull);
      final restored = File('${target.path}/appearance-v1.txt');
      expect(restored.existsSync(), isFalse);
      final review = job.takeReview()!;
      expect(job.takeReview(), isNull);
      try {
        await review.apply();
        expect(restored.readAsStringSync(), 'light\n');
      } finally {
        await review.dispose();
      }
      expect(work.listSync(), isEmpty);
      expect(backup.file.existsSync(), isTrue);
    },
  );

  test(
    'forward source reaches explicit review without an intake copy',
    () async {
      final root = Directory.systemTemp.createTempSync('ocf-job-forward-');
      addTearDown(() => root.deleteSync(recursive: true));
      final source = Directory('${root.path}/source')..createSync();
      final target = Directory('${root.path}/target')..createSync();
      final work = Directory('${root.path}/work')..createSync();
      File('${source.path}/appearance-v1.txt').writeAsStringSync('light\n');
      File('${source.path}/welcome-v1-dismissed').writeAsStringSync('1\n');
      final setting = File('${target.path}/appearance-v1.txt')
        ..writeAsStringSync('dark\n');
      final archive = await prepareNativeBackup(
        source: source,
        workParent: root,
      );
      final input = await archive.file.open();
      final job = NativeBackupPreparation(target: target);
      addTearDown(job.close);
      try {
        await job.prepareForward(
          readNext: (maximum) => input.read(maximum < 19 ? maximum : 19),
          name: 'provider.ocfbackup',
          workParent: () async => work,
        );
      } finally {
        await input.close();
      }
      final welcome = File('${target.path}/welcome-v1-dismissed');
      expect(job.reviewName, 'provider.ocfbackup');
      expect(welcome.existsSync(), isFalse);
      final review = job.takeReview()!;
      try {
        await review.apply();
      } finally {
        await review.dispose();
      }
      expect(setting.readAsStringSync(), 'dark\n');
      expect(welcome.existsSync(), isTrue);
      expect(work.listSync(), isEmpty);
    },
  );

  test(
    'cancel before staging leaves input intact and supports retry',
    () async {
      final root = Directory.systemTemp.createTempSync('ocf-job-cancel-');
      addTearDown(() => root.deleteSync(recursive: true));
      final source = Directory('${root.path}/source')..createSync();
      final target = Directory('${root.path}/target')..createSync();
      final work = Directory('${root.path}/work')..createSync();
      File('${source.path}/appearance-v1.txt').writeAsStringSync('light\n');
      final backup = await prepareNativeBackup(
        source: source,
        workParent: root,
      );
      final job = NativeBackupPreparation(target: target);
      addTearDown(job.close);

      final parent = Completer<Directory>();
      final started = job.prepare(
        archive: backup.file,
        workParent: () => parent.future,
      );
      final rejected = expectLater(
        started,
        throwsA(isA<NativeBackupCancelled>()),
      );
      job.cancel();
      expect(job.cancelling, isTrue);
      parent.complete(work);
      await rejected;
      expect(job.review, isNull);
      expect(job.failureKind, NativeBackupPreparationFailure.cancelled);
      expect(work.listSync(), isEmpty);

      await job.prepare(archive: backup.file, workParent: () async => work);
      expect(job.failure, isNull);
      expect(job.failureKind, isNull);
      await job.discardReview();
      expect(work.listSync(), isEmpty);
      expect(backup.file.existsSync(), isTrue);
      expect(File('${target.path}/appearance-v1.txt').existsSync(), isFalse);
    },
  );
  test('one opt-in ready callback follows the durable review, even on alert failure', () async {
    final root = Directory.systemTemp.createTempSync('ocf-job-ready-');
    addTearDown(() => root.deleteSync(recursive: true));
    final source = Directory('${root.path}/source')..createSync();
    final target = Directory('${root.path}/target')..createSync();
    final work = Directory('${root.path}/work')..createSync();
    File('${source.path}/appearance-v1.txt').writeAsStringSync('light\n');
    final backup = await prepareNativeBackup(source: source, workParent: root);
    final receipt = NativeBackupReadyReceipt(work);
    final restored = File('${target.path}/appearance-v1.txt');
    final job = NativeBackupPreparation(target: target, retainReady: true);
    final reopened = NativeBackupPreparation(target: target, retainReady: true);
    addTearDown(job.close);
    addTearDown(reopened.close);
    final opened = await backup.file.open();
    var alerts = 0;
    var safeAtAlert = false;
    try {
      await job.prepareForward(
        readNext: opened.read,
        name: 'private-example.ocfbackup',
        workParent: () async => work,
        notifyWhenReady: () async {
          alerts++;
          safeAtAlert =
              await receipt.hasPending() &&
              !job.running &&
              job.review != null &&
              !restored.existsSync();
          throw StateError('notification denied');
        },
      );
    } finally {
      await opened.close();
    }
    expect(alerts, 1);
    expect(safeAtAlert, isTrue);
    expect(job.failure, isNull);
    await job.close();
    await reopened.reopen(() async => work);
    expect(reopened.review, isNotNull);
    expect(alerts, 1);
    expect(restored.existsSync(), isFalse);
    await reopened.discardReview();
    expect(await receipt.hasPending(), isFalse);
  });

  test(
    'an opt-in callback never fires for failed, cancelled or transient work',
    () async {
      final root = Directory.systemTemp.createTempSync('ocf-job-no-alert-');
      addTearDown(() => root.deleteSync(recursive: true));
      final source = Directory('${root.path}/source')..createSync();
      final target = Directory('${root.path}/target')..createSync();
      final work = Directory('${root.path}/work')..createSync();
      File('${source.path}/appearance-v1.txt').writeAsStringSync('light\n');
      final backup = await prepareNativeBackup(
        source: source,
        workParent: root,
      );
      final bad = File('${root.path}/invalid.ocfbackup')
        ..writeAsStringSync('bad');
      final job = NativeBackupPreparation(target: target, retainReady: true);
      final transient = NativeBackupPreparation(target: target);
      addTearDown(job.close);
      addTearDown(transient.close);
      var alerts = 0;
      Future<void> notify() async {
        alerts++;
      }

      await expectLater(
        job.prepare(
          archive: bad,
          workParent: () async => work,
          notifyWhenReady: notify,
        ),
        throwsFormatException,
      );
      expect(job.failureKind, NativeBackupPreparationFailure.invalid);
      expect(job.failure, 'Incomplete or invalid OCF native backup.');
      final parent = Completer<Directory>();
      final cancelled = expectLater(
        job.prepare(
          archive: backup.file,
          workParent: () => parent.future,
          notifyWhenReady: notify,
        ),
        throwsA(isA<NativeBackupCancelled>()),
      );
      job.cancel();
      parent.complete(work);
      await cancelled;
      expect(job.failureKind, NativeBackupPreparationFailure.cancelled);
      await transient.prepare(
        archive: backup.file,
        workParent: () async => work,
        notifyWhenReady: notify,
      );
      expect(transient.review, isNotNull);
      expect(alerts, 0);
      await transient.discardReview();
    },
  );
}
