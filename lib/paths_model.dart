// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'portable_store_access.dart';

const pathsMaxBytes = 65536;
const pathsPrepSlots = [
  'part.body-comfort',
  'part.preparation',
  'part.relaxation',
  'part.resonant-tuning',
  'part.energy-ball',
  'part.focus-ten',
];
final pathsFocusSlots = List<String>.unmodifiable(
  List.generate(49, (i) => 'focus.${i + 1}'),
);
final pathsSlots = Set<String>.unmodifiable([
  'free',
  ...pathsPrepSlots,
  ...pathsFocusSlots,
]);
final pathsModes = Set<String>.unmodifiable([...pathsSlots, 'prep', 'journey']);
const pathsFeaturedLevels = [
  1,
  3,
  10,
  11,
  12,
  15,
  16,
  17,
  18,
  19,
  20,
  21,
  22,
  23,
  24,
  25,
  26,
  27,
  34,
  35,
  42,
  49,
];
const pathsDefaultWeights = [10, 15, 30, 20, 15, 10];
const pathsColorHex = {
  'red': '#ff363b',
  'orange': '#ff821e',
  'gold': '#ffb326',
  'yellow': '#ffef43',
  'green': '#34ea81',
  'aqua': '#35e6e4',
  'blue': '#337fff',
  'indigo': '#5841eb',
  'violet': '#af47f6',
  'rose': '#ff93bd',
  'white': '#fffaf2',
};
final pathsLights = Set<String>.unmodifiable([
  'natural',
  'follow',
  'custom',
  'rainbow',
  ...pathsColorHex.keys,
]);

enum PathsScene { surf, beach, forest, meadow, cave, passage, falls, aurora }

extension PathsSceneInfo on PathsScene {
  bool get walking => const [
    PathsScene.beach,
    PathsScene.forest,
    PathsScene.meadow,
    PathsScene.cave,
    PathsScene.passage,
  ].contains(this);
  bool get rainbow => const [
    PathsScene.cave,
    PathsScene.passage,
    PathsScene.falls,
    PathsScene.aurora,
  ].contains(this);
}

String? pathsGroup(String slot) => pathsPrepSlots.contains(slot)
    ? 'prep'
    : pathsFocusSlots.contains(slot)
    ? 'focus'
    : null;
const _defaultScenes = {
  1: PathsScene.beach,
  3: PathsScene.surf,
  10: PathsScene.forest,
  11: PathsScene.meadow,
  12: PathsScene.aurora,
  15: PathsScene.cave,
  16: PathsScene.falls,
  17: PathsScene.falls,
  18: PathsScene.falls,
  19: PathsScene.falls,
  20: PathsScene.falls,
  21: PathsScene.aurora,
  22: PathsScene.cave,
  23: PathsScene.passage,
  24: PathsScene.forest,
  25: PathsScene.cave,
  26: PathsScene.beach,
  27: PathsScene.meadow,
  34: PathsScene.aurora,
  35: PathsScene.aurora,
  42: PathsScene.passage,
  49: PathsScene.aurora,
};

class PathsRecipe {
  const PathsRecipe({
    this.scene = PathsScene.surf,
    this.speed = .75,
    this.flow = 1,
    this.light = 'natural',
    this.hex = '#23dfbf',
  });
  final PathsScene scene;
  final double speed, flow;
  final String light, hex;
  PathsRecipe withChanges({
    PathsScene? scene,
    double? speed,
    double? flow,
    String? light,
    String? hex,
  }) {
    final target = scene ?? this.scene;
    var shade = light ?? this.light;
    if (shade == 'rainbow' && !target.rainbow) shade = 'natural';
    if (scene != null &&
        scene != this.scene &&
        shade == 'natural' &&
        [PathsScene.falls, PathsScene.passage].contains(scene))
      shade = 'rainbow';
    return PathsRecipe(
      scene: target,
      speed: speed ?? this.speed,
      flow: flow ?? this.flow,
      light: shade,
      hex: hex ?? this.hex,
    );
  }

