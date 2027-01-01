// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:math' as math;

import 'audio_source_roles.dart';
import 'media.dart';
import 'guided_visual_slots.dart';
import 'mix.dart';
import 'official_focus_beds.dart';
import 'session_pack.dart';
import 'template_preparation.dart';
import 'timeline.dart';

final _mediaKey = RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$');

Never _invalid(String message) => throw FormatException(message);

Map<String, Object?> _object(Object? value, Set<String> keys) {
  if (value is! Map<String, Object?> ||
      value.length != keys.length ||
      !value.keys.toSet().containsAll(keys)) {
    _invalid('Invalid Focus journey recipe.');
  }
  return value;
}

String _bedKey(Object? value) => RealtimeFocusAudio.known(value) ? value as String : _key(value);

String _key(Object? value) {
  if (value is! String || !_mediaKey.hasMatch(value)) {
    _invalid('Choose an exact local audio identity for the Focus bed.');
  }
  return value;
}

int _level(Object? value) {
  if (value is! int || value < 1 || value > 99) {
    _invalid('Choose a numbered Focus level between 1 and 99.');
  }
  return value;
}

int _frames(Object? value, {int min = 0}) {
  if (value is! int || value < min || value > timelineMaxFrames) {
    _invalid('Set a journey time within 24 hours.');
  }
  return value;
}

double _gain(Object? value) {
  if (value is! num || !value.isFinite || value < 0 || value > 1) {
    _invalid('Set the bed gain between zero and 100%.');
  }
  return value.toDouble();
}

String _title(Object? value) {
  if (value is! String ||
      value.trim().isEmpty ||
      value.trim().length > 120 ||
      value.codeUnits.any((c) => c < 32 || c == 127)) {
    _invalid('Use a name between 1 and 120 characters.');
  }
  return value.trim();
}

const journeyCountWordingMaxLength = 4096;

String _countWording(Object? value) {
  if (value is! String || value.trim().isEmpty ||
      value.trim().length > journeyCountWordingMaxLength ||
      value.codeUnits.any((c) => c < 32 || c == 127)) {
    _invalid('Enter valid reading words.');
  }
  return value.trim();
}

T _enum<T extends Enum>(List<T> values, Object? name) =>
    values.where((value) => value.name == name).firstOrNull ??
    _invalid('Unknown journey option.');

bool _bool(Object? value) =>
    value is bool ? value : _invalid('Invalid journey boolean.');

enum JourneyBedOrigin { catalog, local }

/// An exact content-addressed selection, not a guessed bed by title or number.
class JourneyBedReference {
  JourneyBedReference({
    required String audioKey,
    required this.origin,
    this.acknowledgeExperimental = false,
  }) : audioKey = _bedKey(audioKey) {
    if (RealtimeFocusAudio.known(audioKey) && origin != JourneyBedOrigin.local) {
      _invalid('A live bed cannot claim a pinned file identity.');
    }
    if (origin == JourneyBedOrigin.local && acknowledgeExperimental) {
      _invalid(
        'A user-selected local bed is not an official experimental preset.',
      );
    }
  }

  factory JourneyBedReference.fromJson(Object? value) {
    final data = _object(value, {
      'audioKey',
      'origin',
      'acknowledgeExperimental',
    });
    return JourneyBedReference(
      audioKey: _bedKey(data['audioKey']),
      origin: _enum(JourneyBedOrigin.values, data['origin']),
      acknowledgeExperimental: _bool(data['acknowledgeExperimental']),
    );
  }

  final String audioKey;
  final JourneyBedOrigin origin;
  final bool acknowledgeExperimental;

  Map<String, Object?> toJson() => {
    'audioKey': audioKey,
    'origin': origin.name,
    'acknowledgeExperimental': acknowledgeExperimental,
  };
}

/// The current bundled catalog and its explicit variants. Availability is
/// deliberately separate from timeline Focus metadata and sweep eligibility.
class FocusJourneyBedCatalog {
  factory FocusJourneyBedCatalog(Iterable<OfficialFocusBed> beds) {
    final numbered = <int>{};
    final indexed = <String, OfficialFocusBed>{};
    for (final bed in beds) {
      if (_relatedLevel(bed) == null) continue;
      if (indexed.containsKey(bed.key) ||
          bed.preset == null && !numbered.add(bed.level)) {
        _invalid('Ambiguous numbered Focus bed in catalogue.');
      }
      indexed[bed.key] = bed;
    }
    return FocusJourneyBedCatalog._(Map.unmodifiable(indexed));
  }

  FocusJourneyBedCatalog._(this._beds);
  final Map<String, OfficialFocusBed> _beds;

  static int? _relatedLevel(OfficialFocusBed bed) =>
      bed.preset == null ? bed.level : bed.preset!.relatedFocusLevel;

