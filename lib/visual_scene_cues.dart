// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import 'visual_energy_scene.dart';
import 'visual_energy_scene_settings.dart';

/// Locale-independent scene identities only; never derive a command from
/// narration text or filename. A script author explicitly supplies typed cues.
enum CueCenter {
  root('chakra-root'),
  sacral('chakra-sacral'),
  solarPlexus('chakra-solar-plexus'),
  heart('chakra-heart'),
  throat('chakra-throat'),
  thirdEye('chakra-third-eye'),
  crown('chakra-crown');

  const CueCenter(this.id);
  final String id;
  static CueCenter decode(Object? id) => values.singleWhere((c) => c.id == id);
}

enum CueColor {
  traditional,
  white,
  red,
  orange,
  yellow,
  green,
  blue,
  indigo,
  violet,
}

Color cueColor(CueCenter center, CueColor color) => switch (color) {
  CueColor.traditional => chakraSpectrum[center.index],
  CueColor.white => const Color(0xfff4efff),
  _ => chakraSpectrum[color.index - 2],
};

enum VisualCueAction {
  select,
  activate,
  deactivate,
  animate,
  color,
  transition,
  pose,
  rebal,
  field,
  expansion,
  bodyMap,
  region,
  labels,
}

/// Explicit Stillwater visual commands remain data only. No audio identity,
/// arbitrary code, path or URL is accepted.
enum CueField { off, rebal, sphere }

enum CueBodyMap {
  off('off'),
  nerves('nerves'),
  circulation('circulation'),
  musclesBones('muscles-bones'),
  organsGlands('organs-glands'),
  combined('combined');

  const CueBodyMap(this.wire);
  final String wire;
}

const cueBodyRegions = <String>{
  'body-left-hip',
  'body-left-knee',
  'body-left-ankle',
  'body-left-foot',
  'body-left-thigh',
  'body-left-calf',
  'body-left-shoulder',
  'body-left-elbow',
  'body-left-wrist',
  'body-left-palm',
  'body-left-upper-arm',
  'body-left-forearm',
  'body-right-hip',
  'body-right-knee',
  'body-right-ankle',
  'body-right-foot',
  'body-right-thigh',
  'body-right-calf',
  'body-right-shoulder',
  'body-right-elbow',
  'body-right-wrist',
  'body-right-palm',
  'body-right-upper-arm',
  'body-right-forearm',
  'body-brain',
  'body-brow',
  'body-jaw',
  'body-neck',
  'body-thyroid',
  'body-sternum',
  'body-heart',
  'body-upper-spine',
  'body-mid-spine',
  'body-lower-spine',
  'body-navel',
  'body-pelvis',
  'body-abdomen',
  'body-liver',
  'body-stomach',
  'body-intestines',
  'body-pituitary',
  'body-left-lung',
  'body-left-kidney',
  'body-left-adrenal',
  'body-left-temple',
  'body-left-ear',
  'body-right-lung',
  'body-right-kidney',
  'body-right-adrenal',
  'body-right-temple',
  'body-right-ear',
};

class VisualCue {
  const VisualCue._(
    this.atMs,
    this.action, {
    this.center,
    this.flag,
    this.color,
    this.pose,
    this.targetStrength,
    this.transitionMs,
    this.field,
    this.bodyMap,
    this.region,
  });
  final int atMs;
  final VisualCueAction action;
  final CueCenter? center;
  final bool? flag;
  final CueColor? color;
  final HumanoidPose? pose;
  final double? targetStrength;
  final int? transitionMs;
  final CueField? field;
  final CueBodyMap? bodyMap;
  final String? region;

