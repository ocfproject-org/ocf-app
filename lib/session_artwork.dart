// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

const maxArtworkInput = 8 * 1024 * 1024;
const maxPortableArtwork = 2 * 1024 * 1024;
const _outputDimension = 512;

bool _isPng(Uint8List bytes) {
  if (bytes.length < 33) return false;
  final header = ByteData.sublistView(bytes);
  return header.getUint32(0) == 0x89504e47 &&
      header.getUint32(4) == 0x0d0a1a0a &&
      header.getUint32(8) == 13 &&
      header.getUint32(12) == 0x49484452;
}

bool _isJpeg(Uint8List bytes) =>
    bytes.length >= 4 &&
    bytes[0] == 0xff &&
    bytes[1] == 0xd8 &&
    bytes[2] == 0xff;

Future<Uint8List> normalizeLocalArtwork(File source) async {
  if (await source.length() > maxArtworkInput) {
    throw const FormatException('Choose an image smaller than 8 MB.');
  }
  // The picker may point at a file that changes after the initial size check.
  final reader = await source.open();
  try {
    return await normalizeArtworkBytes(await reader.read(maxArtworkInput + 1));
  } finally {
    await reader.close();
  }
}

/// Decode only a bounded image and write back pixels, never original metadata,
/// filenames or trailing payloads. The caller owns any temporary picker file.
Future<Uint8List> normalizeArtworkBytes(Uint8List bytes) async {
  if (bytes.length > maxArtworkInput || !(_isPng(bytes) || _isJpeg(bytes))) {
    throw const FormatException('Choose a PNG or JPEG image under 8 MB.');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final width = descriptor.width;
      final height = descriptor.height;
      if (width < 1 ||
          height < 1 ||
          width > 4096 ||
          height > 4096 ||
          width * height > 12000000) {
        throw const FormatException(
          'Choose a smaller image (up to 12 megapixels).',
        );
      }
      final scale = math.min(1.0, _outputDimension / math.max(width, height));
      final codec = await descriptor.instantiateCodec(
        targetWidth: math.max(1, (width * scale).round()),
        targetHeight: math.max(1, (height * scale).round()),
      );
      try {
        if (codec.frameCount != 1) {
          throw const FormatException(
            'Choose a still image, not an animation.',
          );
        }
        final frame = await codec.getNextFrame();
        try {
          final pixels = await frame.image.toByteData(
            format: ui.ImageByteFormat.png,
          );
          if (pixels == null || pixels.lengthInBytes > maxPortableArtwork) {
            throw const FormatException(
              'The cover could not be saved as a PNG.',
            );
          }
          return portablePngFromEncodedPixels(pixels);
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } on FormatException {
    rethrow;
  } on Exception {
    throw const FormatException(
      'The image could not be read. Choose another PNG or JPEG.',
    );
  } finally {
    buffer.dispose();
  }
}

/// Flutter's PNG encoder may insert platform-specific color profiles.
/// We only export the core pixel chunks from our own encoder.
Uint8List portablePngFromEncodedPixels(ByteData image) {
  final bytes = image.buffer.asUint8List(
    image.offsetInBytes,
    image.lengthInBytes,
  );
  if (!_isPng(bytes) || bytes.length > maxPortableArtwork) {
    throw const FormatException('The cover could not be encoded.');
  }
  final output = BytesBuilder(copy: false)
    ..add(Uint8List.sublistView(bytes, 0, 8));
  var offset = 8;
  while (offset + 12 <= bytes.length) {
    final length = image.getUint32(offset);
    final type = image.getUint32(offset + 4);
    final end = offset + length + 12;
    if (end > bytes.length) break;
    if (type == 0x49484452 || type == 0x49444154 || type == 0x49454e44) {
      output.add(Uint8List.sublistView(bytes, offset, end));
    }
    if (type == 0x49454e44 && length == 0 && end == bytes.length) {
      return output.takeBytes();
    }
    offset = end;
  }
  throw const FormatException('The cover could not be encoded.');
}

/// Check the bounded portable PNG produced after normalizing artwork. Reject
/// metadata/animation chunks rather than copying them into a session pack.
Future<void> verifyPortableArtwork(Uint8List bytes) async {
  if (bytes.length > maxPortableArtwork || !_isPng(bytes)) {
    throw const FormatException('Invalid session cover.');
  }
  final data = ByteData.sublistView(bytes);
  if (data.getUint32(16) < 1 ||
      data.getUint32(16) > _outputDimension ||
      data.getUint32(20) < 1 ||
      data.getUint32(20) > _outputDimension) {
    throw const FormatException('Invalid session cover dimensions.');
  }
  const header = 0x49484452, image = 0x49444154, end = 0x49454e44;
  var offset = 8;
  var hasPixels = false;
  while (offset + 12 <= bytes.length) {
    final length = data.getUint32(offset);
    final type = data.getUint32(offset + 4);
    final next = offset + length + 12;
    if (next > bytes.length ||
        (offset == 8 ? type != header : type == header) ||
        (type != header && type != image && type != end)) {
      break;
    }
    if (type == image) hasPixels = true;
    if (type == end) {
      if (next != bytes.length || !hasPixels || length != 0) break;
      await normalizeArtworkBytes(bytes);
      return;
    }
    offset = next;
  }
  throw const FormatException('Session cover has unsupported PNG data.');
}
