// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'timeline.dart';
import 'guided_visual_slots.dart';
import 'media.dart';

/// Separate editable arrangement. The linked editor explicitly persists this
/// envelope; compile never silently drops unsupported join settings.
const reusableTimelineFormat = 'org.ocf.timeline-placements';
const reusableTimelineSchemaVersion = 1;

String _id(Object? value) {
  if (value is! String || !RegExp(r'^[a-zA-Z0-9_-]{1,80}$').hasMatch(value)) {
    throw const FormatException('Invalid reusable timeline identity.');
  }
  return value;
}

Map<String, Object?> _object(Object? value) {
  if (value is! Map<String, Object?>) {
    throw const FormatException('Invalid reusable timeline object.');
  }
  return value;
}

void _keys(
  Map<String, Object?> row,
  Set<String> required, [
  Set<String> optional = const {},
]) {
  if (!row.keys.toSet().containsAll(required) ||
      row.keys.any(
        (key) => !required.contains(key) && !optional.contains(key),
      )) {
    throw const FormatException('Invalid reusable timeline fields.');
  }
}

List<Object?> _rows(Object? value, int max) {
  if (value is! List<Object?> || value.length > max) {
    throw const FormatException('Invalid reusable timeline collection.');
  }
  return value;
}

int _frame(Object? value, {int min = 0, int max = timelineMaxFrames}) {
  if (value is! int || value < min || value > max) {
    throw const FormatException('Invalid reusable timeline duration.');
  }
  return value;
}

/// Stable definition owns content only: media, offsets, relative voice
/// positions, gains, loop settings and the selected bed's Focus metadata.
/// It never owns an occurrence's duration or outgoing effects.
class ReusableBlockDefinition {
  ReusableBlockDefinition.fromSegment(String id, SessionSegment source)
    : id = _id(id),
      _content = SessionSegment.fromJson(
        {...source.toJson(), 'fixedFrames': 2, 'tailFrames': 0}
          ..remove('sweepToNext')
          ..remove('userSweepDirection')
          ..remove('exitSignalFrames'),
      );

  final String id;

  // SessionSegment's bounded content parser remains the authority; its fixed
  // duration here is a private parsing sentinel, never used for playback.
  final SessionSegment _content;
  String get title => _content.title;
  bool get hasGuidedVisualMetadata => _content.hasGuidedVisualMetadata;
  String? get bedKey=>_content.bedKey;
  IntervalFocusCue? get intervalCue=>_content.intervalCue;

  factory ReusableBlockDefinition.fromJson(Map<String, Object?> row) {
    _keys(row, {'id', 'content'});
    final data = _object(row['content']);
    _keys(
      data,
      {'title', 'bed', 'loopBed', 'bedGain', 'voices'},
      {
        'bedOffsetFrames',
        'bedOriginalFrames',
        'bedOriginalKey',
        'bedWindowStart',
        'focusLevel',
        'intervalCue',
        if (persistGuidedVisualMetadata) 'visualGuidance',
      },
    );
    return ReusableBlockDefinition.fromSegment(
      _id(row['id']),
      SessionSegment.fromJson({...data, 'fixedFrames': 2, 'tailFrames': 0}),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'content': {..._content.toJson()}
      ..remove('fixedFrames')
      ..remove('tailFrames'),
  };

  SessionSegment materialize(
    TimelinePlacement placement, {
    bool sweep = false,
    UserStereoSweep? userSweepDirection,
  }) {
    if (placement.definitionId != id) {
      throw const FormatException('Reusable block reference does not match.');
    }
    final content=_content.toJson();
    if(placement.overrideIntervalCue) {
      content.remove('intervalCue');
      if(placement.intervalCue!=null) content['intervalCue']=placement.intervalCue!.toJson();
    }
    return SessionSegment.fromJson({
      ...content,
      'fixedFrames': placement.fixedFrames,
      'tailFrames': placement.tailFrames,
      if (sweep) 'sweepToNext': true,
      if (userSweepDirection != null)
        'userSweepDirection': userSweepDirection.name,
      if (placement.exitSignalFrames case final frames?)
        'exitSignalFrames': frames,
    });
  }
}

class TimelinePlacement {
  TimelinePlacement({
    required String id,
    required String definitionId,
    int? fixedFrames,
    int tailFrames = 0,
    int? exitSignalFrames,
    this.overrideIntervalCue=false, this.intervalCue,
  }) : id = _id(id),
       definitionId = _id(definitionId),
       fixedFrames = fixedFrames == null ? null : _frame(fixedFrames, min: 2),
       tailFrames = _frame(tailFrames),
       exitSignalFrames = exitSignalFrames == null
           ? null
           : _frame(exitSignalFrames, min: timelineRate) {
    if (!overrideIntervalCue && intervalCue!=null) throw const FormatException('Invalid reminder override.');
    if (this.fixedFrames != null && this.tailFrames != 0) {
      throw const FormatException(
        'A fixed timeline placement cannot also fit voice with a tail.',
      );
    }
  }

