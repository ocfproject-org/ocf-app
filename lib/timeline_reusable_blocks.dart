// SPDX-License-Identifier: Apache-2.0
import 'timeline.dart';
import 'media.dart';

/// Separate editable arrangement. A future editor must explicitly persist this
/// envelope; [compile] never silently drops unsupported join settings.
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
          ..remove('exitSignalFrames'),
      );

  final String id;

  // SessionSegment's bounded content parser remains the authority; its fixed
  // duration here is a private parsing sentinel, never used for playback.
  final SessionSegment _content;
  String get title => _content.title;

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
  }) {
    if (placement.definitionId != id) {
      throw const FormatException('Reusable block reference does not match.');
    }
    return SessionSegment.fromJson({
      ..._content.toJson(),
      'fixedFrames': placement.fixedFrames,
      'tailFrames': placement.tailFrames,
      if (sweep) 'sweepToNext': true,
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
  }) : id = _id(id),
       definitionId = _id(definitionId),
       fixedFrames = fixedFrames == null ? null : _frame(fixedFrames, min: 2),
       tailFrames = _frame(tailFrames),
       exitSignalFrames = exitSignalFrames == null
           ? null
           : _frame(exitSignalFrames, min: timelineRate) {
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
      {'exitSignalFrames'},
    );
    return TimelinePlacement(
      id: _id(row['id']),
      definitionId: _id(row['definitionId']),
      fixedFrames: row['fixedFrames'] == null
          ? null
          : _frame(row['fixedFrames'], min: 2),
      tailFrames: _frame(row['tailFrames']),
      exitSignalFrames: row.containsKey('exitSignalFrames')
          ? _frame(row['exitSignalFrames'], min: timelineRate)
          : null,
    );
  }

  final String id, definitionId;
  final int? fixedFrames;
  final int tailFrames;
  final int? exitSignalFrames;

  TimelinePlacement withDefinition(String definitionId) => TimelinePlacement(
    id: id,
    definitionId: definitionId,
    fixedFrames: fixedFrames,
    tailFrames: tailFrames,
    exitSignalFrames: exitSignalFrames,
  );

  TimelinePlacement withDuration({int? fixedFrames, int tailFrames = 0}) =>
      TimelinePlacement(
        id: id,
        definitionId: definitionId,
        fixedFrames: fixedFrames,
        tailFrames: tailFrames,
        exitSignalFrames: exitSignalFrames,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'definitionId': definitionId,
    'fixedFrames': fixedFrames,
    'tailFrames': tailFrames,
    if (exitSignalFrames != null) 'exitSignalFrames': exitSignalFrames,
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
        ((fade == PlacementFade.duration) != (this.fadeFrames != null))) {
      throw const FormatException('Invalid reusable timeline join.');
    }
  }

  factory TimelinePlacementJoin.fromJson(Map<String, Object?> row) {
    _keys(row, {'fromId', 'toId', 'sweep', 'cue', 'fade'}, {'fadeFrames'});
    if (row['sweep'] is! bool ||
        !PlacementCue.values.any((v) => v.name == row['cue']) ||
        !PlacementFade.values.any((v) => v.name == row['fade'])) {
      throw const FormatException('Invalid reusable timeline join setting.');
    }
    return TimelinePlacementJoin(
      fromId: _id(row['fromId']),
      toId: _id(row['toId']),
      sweep: row['sweep'] as bool,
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
  background: settings.background,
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
    if (settings.blocks.isNotEmpty ||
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
    if (legacy.blocks.isNotEmpty && legacy.blocks.last.sweepToNext) {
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
          if (block.sweepToNext)
            TimelinePlacementJoin(
              fromId: 'placement-${i + 1}',
              toId: 'placement-${i + 2}',
              sweep: true,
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
        row['schemaVersion'] != reusableTimelineSchemaVersion) {
      throw const FormatException('Unsupported reusable timeline format.');
    }
    return ReusableTimeline(
      settings: SessionTimeline.fromJson(_object(row['settings'])),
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
  }

  Map<String, Object?> toJson() => {
    'format': reusableTimelineFormat,
    'schemaVersion': reusableTimelineSchemaVersion,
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

  /// Compile exactly to the existing native-timeline schema. Per-edge cues
  /// and bed-transition settings are retained by this model, but the current
  /// engine can only play a global choice. Heterogeneous edges fail closed
  /// until an edge-aware native path is supplied; do not flatten.
  SessionTimeline compile(Map<String, LocalAudio> library) {
    final edgeMap = {for (final join in joins) join.key: join};
    final definitionsById = {
      for (final definition in definitions) definition.id: definition,
    };
    final blocks = <SessionSegment>[];
    final cues = <TimelineTransitionCue?>{}, fades = <int?>{};
    for (var i = 0; i < placements.length; i++) {
      final placement = placements[i];
      final edge = i + 1 < placements.length
          ? edgeMap[(placement.id, placements[i + 1].id)]
          : null;
      if (i + 1 < placements.length) {
        cues.add(
          edge == null
              ? settings.transitionCue
              : edge.resolveCue(settings.transitionCue),
        );
        fades.add(
          edge == null
              ? settings.bedTransitionFrames
              : edge.resolveFade(settings.bedTransitionFrames),
        );
      }
      blocks.add(
        definitionsById[placement.definitionId]!.materialize(
          placement,
          sweep: edge?.sweep ?? false,
        ),
      );
    }
    if (cues.length > 1 || fades.length > 1) {
      throw const FormatException(
        'Different per-join sounds or fades require an edge-aware playback engine.',
      );
    }
    final timeline = _copyTimeline(
      settings,
      blocks,
      cue: cues.isEmpty ? settings.transitionCue : cues.single,
      fade: fades.isEmpty ? settings.bedTransitionFrames : fades.single,
    );
    final durations = timeline.resolveDurations(library);
    timeline.resolveSweeps(durations);
    timeline.resolveWakingWindows(durations);
    return timeline;
  }
}
