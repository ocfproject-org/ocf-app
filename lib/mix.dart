// SPDX-License-Identifier: Apache-2.0
import 'media.dart';
import 'dart:convert';
import 'dart:io';

import 'engine.dart';
import 'portable_store_access.dart';

// Portable identifying fields, never absolute paths or Android URIs.
class MixDraft {
  MixDraft();
  final files = List<String?>.filled(3, null);
  final gains = <double>[.65, .5, .7, .35];
  final muted = List<bool>.filled(4, false);
  final repeats = List<bool>.filled(3, false);
  NoiseColor? noise = NoiseColor.pink;
  String? liveBackground;
  Set<String> get sourceKeys => {
    ...files.whereType<String>(),
    if (liveBackground case final key?) key,
  };
  double offset = 0;
  double gap = 30;
  double ambienceCrossfade = 0;
  int timer = 0;
  bool fade = false;
  double master = .4;

  int get loopMask {
    var mask = 0;
    for (var n = 0; n < repeats.length; n++) {
      if (repeats[n] || RealtimeFocusAudio.known(files[n])) mask |= 1 << n;
    }
    return mask;
  }

  double gain(int i) => muted[i] ? 0 : gains[i];

  Map<String, Object?> encode() => {
    'schemaVersion': liveBackground != null ? 5 : noise?.isFieldRecording == true ? 4 : noise == NoiseColor.sweepingPink ? 3 : noise?.isNatural == true ? 2 : 1,
    'sources': files,
    'levels': gains,
    'muted': muted,
    'repeats': repeats,
    'noise': noise?.name,
    if (liveBackground != null) 'liveBackground': liveBackground,
    'speechOffsetSeconds': offset,
    'speechGapSeconds': gap,
    'ambienceCrossfadeSeconds': ambienceCrossfade,
    'timerSeconds': timer,
    'fade': fade,
    'masterVolume': master,
  };

  factory MixDraft.decode(Map<String, Object?> data) {
    final version = data['schemaVersion'];
    if (version != 1 && version != 2 && version != 3 && version != 4 && version != 5) {
      throw const FormatException('This mix format is not supported.');
    }
    final sources = data['sources'];
    final levels = data['levels'];
    final muted = data['muted'];
    final repeats = data['repeats'];
    final noise = data['noise'];
    final live = data['liveBackground'];
    if (version == 5
        ? !RealtimeFocusAudio.known(live) || noise != null
        : data.containsKey('liveBackground')) {
      throw const FormatException('Invalid live mix background.');
    }
    final timer = data['timerSeconds'];
    final fade = data['fade'];
    final master = data['masterVolume'];
    final crossfade = data['ambienceCrossfadeSeconds'] ?? 0;
    final d = MixDraft();
    bool number(Object? x, num max) =>
        x is num && x.isFinite && x >= 0 && x <= max;
    if (sources is! List<Object?> ||
        sources.length != 3 ||
        RealtimeFocusAudio.known(sources[2]) ||
        !sources.every(
          (x) =>
              x == null || RealtimeFocusAudio.known(x) ||
              x is String &&
                  RegExp(r'^[a-f0-9]{64}\.(flac|wav|mp3)$').hasMatch(x),
        ) ||
        levels is! List<Object?> ||
        levels.length != 4 ||
        !levels.every((x) => number(x, 1)) ||
        muted is! List<Object?> ||
        muted.length != 4 ||
        !muted.every((x) => x is bool) ||
        repeats is! List<Object?> ||
        repeats.length != 3 ||
        !repeats.every((x) => x is bool) ||
        !(noise == null ||
            noise is String &&
                NoiseColor.values.any((color) => color.name == noise)) ||
        !number(data['speechOffsetSeconds'], 86400) ||
        !number(data['speechGapSeconds'], 86400) ||
        timer is! int ||
        timer < 0 ||
        timer > 86400 ||
        fade is! bool ||
        !number(master, 1) ||
        !number(crossfade, .25)) {
      throw const FormatException('This mix contains invalid settings.');
    }
    d.files.setAll(0, sources.cast<String?>());
    d.gains.setAll(0, levels.cast<num>().map((x) => x.toDouble()));
    d.muted.setAll(0, muted.cast<bool>());
    d.repeats.setAll(0, repeats.cast<bool>());
    d.liveBackground = live as String?;
    d.noise = noise == null ? null : NoiseColor.values.byName(noise as String);
    if ((version == 2) != (d.noise?.isNatural == true && d.noise?.isFieldRecording != true) ||
        (version == 4) != (d.noise?.isFieldRecording == true) ||
        (version == 3) != (d.noise == NoiseColor.sweepingPink)) {
      throw const FormatException('Invalid mix background format.');
    }
    d.offset = (data['speechOffsetSeconds']! as num).toDouble();
    d.gap = (data['speechGapSeconds']! as num).toDouble();
    d.timer = timer;
    d.fade = fade;
    d.master = (master! as num).toDouble();
    d.ambienceCrossfade = (crossfade as num).toDouble();
    return d;
  }

  static Future<MixDraft?> load(Directory root) =>
      PortableStoreAccess.read(root, () => _load(root));

  static Future<MixDraft?> _load(Directory root) async {
    final file = File('${root.path}/saved-mix.json');
    if (!await file.exists()) return null;
    if (await file.length() > 16384) {
      throw const FormatException('The saved mix is too large.');
    }
    return MixDraft.decode(
      jsonDecode(await file.readAsString()) as Map<String, Object?>,
    );
  }

  Future<void> save(Directory root) =>
      PortableStoreAccess.write(root, () => _save(root));

  Future<void> _save(Directory root) async {
    await root.create(recursive: true);
    final temp = await root.createTemp('.mix-');
    try {
      final file = await File('${temp.path}/draft.json')
          .writeAsString(jsonEncode(encode()), flush: true);
      await file.rename('${root.path}/saved-mix.json');
    } finally {
      await temp.delete(recursive: true);
    }
  }
}
