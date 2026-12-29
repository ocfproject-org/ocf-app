// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;

import 'media.dart';
import 'guided_visual_slots.dart';
import 'personal_takes.dart';
import 'timeline.dart';

/// The neutral guided-preparation starter. Its stable control IDs overlap
/// Smart Play where applicable, but it never splices a recorded Smart session.
enum PreparationPart {
  comfort('body-comfort', 'Settle in'),
  box('preparation', 'Transmutation Box'),
  relaxation('relaxation', 'Relaxation'),
  tuning('resonant-tuning', 'Resonant Tuning'),
  energyBall('energy-ball', 'Energy Ball'),
  focusTen('focus-ten', 'Focus 10 entry');

  const PreparationPart(this.id, this.label);
  final String id, label;

  Set<PreparationOption> get options => switch (this) {
    comfort ||
    focusTen => const {PreparationOption.full, PreparationOption.off},
    relaxation => const {
      PreparationOption.full,
      PreparationOption.short,
      PreparationOption.off,
    },
    box || tuning || energyBall => const {
      PreparationOption.full,
      PreparationOption.reminder,
      PreparationOption.off,
    },
  };
}

enum PreparationOption { full, short, reminder, off }

enum PreparationMode { guided, silent, omitted }

typedef PreparationSelection = ({
  PreparationPart part,
  PreparationOption option,
});

final _mediaKey = RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$');
final _sha = RegExp(r'^[a-f0-9]{64}$');
final _locale = RegExp(r'^[a-z]{2,3}(?:-[a-zA-Z0-9]{2,8}){0,3}$');
final _resource = RegExp(r'^hplus\.[a-z0-9]+(?:[.-][a-z0-9]+)+$');

Never _invalid(String message) => throw FormatException(message);

Map<String, Object?> _object(Object? value, Set<String> keys) {
  if (value is! Map<String, Object?> ||
      value.length != keys.length ||
      !value.keys.toSet().containsAll(keys)) {
    _invalid('Invalid preparation object.');
  }
  return value;
}

T _enum<T extends Enum>(List<T> values, Object? name) =>
    values.where((value) => value.name == name).firstOrNull ??
    _invalid('Unsupported preparation option.');

String _key(Object? value) {
  if (value is! String || !_mediaKey.hasMatch(value)) {
    _invalid('Select an exact local narration audio key.');
  }
  return value;
}

int _frames(Object? value, {int min = 0}) {
  if (value is! int || value < min || value > timelineMaxFrames) {
    _invalid('Preparation timing must be within 24 hours.');
  }
  return value;
}

TakePrompt _identity(Object? value) {
  final data = _object(value, {
    'resource',
    'locale',
    'sourceRevision',
    'wordingRevision',
  });
  final resource = data['resource'];
  final locale = data['locale'];
  final source = data['sourceRevision'];
  final words = data['wordingRevision'];
  if (resource is! String ||
      resource.length > 160 ||
      !_resource.hasMatch(resource) ||
      locale is! String ||
      !_locale.hasMatch(locale) ||
      source is! String ||
      !_sha.hasMatch(source) ||
      words is! String ||
      !_sha.hasMatch(words)) {
    _invalid('Invalid shared preparation prompt identity.');
  }
  return (
    resource: resource,
    locale: locale,
    sourceRevision: source,
    wordingRevision: words,
  );
}

Map<String, Object?> _identityJson(TakePrompt prompt) => {
  'resource': prompt.resource,
  'locale': prompt.locale,
  'sourceRevision': prompt.sourceRevision,
  'wordingRevision': prompt.wordingRevision,
};

/// A local narration clip, optionally an exact accepted shared-take identity.
/// A local clip without an identity is an explicit listener-selected recording,
/// never a verified project clip or a claim about what its narration says.
class PreparationClip {
  PreparationClip({
    required String audioKey,
    int startFrame = 0,
    this.sharedPrompt,
  }) : audioKey = _key(audioKey),
       startFrame = _frames(startFrame) {
    if (sharedPrompt case final prompt?) {
      _identity(_identityJson(prompt));
    }
  }

  factory PreparationClip.fromJson(Object? value) {
    final data = _object(value, {'audioKey', 'startFrame', 'sharedPrompt'});
    return PreparationClip(
      audioKey: _key(data['audioKey']),
      startFrame: _frames(data['startFrame']),
      sharedPrompt: data['sharedPrompt'] == null
          ? null
          : _identity(data['sharedPrompt']),
    );
  }

  final String audioKey;
  final int startFrame;
  final TakePrompt? sharedPrompt;

  Map<String, Object?> toJson() => {
    'audioKey': audioKey,
    'startFrame': startFrame,
    'sharedPrompt': sharedPrompt == null ? null : _identityJson(sharedPrompt!),
  };
}

/// A caller must supply the ordered expected prompt identities from an
/// independently resolved supported version of the shared preparation.
/// Independently resolved authored anchors for an exact accepted take set.
class SharedPreparationTiming {
  SharedPreparationTiming(List<int> starts, int durationFrames)
    : starts = List.unmodifiable(starts.map(_frames)),
      durationFrames = _frames(durationFrames, min: 2);
  final List<int> starts;
  final int durationFrames;
}