  static VisualCue parse(Map<String, dynamic> row, int duration) {
    final stamp = row['at_ms'];
    if (stamp is! int || stamp < 0 || stamp > duration)
      throw const FormatException('Invalid visual cue time');
    final action = VisualCueAction.values.byName(row['action'] as String);
    final target = row['center'];
    final center = target == null ? null : CueCenter.decode(target);
    final keys = <String>{'at_ms', 'action'};
    bool? flag;
    CueColor? color;
    HumanoidPose? pose;
    double? strength;
    int? transition;
    CueField? field;
    CueBodyMap? bodyMap;
    String? region;
    switch (action) {
      case VisualCueAction.select:
      case VisualCueAction.activate:
      case VisualCueAction.deactivate:
        if (center == null)
          throw const FormatException('Missing center target');
        keys.add('center');
        break;
      case VisualCueAction.animate:
        if (center == null)
          throw const FormatException('Missing animation target');
        keys.addAll(['center', 'enabled']);
        flag = row['enabled'] as bool;
        break;
      case VisualCueAction.color:
        if (center == null) throw const FormatException('Missing color target');
        keys.addAll(['center', 'color']);
        color = CueColor.values.byName(row['color'] as String);
        break;
      case VisualCueAction.transition:
        if (center == null)
          throw const FormatException('Missing transition target');
        keys.addAll(['center', 'strength', 'duration_ms']);
        strength = (row['strength'] as num).toDouble();
        transition = row['duration_ms'] as int;
        if (!strength.isFinite ||
            strength < 0 ||
            strength > 1 ||
            transition < 0 ||
            transition > 60000 ||
            stamp + transition > duration)
          throw const FormatException('Invalid visual transition');
        break;
      case VisualCueAction.pose:
        keys.add('pose');
        pose = HumanoidPose.values.byName(row['pose'] as String);
        break;
      case VisualCueAction.rebal:
      case VisualCueAction.labels:
        keys.add('enabled');
        flag = row['enabled'] as bool;
        break;
      case VisualCueAction.field:
        keys.add('field');
        field = CueField.values.byName(row['field'] as String);
        break;
      case VisualCueAction.expansion:
        keys.addAll(['fraction', 'duration_ms']);
        strength = (row['fraction'] as num).toDouble();
        transition = row['duration_ms'] as int;
        if (!strength.isFinite ||
            strength < 0 ||
            strength > 1 ||
            transition < 0 ||
            transition > 60000 ||
            stamp + transition > duration)
          throw const FormatException('Invalid sphere expansion');
        break;
      case VisualCueAction.bodyMap:
        keys.add('system');
        bodyMap = CueBodyMap.values.singleWhere((m) => m.wire == row['system']);
        break;
      case VisualCueAction.region:
        keys.add('region');
        region = row['region'] as String;
        if (region != 'all' && !cueBodyRegions.contains(region))
          throw const FormatException('Invalid body region');
        break;
    }
    if (row.length != keys.length || !row.keys.every(keys.contains))
      throw const FormatException('Unknown visual cue field');
    return VisualCue._(
      stamp,
      action,
      center: center,
      flag: flag,
      color: color,
      pose: pose,
      targetStrength: strength,
      transitionMs: transition,
      field: field,
      bodyMap: bodyMap,
      region: region,
    );
  }

  Map<String, Object?> toJson() => {
    'at_ms': atMs,
    'action': action.name,
    if (center != null) 'center': center!.id,
    if (flag != null) 'enabled': flag,
    if (color != null) 'color': color!.name,
    if (pose != null) 'pose': pose!.name,
    if (targetStrength != null)
      (action == VisualCueAction.expansion ? 'fraction' : 'strength'):
          targetStrength,
    if (transitionMs != null) 'duration_ms': transitionMs,
    if (field != null) 'field': field!.name,
    if (bodyMap != null) 'system': bodyMap!.wire,
    if (region != null) 'region': region,
  };
}

class _Strength {
  const _Strength(this.start, this.end, this.from, this.to);
  final int start, end;
  final double from, to;
  double at(int time) => end == start || time >= end
      ? to
      : time <= start
      ? from
      : from + (to - from) * (time - start) / (end - start);
}

class _Motion {
  const _Motion(this.at, this.elapsed, this.running);
  final int at, elapsed;
  final bool running;
  int elapsedAt(int time) => elapsed + (running ? time - at : 0);
}

/// Immutable scene frame at a script/session playback position. The app
/// renderer and offline frame export share this deterministic state.
class VisualCueFrame {
  VisualCueFrame({
    required this.positionMs,
    required this.pose,
    required this.overlay,
    required this.selected,
    required Map<CueCenter, double> strengths,
    required Map<CueCenter, CueColor> colors,
    required Map<CueCenter, int> elapsed,
    this.field = CueField.off,
    this.expansion = 0,
    this.bodyMap = CueBodyMap.off,
    this.region = 'all',
    this.labels = true,
  }) : strengths = Map.unmodifiable(strengths),
       colors = Map.unmodifiable(colors),
       motionElapsedMs = Map.unmodifiable(elapsed);
  final int positionMs;
  final HumanoidPose pose;
  final bool overlay;
  final CueCenter selected;
  final Map<CueCenter, double> strengths;
  final Map<CueCenter, CueColor> colors;
  final Map<CueCenter, int> motionElapsedMs;
  final CueField field;
  final double expansion;
  final CueBodyMap bodyMap;
  final String region;
  final bool labels;