  /// The explicitly named older profile in the existing pinned catalogue.
  /// Never decide a profile's provenance by matching a translated title.
  static bool isExperimental(OfficialFocusBed bed) =>
      bed.preset?.id == 'focus-11-older-flac';

  List<OfficialFocusBed> choicesFor(int level) => List.unmodifiable([
    for (final bed in _beds.values)
      if (_relatedLevel(bed) == level && level != 20) bed,
  ]);

  Set<int> get availableLevels => {
    for (final bed in _beds.values)
      if (_relatedLevel(bed) case final int level when level != 20) level,
  };

  /// A starter may preselect the exact same-level numbered asset only; never
  /// pick a derivative or another level when that asset is unavailable.
  JourneyBedReference? preferred(int level) {
    if (level == 20) return null;
    final bed = choicesFor(level)
        .where((bed) => bed.preset == null)
        .firstOrNull;
    return bed == null
        ? null
        : JourneyBedReference(
            audioKey: bed.key,
            origin: JourneyBedOrigin.catalog,
          );
  }

  /// New preparation can reuse the only exact installed same-level Focus 10
  /// variant if the numbered bed is not local. Never guess among several
  /// variants or choose another level. Actual package bytes are still verified
  /// on review. This does not reinterpret any saved reference.
  JourneyBedReference? preferredPreparation(Map<String, LocalAudio> library) {
    final primary = preferred(10);
    if (primary != null && matchingInstalledPreset(library[primary.audioKey]) != null) return primary;
    final installed = choicesFor(10).where((bed) =>
      !isExperimental(bed) && matchingInstalledPreset(library[bed.key]) == bed).toList();
    if (installed.length == 1) {
      return JourneyBedReference(audioKey: installed.single.key, origin: JourneyBedOrigin.catalog);
    }
    return primary;
  }

  /// A matching installed identity is a candidate for explicit re-selection,
  /// never an automatic upgrade of a user-owned reference. Review still
  /// hashes and measures the actual managed file before playback.
  /// Match solely by the unique content-addressed catalogue identity; a
  /// renamed Library item is still the same exact candidate. Byte length,
  /// digest and native duration are checked again during real review.
  OfficialFocusBed? matchingInstalledPreset(LocalAudio? media) {
    if (media == null ||
        !const {MediaRole.signalBed, MediaRole.ambience}.contains(media.role))
      return null;
    final bed = _beds[media.key];
    if (bed == null ||
        _relatedLevel(bed) == null ||
        _relatedLevel(bed) == 20 ||
        (media.seconds - bed.seconds).abs() > .005)
      return null;
    return bed;
  }

  int catalogLevel(OfficialFocusBed bed) => _relatedLevel(bed)!;

  OfficialFocusBed? matchingInstalledSweepBed(
    int level,
    JourneyBedReference? reference,
    Map<String, LocalAudio> library,
  ) {
    if (reference == null ||
        !selectableFocusLevels.contains(level) ||
        level == 20)
      return null;
    final media = library[reference.audioKey];
    if (media?.key != reference.audioKey) return null;
    final bed = matchingInstalledPreset(media);
    if (bed == null || _relatedLevel(bed) != level || isExperimental(bed))
      return null;
    return bed;
  }

  OfficialFocusBed requireCatalogBed(int level, JourneyBedReference ref) {
    final bed = _beds[ref.audioKey];
    if (ref.origin != JourneyBedOrigin.catalog ||
        bed == null ||
        _relatedLevel(bed) != level ||
        level == 20) {
      _invalid(
        'No exact pinned Focus $level bed matches this selection. Choose a supported profile or explicitly select a local bed.',
      );
    }
    if (isExperimental(bed) && !ref.acknowledgeExperimental) {
      _invalid(
        'Confirm the experimental Focus $level profile before using it.',
      );
    }
    if (!isExperimental(bed) && ref.acknowledgeExperimental) {
      _invalid(
        'The selected Focus $level profile is not the acknowledged experimental variant.',
      );
    }
    return bed;
  }
}

/// Suggested editing starters, not a claimed signal protocol. Unsupported
/// target 18 is deliberately included only as a visible unresolved choice.
List<int> suggestedFocusProgression(int target) {
  _level(target);
  return switch (target) {
    10 => const [10],
    11 => const [10, 11],
    12 => const [10, 12],
    15 => const [10, 12, 15],
    18 => const [10, 12, 15, 18],
    20 => const [10, 20],
    21 => const [10, 12, 15, 21],
    _ => [10, target],
  };
}

