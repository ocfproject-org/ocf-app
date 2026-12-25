// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// Narrow Apple system document transfer: reviewed portable JSON only.
/// Native code never returns or stores an external provider path.
class AppleRecipeFiles {
  const AppleRecipeFiles();
  static const channel = MethodChannel('org.ocfproject.ocf/apple-recipes');
  static const maxBytes = 256 * 1024;

  static bool get available => Platform.isIOS || Platform.isMacOS;

  Future<String?> pick({required int limit}) async {
    if (limit <= 0 || limit > maxBytes) throw ArgumentError.value(limit);
    final bytes = await channel.invokeMethod<Uint8List>('pickRecipeJson', {
      'limit': limit,
    });
    if (bytes == null) return null;
    if (bytes.isEmpty || bytes.length > limit) {
      throw const FormatException('Choose a valid JSON recipe.');
    }
    return utf8.decode(bytes);
  }

  Future<bool> export(String name, String json, {required int limit}) async {
    if (limit <= 0 || limit > maxBytes) throw ArgumentError.value(limit);
    final bytes = utf8.encode(json);
    if (bytes.isEmpty ||
        bytes.length > limit ||
        !name.endsWith('.json') ||
        utf8.encode(name).length > 185 ||
        name.startsWith('.') ||
        name.contains(RegExp(r'[/\\:\x00-\x1f\x7f]'))) {
      throw const FormatException('Invalid portable JSON recipe export.');
    }
    return await channel.invokeMethod<bool>('saveRecipeJson', {
          'name': name,
          'bytes': Uint8List.fromList(bytes),
        }) ==
        true;
  }
}
