// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';

import 'desktop_file_selector.dart';

const _maxBytes = 8 * 1024 * 1024;
const _maxPreviewSide = 2048;

bool get diagnosticScreenshotPickerAvailable =>
    Platform.isAndroid || Platform.isLinux || Platform.isWindows || Platform.isIOS || Platform.isMacOS;

/// Open the system picker explicitly. Keep only bounded bytes in memory;
/// this path does not create a local copy or request lasting access.
Future<Uint8List?> pickDiagnosticScreenshot({MethodChannel? nativeChannel}) async {
  if (nativeChannel != null || Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
    const channel = MethodChannel('org.ocfproject.ocf.preview/files');
    final bytes = await (nativeChannel ?? channel).invokeMethod<Uint8List>('pickDiagnosticsScreenshot');
    if (bytes != null && bytes.length > _maxBytes) {
      throw const FormatException('Choose a PNG or JPEG under 8 MB.');
    }
    return bytes;
  }
  final picked = await desktopFileSelector().openFile(
    acceptedTypeGroups: const [
      XTypeGroup(label: 'Screenshot image', extensions: ['png', 'jpg', 'jpeg']),
    ],
  );
  if (picked == null) return null;
  final reader = await File(picked.path).open();
  try {
    return await reader.read(_maxBytes + 1);
  } finally {
    await reader.close();
  }
}

/// Decode only still PNG/JPEG in an explicit review and keep the preview out
/// of the global image cache. The review route owns and disposes the pixels.
Future<ui.Image> decodeDiagnosticScreenshot(Uint8List bytes) async {
  final isPng =
      bytes.length >= 33 &&
      ByteData.sublistView(bytes).getUint32(0) == 0x89504e47 &&
      ByteData.sublistView(bytes).getUint32(4) == 0x0d0a1a0a;
  final isJpeg =
      bytes.length >= 4 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff;
  if (bytes.length > _maxBytes || !(isPng || isJpeg)) {
    throw const FormatException('Choose a PNG or JPEG under 8 MB.');
  }
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final width = descriptor.width;
      final height = descriptor.height;
      if (width <= 0 ||
          height <= 0 ||
          width > 8192 ||
          height > 8192 ||
          width * height > 16000000) {
        throw const FormatException('Choose an image up to 16 megapixels.');
      }
      final scale = math.min(1.0, _maxPreviewSide / math.max(width, height));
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
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}
