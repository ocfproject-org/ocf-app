// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_inventory.dart';

void main() {
  late Directory scratch, payload, work;
  late NativeBackupInventory inventory;
  const setting = 'appearance-v1.txt';
  late String asset;
  late List<int> voice;

  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-backup-archive-test-');
    payload = await Directory('${scratch.path}/snapshot').create();
    work = await Directory('${scratch.path}/stages').create();
    // Exceeds two copy chunks; this is an integrity fixture, not decoded audio.
    voice = Uint8List.fromList(List.generate(145000, (i) => i % 251));
    asset = 'media/${sha256.convert(voice)}.wav';
    final data = <String, List<int>>{
      setting: utf8.encode('dark\n'),
      asset: voice,
      '$asset.json': utf8.encode('{}'),
    };
    for (final item in data.entries) {
      final file = File('${payload.path}/${item.key}');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(item.value);
    }
    inventory = NativeBackupInventory.decode(
      utf8.encode(
        jsonEncode({
          'format': 'ocf-native-backup',
          'version': 1,
          'files': [
            for (final item in data.entries)
              {
                'path': item.key,
                'bytes': item.value.length,
                'sha256': sha256.convert(item.value).toString(),
              },
          ],
        }),
      ),
    );
  });
  tearDown(() => scratch.delete(recursive: true));

  Future<File> write({bool Function()? cancelled}) => NativeBackupArchive.write(
    payload: payload,
    inventory: inventory,
    workParent: work,
    cancelled: cancelled,
  );

  Future<({Directory stage, NativeBackupInventory inventory})> forward(
    List<int> bytes, {
    bool oversizedChunk = false,
    bool Function()? cancelled,
    void Function(NativeBackupReadProgress)? onProgress,
  }) {
    var position = 0;
    return NativeBackupArchive.readForward(
      workParent: work,
      cancelled: cancelled,
      onProgress: onProgress,
      readNext: (maximum) async {
        expect(maximum, inInclusiveRange(1, 64 * 1024));
        final remaining = bytes.length - position;
        if (remaining == 0) return Uint8List(0);
        if (oversizedChunk) return Uint8List(maximum + 1);
        final length = [
          maximum,
          remaining,
          701,
        ].reduce((a, b) => a < b ? a : b);
        final result = Uint8List.fromList(
          bytes.sublist(position, position + length),
        );
        position += length;
        return result;
      },
    );
  }

  test(
    'written backup verifies and hashes without extracting a payload copy',
    () async {
      final file = await write();
      final bytes = await file.readAsBytes();
      final before = await work.list().map((e) => e.path).toList();
      final checked = await NativeBackupArchive.verifyWritten(
        archive: file,
        expected: inventory,
        workParent: work,
      );
      expect(checked.bytes, bytes.length);
      expect(checked.sha256Hex, sha256.convert(bytes).toString());
      expect(await work.list().map((e) => e.path).toList(), before);
      await file.writeAsBytes(Uint8List.fromList(bytes)..last ^= 1);
      await expectLater(
        NativeBackupArchive.verifyWritten(
          archive: file,
          expected: inventory,
          workParent: work,
        ),
        throwsFormatException,
      );
      expect(await work.list().map((e) => e.path).toList(), before);
    },
  );

  test(
    'faster private write preserves backup bytes and readback authority',
    () async {
      final old = await write();
      final bytes = await old.readAsBytes();
      final result = await NativeBackupArchive.writeVerified(
        payload: payload,
        inventory: inventory,
        workParent: work,
      );
      expect(await result.file.readAsBytes(), bytes);
      expect(result.bytes, bytes.length);
      expect(result.sha256Hex, sha256.convert(bytes).toString());
      await result.file.parent.delete(recursive: true);

      final file = File('${payload.path}/$asset');
      await file.writeAsBytes(Uint8List.fromList(voice)..last ^= 1);
      var verificationStarted = false;
      await expectLater(
        NativeBackupArchive.writeVerified(
          payload: payload,
          inventory: inventory,
          workParent: work,
          onVerify: () => verificationStarted = true,
        ),
        throwsFormatException,
      );
      expect(verificationStarted, isTrue);
      expect(await work.list().map((e) => e.path).toList(), [old.parent.path]);

      await file.writeAsBytes(voice);
      var cancel = false;
      await expectLater(
        NativeBackupArchive.writeVerified(
          payload: payload,
          inventory: inventory,
          workParent: work,
          onVerify: () => cancel = true,
          cancelled: () => cancel,
        ),
        throwsA(isA<NativeBackupCancelled>()),
      );
      expect(await work.list().map((e) => e.path).toList(), [old.parent.path]);
      expect(await old.readAsBytes(), bytes);
    },
  );

  test(
    'non-seekable input verifies without knowing its length beforehand',
    () async {
      final file = await write();
      final result = await forward(await file.readAsBytes());
      expect(result.inventory.entries, inventory.entries);
      expect(await File('${result.stage.path}/$asset').readAsBytes(), voice);
      expect(
        await File('${result.stage.path}/$setting').readAsString(),
        'dark\n',
      );
    },
  );

  test(
    'non-seekable failures never verify or leave an extraction stage',
    () async {
      final file = await write();
      final bytes = await file.readAsBytes();
      final updates = <NativeBackupReadProgress>[];
      for (final invalid in [
        bytes.sublist(0, 8),
        bytes.sublist(0, bytes.length - 1),
        [...bytes, 0],
        (Uint8List.fromList(bytes)..last ^= 1),
      ]) {
        await expectLater(
          forward(invalid, onProgress: updates.add),
          throwsFormatException,
        );
      }
      await expectLater(
        forward(bytes, oversizedChunk: true),
        throwsFormatException,
      );
      var checks = 0;
      await expectLater(
        forward(
          bytes,
          cancelled: () => ++checks > 100,
          onProgress: updates.add,
        ),
        throwsA(isA<NativeBackupCancelled>()),
      );
      expect(updates.where((event) => event.verified), isEmpty);
      expect(await work.list().length, 1);
      expect(await file.readAsBytes(), bytes);
    },
  );

  test('selected staging stays under a cap below the archive size', () async {
    final file = await write();
    final updates = <NativeBackupReadProgress>[];
    expect(await file.length(), greaterThan(140000));
    final result = await NativeBackupArchive.read(
      archive: file,
      workParent: work,
      selectPaths: (_) => {setting},
      maxStagedBytes: 8,
      onProgress: updates.add,
    );
    expect(result.inventory.entries.keys, [setting]);
    expect(
      await result.stage.list().map((e) => e.uri.pathSegments.last).toList(),
      [setting],
    );
    expect(
      await File('${result.stage.path}/$setting').readAsString(),
      'dark\n',
    );
    expect(updates.last, (
      copiedBytes: 145007,
      totalBytes: 145007,
      verified: true,
    ));
  });

  test(
    'selection still validates unselected bytes and rejects incomplete sets',
    () async {
      final file = await write();
      await expectLater(
        NativeBackupArchive.read(
          archive: file,
          workParent: work,
          selectPaths: (_) => {asset},
        ),
        throwsFormatException,
      );
      await expectLater(
        NativeBackupArchive.read(
          archive: file,
          workParent: work,
          selectPaths: (_) => {setting},
          maxStagedBytes: 4,
        ),
        throwsFormatException,
      );
      final changed = await file.readAsBytes();
      changed.last ^= 1;
      await file.writeAsBytes(changed);
      final updates = <NativeBackupReadProgress>[];
      await expectLater(
        NativeBackupArchive.read(
          archive: file,
          workParent: work,
          selectPaths: (_) => {setting},
          onProgress: updates.add,
        ),
        throwsFormatException,
      );
      expect(updates.any((e) => e.verified), isFalse);
      expect(await work.list().length, 1);
    },
  );

  test('round trips exact bytes into a new stage', () async {
    final file = await write();
    final result = await NativeBackupArchive.read(
      archive: file,
      workParent: work,
    );
    expect(result.inventory.entries, inventory.entries);
    expect(
      await File('${result.stage.path}/$setting').readAsString(),
      'dark\n',
    );
    expect(await File('${result.stage.path}/$asset').readAsBytes(), voice);
    expect(await File('${result.stage.path}/$asset.json').readAsString(), '{}');
    expect(await File('${payload.path}/$asset').readAsBytes(), voice);
  });

  test(
    'rejects wrong magic, extra/truncated bytes and same-length corruption',
    () async {
      final file = await write();
      final bytes = await file.readAsBytes();
      final variations = [
        (Uint8List.fromList(bytes)..first ^= 1),
        [...bytes, 0],
        bytes.sublist(0, bytes.length - 1),
        (Uint8List.fromList(bytes)..last ^= 1),
      ];
      for (final changed in variations) {
        await file.writeAsBytes(changed);
        await expectLater(
          NativeBackupArchive.read(archive: file, workParent: work),
          throwsFormatException,
        );
        expect(await work.list().length, 1);
      }
    },
  );

  test(
    'export rejects changed same-length data and removes partial output',
    () async {
      final changed = Uint8List.fromList(voice)..last ^= 1;
      final source = await File('${payload.path}/$asset').writeAsBytes(changed);
      await expectLater(write(), throwsFormatException);
      expect(await work.list().length, 0);
      expect(await source.readAsBytes(), changed);
    },
  );

  test(
    'progress verifies only after all bytes pass integrity checks',
    () async {
      final file = await write();
      final updates = <NativeBackupReadProgress>[];
      final result = await NativeBackupArchive.read(
        archive: file,
        workParent: work,
        onProgress: updates.add,
      );
      await result.stage.delete(recursive: true);
      final total = inventory.entries.values.fold(
        0,
        (sum, row) => sum + row.size,
      );
      expect(updates, [
        (copiedBytes: 0, totalBytes: total, verified: false),
        (copiedBytes: total, totalBytes: total, verified: true),
      ]);
      final bytes = await file.readAsBytes();
      bytes[bytes.length - 1] ^= 1;
      await file.writeAsBytes(bytes);
      updates.clear();
      await expectLater(
        NativeBackupArchive.read(
          archive: file,
          workParent: work,
          onProgress: updates.add,
        ),
        throwsFormatException,
      );
      expect(updates, [(copiedBytes: 0, totalBytes: total, verified: false)]);
      expect(await work.list().length, 1);
    },
  );

  test('cancelled write and read remove partial stages', () async {
    var checks = 0;
    await expectLater(
      write(cancelled: () => ++checks == 7),
      throwsA(isA<NativeBackupCancelled>()),
    );
    expect(await work.list().length, 0);
    final file = await write();
    final bytes = await file.readAsBytes();
    checks = 0;
    await expectLater(
      NativeBackupArchive.read(
        archive: file,
        workParent: work,
        cancelled: () => ++checks == 7,
      ),
      throwsA(isA<NativeBackupCancelled>()),
    );
    expect(await work.list().length, 1);
    expect(await file.readAsBytes(), bytes);
    expect(await File('${payload.path}/$asset').readAsBytes(), voice);
  });
}