  Map<String, Object> toJson() => {
    'id': scene.name,
    'speed': speed,
    'flow': flow,
    'light': light,
    'hex': hex,
  };
  static PathsRecipe parse(Object? raw) {
    final m = _map(raw);
    _keys(m, {'id', 'speed', 'flow', 'light', 'hex'});
    final scene = PathsScene.values.where((s) => s.name == m['id']).firstOrNull;
    final light = m['light'], hex = m['hex'];
    if (scene == null ||
        light is! String ||
        !pathsLights.contains(light) ||
        (light == 'rainbow' && !scene.rainbow) ||
        hex is! String ||
        !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex))
      throw const FormatException('Invalid landscape recipe');
    return PathsRecipe(
      scene: scene,
      speed: _number(m['speed'], 0, 1.6),
      flow: _number(m['flow'], 0, 1.5),
      light: light,
      hex: hex,
    );
  }

  static PathsRecipe defaultFor(String slot) {
    final n = pathsFocusSlots.indexOf(slot) + 1;
    if (n == 0) return const PathsRecipe();
    final scene =
        _defaultScenes[n] ??
        [
          PathsScene.surf,
          PathsScene.forest,
          PathsScene.aurora,
          PathsScene.meadow,
          PathsScene.beach,
          PathsScene.cave,
        ][n % 6];
    return PathsRecipe(scene: scene, light: 'follow');
  }
}

Map<String, Object?> _map(Object? raw) {
  if (raw is! Map || raw.keys.any((k) => k is! String))
    throw const FormatException('Invalid Paths settings');
  return Map<String, Object?>.from(raw);
}

void _keys(Map<String, Object?> m, Set<String> keys) {
  if (m.length != keys.length || m.keys.any((k) => !keys.contains(k)))
    throw const FormatException('Invalid Paths settings keys');
}

double _number(Object? raw, double min, double max) {
  if (raw is! num || !raw.isFinite || raw < min || raw > max)
    throw const FormatException('Invalid Paths number');
  return raw.toDouble();
}

bool _bool(Object? raw) {
  if (raw is! bool) throw const FormatException('Invalid Paths flag');
  return raw;
}

class PathsMap {
  PathsMap({
    this.last = 'free',
    this.duration = 1200,
    this.loop = true,
    this.sway = false,
    this.reduced = false,
    this.guide = true,
    this.resolution = 'normal',
    List<int> weights = pathsDefaultWeights,
    this.prepPin,
    this.focusPin,
    Map<String, PathsRecipe> views = const {},
    Set<String> offSlots = const {},
    Map<String, String> foreground = const {},
  }) : weights = List.unmodifiable(weights),
       views = Map.unmodifiable(views),
       offSlots = Set.unmodifiable(offSlots),
       foreground = Map.unmodifiable(foreground);
  final String last, resolution;
  final double duration;
  final bool loop, sway, reduced, guide;
  final List<int> weights;
  final PathsRecipe? prepPin, focusPin;
  final Map<String, PathsRecipe> views;
  final Set<String> offSlots;
  // Optional overlay choice per existing foreground route; default Off preserves
  // its previous appearance. "saved" follows slot assignment and pins.
  final Map<String, String> foreground;
  PathsRecipe? pin(String? group) => group == 'prep'
      ? prepPin
      : group == 'focus'
      ? focusPin
      : null;
  PathsRecipe view(String slot) =>
      pin(pathsGroup(slot)) ?? views[slot] ?? PathsRecipe.defaultFor(slot);
  bool off(String slot) =>
      pin(pathsGroup(slot)) == null && offSlots.contains(slot);
  String foregroundChoice(String slot) => foreground[slot] ?? 'off';
  PathsMap changed({
    String? last,
    double? duration,
    bool? loop,
    bool? sway,
    bool? reduced,
    bool? guide,
    String? resolution,
    List<int>? weights,
    PathsRecipe? prepPin,
    PathsRecipe? focusPin,
    bool clearPrep = false,
    bool clearFocus = false,
    Map<String, PathsRecipe>? views,
    Set<String>? offSlots,
    Map<String, String>? foreground,
  }) => PathsMap(
    last: last ?? this.last,
    duration: duration ?? this.duration,
    loop: loop ?? this.loop,
    sway: sway ?? this.sway,
    reduced: reduced ?? this.reduced,
    guide: guide ?? this.guide,
    resolution: resolution ?? this.resolution,
    weights: weights ?? this.weights,
    prepPin: clearPrep ? null : prepPin ?? this.prepPin,
    focusPin: clearFocus ? null : focusPin ?? this.focusPin,
    views: views ?? this.views,
    offSlots: offSlots ?? this.offSlots,
    foreground: foreground ?? this.foreground,
  );
  PathsMap assign(String slot, PathsRecipe value, {bool editPin = true}) {
    if (editPin && pathsGroup(slot) == 'prep' && prepPin != null)
      return changed(prepPin: value);
    if (editPin && pathsGroup(slot) == 'focus' && focusPin != null)
      return changed(focusPin: value);
    return changed(
      views: {...views, slot: value},
      offSlots: {...offSlots}..remove(slot),
    );
  }

