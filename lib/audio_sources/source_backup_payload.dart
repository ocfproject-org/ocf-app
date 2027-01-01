// SPDX-License-Identifier: Apache-2.0
import 'dart:typed_data';

/// Only the authenticated opaque envelope is portable. It contains no
/// plaintext bookmark metadata and cannot be used without the backup password.
abstract final class SourceBackupPayload {
  static const archivePath = 'audio-source-bookmarks-v1.enc';
  static const maxBytes = 4 * 1024 * 1024 + 52;
  static const _magic = <int>[79, 67, 70, 83, 82, 67, 48, 49];

  static Uint8List validate(List<int> bytes) {
    if (bytes.length <= 52 || bytes.length > maxBytes ||
        !_magic.asMap().entries.every((e) => bytes[e.key] == e.value)) {
      throw const FormatException('Invalid encrypted source backup.');
    }
    return Uint8List.fromList(bytes);
  }
}