/// An optional user-owned spoken instruction and an explicit quiet counting
/// wait, bound to the exact ascending pair in the editable recipe. The
/// wording is an editable reading aid, not an official script or TTS source.
class JourneyCountPrompt {
  JourneyCountPrompt({
    required int from,
    required int to,
    required String wording,
    required int waitFrames,
    String? audioKey,
  }) : from = _level(from),
       to = _level(to),
       wording = _countWording(wording),
       waitFrames = _frames(waitFrames),
       audioKey = audioKey == null ? null : _key(audioKey) {
    if (from >= to || from == 20) _invalid('Count prompts need an ascending awake transition.');
  }

  factory JourneyCountPrompt.fromJson(Object? value) {
    final data = _object(value, {'from', 'to', 'wording', 'waitFrames', 'audioKey'});
    return JourneyCountPrompt(
      from: _level(data['from']),
      to: _level(data['to']),
      wording: _countWording(data['wording']),
      waitFrames: _frames(data['waitFrames']),
      audioKey: data['audioKey'] == null ? null : _key(data['audioKey']),
    );
  }

  final int from, to, waitFrames;
  final String wording;
  final String? audioKey;

  Map<String, Object?> toJson() => {
    'from': from, 'to': to, 'wording': wording,
    'waitFrames': waitFrames, 'audioKey': audioKey,
  };

  bool matches(int current, int? next) => from == current && to == next;

  JourneyCountPrompt edit({String? wording, int? waitFrames, String? audioKey, bool clearAudio = false}) =>
      JourneyCountPrompt(from: from, to: to, wording: wording ?? this.wording,
        waitFrames: waitFrames ?? this.waitFrames,
        audioKey: clearAudio ? null : audioKey ?? this.audioKey);
}

typedef JourneyCountInterval = ({int from, int to, String wording, String audioKey, int startFrame,
    int speechEndFrame, int waitEndFrame});

class FocusJourneyHold {
  FocusJourneyHold({
    required int level,
    required int durationFrames,
    this.bed,
    double bedGain = .65,
    this.sweepToNext = false,
    this.intervalCue,
    this.countPrompt,
  }) : level = _level(level),
       durationFrames = _frames(durationFrames, min: 2),
       bedGain = _gain(bedGain) {
    if(intervalCue!=null && bed==null) _invalid('Select a bed before adding an interval reminder.');
    if (level == 20 && bed != null) {
      _invalid('Focus 20 is an explicit sleep hold without a Focus bed.');
    }
  }

  factory FocusJourneyHold.fromJson(Object? value) {
    final data = _object(value, {
      'level',
      'durationFrames',
      'bed',
      'bedGain',
      'sweepToNext',
      if(value is Map && value.containsKey('intervalCue')) 'intervalCue',
      if(value is Map && value.containsKey('countPrompt')) 'countPrompt',
    });
    return FocusJourneyHold(
      level: _level(data['level']),
      durationFrames: _frames(data['durationFrames'], min: 2),
      bed: data['bed'] == null
          ? null
          : JourneyBedReference.fromJson(data['bed']),
      bedGain: _gain(data['bedGain']),
      sweepToNext: _bool(data['sweepToNext']),
      intervalCue:data.containsKey('intervalCue')?IntervalFocusCue.fromJson(data['intervalCue']):null,
      countPrompt: data.containsKey('countPrompt') ? JourneyCountPrompt.fromJson(data['countPrompt']) : null,
    );
  }

  final int level, durationFrames;

  /// Null in a normal hold is an unresolved draft, never silent playback.
  /// A deliberate Focus 20 sleep hold is the only source-free hold.
  final JourneyBedReference? bed;
  final double bedGain;
  final bool sweepToNext;
  final IntervalFocusCue? intervalCue;
  final JourneyCountPrompt? countPrompt;

  Map<String, Object?> toJson() => {
    'level': level,
    'durationFrames': durationFrames,
    'bed': bed?.toJson(),
    'bedGain': bedGain,
    'sweepToNext': sweepToNext,
    if(intervalCue!=null) 'intervalCue':intervalCue!.toJson(),
    if (countPrompt != null) 'countPrompt': countPrompt!.toJson(),
  };
}

enum JourneySweepProblem { noNext, shortJoin, overlap }

/// A user-authored sweep is independent of the source; only its window matters.
JourneySweepProblem? journeySweepProblem(
  List<FocusJourneyHold> holds,
  int index,
) {
  if (index + 1 >= holds.length) return JourneySweepProblem.noNext;
  final hold = holds[index];
  if (hold.durationFrames < focusSweepBefore ||
      holds[index + 1].durationFrames < focusSweepAfter) {
    return JourneySweepProblem.shortJoin;
  }
  if (index > 0 &&
      holds[index - 1].sweepToNext &&
      hold.durationFrames < focusSweepBefore + focusSweepAfter) {
    return JourneySweepProblem.overlap;
  }
  return null;
}

