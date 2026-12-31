// SPDX-License-Identifier: Apache-2.0
// Portable native-proof data contract test. Its sole stdout is the exact
// synthetic Paths creation params for the unchanged JS bridge regression.
import 'dart:convert';

import '../../lib/paths_model.dart';
import '../../tool/guided_desktop_proof_scenes.dart';

void main() {
  final sequence = scenes
      .map((entry) => [entry.$1, entry.$2['mode'] ?? entry.$1])
      .toList();
  final expected = [
    ['stillwater', 'stillwater'],
    ['stillwater', 'energyBar'],
    ['light-and-box', 'trip'],
    ['light-and-box', 'box'],
    ['paths', 'paths'],
  ];
  if (jsonEncode(sequence) != jsonEncode(expected)) {
    throw StateError('Exact five native proof scenes differ');
  }
  final params = scenes[4].$2;
  final raw = params['map'];
  if (params.length != 3 ||
      raw is! String ||
      utf8.encode(raw).length > pathsMaxBytes ||
      raw != jsonEncode(PathsMap().kitJson()) ||
      params['slot'] != 'free' ||
      params['seconds'] != 0) {
    throw StateError('Paths proof differs from the serialized kit contract');
  }
  print(jsonEncode(params));
}