  EnergySceneSettings settings(EnergySceneSettings preferences) =>
      preferences.copyWith(pose: pose, overlay: overlay);
  List<EnergyVortex> vortices(
    String Function(CueCenter) label, {
    bool reducedMotion = false,
  }) => [
    for (final c in CueCenter.values)
      EnergyVortex(
        index: c.index,
        color: cueColor(c, colors[c]!),
        label: label(c),
        active: selected == c,
        strength: strengths[c]!,
        phaseOverride: reducedMotion ? 0 : motionElapsedMs[c]! / 12000,
      ),
  ];
}

/// Version 1 closed data schema. Reject unknown IDs, arbitrary actions and
/// fields, nonmonotonic times, unbounded lengths, or transitions past end.
/// JSON never carries a URL, code, media file, audio bed or device identifier.
class VisualCueTrack {
  VisualCueTrack._(this.durationMs, List<VisualCue> cues)
    : cues = List.unmodifiable(cues);
  final int durationMs;
  final List<VisualCue> cues;
  static VisualCueTrack decode(String source) {
    if (source.length > 65536)
      throw const FormatException('Visual cue track too large');
    try {
      final data = jsonDecode(source);
      if (data is! Map<String, dynamic> ||
          data.length != 4 ||
          data['schema'] != 1 ||
          data['scene'] != 'energy-practice-v1' ||
          data['duration_ms'] is! int ||
          data['cues'] is! List)
        throw const FormatException('Invalid visual cue track');
      final duration = data['duration_ms'] as int;
      final rows = data['cues'] as List;
      if (duration < 1 || duration > 24 * 60 * 60 * 1000 || rows.length > 512)
        throw const FormatException('Visual track bounds');
      final cues = <VisualCue>[];
      var previous = -1;
      for (final row in rows) {
        final cue = VisualCue.parse(row as Map<String, dynamic>, duration);
        if (cue.atMs < previous)
          throw const FormatException('Unordered visual cue track');
        previous = cue.atMs;
        cues.add(cue);
      }
      return VisualCueTrack._(duration, cues);
    } catch (e) {
      throw const FormatException('Invalid visual cue track');
    }
  }

  Map<String, Object> toJson() => {
    'schema': 1,
    'scene': 'energy-practice-v1',
    'duration_ms': durationMs,
    'cues': cues.map((c) => c.toJson()).toList(),
  };

  VisualCueFrame frameAt(int positionMs) {
    final time = positionMs.clamp(0, durationMs);
    var pose = HumanoidPose.seated;
    var overlay = false;
    var selected = CueCenter.root;
    var field = CueField.off, bodyMap = CueBodyMap.off;
    var expansion = const _Strength(0, 0, 0, 0);
    var region = 'all', labels = true;
    final strengths = {
      for (final c in CueCenter.values) c: const _Strength(0, 0, .35, .35),
    };
    final colors = {for (final c in CueCenter.values) c: CueColor.traditional};
    final motion = {
      for (final c in CueCenter.values) c: const _Motion(0, 0, false),
    };
    for (final cue in cues) {
      if (cue.atMs > time) break;
      final c = cue.center;
      switch (cue.action) {
        case VisualCueAction.select:
          selected = c!;
          break;
        case VisualCueAction.activate:
        case VisualCueAction.deactivate:
          final v = cue.action == VisualCueAction.activate ? 1.0 : 0.0;
          strengths[c!] = _Strength(cue.atMs, cue.atMs, v, v);
          break;
        case VisualCueAction.animate:
          motion[c!] = _Motion(
            cue.atMs,
            motion[c]!.elapsedAt(cue.atMs),
            cue.flag!,
          );
          break;
        case VisualCueAction.color:
          colors[c!] = cue.color!;
          break;
        case VisualCueAction.transition:
          strengths[c!] = _Strength(
            cue.atMs,
            cue.atMs + cue.transitionMs!,
            strengths[c]!.at(cue.atMs),
            cue.targetStrength!,
          );
          break;
        case VisualCueAction.pose:
          pose = cue.pose!;
          break;
        case VisualCueAction.rebal:
          overlay = cue.flag!;
          break;
        case VisualCueAction.field:
          field = cue.field!;
          break;
        case VisualCueAction.expansion:
          expansion = _Strength(
            cue.atMs,
            cue.atMs + cue.transitionMs!,
            expansion.at(cue.atMs),
            cue.targetStrength!,
          );
          break;
        case VisualCueAction.bodyMap:
          bodyMap = cue.bodyMap!;
          break;
        case VisualCueAction.region:
          region = cue.region!;
          break;
        case VisualCueAction.labels:
          labels = cue.flag!;
          break;
      }
    }
    return VisualCueFrame(
      positionMs: time,
      pose: pose,
      overlay: overlay,
      selected: selected,
      field: field,
      expansion: expansion.at(time),
      bodyMap: bodyMap,
      region: region,
      labels: labels,
      strengths: {for (final c in CueCenter.values) c: strengths[c]!.at(time)},
      colors: colors,
      elapsed: {
        for (final c in CueCenter.values) c: motion[c]!.elapsedAt(time),
      },
    );
  }
}