class SharedPreparationBindings {
  SharedPreparationBindings({
    required Map<PreparationSelection, List<TakePrompt>> expected,
    required Map<TakePrompt, String> accepted,
    Map<PreparationSelection, SharedPreparationTiming> timing = const {},
    this.requireTiming = false,
  }) : timing = Map.unmodifiable(timing),
       expected = Map.unmodifiable({
         for (final entry in expected.entries)
           entry.key: List<TakePrompt>.unmodifiable(entry.value),
       }),
       accepted = Map.unmodifiable(accepted);

  final Map<PreparationSelection, List<TakePrompt>> expected;
  final Map<TakePrompt, String> accepted;
  final Map<PreparationSelection, SharedPreparationTiming> timing;
  final bool requireTiming;
}

class PreparationStep {
  PreparationStep({
    required this.part,
    required this.option,
    required this.mode,
    int? durationFrames,
    List<PreparationClip> clips = const [],
  }) : durationFrames = durationFrames == null
           ? null
           : _frames(durationFrames, min: 2),
       clips = List.unmodifiable(clips) {
    if (!part.options.contains(option) ||
        (option == PreparationOption.off) !=
            (mode == PreparationMode.omitted) ||
        (mode == PreparationMode.omitted && durationFrames != null) ||
        (mode == PreparationMode.silent && durationFrames == null) ||
        (mode != PreparationMode.guided && clips.isNotEmpty) ||
        clips.length > 64) {
      _invalid('Invalid preparation choices for ${part.label}.');
    }
    if (clips.any((clip) => clip.sharedPrompt != null) &&
        clips.any((clip) => clip.sharedPrompt == null)) {
      _invalid(
        'Select either an exact shared sequence or local narration for ${part.label}.',
      );
    }
  }

  factory PreparationStep.fromJson(Object? value) {
    final data = _object(value, {
      'part',
      'option',
      'mode',
      'durationFrames',
      'clips',
    });
    final part =
        PreparationPart.values.where((p) => p.id == data['part']).firstOrNull ??
        _invalid('Unknown preparation component.');
    final clips = data['clips'];
    if (clips is! List || clips.length > 64) {
      _invalid('Too many preparation clips.');
    }
    return PreparationStep(
      part: part,
      option: _enum(PreparationOption.values, data['option']),
      mode: _enum(PreparationMode.values, data['mode']),
      durationFrames: data['durationFrames'] == null
          ? null
          : _frames(data['durationFrames'], min: 2),
      clips: clips.map(PreparationClip.fromJson).toList(),
    );
  }

  final PreparationPart part;
  final PreparationOption option;
  final PreparationMode mode;
  final int? durationFrames;
  final List<PreparationClip> clips;

  PreparationSelection get selection => (part: part, option: option);

  /// Null is the existing portable fit-to-narration representation. An
  /// explicit duration (including legacy saved values) is never inferred to
  /// be automatic just because it happens to match a source's duration.
  PreparationStep withDuration(int? frames) => PreparationStep(
    part: part,
    option: option,
    mode: mode,
    durationFrames: frames,
    clips: clips,
  );

  /// Use the same verified placements and measured lengths as compilation,
  /// including authored pauses for exact shared sources. An unresolved or
  /// invalid source is not assigned an invented default.
  int? fittedDurationFrames(
    Map<String, LocalAudio> library, {
    SharedPreparationBindings? shared,
  }) {
    if (mode != PreparationMode.guided || clips.isEmpty) return null;
    try {
      final blocks = withDuration(null).compileBlocks(library, shared: shared);
      return blocks.fold<int>(
        0,
        (total, block) => total + block.resolveFrames(library),
      );
    } on FormatException {
      return null;
    }
  }

  Map<String, Object?> toJson() => {
    'part': part.id,
    'option': option.name,
    'mode': mode.name,
    'durationFrames': durationFrames,
    'clips': clips.map((clip) => clip.toJson()).toList(),
  };

  SessionSegment? compile(
    Map<String, LocalAudio> library, {
    SharedPreparationBindings? shared,
    String? title,
  }) {
    final blocks = compileBlocks(library, shared: shared, title: title);
    if (blocks.length > 1) {
      _invalid(
        'Use the complete ordered preparation blocks for ${part.label}.',
      );
    }
    return blocks.firstOrNull;
  }