  factory TimelinePlacement.fromJson(Map<String, Object?> row) {
    _keys(
      row,
      {'id', 'definitionId', 'fixedFrames', 'tailFrames'},
      {'exitSignalFrames','intervalCueOverride'},
    );
    return TimelinePlacement(
      id: _id(row['id']),
      definitionId: _id(row['definitionId']),
      fixedFrames: row['fixedFrames'] == null
          ? null
          : _frame(row['fixedFrames'], min: 2),
      tailFrames: _frame(row['tailFrames']),
      overrideIntervalCue: row.containsKey('intervalCueOverride'),
      intervalCue: row['intervalCueOverride']==null ? null : IntervalFocusCue.fromJson(row['intervalCueOverride']),
      exitSignalFrames: row.containsKey('exitSignalFrames')
          ? _frame(row['exitSignalFrames'], min: timelineRate)
          : null,
    );
  }

  final String id, definitionId;
  final int? fixedFrames;
  final int tailFrames;
  final int? exitSignalFrames;
  final bool overrideIntervalCue;
  final IntervalFocusCue? intervalCue;

  TimelinePlacement withDefinition(String definitionId) => TimelinePlacement(
    id: id,
    definitionId: definitionId,
    fixedFrames: fixedFrames,
    tailFrames: tailFrames,
    exitSignalFrames: exitSignalFrames,
    overrideIntervalCue:overrideIntervalCue,intervalCue:intervalCue,
  );

  TimelinePlacement withDuration({int? fixedFrames, int tailFrames = 0}) =>
      TimelinePlacement(
        id: id,
        definitionId: definitionId,
        fixedFrames: fixedFrames,
        tailFrames: tailFrames,
        exitSignalFrames: exitSignalFrames,
        overrideIntervalCue:overrideIntervalCue,intervalCue:intervalCue,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'definitionId': definitionId,
    'fixedFrames': fixedFrames,
    'tailFrames': tailFrames,
    if (exitSignalFrames != null) 'exitSignalFrames': exitSignalFrames,
    if(overrideIntervalCue) 'intervalCueOverride':intervalCue?.toJson(),
  };
}

enum PlacementCue { inherit, none, chime, gong }

enum PlacementFade { inherit, auto, duration }

/// Directed edge anchored to exact ordered adjacent placement IDs, never
/// a shared definition or positional index. Reordering explicitly removes
/// stale joins, rather than retargeting them or leaving dormant effects.
class TimelinePlacementJoin {
  TimelinePlacementJoin({
    required String fromId,
    required String toId,
    this.sweep = false,
    this.userSweepDirection,
    this.cue = PlacementCue.inherit,
    this.fade = PlacementFade.inherit,
    int? fadeFrames,
  }) : fromId = _id(fromId),
       toId = _id(toId),
       fadeFrames = fadeFrames == null
           ? null
           : _frame(
               fadeFrames,
               min: timelineBedTransitionMinFrames,
               max: timelineBedTransitionMaxFrames,
             ) {
    if (this.fromId == this.toId ||
        sweep && userSweepDirection != null ||
        ((fade == PlacementFade.duration) != (this.fadeFrames != null))) {
      throw const FormatException('Invalid reusable timeline join.');
    }
  }