/// Playback adapter: position comes from the session/narration transport, never
/// from a selected background Focus bed, its gain, or renderer wall time.
/// Seeking is a pure resample, not replaying old visual cues. Pause freezes the
/// provided position. Manual override/no-image are viewer policy, not script.
class VisualCuePlayback {
  VisualCuePlayback(this.track);
  final VisualCueTrack track;
  int _position = 0;
  bool _playing = false;
  bool follow = true;
  bool noImage = false;
  bool reducedMotion = false;
  VisualCueFrame? _manual;
  bool get playing => _playing;
  int get positionMs => _position;
  void transport({required int positionMs, required bool playing}) {
    if (playing || _playing) _position = positionMs.clamp(0, track.durationMs);
    _playing = playing;
  }

  void seek(int positionMs) {
    _position = positionMs.clamp(0, track.durationMs);
  }

  void reset() {
    _position = 0;
    _playing = false;
    follow = true;
    _manual = null;
  }

  void manual(VisualCueFrame frame) {
    follow = false;
    _manual = frame;
  }

  VisualCueFrame? get frame => noImage
      ? null
      : (!follow && _manual != null ? _manual : track.frameAt(_position));
  double get fieldPhase => reducedMotion
      ? 0
      : (follow ? _position : _manual?.positionMs ?? _position) / 12000;
}

/// Deliberately synthetic, silent local demonstration, not an official guided
/// recording or inferred cue track. Used by live preview and offline exports.
const sampleVisualCueScript = '''
{"schema":1,"scene":"energy-practice-v1","duration_ms":12000,"cues":[
{"at_ms":0,"action":"pose","pose":"seated"},
{"at_ms":0,"action":"select","center":"chakra-root"},
{"at_ms":0,"action":"activate","center":"chakra-root"},
{"at_ms":0,"action":"animate","center":"chakra-root","enabled":true},
{"at_ms":2000,"action":"transition","center":"chakra-root","strength":0.35,"duration_ms":1000},
{"at_ms":3000,"action":"select","center":"chakra-heart"},
{"at_ms":3000,"action":"animate","center":"chakra-heart","enabled":true},
{"at_ms":3000,"action":"transition","center":"chakra-heart","strength":1,"duration_ms":1000},
{"at_ms":4000,"action":"rebal","enabled":true},
{"at_ms":6000,"action":"select","center":"chakra-throat"},
{"at_ms":6000,"action":"color","center":"chakra-throat","color":"white"},
{"at_ms":6000,"action":"activate","center":"chakra-throat"},
{"at_ms":6000,"action":"animate","center":"chakra-throat","enabled":true},
{"at_ms":8000,"action":"pose","pose":"supine"},
{"at_ms":9000,"action":"select","center":"chakra-crown"},
{"at_ms":9000,"action":"activate","center":"chakra-crown"},
{"at_ms":9000,"action":"animate","center":"chakra-crown","enabled":true},
{"at_ms":11000,"action":"animate","center":"chakra-crown","enabled":false},
{"at_ms":11000,"action":"deactivate","center":"chakra-throat"}
]}''';