  /// Split long narration sections at the next authored clip anchor. The
  /// native block voice limit stays unchanged; no clip or pause is truncated.
  List<SessionSegment> compileBlocks(
    Map<String, LocalAudio> library, {
    SharedPreparationBindings? shared,
    String? title,
  }) {
    final label = title ?? part.label;
    if (mode == PreparationMode.omitted) return const [];
    if (mode == PreparationMode.silent) {
      return [
        withGuidedPreparationSlot(
          SessionSegment(
            title: label,
            voices: const [],
            fixedFrames: durationFrames!,
          ),
          GuidedPreparationSlot.values.byName(part.name),
        ),
      ];
    }
    SharedPreparationTiming? authored;
    if (clips.isEmpty) {
      _invalid(
        'Choose or record guided narration for $label, or explicitly select silence or omit it.',
      );
    }
    if (clips.first.sharedPrompt != null) {
      final expected = shared?.expected[selection];
      if (shared == null ||
          expected == null ||
          expected.length != clips.length) {
        _invalid('Resolve the complete exact shared preparation for $label.');
      }
      for (final (i, clip) in clips.indexed) {
        if (clip.sharedPrompt != expected[i] ||
            shared.accepted[expected[i]] != clip.audioKey) {
          _invalid('Restore the exact accepted wording and locale for $label.');
        }
      }
      authored = shared.timing[selection];
      if ((shared.requireTiming && authored == null) ||
          (authored != null &&
              (authored.starts.length != clips.length ||
                  !clips.indexed.every(
                    (row) => row.$2.startFrame == authored!.starts[row.$1],
                  )))) {
        _invalid('Restore the exact shared preparation timing for $label.');
      }
    }
    var end = 0;
    for (final clip in clips) {
      final audio = library[clip.audioKey];
      if (audio == null ||
          audio.key != clip.audioKey ||
          audio.role != MediaRole.narration) {
        _invalid(
          'Restore the selected local narration for $label (not a mixed recording).',
        );
      }
      // Honor the authored anchors and the actual measured narration length.
      // No time stretching, guessing a clip range, or overlapping speech.
      if (clip.startFrame < end) _invalid('Narration clips overlap in $label.');
      final measured = timelineFramesForSeconds(audio.seconds);
      if (measured < 2)
        _invalid('The local narration for $label is too short.');
      end = clip.startFrame + measured;
    }
    final minimum = math.max(end, authored?.durationFrames ?? end);
    if (durationFrames != null && durationFrames! < minimum) {
      _invalid('Increase the duration for $label to fit its narration.');
    }
    final total = _frames(math.max(minimum, durationFrames ?? minimum), min: 2);
    final blocks = <SessionSegment>[];
    for (var first = 0; first < clips.length; first += timelineMaxVoices) {
      final next = math.min(clips.length, first + timelineMaxVoices);
      final start = first == 0 ? 0 : clips[first].startFrame;
      final stop = next == clips.length ? total : clips[next].startFrame;
      blocks.add(
        withGuidedPreparationSlot(
          SessionSegment(
            title: label,
            voices: [
              for (var i = first; i < next; i++)
                SegmentVoice(clips[i].audioKey, clips[i].startFrame - start, 1),
            ],
            fixedFrames: _frames(stop - start, min: 2),
          ),
          GuidedPreparationSlot.values.byName(part.name),
        ),
      );
    }
    return List.unmodifiable(blocks);
  }
}

/// Immutable, complete ordered preparation choices. The default is full
/// guided, *unresolved* until the listener chooses actual narration. There is
/// no auto-selection of a mixed recording and no implicit conversion to silence.
class PreparationPlan {
  PreparationPlan(List<PreparationStep> steps)
    : steps = List.unmodifiable(steps) {
    if (steps.length != PreparationPart.values.length ||
        !steps.indexed.every(
          (row) => row.$2.part == PreparationPart.values[row.$1],
        )) {
      _invalid('Preparation needs every component in the supported order.');
    }
  }

  factory PreparationPlan.full() => PreparationPlan([
    for (final part in PreparationPart.values)
      PreparationStep(
        part: part,
        option: PreparationOption.full,
        mode: PreparationMode.guided,
      ),
  ]);

  factory PreparationPlan.fromJson(Object? value) {
    final data = _object(value, {'schemaVersion', 'steps'});
    final steps = data['steps'];
    if (data['schemaVersion'] != 1 ||
        steps is! List ||
        steps.length != PreparationPart.values.length) {
      _invalid('Unsupported preparation recipe.');
    }
    return PreparationPlan(steps.map(PreparationStep.fromJson).toList());
  }

  final List<PreparationStep> steps;

  PreparationPlan withStep(PreparationStep replacement) => PreparationPlan([
    for (final step in steps)
      step.part == replacement.part ? replacement : step,
  ]);

  Map<String, Object?> toJson() => {
    'schemaVersion': 1,
    'steps': steps.map((step) => step.toJson()).toList(),
  };

  List<SessionSegment> compile(
    Map<String, LocalAudio> library, {
    SharedPreparationBindings? shared,
    Set<PreparationPart> requiredGuided = const {},
    String Function(PreparationPart)? label,
  }) => [
    for (final step in steps)
      ..._compileStep(step, library, shared, requiredGuided, label),
  ];

  List<SessionSegment> _compileStep(
    PreparationStep step,
    Map<String, LocalAudio> library,
    SharedPreparationBindings? shared,
    Set<PreparationPart> requiredGuided,
    String Function(PreparationPart)? label,
  ) {
    if (requiredGuided.contains(step.part) &&
        step.mode != PreparationMode.guided) {
      _invalid('This template requires guided ${step.part.label}.');
    }
    return step.compileBlocks(
      library,
      shared: shared,
      title: label?.call(step.part),
    );
  }
}
