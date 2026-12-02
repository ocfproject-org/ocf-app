// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import 'timeline.dart';

const _assets = {
  true: (
    name: 'focus-up',
    sha: '479425b3a95b8c2c14a85f75ceca5083723d9611800f0f13ca85a6e7f4b6a1ed',
  ),
  false: (
    name: 'focus-down',
    sha: '41c34fdf2fa8d1fa7319b19699866ac28c821d23e3fdc777bc4be9b6558bac6f',
  ),
};

Future<List<({String path, int start})>> resolveFocusSweepAssets(
  Directory root,
  List<TimelineSweep> sweeps,
) async {
  if (sweeps.isEmpty) return [];
  final store = await Directory('${root.path}/builtin-effects')
      .create(recursive: true);
  final paths = <bool, String>{};
  for (final direction in sweeps.map((s) => s.upward).toSet()) {
    final asset = _assets[direction]!;
    final file = File('${store.path}/${asset.sha}.flac');
    if (!await file.exists() ||
        (await sha256.bind(file.openRead()).first).toString() != asset.sha) {
      final packed = await rootBundle.load('assets/focus/${asset.name}.flac');
      final bytes = packed.buffer.asUint8List(
        packed.offsetInBytes,
        packed.lengthInBytes,
      );
      if (sha256.convert(bytes).toString() != asset.sha) {
        throw const FormatException(
          'A built-in stereo sweep could not be verified.',
        );
      }
      final scratch = await store.createTemp('.effect-');
      try {
        final fresh = await File('${scratch.path}/effect.flac')
            .writeAsBytes(bytes, flush: true);
        await fresh.rename(file.path);
      } finally {
        await scratch.delete(recursive: true);
      }
    }
    paths[direction] = file.path;
  }
  return [
    for (final effect in sweeps)
      (path: paths[effect.upward]!, start: effect.start),
  ];
}