class JourneyReviewFailure extends FormatException {
  const JourneyReviewFailure(super.message, {this.part, this.holdIndex});
  final PreparationPart? part;
  final int? holdIndex;
}

/// Explicit optional bed for guided preparation; local beds carry no
/// verified Focus level. Preparation does not introduce stereo sweeps.
class JourneyPreparationBed {
  JourneyPreparationBed({required this.bed, this.level, double gain = .65})
    : gain = _gain(gain) {
    if ((bed.origin == JourneyBedOrigin.catalog) != (level != null) ||
        level == 20)
      _invalid('Invalid preparation bed selection.');
    if (level != null) _level(level);
  }

  factory JourneyPreparationBed.fromJson(Object? value) {
    final data = _object(value, {'bed', 'level', 'gain'});
    return JourneyPreparationBed(
      bed: JourneyBedReference.fromJson(data['bed']),
      level: data['level'] == null ? null : _level(data['level']),
      gain: _gain(data['gain']),
    );
  }

  final JourneyBedReference bed;
  final int? level;
  final double gain;

  Map<String, Object?> toJson() => {
    'bed': bed.toJson(),
    'level': level,
    'gain': gain,
  };

  SessionSegment apply(
    SessionSegment block,
    FocusJourneyBedCatalog catalog,
    Map<String, LocalAudio> library,
  ) {
    final pinned = level == null
        ? null
        : catalog.requireCatalogBed(level!, bed);
    final media = library[bed.audioKey];
    if (media == null ||
        media.key != bed.audioKey ||
        !const {MediaRole.signalBed, MediaRole.ambience}.contains(media.role) ||
        timelineFramesForSeconds(media.seconds) < 2 ||
        pinned != null && (media.seconds - pinned.seconds).abs() > .005) {
      _invalid('Restore the selected preparation bed.');
    }
    return SessionSegment(
      title: block.title,
      voices: block.voices,
      fixedFrames: block.fixedFrames,
      bedKey: media.key,
      bedGain: gain,
      loopBed: true,
      focusLevel:
          pinned != null &&
              !FocusJourneyBedCatalog.isExperimental(pinned) &&
              selectableFocusLevels.contains(level)
          ? level
          : null,
    );
  }
}

/// Independent original editable recipe. It is intentionally not a session
/// package: the current portable timeline can store the compiled playback
/// while this envelope retains exact preparation and progression choices.
class FocusJourneyDraft {
  FocusJourneyDraft({
    required String title,
    required this.preparation,
    required List<FocusJourneyHold> holds,
    Map<PreparationPart, JourneyPreparationBed> preparationBeds = const {},
    int limitFrames = 0,
    this.ending = TimelineEnding.unchanged,
    this.wakingTailFrames,
    this.bedTransitionFrames,
    this.endFadeFrames,
    this.background,
    String? backgroundAudioKey,
    this.transitionCue,
  }) : title = _title(title),
       holds = List.unmodifiable(holds),
       preparationBeds = Map.unmodifiable(preparationBeds),
       backgroundAudioKey = backgroundAudioKey == null
           ? null
           : _bedKey(backgroundAudioKey),
       limitFrames = _frames(limitFrames) {
    if (background != null && this.backgroundAudioKey != null) {
      _invalid('Choose only one continuous background source.');
    }
    if (preparationBeds.keys.any(
      (part) =>
          preparation.steps.firstWhere((step) => step.part == part).mode !=
          PreparationMode.guided,
    )) {
      _invalid('Only guided preparation can have a preparation bed.');
    }
    if (holds.isEmpty || holds.length > timelineMaxBlocks) {
      _invalid('Choose between one and 64 Focus holds.');
    }
    if ((ending == TimelineEnding.wakingC1) != (wakingTailFrames != null)) {
      _invalid('Choose explicit Waking C1 timing only for that ending.');
    }
    if (wakingTailFrames != null) {
      _frames(wakingTailFrames, min: timelineRate);
    }
    if (bedTransitionFrames != null &&
        (bedTransitionFrames! < timelineBedTransitionMinFrames ||
            bedTransitionFrames! > timelineBedTransitionMaxFrames)) {
      _invalid('Bed transition fade must be between 0.25 and 10 seconds.');
    }
    if (endFadeFrames != null &&
        (endFadeFrames! < timelineRate ||
            endFadeFrames! > timelineEndFadeMaxFrames)) {
      _invalid('End fade must be between 1 and 300 seconds.');
    }
  }

