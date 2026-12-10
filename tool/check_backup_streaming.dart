// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_inventory.dart';

/// Offline codec smoke test. Uses only generated payloads and private scratch.
/// Peak RSS covers the entire process, not Android restore or file-cache usage.
Future<void> main(List<String> args) async {
  final mib = args.length == 1 ? int.tryParse(args.single) : null;
  if (mib == null || mib < 1 || mib > 4096) {
    stderr.writeln(
      'Usage: dart run tool/check_backup_streaming.dart <1–4096 MiB>',
    );
    exitCode = 64;
    return;
  }
  final root = await Directory.systemTemp.createTemp('ocf-backup-stream-');
  try {
    await _check(root, mib);
  } finally {
    await root.delete(recursive: true);
  }
}

Future<void> _check(Directory root, int mib) async {
  const mebibyte = 1024 * 1024;
  final size = mib * mebibyte;
  final payload = await Directory('${root.path}/payload').create();
  final work = await Directory('${root.path}/work').create();
  final media = await Directory('${payload.path}/media').create();
  final rows = <Map<String, Object>>[];
  // Separate files exercise more than one archive entry and stay below
  // the normal per-file limit even for the multi-gigabyte workload.
  for (var offset = 0; offset < size; offset += 256 * mebibyte) {
    final remaining = size - offset;
    final length = remaining > 256 * mebibyte ? 256 * mebibyte : remaining;
    final input = File('${media.path}/generated');
    final block = Uint8List(64 * 1024);
    final counter = ByteData.sublistView(block);
    final output = await input.open(mode: FileMode.write);
    try {
      for (var position = 0; position < length; position += block.length) {
        counter.setUint64(0, offset + position);
        await output.writeFrom(block);
      }
    } finally {
      await output.close();
    }
    final hash = await _digest(input);
    final path = 'media/$hash.wav';
    await input.rename('${payload.path}/$path');
    final metadata = utf8.encode('{}');
    await File('${payload.path}/$path.json').writeAsBytes(metadata);
    rows.addAll([
      {'path': path, 'bytes': length, 'sha256': hash},
      {
        'path': '$path.json',
        'bytes': metadata.length,
        'sha256': sha256.convert(metadata).toString(),
      },
    ]);
  }
  final index = NativeBackupInventory.decode(
    utf8.encode(
      jsonEncode({'format': 'ocf-native-backup', 'version': 1, 'files': rows}),
    ),
  );
  final time = Stopwatch()..start();
  final archive = await NativeBackupArchive.write(
    payload: payload,
    inventory: index,
    workParent: work,
  );
  var checks = 0;
  try {
    await NativeBackupArchive.read(
      archive: archive,
      workParent: work,
      cancelled: () => ++checks == 8,
    );
    throw StateError('Cancellation did not stop decoder');
  } on NativeBackupCancelled {
    if (await work.list().length != 1) {
      throw StateError('Partial decode stage remained after cancellation');
    }
  }
  var reports = 0;
  var previous = -1;
  var verified = false;
  final input = await archive.open();
  late final ({Directory stage, NativeBackupInventory inventory}) decoded;
  try {
    decoded = await NativeBackupArchive.readForward(
      readNext: input.read,
      workParent: work,
      onProgress: (event) {
        if (verified ||
            event.copiedBytes <= previous ||
            event.copiedBytes > event.totalBytes ||
            event.verified != (event.copiedBytes == event.totalBytes)) {
          throw StateError('Incorrect archive progress event');
        }
        previous = event.copiedBytes;
        verified = event.verified;
        reports++;
      },
    );
  } finally {
    await input.close();
  }
  if (!verified || reports < 2 || reports > mib + 2) {
    throw StateError('Archive progress must be complete and rate-limited');
  }
  for (final row in rows) {
    final file = File('${decoded.stage.path}/${row['path']}');
    if (await file.length() != row['bytes'] ||
        await _digest(file) != row['sha256']) {
      throw StateError('Restored data does not match the generated fixture');
    }
  }
  stdout.writeln(
    'Verified $size bytes, cancel cleanup and retry; '
    '${time.elapsed.inMilliseconds} ms, peak RSS ${ProcessInfo.maxRss} bytes.',
  );
}

Future<String> _digest(File file) async =>
    (await sha256.bind(file.openRead()).first).toString();
