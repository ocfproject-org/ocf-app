// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:math' as math;

import 'media.dart';
import 'personal_plan.dart';
import 'personal_takes.dart';
import 'template_preparation.dart';
import 'timeline.dart';

/// Resolve only the neutral sections already present in the exact timing
/// catalog and the active locale's separately admitted recording catalogue.
/// No Smart Play sealed/opaque original media, function-specific instructions,
/// inferred section slices, or English fallback.
class FocusJourneySharedPreparation {
  FocusJourneySharedPreparation({
    required String timingSource,
    required PersonalFunctionCatalog active,
    required String locale,
  }) : _plans = _resolve(timingSource, active, locale);

  final Map<PreparationSelection, _NeutralSection> _plans;

  static const _sections = {
    PreparationPart.comfort: 'body-comfort',
    PreparationPart.box: 'transmutation-box',
    PreparationPart.relaxation: 'relaxation',
    PreparationPart.tuning: 'resonant-tuning',
    PreparationPart.focusTen: 'focus-ten',
  };

  static Map<PreparationSelection, _NeutralSection> _resolve(
    String timingSource,
    PersonalFunctionCatalog active,
    String locale,
  ) {
    final raw = jsonDecode(timingSource);
    if (raw is! Map ||
        raw['upstreamCommit'] != active.upstream ||
        raw['functions'] is! List) {
      throw const FormatException('Invalid shared preparation source.');
    }
    final byId = {
      for (final value in raw['functions'] as List)
        if (value is Map && value['id'] is String) value['id'] as String: value,
    };
    final normalizedLocale = locale.split('-').first == 'en' ? 'en-US' : locale;
    final output = <PreparationSelection, _NeutralSection>{};
    for (final entry in _sections.entries) {
      _NeutralSection? agreed;
      var ambiguous = false;
      for (final plan in active.functions) {
        if (!plan.sections.contains(entry.value)) continue;
        final rawPlan = byId[plan.id];
        if (rawPlan == null || rawPlan['sections'] is! List) {
          ambiguous = true;
          break;
        }
        try {
          final sections = (rawPlan['sections'] as List)
              .whereType<Map<String, Object?>>()
              .where((row) => row['id'] == entry.value)
              .toList();
          if (sections.length != 1) throw const FormatException();
          final candidate = _NeutralSection.parse(
            sections.single,
            plan,
            active,
            normalizedLocale,
          );
          if (agreed != null && agreed.fingerprint != candidate.fingerprint) {
            throw const FormatException();
          }
          agreed = candidate;
        } on FormatException {
          ambiguous = true;
          break;
        }
      }
      if (!ambiguous && agreed != null) {
        output[(part: entry.key, option: PreparationOption.full)] = agreed;
      }
    }
    return Map.unmodifiable(output);
  }

  bool supports(PreparationSelection selection) =>
      _plans.containsKey(selection);
  List<PersonalPromptRow>? prompts(PreparationSelection selection) =>
      _plans[selection]?.prompts;

  SharedPreparationBindings bindings(
    Map<TakePrompt, AcceptedTake> accepted,
    Map<String, LocalAudio> library,
  ) {
    final timings = <PreparationSelection, SharedPreparationTiming>{};
    for (final entry in _plans.entries) {
      final placement = entry.value.place(accepted, library);
      if (placement != null) {
        timings[entry.key] = SharedPreparationTiming(
          placement.clips.map((clip) => clip.startFrame).toList(),
          placement.duration,
        );
      }
    }
    return SharedPreparationBindings(
      expected: {
        for (final entry in _plans.entries)
          entry.key: entry.value.prompts.map((row) => row.identity()).toList(),
      },
      accepted: {for (final row in accepted.entries) row.key: row.value.audio},
      timing: timings,
      requireTiming: true,
    );
  }

  PreparationStep? readyStep(
    PreparationSelection selection,
    Map<TakePrompt, AcceptedTake> accepted,
    Map<String, LocalAudio> library,
  ) {
    final placed = _plans[selection]?.place(accepted, library);
    if (placed == null) return null;
    return PreparationStep(
      part: selection.part,
      option: selection.option,
      mode: PreparationMode.guided,
      // Keep automatic fit distinct from a user-entered fixed duration.
      // The checked shared binding still preserves authored pauses.
      clips: placed.clips,
    );
  }
}

typedef _Anchor = ({
  PersonalPromptRow? prompt,
  int offset,
  String anchor,
  int pause,
  int transition,
});