  factory TimelinePlacementJoin.fromJson(Map<String, Object?> row) {
    _keys(
      row,
      {'fromId', 'toId', 'sweep', 'cue', 'fade'},
      {'fadeFrames', 'userSweepDirection'},
    );
    if (row['sweep'] is! bool ||
        !PlacementCue.values.any((v) => v.name == row['cue']) ||
        !PlacementFade.values.any((v) => v.name == row['fade'])) {
      throw const FormatException('Invalid reusable timeline join setting.');
    }
    return TimelinePlacementJoin(
      fromId: _id(row['fromId']),
      toId: _id(row['toId']),
      sweep: row['sweep'] as bool,
      userSweepDirection: row.containsKey('userSweepDirection')
          ? decodeUserStereoSweep(row['userSweepDirection'])
          : null,
      cue: PlacementCue.values.byName(row['cue'] as String),
      fade: PlacementFade.values.byName(row['fade'] as String),
      fadeFrames: row.containsKey('fadeFrames')
          ? _frame(
              row['fadeFrames'],
              min: timelineBedTransitionMinFrames,
              max: timelineBedTransitionMaxFrames,
            )
          : null,
    );
  }

  final String fromId, toId;
  final bool sweep;
  final UserStereoSweep? userSweepDirection;
  final PlacementCue cue;
  final PlacementFade fade;
  final int? fadeFrames;
  (String, String) get key => (fromId, toId);

  TimelineTransitionCue? resolveCue(TimelineTransitionCue? global) =>
      switch (cue) {
        PlacementCue.inherit => global,
        PlacementCue.none => null,
        PlacementCue.chime => TimelineTransitionCue.chime,
        PlacementCue.gong => TimelineTransitionCue.gong,
      };
  int? resolveFade(int? global) => switch (fade) {
    PlacementFade.inherit => global,
    PlacementFade.auto => null,
    PlacementFade.duration => fadeFrames,
  };

  Map<String, Object?> toJson() => {
    'fromId': fromId,
    'toId': toId,
    'sweep': sweep,
    if (userSweepDirection != null)
      'userSweepDirection': userSweepDirection!.name,
    'cue': cue.name,
    'fade': fade.name,
    if (fadeFrames != null) 'fadeFrames': fadeFrames,
  };
}

SessionTimeline _copyTimeline(
  SessionTimeline settings,
  List<SessionSegment> blocks, {
  required TimelineTransitionCue? cue,
  required int? fade,
}) => SessionTimeline(
  title: settings.title,
  blocks: blocks,
  limitFrames: settings.limitFrames,
  ending: settings.ending,
  wakingMarkers: settings.wakingMarkers,
  wakingTailFrames: settings.wakingTailFrames,
  templateOrigin: settings.templateOrigin,
  personalFunctionId: settings.personalFunctionId,
  bedTransitionFrames: fade,
  endFadeFrames: settings.endFadeFrames,
  background: settings.background, backgroundAudioKey: settings.backgroundAudioKey,
  transitionCue: cue,
);

class ReusableTimeline {
  ReusableTimeline({
    required this.settings,
    required List<ReusableBlockDefinition> definitions,
    required List<TimelinePlacement> placements,
    List<TimelinePlacementJoin> joins = const [],
  }) : definitions = List.unmodifiable(definitions),
       placements = List.unmodifiable(placements),
       joins = List.unmodifiable(joins) {
    if (settings.arrangement != null ||
        settings.blocks.isNotEmpty ||
        definitions.length > timelineMaxBlocks ||
        placements.length > timelineMaxBlocks ||
        joins.length > timelineMaxBlocks - 1 ||
        definitions.map((d) => d.id).toSet().length != definitions.length ||
        placements.map((p) => p.id).toSet().length != placements.length ||
        joins.map((j) => j.key).toSet().length != joins.length) {
      throw const FormatException(
        'Invalid or duplicate reusable timeline identities.',
      );
    }
    final ids = definitions.map((d) => d.id).toSet();
    final bedlessIds = definitions.where((d) => d.bedKey == null).map((d) => d.id).toSet();
    if (placements.any((p) => p.intervalCue != null && bedlessIds.contains(p.definitionId))) {
      throw const FormatException('Interval reminders require an occurrence with a sound bed.');
    }

    final adjacent = _adjacent(placements);
    if (placements.any((p) => !ids.contains(p.definitionId)) ||
        joins.any((j) => !adjacent.contains(j.key))) {
      throw const FormatException(
        'Missing reusable block or non-adjacent timeline join.',
      );
    }
  }

