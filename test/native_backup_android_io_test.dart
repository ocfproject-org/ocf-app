// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_android_io.dart';
import 'package:ocf_preview/native_backup_export.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('org.ocfproject.ocf.preview/files');
  late Directory root;
  late AndroidNativeBackupDocuments documents;

  void reply(Future<Object?> Function(MethodCall) handler) {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, handler);
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-android-docs-');
    documents = AndroidNativeBackupDocuments(root);
  });
  tearDown(() async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    await root.delete(recursive: true);
  });

  const streamId = '12345678-1234-1234-1234-123456789abc';

  test('restore reads fresh app-private capacity without a path', () async {
    int? free = 0;
    var requests = 0;
    reply((call) async {
      expect(call.method, 'nativeBackupRestoreAvailableBytes');
      expect(call.arguments, isNull);
      requests++;
      return free;
    });
    expect(await documents.availableRestoreBytes(), 0);
    free = 9 * 1024 * 1024 * 1024;
    expect(await documents.availableRestoreBytes(), free);
    free = null;
    await expectLater(documents.availableRestoreBytes(), throwsFormatException);
    expect(requests, 3);
  });

  test('stream reads bounded chunks and closes only its own handle', () async {
    var reads = 0;
    var closes = 0;
    reply((call) async {
      switch (call.method) {
        case 'pickNativeBackupStream':
          return {
            'id': streamId,
            'name': 'selected.ocfbackup',
            'maxStagedBytes': 4096,
          };
        case 'readNativeBackupStream':
          expect(call.arguments, {'id': streamId, 'maximum': 65536});
          return Uint8List.fromList(++reads == 1 ? [1, 2, 3] : []);
        case 'closeNativeBackupStream':
          expect(call.arguments, {'id': streamId});
          closes++;
          return null;
        default:
          fail('Unexpected backup method: ${call.method}');
      }
    });
    final stream = (await documents.pickStream())!;
    expect(stream.name, 'selected.ocfbackup');
    expect(stream.maxStagedBytes, 4096);
    await expectLater(stream.read(65537), throwsFormatException);
    expect(await stream.read(65536), [1, 2, 3]);
    expect(await stream.read(65536), isEmpty);
    await stream.close();
    await stream.close();
    await expectLater(stream.read(1), throwsFormatException);
    expect(reads, 2);
    expect(closes, 1);
    expect(await root.list().toList(), isEmpty);
  });

  test(
    'reopen starts at byte zero on the same opaque handle only once',
    () async {
      var offset = 0;
      var restarts = 0;
      var closes = 0;
      reply((call) async {
        switch (call.method) {
          case 'pickNativeBackupStream':
            return {
              'id': streamId,
              'name': 'chosen.ocfbackup',
              'maxStagedBytes': 4096,
            };
          case 'readNativeBackupStream':
            expect(call.arguments, {'id': streamId, 'maximum': 1});
            return Uint8List.fromList(offset++ == 0 ? [42] : []);
          case 'reopenNativeBackupStream':
            expect(call.arguments, {'id': streamId});
            restarts++;
            offset = 0;
            return null;
          case 'closeNativeBackupStream':
            expect(call.arguments, {'id': streamId});
            closes++;
            return null;
          default:
            fail('Unexpected backup method: ${call.method}');
        }
      });
      final stream = (await documents.pickStream())!;
      await expectLater(stream.reopen(), throwsFormatException);
      expect(await stream.read(1), [42]);
      expect(await stream.read(1), isEmpty);
      await stream.reopen();
      expect(await stream.read(1), [42]);
      expect(await stream.read(1), isEmpty);
      await expectLater(stream.reopen(), throwsFormatException);
      await stream.close();
      await expectLater(stream.reopen(), throwsFormatException);
      expect((restarts, closes), (1, 1));
      expect(await root.list().toList(), isEmpty);
    },
  );

  test('full picker rejects missing or invalid space and closes once', () async {
    var closes = 0;
    for (final budget in [null, 0, -1, 1 << 50, '4096']) {
      reply((call) async {
        if (call.method == 'pickNativeBackupStream') {
          expect(call.arguments, isNull);
          return {
            'id': streamId,
            'name': 'provider.ocfbackup',
            if (budget != null) 'maxStagedBytes': budget,
          };
        }
        expect(call.method, 'closeNativeBackupStream');
        expect(call.arguments, {'id': streamId});
        closes++;
        return null;
      });
      await expectLater(documents.pickStream(), throwsFormatException);
    }
    expect(closes, 5);
  });

  test('selective picker requires the native scratch-space budget', () async {
    int? budget = 4096;
    var closes = 0;
    reply((call) async {
      if (call.method == 'pickNativeBackupStream') {
        expect(call.arguments, {'selective': true});
        return {
          'id': streamId,
          'name': 'known-size.ocfbackup',
          if (budget != null) 'maxStagedBytes': budget,
        };
      }
      expect(call.method, 'closeNativeBackupStream');
      expect(call.arguments, {'id': streamId});
      closes++;
      return null;
    });
    final stream = (await documents.pickStream(selective: true))!;
    expect(stream.maxStagedBytes, 4096);
    await stream.close();
    budget = null;
    await expectLater(
      documents.pickStream(selective: true),
      throwsFormatException,
    );
    expect(closes, 2);
  });

  test(
    'bad metadata releases the selected handle and invalid replies fail',
    () async {
      var closes = 0;
      reply((call) async {
        if (call.method == 'pickNativeBackupStream') {
          return {'id': streamId, 'name': '../unrelated.ocfbackup'};
        }
        expect(call.method, 'closeNativeBackupStream');
        expect(call.arguments, {'id': streamId});
        closes++;
        return null;
      });
      await expectLater(documents.pickStream(), throwsFormatException);
      expect(closes, 1);

      reply(
        (call) async => call.method == 'pickNativeBackupStream'
            ? {
                'id': streamId,
                'name': 'valid.ocfbackup',
                'maxStagedBytes': 4096,
              }
            : Uint8List(2),
      );
      final stream = (await documents.pickStream())!;
      await expectLater(stream.read(1), throwsFormatException);
    },
  );

  test('cancellation is not a restore selection', () async {
    reply((call) async {
      expect(call.method, 'pickNativeBackup');
      return null;
    });
    expect(await documents.pick(), isNull);
  });

  test(
    'accepts a private staged file and hands cleanup to the caller',
    () async {
      final dir = await Directory('${root.path}/native-backup/intake')
          .create(recursive: true);
      final file = await File('${dir.path}/ocf-intake-123.ocfbackup')
          .writeAsBytes(List.filled(13, 0));
      reply(
        (_) async => {
          'path': file.path,
          'name': 'My OCF backup (1).ocfbackup',
          'bytes': 13,
        },
      );
      final picked = (await documents.pick())!;
      expect(picked.file.path, file.path);
      expect(picked.name, 'My OCF backup (1).ocfbackup');
      expect(await file.exists(), isTrue);
    },
  );

  test(
    'invalid receipts never remove unrelated files or follow links',
    () async {
      final dir = await Directory('${root.path}/native-backup/intake')
          .create(recursive: true);
      final prior = await File('${root.path}/prior.ocfbackup')
          .writeAsBytes(List.filled(13, 1));
      final link = await Link('${dir.path}/ocf-intake-123.ocfbackup')
          .create(prior.path);
      for (final path in [prior.path, link.path]) {
        reply(
          (_) async => {'path': path, 'name': 'prior.ocfbackup', 'bytes': 13},
        );
        await expectLater(documents.pick(), throwsFormatException);
        expect(await prior.readAsBytes(), List.filled(13, 1));
      }
      final partial = await File('${dir.path}/ocf-intake-456.ocfbackup')
          .writeAsBytes(List.filled(13, 0));
      reply(
        (_) async => {
          'path': partial.path,
          'name': 'new.ocfbackup',
          'bytes': 99,
        },
      );
      await expectLater(documents.pick(), throwsFormatException);
      expect(await partial.exists(), isFalse);
    },
  );

  test(
    'one picker token, verified receipt, explicit close, no retry after write',
    () async {
      const id = '11111111-2222-3333-4444-555555555555';
      const name = 'OCF-backup.ocfbackup';
      const renamed = 'OCF-backup (1).ocfbackup';
      final work = await documents.exportWorkParent.create(recursive: true);
      await File('${root.path}/appearance-v1.txt').writeAsString('dark\n');
      final backup = await prepareNativeBackup(source: root, workParent: work);
      addTearDown(backup.dispose);
      final calls = <String>[];
      var lying = false;
      reply((call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'chooseNativeBackupDestination':
            expect(call.arguments, {'name': name});
            return {'id': id};
          case 'writeNativeBackupDestination':
            expect(call.arguments, {
              'id': id,
              'path': backup.file.path,
              'bytes': backup.bytes,
              'sha256': backup.sha256Hex,
            });
            return {
              'name': renamed,
              'location': 'Files',
              'bytes': backup.bytes,
              'sha256': lying ? 'bad' : backup.sha256Hex,
            };
          case 'closeNativeBackupDestination':
            expect(call.arguments, {'id': id});
            return null;
          default:
            fail('Unexpected platform method: ${call.method}');
        }
      });
      final destination = (await documents.chooseDestination(name))!;
      expect(await destination.write(backup), (
        name: renamed,
        location: 'Files',
      ));
      await expectLater(destination.write(backup), throwsFormatException);
      await destination.close();
      await destination.close();
      expect(calls, [
        'chooseNativeBackupDestination',
        'writeNativeBackupDestination',
        'closeNativeBackupDestination',
      ]);
      lying = true;
      final invalidReceipt = (await documents.chooseDestination(name))!;
      await expectLater(invalidReceipt.write(backup), throwsFormatException);
      await invalidReceipt.close();
      reply((_) async => null);
      expect(await documents.chooseDestination(name), isNull);
    },
  );
}