  PathsMap setOff(String slot) => changed(
    offSlots: {...offSlots, slot},
    clearPrep: pathsGroup(slot) == 'prep',
    clearFocus: pathsGroup(slot) == 'focus',
  );
  PathsMap resetSlot(String slot) => changed(
    views: {...views}..remove(slot),
    offSlots: {...offSlots}..remove(slot),
    clearPrep: pathsGroup(slot) == 'prep',
    clearFocus: pathsGroup(slot) == 'focus',
  );
  PathsMap setForeground(String slot, String choice) =>
      changed(foreground: {...foreground, slot: choice});
  PathsMap? forForeground(String slot) {
    final choice = foregroundChoice(slot);
    if (choice == 'off') return null;
    if (choice == 'saved') return off(slot) ? null : this;
    final scene = PathsScene.values.where((s) => s.name == choice).firstOrNull;
    if (scene == null) return null;
    return changed(
      clearPrep: pathsGroup(slot) == 'prep',
      clearFocus: pathsGroup(slot) == 'focus',
    ).assign(slot, view(slot).withChanges(scene: scene), editPin: false);
  }

  // Exactly the authored closed version-1 renderer map; Off and foreground
  // layering choices live in the app envelope rather than modifying kit IDs.
  Map<String, Object?> kitJson() => {
    'version': 1,
    'last': last,
    'duration': duration,
    'loop': loop,
    'sway': sway,
    'reduced': reduced,
    'guide': guide,
    'resolution': resolution,
    'weights': weights,
    'pins': {'prep': prepPin?.toJson(), 'focus': focusPin?.toJson()},
    'views': {for (final e in views.entries) e.key: e.value.toJson()},
  };
  Map<String, Object?> toJson() => {
    'schema': 'ocf-paths-private-v1',
    'map': kitJson(),
    'off': offSlots.toList()..sort(),
    'foreground': foreground,
  };
  String encode() => jsonEncode(toJson());
  static PathsMap decode(String raw) {
    if (utf8.encode(raw).length > pathsMaxBytes)
      throw const FormatException('Paths map too large');
    var m = _map(jsonDecode(raw));
    Set<String> off = {};
    Map<String, String> foreground = {};
    if (m['schema'] == 'ocf-paths-private-v1') {
      _keys(m, {'schema', 'map', 'off', 'foreground'});
      final list = m['off'];
      if (list is! List ||
          list.length > pathsSlots.length ||
          list.any((x) => x is! String || !pathsSlots.contains(x)))
        throw const FormatException('Invalid off choices');
      off = Set<String>.from(list);
      if (off.length != list.length)
        throw const FormatException('Duplicate off choice');
      final f = _map(m['foreground']);
      for (final e in f.entries) {
        if (!pathsSlots.contains(e.key) ||
            e.value is! String ||
            ![
              'off',
              'saved',
              ...PathsScene.values.map((s) => s.name),
            ].contains(e.value))
          throw const FormatException('Invalid foreground choice');
        foreground[e.key] = e.value as String;
      }
      m = _map(m['map']);
    }
    _keys(m, {
      'version',
      'last',
      'duration',
      'loop',
      'sway',
      'reduced',
      'guide',
      'resolution',
      'weights',
      'pins',
      'views',
    });
    if (m['version'] != 1 ||
        !pathsModes.contains(m['last']) ||
        !['eco', 'normal', 'high'].contains(m['resolution']))
      throw const FormatException('Invalid Paths map');
    final weights = m['weights'];
    if (weights is! List ||
        weights.length != 6 ||
        weights.any((n) => n is! int || n < 1 || n > 999))
      throw const FormatException('Invalid cue weights');
    final pins = _map(m['pins']);
    _keys(pins, {'prep', 'focus'});
    final rawViews = _map(m['views']);
    if (rawViews.keys.any((k) => !pathsSlots.contains(k)))
      throw const FormatException('Invalid Paths slot');
    return PathsMap(
      last: m['last'] as String,
      duration: _number(m['duration'], 15, 10800),
      loop: _bool(m['loop']),
      sway: _bool(m['sway']),
      reduced: _bool(m['reduced']),
      guide: _bool(m['guide']),
      resolution: m['resolution'] as String,
      weights: List<int>.from(weights),
      prepPin: pins['prep'] == null ? null : PathsRecipe.parse(pins['prep']),
      focusPin: pins['focus'] == null ? null : PathsRecipe.parse(pins['focus']),
      views: {
        for (final e in rawViews.entries) e.key: PathsRecipe.parse(e.value),
      },
      offSlots: off,
      foreground: foreground,
    );
  }
}