  final SessionTimeline settings;
  final List<ReusableBlockDefinition> definitions;
  final List<TimelinePlacement> placements;
  final List<TimelinePlacementJoin> joins;

  static Set<(String, String)> _adjacent(List<TimelinePlacement> placements) =>
      {
        for (var i = 0; i + 1 < placements.length; i++)
          (placements[i].id, placements[i + 1].id),
      };

  /// Mechanical snapshot conversion: equal legacy segments remain independent.
  /// No change to the legacy library is performed by this method.
  factory ReusableTimeline.fromLegacy(SessionTimeline legacy) {
    if (legacy.blocks.isNotEmpty &&
        (legacy.blocks.last.sweepToNext ||
            legacy.blocks.last.userSweepDirection != null)) {
      throw const FormatException(
        'Resolve the last block’s outgoing sweep before converting this timeline.',
      );
    }
    final settings = _copyTimeline(
      legacy,
      [],
      cue: legacy.transitionCue,
      fade: legacy.bedTransitionFrames,
    );
    return ReusableTimeline(
      settings: settings,
      definitions: [
        for (final (i, block) in legacy.blocks.indexed)
          ReusableBlockDefinition.fromSegment('definition-${i + 1}', block),
      ],
      placements: [
        for (final (i, block) in legacy.blocks.indexed)
          TimelinePlacement(
            id: 'placement-${i + 1}',
            definitionId: 'definition-${i + 1}',
            fixedFrames: block.fixedFrames,
            tailFrames: block.tailFrames,
            exitSignalFrames: block.exitSignalFrames,
          ),
      ],
      joins: [
        for (final (i, block) in legacy.blocks.indexed)
          if (block.sweepToNext || block.userSweepDirection != null)
            TimelinePlacementJoin(
              fromId: 'placement-${i + 1}',
              toId: 'placement-${i + 2}',
              sweep: block.sweepToNext,
              userSweepDirection: block.userSweepDirection,
            ),
      ],
    );
  }

  factory ReusableTimeline.fromJson(Map<String, Object?> row) {
    _keys(row, {
      'format',
      'schemaVersion',
      'settings',
      'definitions',
      'placements',
      'joins',
    });
    if (row['format'] != reusableTimelineFormat ||
        row['schemaVersion'] != reusableTimelineSchemaVersion &&
            row['schemaVersion'] != 2 && row['schemaVersion'] != 3) {
      throw const FormatException('Unsupported reusable timeline format.');
    }
    final settings = _object(row['settings']);
    if (settings['schemaVersion'] == 14 ||
        settings.containsKey('arrangement')) {
      throw const FormatException(
        'Nested linked timeline envelopes are invalid.',
      );
    }
    final result = ReusableTimeline(
      settings: SessionTimeline.fromJson(settings),
      definitions: _rows(
        row['definitions'],
        timelineMaxBlocks,
      ).map((r) => ReusableBlockDefinition.fromJson(_object(r))).toList(),
      placements: _rows(
        row['placements'],
        timelineMaxBlocks,
      ).map((r) => TimelinePlacement.fromJson(_object(r))).toList(),
      joins: _rows(
        row['joins'],
        timelineMaxBlocks - 1,
      ).map((r) => TimelinePlacementJoin.fromJson(_object(r))).toList(),
    );
    if ((row['schemaVersion']==3)!=result.hasIntervalSettings) throw const FormatException('Invalid linked interval reminder format.');
    if (row['schemaVersion']!=3 && (row['schemaVersion'] == 2) !=
        result.joins.any((join) => join.userSweepDirection != null)) {
      throw const FormatException('Invalid linked user stereo sweep format.');
    }
    return result;
  }

  Map<String, Object?> toJson() => {
    'format': reusableTimelineFormat,
    'schemaVersion': hasIntervalSettings ? 3 : joins.any((join) => join.userSweepDirection != null)
        ? 2
        : reusableTimelineSchemaVersion,
    'settings': settings.toJson(),
    'definitions': definitions.map((r) => r.toJson()).toList(),
    'placements': placements.map((r) => r.toJson()).toList(),
    'joins': joins.map((r) => r.toJson()).toList(),
  };