  factory FocusJourneyDraft.starter({
    required String title,
    required int target,
    required FocusJourneyBedCatalog catalog,
    int holdFrames = 5 * 60 * timelineRate,
    Map<String, LocalAudio> availableAudio = const {},
  }) => FocusJourneyDraft(
    title: title,
    preparation: PreparationPlan.full(),
    preparationBeds: {
      if (catalog.preferredPreparation(availableAudio) case final bed?)
        for (final part in PreparationPart.values)
          part: JourneyPreparationBed(bed: bed, level: 10),
    },
    holds: [
      for (final level in suggestedFocusProgression(target))
        FocusJourneyHold(
          level: level,
          durationFrames: holdFrames,
          bed: catalog.preferred(level),
        ),
    ],
    ending: target == 20
        ? TimelineEnding.leaveAsleep
        : TimelineEnding.unchanged,
  );

  factory FocusJourneyDraft.fromJson(Object? value) {
    if (value is! Map<String, Object?> ||
        value['schemaVersion'] is! int ||
        !const {1, 2}.contains(value['schemaVersion'])) {
      _invalid('Unsupported Focus journey recipe.');
    }
    final version = value['schemaVersion'] as int;
    final data = _object(value, {
      'format',
      'schemaVersion',
      'title',
      'preparation',
      'holds',
      'limitFrames',
      'ending',
      'wakingTailFrames',
      'bedTransitionFrames',
      'background',
      'transitionCue',
      if (version == 2) 'requiredCapabilities',
      if (version == 2 && value.containsKey('endFadeFrames')) 'endFadeFrames',
      if (version == 2 && value.containsKey('backgroundAudioKey'))
        'backgroundAudioKey',
      if (version == 2 && value.containsKey('preparationBeds'))
        'preparationBeds',
    });
    final holds = data['holds'];
    if (data['format'] != 'org.ocfproject.focus-journey' ||
        holds is! List ||
        holds.isEmpty ||
        holds.length > timelineMaxBlocks) {
      _invalid('Unsupported Focus journey recipe.');
    }
    final prepBeds = <PreparationPart, JourneyPreparationBed>{};
    if (data.containsKey('preparationBeds')) {
      final rows = data['preparationBeds'];
      if (rows is! Map<String, Object?> || rows.isEmpty) {
        _invalid('Invalid preparation beds.');
      }
      for (final row in rows.entries) {
        final part = PreparationPart.values
            .where((p) => p.id == row.key)
            .firstOrNull;
        if (part == null) _invalid('Unknown preparation component.');
        prepBeds[part] = JourneyPreparationBed.fromJson(row.value);
      }
    }
    final result = FocusJourneyDraft(
      title: _title(data['title']),
      preparation: PreparationPlan.fromJson(data['preparation']),
      preparationBeds: prepBeds,
      holds: holds.map(FocusJourneyHold.fromJson).toList(),
      limitFrames: _frames(data['limitFrames']),
      ending: _enum(TimelineEnding.values, data['ending']),
      wakingTailFrames: data['wakingTailFrames'] == null
          ? null
          : _frames(data['wakingTailFrames'], min: timelineRate),
      bedTransitionFrames: data['bedTransitionFrames'] == null
          ? null
          : _frames(data['bedTransitionFrames'], min: 2),
      endFadeFrames: data.containsKey('endFadeFrames')
          ? _frames(data['endFadeFrames'], min: timelineRate)
          : null,
      backgroundAudioKey: data.containsKey('backgroundAudioKey')
          ? _bedKey(data['backgroundAudioKey'])
          : null,
      background: data['background'] == null
          ? null
          : _enum(TimelineBackground.values, data['background']),
      transitionCue: data['transitionCue'] == null
          ? null
          : _enum(TimelineTransitionCue.values, data['transitionCue']),
    );
    // Old v1 envelopes are deliberately unchanged. A new background or
    // final fade needs the v2 envelope and an exact, ordered capability
    // declaration. Unknown, duplicate or omitted capabilities fail closed.
    final expected = result.requiredCapabilities;
    if ((version == 2) != expected.isNotEmpty) {
      _invalid('Unsupported Focus journey recipe capability.');
    }
    if (version == 2) {
      final supplied = data['requiredCapabilities'];
      if (supplied is! List ||
          supplied.length != expected.length ||
          !expected.indexed.every((row) => supplied[row.$1] == row.$2)) {
        _invalid('Unsupported Focus journey recipe capability.');
      }
    }
    return result;
  }

  factory FocusJourneyDraft.decode(String raw) {
    if (raw.length > 256 * 1024 || utf8.encode(raw).length > 256 * 1024) {
      _invalid('Focus journey recipe is too large.');
    }
    return FocusJourneyDraft.fromJson(jsonDecode(raw));
  }

  final String title;
  final PreparationPlan preparation;
  final Map<PreparationPart, JourneyPreparationBed> preparationBeds;
  final List<FocusJourneyHold> holds;
  final int limitFrames;
  final TimelineEnding ending;
  final int? wakingTailFrames, bedTransitionFrames, endFadeFrames;
  final TimelineBackground? background;
  final String? backgroundAudioKey;
  final TimelineTransitionCue? transitionCue;