class PathsMapStore {
  PathsMapStore(this.root);
  final Directory root;
  File get file => File('${root.path}/labs-paths-v1.json');
  Future<PathsMap> load() => PortableStoreAccess.read(root, () async {
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await file.length() > pathsMaxBytes)
      return PathsMap();
    try {
      return PathsMap.decode(await file.readAsString());
    } catch (_) {
      return PathsMap();
    }
  });
  Future<void> save(PathsMap map) => PortableStoreAccess.write(root, () async {
    final verified = PathsMap.decode(map.encode());
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type != FileSystemEntityType.notFound &&
        type != FileSystemEntityType.file)
      throw const FileSystemException('Invalid private Paths map target');
    final temp = await root.createTemp('.paths-map-');
    try {
      final f = await File('${temp.path}/map.json')
          .writeAsString(verified.encode(), flush: true);
      await f.rename(file.path);
    } finally {
      await temp.delete(recursive: true);
    }
  });
}

/// Preview weights are local practice timing only. Audio marker clocks must
/// provide the exact stable slot and absolute time instead of guessing.
class PathsClock {
  PathsClock(this.map);
  PathsMap map;
  double cumulative = 0;
  bool running = false;
  double get position => map.loop
      ? cumulative % map.duration
      : cumulative.clamp(0.0, map.duration);
  void advance(double dt) {
    if (!running || !dt.isFinite || dt < 0) return;
    cumulative = (cumulative + dt).clamp(0.0, 1e7);
    if (!map.loop && cumulative >= map.duration) {
      cumulative = map.duration;
      running = false;
    }
  }

  void seek(double value) {
    if (value.isFinite) cumulative = value.clamp(0.0, map.duration);
  }

  void play() {
    if (!map.loop && position >= map.duration) cumulative = 0;
    running = true;
  }

  void pause() {
    running = false;
  }

  void change(PathsMap next) {
    if (next.duration != map.duration)
      cumulative = position / map.duration * next.duration;
    map = next;
  }

  String slot([String? override]) {
    final mode = override ?? map.last;
    if (mode == 'journey')
      return 'focus.${15 + (position / map.duration * 7).floor().clamp(0, 6)}';
    if (mode != 'prep') return pathsSlots.contains(mode) ? mode : 'free';
    final target =
        position / map.duration * map.weights.fold<int>(0, (a, b) => a + b);
    var total = 0;
    for (var i = 0; i < 6; i++) {
      total += map.weights[i];
      if (target < total) return pathsPrepSlots[i];
    }
    return pathsPrepSlots.last;
  }
}
