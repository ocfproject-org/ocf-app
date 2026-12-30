// SPDX-License-Identifier: Apache-2.0
// Exact synthetic creation parameters shared by the held native proof and
// its portable contract test; never a replacement renderer.
import 'dart:convert';

import '../lib/paths_model.dart';

final scenes = <(String, Map<String, Object>)>[
  ('stillwater', {'locale': 'en'}),
  ('stillwater', {'locale': 'en', 'mode': 'energyBar'}),
  ('light-and-box', {'locale': 'en', 'mode': 'trip'}),
  ('light-and-box', {'locale': 'en', 'mode': 'box'}),
  // The ordinary PathsSurface sends serialized kit JSON, not a nested map.
  // Preserve the closed native bridge string contract, including its bound.
  (
    'paths',
    {'map': jsonEncode(PathsMap().kitJson()), 'slot': 'free', 'seconds': 0},
  ),
];