  /// Editable references may be unresolved; keep exact keys without guessing.
  Set<String> get sources => {
    for (final step in preparation.steps)
      for (final clip in step.clips) clip.audioKey,
    for (final bed in preparationBeds.values) bed.bed.audioKey,
    for (final hold in holds)
      if (hold.bed case final bed?) bed.audioKey,
    for(final hold in holds) if(hold.intervalCue?.audioKey case final key?) key,
    for (final hold in holds) if (hold.countPrompt?.audioKey case final key?) key,
    if (backgroundAudioKey case final key?) key,
  };

  List<String> get requiredCapabilities => [
    if(holds.any((h)=>h.intervalCue!=null)) 'ocf.timeline.interval-cue.v1',
    if (holds.any((h) => h.countPrompt != null)) 'ocf.focus-journey.count-prompt.v1',
    if (holds.any((h) => (h.countPrompt?.wording.length ?? 0) > 120))
      'ocf.focus-journey.long-count-wording.v1',
    if (endFadeFrames != null) 'ocf.timeline.end-fade.v1',
    if (preparationBeds.isNotEmpty) 'ocf.focus-journey.preparation-beds.v1',
    if (background == TimelineBackground.sweepingPink)
      'ocf.background.stereo-sweeping-pink.v1',
    if (background?.isFieldRecording == true)
      'ocf.background.field-recordings.v1',
    if (backgroundAudioKey != null) 'ocf.timeline.custom-background.v1',
  ];

  Map<String, Object?> toJson() => {
    'format': 'org.ocfproject.focus-journey',
    'schemaVersion': requiredCapabilities.isEmpty ? 1 : 2,
    if (requiredCapabilities.isNotEmpty)
      'requiredCapabilities': requiredCapabilities,
    'title': title,
    'preparation': preparation.toJson(),
    if (preparationBeds.isNotEmpty)
      'preparationBeds': {
        for (final part in PreparationPart.values)
          if (preparationBeds[part] case final selected?)
            part.id: selected.toJson(),
      },
    'holds': holds.map((hold) => hold.toJson()).toList(),
    'limitFrames': limitFrames,
    'ending': ending.name,
    'wakingTailFrames': wakingTailFrames,
    'bedTransitionFrames': bedTransitionFrames,
    if (endFadeFrames != null) 'endFadeFrames': endFadeFrames,
    'background': background?.name,
    if (backgroundAudioKey != null) 'backgroundAudioKey': backgroundAudioKey,
    'transitionCue': transitionCue?.name,
  };

  String encode() => jsonEncode(toJson());

