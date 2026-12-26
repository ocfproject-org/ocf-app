// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'audio_import_operation.dart';

/// Only issued for the private output of an already successful, full codec
/// decode. Arbitrary selected WAV inputs continue through full native inspect.
class NormalizedAudioReceipt {
  const NormalizedAudioReceipt._(
    this.path,
    this.bytes,
    this.frames,
    this.rate,
    this.channels,
    this.modified,
    this.sha,
  );
  final String path;
  final int bytes, frames, rate, channels;
  final DateTime modified;
  final String? sha;
  double get duration => frames / rate;
  Future<void> verify(File file) async {
    final stat = await file.stat();
    if (file.path != path ||
        stat.type != FileSystemEntityType.file ||
        stat.size != bytes ||
        stat.modified != modified)
      throw const FormatException('Decoded audio changed.');
  }

  static Future<NormalizedAudioReceipt> readInBackground(
    String path, {
    required bool hash,
    String? cancelPath,
  }) => Isolate.run(() => read(path, hash: hash, cancelPath: cancelPath));

  /// Worker isolate only. Verify exact RIFF and float PCM structure, bounded
  /// channel/rate/frame counts, and optional digest in a single streaming pass.
  static Future<NormalizedAudioReceipt> read(
    String path, {
    required bool hash,
    String? cancelPath,
  }) async {
    final file = File(path), before = await File(path).stat();
    const invalid = FormatException('Invalid normalized audio.');
    if (before.type != FileSystemEntityType.file ||
        before.size <= 44 ||
        before.size >= 0xffffffff - 65536)
      throw invalid;
    void check() {
      if (cancelPath != null && File(cancelPath).existsSync())
        throw const AudioImportCancelled();
    }

    check();
    final input = await file.open();
    int? channels, rate, frames;
    try {
      Future<Uint8List> at(int start, int length) async {
        await input.setPosition(start);
        final x = await input.read(length);
        if (x.length != length) throw invalid;
        return x;
      }

      String type(Uint8List x, int p) => String.fromCharCodes(x, p, p + 4);
      final header = await at(0, 12);
      if (type(header, 0) != 'RIFF' ||
          type(header, 8) != 'WAVE' ||
          ByteData.sublistView(header).getUint32(4, Endian.little) + 8 !=
              before.size)
        throw invalid;
      var pos = 12, count = 0;
      int? dataBytes;
      while (pos < before.size) {
        if (++count > 128 || before.size - pos < 8) throw invalid;
        final h = await at(pos, 8),
            n = ByteData.sublistView(h).getUint32(4, Endian.little);
        final end = pos + 8 + n;
        if (end > before.size || end + (n & 1) > before.size) throw invalid;
        switch (type(h, 0)) {
          case 'fmt ':
            if (channels != null || n < 16 || n > 256) throw invalid;
            final bytes = await at(pos + 8, n), d = ByteData.sublistView(bytes);
            final fmt = d.getUint16(0, Endian.little);
            channels = d.getUint16(2, Endian.little);
            rate = d.getUint32(4, Endian.little);
            if (channels < 1 ||
                channels > 2 ||
                rate < 8000 ||
                rate > 384000 ||
                d.getUint32(8, Endian.little) != rate * channels * 4 ||
                d.getUint16(12, Endian.little) != channels * 4 ||
                d.getUint16(14, Endian.little) != 32)
              throw invalid;
            if (fmt == 0xfffe) {
              const floatGuid = [
                3,
                0,
                0,
                0,
                0,
                0,
                16,
                0,
                128,
                0,
                0,
                170,
                0,
                56,
                155,
                113,
              ];
              if (n < 40 ||
                  d.getUint16(16, Endian.little) < 22 ||
                  d.getUint16(18, Endian.little) != 32 ||
                  !List.generate(
                    16,
                    (i) => bytes[24 + i] == floatGuid[i],
                  ).every((x) => x))
                throw invalid;
            } else if (fmt != 3)
              throw invalid;
          case 'data':
            if (dataBytes != null || n == 0) throw invalid;
            dataBytes = n;
        }
        pos = end + (n & 1);
      }
      if (channels == null ||
          rate == null ||
          dataBytes == null ||
          dataBytes % (channels * 4) != 0)
        throw invalid;
      frames = dataBytes ~/ (channels * 4);
      if (frames <= 0 || frames > rate * 86400) throw invalid;
    } finally {
      await input.close();
    }
    check();
    final digest = hash
        ? (await sha256
                  .bind(
                    file.openRead().map((chunk) {
                      check();
                      return chunk;
                    }),
                  )
                  .first)
              .toString()
        : null;
    check();
    final after = await file.stat();
    if (after.type != before.type ||
        after.size != before.size ||
        after.modified != before.modified)
      throw invalid;
    return NormalizedAudioReceipt._(
      path,
      before.size,
      frames,
      rate,
      channels,
      before.modified,
      digest,
    );
  }
}