  ReusableTimeline _copy({
    List<ReusableBlockDefinition>? definitions,
    List<TimelinePlacement>? placements,
    List<TimelinePlacementJoin>? joins,
  }) => ReusableTimeline(
    settings: settings,
    definitions: definitions ?? this.definitions,
    placements: placements ?? this.placements,
    joins: joins ?? this.joins,
  );

  ReusableTimeline replaceDefinition(ReusableBlockDefinition edited) {
    if (!definitions.any((d) => d.id == edited.id)) {
      throw const FormatException('Missing reusable block definition.');
    }
    return _copy(
      definitions: [
        for (final d in definitions) d.id == edited.id ? edited : d,
      ],
    );
  }

  ReusableTimeline replacePlacement(TimelinePlacement edited) {
    if (!placements.any((p) => p.id == edited.id)) {
      throw const FormatException('Missing reusable block occurrence.');
    }
    return _copy(
      placements: [for (final p in placements) p.id == edited.id ? edited : p],
    );
  }

  /// Explicitly detach one occurrence from shared content by creating a copy.
  ReusableTimeline cloneOccurrence(String placementId, String newDefinitionId) {
    final matches = placements.where((p) => p.id == placementId);
    if (matches.isEmpty || definitions.any((d) => d.id == newDefinitionId)) {
      throw const FormatException(
        'Missing occurrence or duplicate clone identity.',
      );
    }
    final chosen = matches.single;
    final source = definitions.singleWhere((d) => d.id == chosen.definitionId);
    return _copy(
      definitions: [
        ...definitions,
        ReusableBlockDefinition.fromSegment(newDefinitionId, source._content),
      ],
      placements: [
        for (final p in placements)
          p.id == placementId ? p.withDefinition(newDefinitionId) : p,
      ],
    );
  }

  /// The caller can show [removedJoins] for a deliberate reorder before
  /// committing it. No former edge is automatically reassigned.
  ({ReusableTimeline timeline, List<TimelinePlacementJoin> removedJoins})
  reorder(List<String> ids) {
    if (ids.length != placements.length ||
        ids.toSet().length != ids.length ||
        !ids.toSet().containsAll(placements.map((p) => p.id))) {
      throw const FormatException('Invalid reusable timeline order.');
    }
    final index = {for (final p in placements) p.id: p};
    final ordered = [for (final id in ids) index[id]!];
    final adjacent = _adjacent(ordered);
    return (
      timeline: _copy(
        placements: ordered,
        joins: [
          for (final j in joins)
            if (adjacent.contains(j.key)) j,
        ],
      ),
      removedJoins: List.unmodifiable(
        joins.where((j) => !adjacent.contains(j.key)),
      ),
    );
  }

  ReusableTimeline withJoin(TimelinePlacementJoin join) => _copy(
    joins: [
      for (final j in joins)
        if (j.key != join.key) j,
      join,
    ],
  );

  bool get hasIntervalSettings => definitions.any((d)=>d._content.intervalCue!=null) ||
      placements.any((p)=>p.overrideIntervalCue);
  Set<String> get definitionSources => {
    for(final p in placements) if(p.intervalCue?.audioKey case final key?) key,
    for (final definition in definitions) ...definition._content.sources,
  };

  ReusableTimeline withSettings(SessionTimeline edited) => ReusableTimeline(
    settings: edited,
    definitions: definitions,
    placements: placements,
    joins: joins,
  );

  ReusableTimeline addDefinition(ReusableBlockDefinition definition) =>
      _copy(definitions: [...definitions, definition]);

  ReusableTimeline addPlacement(TimelinePlacement placement) =>
      _copy(placements: [...placements, placement]);

  ReusableTimeline removeUnusedDefinition(String id) {
    if (placements.any((p) => p.definitionId == id)) {
      throw const FormatException(
        'Remove linked occurrences before deleting this definition.',
      );
    }
    return _copy(definitions: definitions.where((d) => d.id != id).toList());
  }

