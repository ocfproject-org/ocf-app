// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

/// Inspect only our recorder's stereo PCM16 WAV. An OS mic privacy switch
/// can return successfully but write all zeros. Quiet nonzero speech is not
/// rejected using an arbitrary loudness threshold.
Future<bool> recordingHasSignal(File wav) async {
  final length = await wav.length();
  final file = await wav.open(mode: FileMode.read);
  Never invalid() => throw const FormatException(
    'The local microphone draft is not a valid recording.',
  );
  try {
    final header = await file.read(12);
    if (header.length != 12 ||
        String.fromCharCodes(header, 0, 4) != 'RIFF' ||
        String.fromCharCodes(header, 8, 12) != 'WAVE')
      invalid();
    var offset = 12;
    var validFormat = false;
    while (offset + 8 <= length) {
      await file.setPosition(offset);
      final h = await file.read(8);
      if (h.length != 8) invalid();
      final id = String.fromCharCodes(h, 0, 4);
      final size = ByteData.sublistView(h).getUint32(4, Endian.little);
      offset += 8;
      if (offset + size > length) invalid();
      if (id == 'fmt ') {
        if (size < 16) invalid();
        final bytes = await file.read(16);
        if (bytes.length != 16) invalid();
        final d = ByteData.sublistView(bytes);
        validFormat =
            d.getUint16(0, Endian.little) == 1 &&
            d.getUint16(2, Endian.little) == 2 &&
            d.getUint32(4, Endian.little) == 48000 &&
            d.getUint16(14, Endian.little) == 16;
        if (!validFormat) invalid();
      } else if (id == 'data') {
        if (!validFormat || size == 0 || size % 4 != 0) invalid();
        for (var remaining = size; remaining > 0;) {
          final count = remaining < 65536 ? remaining : 65536;
          final block = await file.read(count);
          if (block.length != count) invalid();
          if (block.any((byte) => byte != 0)) return true;
          remaining -= count;
        }
        return false;
      }
      offset += size + (size % 2);
    }
    invalid();
  } finally {
    await file.close();
  }
}