class _NeutralSection {
  _NeutralSection(this.events);

  final List<_Anchor> events;
  List<PersonalPromptRow> get prompts => List.unmodifiable([
    for (final event in events)
      if (event.prompt case final prompt?) prompt,
  ]);

  String get fingerprint => jsonEncode([
    for (final event in events)
      [
        event.prompt?.key,
        event.prompt?.locale,
        event.prompt?.sourceRevision,
        event.offset,
        event.anchor,
        event.pause,
        event.transition,
      ],
  ]);

  static _NeutralSection parse(
    Map<String, Object?> raw,
    PersonalFunctionPlan plan,
    PersonalFunctionCatalog active,
    String locale,
  ) {
    final rows = raw['events'];
    if (raw['gainDb'] != 0 ||
        rows is! List ||
        rows.isEmpty ||
        rows.length > 64) {
      throw const FormatException();
    }
    final result = <_Anchor>[];
    final narrated = <({String id, String section, String key})>[];
    final seen = <String>{};
    String? previous;
    int frames(Object? seconds) {
      if (seconds is! num) throw const FormatException();
      return timelineFramesForSeconds(seconds.toDouble());
    }

    for (final row in rows) {
      if (row is! Map ||
          row['id'] is! String ||
          !seen.add(row['id'] as String) ||
          (previous != null && row['after'] != previous)) {
        throw const FormatException();
      }
      final offset = frames(row['offset']);
      final anchor = row['anchor'];
      if ((previous == null && offset != 0) ||
          (previous != null &&
              !const {'speech-end', 'event-end'}.contains(anchor))) {
        throw const FormatException();
      }
      final key = row['prompt'];
      PersonalPromptRow? prompt;
      if (key != null) {
        if (key is! String ||
            !(key.startsWith('hplus.shared.') ||
                key.startsWith('hplus.optional.')) ||
            plan.isFunctionPrompt(key)) {
          throw const FormatException();
        }
        prompt = active.prompts[key];
        if (prompt == null || prompt.locale != locale)
          throw const FormatException();
        narrated.add((
          id: row['id'] as String,
          section: raw['id'] as String,
          key: key,
        ));
      }
      result.add((
        prompt: prompt,
        offset: offset,
        anchor: previous == null ? 'start' : anchor as String,
        pause: frames(row['pauseAfter']),
        transition: frames(row['transition']),
      ));
      previous = row['id'] as String;
    }
    final expected = plan.narratedEvents
        .where((row) => row.section == raw['id'])
        .toList();
    if (narrated.isEmpty ||
        expected.length != narrated.length ||
        !expected.indexed.every((row) => row.$2 == narrated[row.$1])) {
      throw const FormatException();
    }
    return _NeutralSection(List.unmodifiable(result));
  }

  ({List<PreparationClip> clips, int duration})? place(
    Map<TakePrompt, AcceptedTake> accepted,
    Map<String, LocalAudio> library,
  ) {
    final clips = <PreparationClip>[];
    var priorStart = 0, priorSpeech = 0, priorPause = 0, priorTransition = 0;
    var duration = 0, speechAvailable = 0;
    for (final event in events) {
      final start = event.anchor == 'start'
          ? 0
          : priorStart +
                event.offset +
                priorPause +
                (event.anchor == 'event-end'
                    ? math.max(priorSpeech, priorTransition).toInt()
                    : priorSpeech);
      var speech = 0;
      if (event.prompt case final prompt?) {
        final identity = prompt.identity();
        final key = accepted[identity]?.audio;
        final audio = library[key];
        if (audio == null ||
            audio.key != key ||
            audio.role != MediaRole.narration) {
          return null;
        }
        speech = timelineFramesForSeconds(audio.seconds);
        if (speech < 2 || start < speechAvailable) return null;
        clips.add(
          PreparationClip(
            audioKey: audio.key,
            startFrame: start,
            sharedPrompt: identity,
          ),
        );
        speechAvailable = start + speech + event.pause;
      }
      duration = math
          .max(
            duration,
            start + math.max(speech, event.transition).toInt() + event.pause,
          )
          .toInt();
      if (duration > timelineMaxFrames) return null;
      priorStart = start;
      priorSpeech = speech;
      priorPause = event.pause;
      priorTransition = event.transition;
    }
    return (clips: List.unmodifiable(clips), duration: duration);
  }
}