  ({ReusableTimeline timeline, List<TimelinePlacementJoin> removedJoins})
  removePlacement(String id) {
    if (!placements.any((p) => p.id == id)) {
      throw const FormatException('Missing reusable block occurrence.');
    }
    final ordered = placements.where((p) => p.id != id).toList();
    final adjacent = _adjacent(ordered);
    return (
      timeline: _copy(
        placements: ordered,
        joins: [
          for (final j in joins)
            if (adjacent.contains(j.key)) j,
        ],
      ),
      removedJoins: List.unmodifiable(
        joins.where((j) => !adjacent.contains(j.key)),
      ),
    );
  }

  ReusableTimeline withoutJoin(String fromId, String toId) =>
      _copy(joins: joins.where((j) => j.key != (fromId, toId)).toList());

  /// Resolve stable adjacent IDs into a complete ordered array for ABI v8.
  /// A missing edge explicitly inherits the current global preference.
  List<({int? bedTransitionFrames, TimelineTransitionCue? cue})>
  get resolvedJoins {
    final edgeMap = {for (final join in joins) join.key: join};
    return List.unmodifiable([
      for (var i = 0; i + 1 < placements.length; i++)
        (() {
          final edge = edgeMap[(placements[i].id, placements[i + 1].id)];
          return (
            cue: edge == null
                ? settings.transitionCue
                : edge.resolveCue(settings.transitionCue),
            bedTransitionFrames: edge == null
                ? settings.bedTransitionFrames
                : edge.resolveFade(settings.bedTransitionFrames),
          );
        })(),
    ]);
  }

  List<SessionSegment> materializeBlocks() {
    final edges = {for (final join in joins) join.key: join};
    final byId = {
      for (final definition in definitions) definition.id: definition,
    };
    return [
      for (var i = 0; i < placements.length; i++)
        byId[placements[i].definitionId]!.materialize(
          placements[i],
          sweep:
              i + 1 < placements.length &&
              (edges[(placements[i].id, placements[i + 1].id)]?.sweep ?? false),
          userSweepDirection: i + 1 < placements.length
              ? edges[(placements[i].id, placements[i + 1].id)]
                    ?.userSweepDirection
              : null,
        ),
    ];
  }

  /// Shared content-changing operations (e.g. replacement, bulk levels)
  /// cannot quietly split equal-linked uses. Require explicit clone first.
  ReusableTimeline replaceMaterializedContent(List<SessionSegment> blocks) {
    if (blocks.length != placements.length) {
      throw const FormatException('Linked occurrence count changed.');
    }
    final edits = <String, ReusableBlockDefinition>{};
    for (var i = 0; i < blocks.length; i++) {
      final id = placements[i].definitionId;
      final definition = ReusableBlockDefinition.fromSegment(id, blocks[i]);
      final prior = edits[id];
      if (prior != null &&
          jsonEncode(prior.toJson()) != jsonEncode(definition.toJson())) {
        throw const FormatException(
          'Linked occurrences require one shared content edit or an explicit independent copy.',
        );
      }
      edits[id] = definition;
    }
    return _copy(definitions: [for (final d in definitions) edits[d.id] ?? d]);
  }

  /// Keep the editable arrangement in the v14 timeline. Bounds, exact media,
  /// voice lengths, wake/sleep and sweep rules remain the current authorities.
  SessionTimeline compile(Map<String, LocalAudio> library) {
    final timeline = SessionTimeline.fromArrangement(this);
    final durations = timeline.resolveDurations(library);
    timeline.resolveSweeps(durations);
    timeline.resolveWakingWindows(durations);
    return timeline;
  }

  /// For regression or an explicit one-way conversion of uniform joins only.
  /// This is never invoked implicitly by saving, sharing or playback.
  SessionTimeline legacySnapshot(Map<String, LocalAudio> library) {
    final cues = resolvedJoins.map((j) => j.cue).toSet();
    final fades = resolvedJoins.map((j) => j.bedTransitionFrames).toSet();
    if (cues.length > 1 || fades.length > 1) {
      throw const FormatException(
        'Different joins cannot be represented by the legacy snapshot format.',
      );
    }
    final snapshot = _copyTimeline(
      settings,
      materializeBlocks(),
      cue: cues.isEmpty ? settings.transitionCue : cues.single,
      fade: fades.isEmpty ? settings.bedTransitionFrames : fades.single,
    );
    snapshot.resolveDurations(library);
    snapshot.resolveSweeps(snapshot.resolveDurations(library));
    return snapshot;
  }
}