  /// Every transition and source is validated through the existing timeline
  /// engine contract. A missing/unpinned level never compiles into silence
  /// or a nearby bed. Local user-labelled beds and unsupported metadata
  /// remain playable, but cannot imply verified stereo sweep eligibility.
  FocusJourneyCompilation compile({
    required FocusJourneyBedCatalog catalog,
    required Map<String, LocalAudio> library,
    SharedPreparationBindings? shared,
    Set<String> acceptedTakeKeys = const {},
    String Function(PreparationPart)? preparationLabel,
    String Function(int)? focusLabel,
    String Function(int, OfficialFocusBed?, JourneyBedOrigin)? bedLabel,
  }) {
    final catalogBeds = <String, OfficialFocusBed>{};
    final prep = <SessionSegment>[];
    for (final step in preparation.steps) {
      try {
        final selected = preparationBeds[step.part];
        if (selected?.bed.origin == JourneyBedOrigin.catalog) {
          final pinned = catalog.requireCatalogBed(
            selected!.level!,
            selected.bed,
          );
          catalogBeds[pinned.key] = pinned;
        }
        for (final block in step.compileBlocks(
          library,
          shared: shared,
          title: preparationLabel?.call(step.part),
        )) {
          prep.add(
            withGuidedPreparationSlot(
              preparationBeds[step.part]?.apply(block, catalog, library) ?? block,
              GuidedPreparationSlot.values.byName(step.part.name),
            ),
          );
        }
      } on FormatException catch (error) {
        throw JourneyReviewFailure(error.message, part: step.part);
      }
    }
    final blocks = <SessionSegment>[...prep];
    final countIntervals = <JourneyCountInterval>[];
    var cursor = prep.fold<int>(0, (sum, block) => sum + block.resolveFrames(library));
    bool verified(FocusJourneyHold hold) =>
        hold.bed?.origin == JourneyBedOrigin.catalog &&
        catalog.matchingInstalledSweepBed(hold.level, hold.bed, library) !=
            null;
    for (final (index, hold) in holds.indexed) {
      try {
        final label = focusLabel?.call(hold.level) ?? 'Focus ${hold.level}';
        final problem = hold.sweepToNext
            ? journeySweepProblem(holds, index)
            : null;
        if (problem != null) {
          _invalid(switch (problem) {
            JourneySweepProblem.noNext => 'A sweep needs a next hold.',
            JourneySweepProblem.shortJoin => 'A sweep needs 30 seconds before the join and 4 seconds in the next hold.',
            JourneySweepProblem.overlap =>
              'This sweep overlaps the previous sweep.',
          });
        }
        final next = index + 1 < holds.length ? holds[index + 1] : null;
        var duration = hold.durationFrames;
        final voices = <SegmentVoice>[];
        if (hold.countPrompt case final count?) {
          if (!count.matches(hold.level, next?.level) || hold.level == 20) {
            _invalid('The count prompt no longer matches this transition.');
          }
          if (hold.intervalCue != null) {
            _invalid('Turn off the interval reminder or the count prompt for this hold.');
          }
          final audio = library[count.audioKey];
          if (audio == null || audio.key != count.audioKey ||
              !isOrdinaryNarration(audio, acceptedTakeKeys: {
                ...acceptedTakeKeys, ...?shared?.accepted.values,
              })) {
            _invalid('Choose or record ordinary local narration for this count prompt.');
          }
          final speech = timelineFramesForSeconds(audio.seconds);
          if (speech < 2) _invalid('Choose or record ordinary local narration for this count prompt.');
          duration = _frames(hold.durationFrames + speech + count.waitFrames, min: 2);
          // The native bed join can start early by at most the requested fade
          // (Auto: 1.5 s) or a quarter of this extended block. Reserve that
          // existing tail even without a sweep; do not invent another join.
          final tail = hold.sweepToNext ? focusSweepBefore :
              next?.bed == null ? 0 : math.min(
                bedTransitionFrames ?? 3 * timelineRate ~/ 2, duration ~/ 4);
          final start = hold.durationFrames - tail;
          // Any incoming bed blend can continue after its boundary; reserve
          // its existing ceiling conservatively, and the exact sweep tail.
          final incoming = index == 0 ? 0 : math.max(
            math.max(holds[index - 1].sweepToNext ? focusSweepAfter : 0,
                transitionCue == null ? 0 : timelineRate),
            holds[index - 1].bed != null && hold.bed != null
              ? math.min(bedTransitionFrames ?? 3 * timelineRate ~/ 2, duration ~/ 4)
              : 0,
          );
          if (start < incoming) {
            _invalid('Extend this hold so the count prompt fits between transitions.');
          }
          voices.add(SegmentVoice(audio.key, start, 1));
          countIntervals.add((
            from: count.from, to: count.to, wording: count.wording, audioKey: audio.key,
            startFrame: cursor + start, speechEndFrame: cursor + start + speech,
            waitEndFrame: cursor + start + speech + count.waitFrames,
          ));
        }
        final legacy =
            hold.sweepToNext &&
            next != null &&
            hold.level != next.level &&
            verified(hold) &&
            verified(next);
        final user = hold.sweepToNext && !legacy && next != null
            ? (next.level >= hold.level
                  ? UserStereoSweep.up
                  : UserStereoSweep.down)
            : null;
        if (hold.level == 20) {
          blocks.add(
            withGuidedFocusLevel(
              SessionSegment(
                title: label,
                voices: const [],
                fixedFrames: duration,
                focusLevel: 20,
                userSweepDirection: user,
              ),
              hold.level,
            ),
          );
          cursor += duration;
          continue;
        }
        final ref = hold.bed;
        if (ref == null) {
          _invalid(
            'Choose the exact Focus ${hold.level} bed before playing. No fallback bed is substituted.',
          );
        }
        final pinned = ref.origin == JourneyBedOrigin.catalog
            ? catalog.requireCatalogBed(hold.level, ref)
            : null;
        if (pinned != null) catalogBeds[pinned.key] = pinned;
        final media = library[ref.audioKey];
        if (media == null || media.key != ref.audioKey) {
          _invalid(
            'Restore or select the exact Focus ${hold.level} audio locally before playing.',
          );
        }
        if (!const {
              MediaRole.signalBed,
              MediaRole.ambience,
            }.contains(media.role) ||
            timelineFramesForSeconds(media.seconds) < 2) {
          _invalid(
            'Choose a saved signal bed or ambience for Focus ${hold.level}, not a mixed recording.',
          );
        }
        if (pinned != null && (media.seconds - pinned.seconds).abs() > .005) {
          _invalid(
            'The Focus ${hold.level} bed duration differs from the pinned catalog.',
          );
        }
        final eligible =
            pinned != null &&
            !FocusJourneyBedCatalog.isExperimental(pinned) &&
            selectableFocusLevels.contains(hold.level);
        final matching = pinned ?? catalog.matchingInstalledPreset(media);
        if (matching != null) catalogBeds[matching.key] = matching;
        final descriptiveLabel = media is RealtimeFocusAudio ? media.title :
            bedLabel?.call(hold.level, matching, ref.origin) ??
            (ref.origin == JourneyBedOrigin.local
                ? '$label · User-selected bed'
                : pinned?.preset?.title ?? label);
        blocks.add(
          withGuidedFocusLevel(
            SessionSegment(
              title: descriptiveLabel,
              bedKey: media.key,
              loopBed: true,
              bedGain: hold.bedGain,
              voices: voices,
              fixedFrames: duration,
              focusLevel: eligible ? hold.level : null,
              sweepToNext: legacy,
              userSweepDirection: user,
              intervalCue:hold.intervalCue,
            ),
            hold.level,
          ),
        );
        cursor += duration;
      } on FormatException catch (error) {
        throw JourneyReviewFailure(error.message, holdIndex: index);
      }
    }
    final timeline = SessionTimeline(
      title: title,
      blocks: blocks,
      limitFrames: limitFrames,
      ending: ending,
      wakingTailFrames: wakingTailFrames,
      bedTransitionFrames: bedTransitionFrames,
      endFadeFrames: endFadeFrames,
      background: background,
      backgroundAudioKey: backgroundAudioKey,
      transitionCue: transitionCue,
    );
    final durations = timeline.resolveDurations(library);
    final sweeps = timeline.resolveSweeps(durations);
    final total = durations.fold<int>(0, (a, b) => a + b);
    final stop = limitFrames == 0 ? total : math.min(limitFrames, total);
    if (stop <= total - durations.last) {
      _invalid(
        'The time limit ends before the final selected Focus hold. Increase the limit or edit the progression.',
      );
    }
    cursor = 0;
    return FocusJourneyCompilation(
      timeline: timeline,
      durations: durations,
      intervals: [
        for (final (index, duration) in durations.indexed)
          (
            title: blocks[index].title,
            startFrame: cursor,
            endFrame: cursor += duration,
            preparation: index < prep.length,
          ),
      ],
      stopFrame: stop,
      countIntervals: countIntervals,
      sweeps: sweeps,
      catalogBeds: catalogBeds,
      media: [
        for (final key in timeline.sources.where((key) => !RealtimeFocusAudio.known(key)))
          if (library[key] case final LocalAudio audio when audio.key == key)
            LocalAudio(
              audio.sha256,
              audio.extension,
              audio.title,
              audio.role,
              audio.seconds,
            )
          else
            _invalid('Restore missing journey media before review.'),
      ],
    );
  }
}

