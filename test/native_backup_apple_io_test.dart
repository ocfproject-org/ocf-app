// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_apple_io.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_space.dart';
import 'package:ocf_preview/native_backup_preparation.dart';
import 'package:ocf_preview/native_backup_selection.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('org.ocfproject.ocf.preview/files');
  const id = '12345678-1234-1234-1234-123456789abc';
  late Directory root;
  late AppleNativeBackupDocuments documents;
  void reply(Future<Object?> Function(MethodCall) handler) {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, handler);
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-apple-backup-test-');
    documents = AppleNativeBackupDocuments(root);
  });
  tearDown(() async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    await root.delete(recursive: true);
  });

  test('only opaque bounded stream reads; one EOF reopen; close; actual capacity refreshed', () async {
    final bytes = List<int>.generate(131073, (i) => i & 255);
    var offset = 0, closes = 0, restarts = 0;
    var free = 32 * 1024 * 1024 * 1024;
    reply((call) async {
      switch (call.method) {
        case 'pickNativeBackupStream':
          expect(call.arguments, {'selective': true});
          return {'id': id, 'name': 'chosen.ocfbackup', 'maxStagedBytes': 1024};
        case 'readNativeBackupStream':
          final args = call.arguments as Map;
          expect(args['id'], id);
          final max = args['maximum'] as int;
          expect(max, inInclusiveRange(1, 65536));
          final end = min(offset + max, bytes.length);
          final data = Uint8List.fromList(bytes.sublist(offset, end));
          offset = end;
          return data;
        case 'reopenNativeBackupStream':
          expect(call.arguments, {'id': id});
          restarts++;
          offset = 0;
          return null;
        case 'closeNativeBackupStream':
          expect(call.arguments, {'id': id});
          closes++;
          return null;
        case 'nativeBackupRestoreAvailableBytes':
          return free;
      }
      fail('Unexpected ${call.method}');
    });
    final stream = (await documents.pickStream(selective: true))!;
    expect(stream.maxStagedBytes, 1024);
    await expectLater(stream.reopen(), throwsFormatException);
    await expectLater(stream.read(65537), throwsFormatException);
    Future<List<int>> readAll() async {
      final all = <int>[];
      while (true) {
        final part = await stream.read(65536);
        if (part.isEmpty) break;
        all.addAll(part);
      }
      return all;
    }

    expect(await readAll(), bytes);
    await stream.reopen();
    expect(await readAll(), bytes);
    await expectLater(stream.reopen(), throwsFormatException);
    await stream.close();
    await stream.close();
    await expectLater(stream.read(1), throwsFormatException);
    expect(restarts, 1);
    expect(closes, 1);
    expect(await documents.availableRestoreBytes(), free);
    free = 0;
    expect(await documents.availableRestoreBytes(), 0);
    expect(root.listSync(), isEmpty);
  });

  test('native low/unavailable space and no fake saved receipt; cancel leaves verified input unchanged', () async {
    final source = await Directory('${root.path}/source').create();
    final work = await Directory('${root.path}/work').create();
    await File('${source.path}/appearance-v1.txt').writeAsString('dark\n');
    final backup = await prepareNativeBackup(source: source, workParent: work);
    addTearDown(backup.dispose);
    int mode = 0;
    const name = 'OCF-backup-synthetic.ocfbackup';
    reply((call) async {
      if (call.method == 'nativeBackupExportBudget') {
        if (mode == 0) throw PlatformException(code: 'backup_space');
        if (mode == 1) return null;
        return 1024;
      }
      if (call.method == 'pickNativeBackupStream')
        throw PlatformException(code: 'backup_space_unavailable');
      expect(call.method, 'saveAppleNativeBackup');
      expect(call.arguments, {
        'name': name,
        'path': backup.file.path,
        'bytes': backup.bytes,
        'sha256': backup.sha256Hex,
      });
      if (mode == 2) return null;
      if (mode == 3)
        return {'name': name, 'bytes': backup.bytes, 'sha256': 'bad'};
      return {'name': name, 'bytes': backup.bytes, 'sha256': backup.sha256Hex};
    });
    await expectLater(
      documents.exportBudget(),
      throwsA(isA<NativeBackupSpaceException>()),
    );
    mode = 1;
    await expectLater(
      documents.exportBudget(),
      throwsA(isA<NativeBackupSpaceException>()),
    );
    mode = 2;
    expect(await documents.exportBudget(), 1024);
    await expectLater(
      documents.pickStream(selective: true),
      throwsA(isA<NativeBackupSpaceException>()),
    );
    expect(await documents.save(backup, name), isNull);
    mode = 3;
    await expectLater(documents.save(backup, name), throwsFormatException);
    mode = 4;
    expect(await documents.save(backup, name), (name: name, location: null));
    expect(
      await File('${source.path}/appearance-v1.txt').readAsString(),
      'dark\n',
    );
  });

  test('actual selective preparation streams twice and closes; changed archive cannot mutate target', () async {
    final source = await Directory('${root.path}/source').create();
    final target = await Directory('${root.path}/target').create();
    final work = await Directory('${root.path}/work').create();
    await File('${source.path}/appearance-v1.txt').writeAsString('dark\n');
    final backup = await prepareNativeBackup(source: source, workParent: work);
    final original = await backup.file.readAsBytes();
    final modified = Uint8List.fromList(original)..[original.length - 1] ^= 1;
    var data = original, offset = 0, restarts = 0, closes = 0;
    reply((call) async {
      switch (call.method) {
        case 'pickNativeBackupStream':
          expect(call.arguments, {'selective': true});
          return {
            'id': id,
            'name': 'chosen.ocfbackup',
            'maxStagedBytes': 100 * 1024 * 1024,
          };
        case 'readNativeBackupStream':
          final maximum = (call.arguments as Map)['maximum'] as int;
          final end = min(offset + maximum, data.length);
          final bytes = Uint8List.fromList(data.sublist(offset, end));
          offset = end;
          return bytes;
        case 'reopenNativeBackupStream':
          restarts++;
          data = modified;
          offset = 0;
          return null;
        case 'closeNativeBackupStream':
          closes++;
          return null;
      }
      fail('Unexpected ${call.method}');
    });
    final stream = (await documents.pickStream(selective: true))!;
    final job = NativeBackupPreparation(target: target);
    addTearDown(job.close);
    var first = true;
    try {
      await expectLater(
        job.prepareSelection(
          categories: {BackupCategory.voice},
          withReader: (consume) async {
            if (!first) await stream.reopen();
            first = false;
            return consume(stream.read);
          },
          maxStagedBytes: stream.maxStagedBytes,
          name: stream.name,
          workParent: () => Future.value(work),
        ),
        throwsFormatException,
      );
    } finally {
      await stream.close();
    }
    expect(restarts, 1);
    expect(closes, 1);
    expect(job.review, isNull);
    expect(job.failureKind, isNotNull);
    expect(await File('${target.path}/appearance-v1.txt').exists(), isFalse);
    expect(await backup.file.readAsBytes(), original);
    await backup.dispose();
  });
}