typedef FocusJourneyInterval = ({
  String title,
  int startFrame,
  int endFrame,
  bool preparation,
});

class FocusJourneyCompilation {
  FocusJourneyCompilation({
    required this.timeline,
    required List<int> durations,
    required List<FocusJourneyInterval> intervals,
    required this.stopFrame,
    List<JourneyCountInterval> countIntervals = const [],
    required List<TimelineSweep> sweeps,
    required List<LocalAudio> media,
    required Map<String, OfficialFocusBed> catalogBeds,
  }) : catalogBeds = Map.unmodifiable(catalogBeds),
       _media = List.unmodifiable(media),
       durations = List.unmodifiable(durations),
       intervals = List.unmodifiable(intervals),
       countIntervals = List.unmodifiable(countIntervals),
       sweeps = List.unmodifiable(sweeps);

  final SessionTimeline timeline;
  final Map<String, OfficialFocusBed> catalogBeds;
  final List<int> durations;
  final List<FocusJourneyInterval> intervals;
  final List<JourneyCountInterval> countIntervals;
  final int stopFrame;
  final List<TimelineSweep> sweeps;
  final List<LocalAudio> _media;

  /// Ordinary portable playback metadata. The independent editable journey
  /// recipe retains the starter choices; this uses the existing PackRecipe
  /// and selected-media ZIP path without changing any required capabilities.
  /// Personal notes, local paths and unrelated media are never copied.
  PackRecipe playbackRecipe({Set<String> includedMedia = const {}}) {
    final sources = timeline.sources;
    if (includedMedia.any(RealtimeFocusAudio.known) || !sources.containsAll(includedMedia)) {
      _invalid('Choose only media referenced by this Focus journey.');
    }
    return PackRecipe(
      timeline.title,
      MixDraft()..noise = null,
      _media,
      Set.unmodifiable(includedMedia),
      const {},
      timeline,
    );
  }
}
