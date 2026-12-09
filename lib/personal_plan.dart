// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';

import 'complete_text_preview.dart';
import 'function_catalog_preview.dart';

import 'personal_takes.dart';
import 'timeline.dart';

typedef PersonalPlacement = ({
  String section,
  String event,
  String? resource,
  String? semantic,
  int start,
  int speechFrames,
  int end,
  double gain,
});

Map<String, Object?> _object(Object? value) {
  if (value is! Map<String, Object?>) {
    throw const FormatException('Invalid OCF Personal Function plan.');
  }
  return value;
}

String _requiredText(Object? value) {
  if (value is! String || value.trim().isEmpty) {
    throw const FormatException('Missing OCF Personal Function plan text.');
  }
  return value;
}

List<Object?> _rows(Object? value, int limit) {
  if (value is! List<Object?> || value.isEmpty || value.length > limit) {
    throw const FormatException('Invalid Personal Function plan list.');
  }
  return value;
}

int _seconds(Object? value) {
  if (value is! num) throw const FormatException('Invalid plan time.');
  return timelineFramesForSeconds(value.toDouble());
}

class PersonalPromptRow {
  PersonalPromptRow.fromJson(this.key, this.locale, Map<String, Object?> row)
    : sourceRevision = _requiredText(row['revision']),
      text = _requiredText(row['text']) {
    if (identity().sourceRevision != identity().wordingRevision) {
      throw const FormatException(
        'The bundled OCF prompt digest does not match.',
      );
    }
  }
  final String key, locale, sourceRevision, text;

  TakePrompt identity([String? edited]) => personalPrompt(
    resource: key,
    locale: locale,
    sourceRevision: sourceRevision,
    wording: edited ?? text,
  );
}

class _Event {
  _Event.fromJson(Map<String, Object?> row)
    : id = _requiredText(row['id']),
      after = row['after'] as String?,
      anchor = _requiredText(row['anchor']),
      resource = row['prompt'] as String?,
      semantic = row['semantic'] as String?,
      offset = _seconds(row['offset']),
      pause = _seconds(row['pauseAfter']),
      transition = _seconds(row['transition']) {
    if (!const ['start', 'speech-end', 'event-end'].contains(anchor)) {
      throw const FormatException('Invalid session timing anchor.');
    }
  }
  final String id, anchor;
  final String? after, resource, semantic;
  final int offset, pause, transition;
}

class _Section {
  _Section.fromJson(Map<String, Object?> row)
    : id = _requiredText(row['id']),
      events = _rows(
        row['events'],
        64,
      ).map((r) => _Event.fromJson(_object(r))).toList(),
      gain = _gain(row['gainDb']);
  final String id;
  final double gain;
  final List<_Event> events;

  static double _gain(Object? db) {
    if (db is! num || !db.isFinite || db > 0 || db < -90) {
      throw const FormatException('Invalid Personal Function voice level.');
    }
    return math.pow(10, db / 20).toDouble();
  }
}

class PersonalFunctionPlan {
  PersonalFunctionPlan.fromJson(Map<String, Object?> row)
    : id = _requiredText(row['id']),
      title = _requiredText(row['title']),
      slots = Map.unmodifiable({
        for (final e in _object(row['slots']).entries)
          e.key: _requiredText(e.value),
      }),
      _sections = _rows(
        row['sections'],
        64,
      ).map((r) => _Section.fromJson(_object(r))).toList() {
    final names = _sections.map((s) => s.id).toSet();
    if (names.length != _sections.length ||
        slots.length != 3 ||
        !slots.keys.toSet().containsAll([
          'opener',
          'closer',
          'function_body',
        ])) {
      throw const FormatException('Invalid Personal Function structure.');
    }
  }
  PersonalFunctionPlan._withTitle(PersonalFunctionPlan plan, this.title)
    : id = plan.id,
      slots = plan.slots,
      _sections = plan._sections;

  final String id, title;
  final Map<String, String> slots;
  final List<_Section> _sections;

  bool isFunctionPrompt(String key) =>
      slots.values.contains(key) ||
      key.startsWith('hplus.function.${id.toLowerCase()}.');

  Iterable<String> get sections => _sections.map((s) => s.id);
  Set<String> get promptKeys => requiredPrompts();
  static const preparation = {
    'body-comfort',
    'transmutation-box',
    'relaxation',
    'focus-ten',
  };

  /// A premix ending at Focus 10 cannot also go before authored exercises
  /// that must precede that entry, nor silently replace those exercises.
  bool get supportsPremixedPreparation => !_sections.any(
    (section) =>
        const {'resonant-tuning', 'guided-practice'}.contains(section.id),
  );
  static const sleep = {'focus20-enter', 'sleep20-body', 'focus20-close'};

  bool _skip(String section, bool playSleep, bool leaveAsleep, bool premixed) =>
      (!playSleep && sleep.contains(section)) ||
      (leaveAsleep && section == 'return') ||
      (premixed && preparation.contains(section));

  Set<String> requiredPrompts({
    bool playSleep = true,
    bool leaveAsleep = false,
    bool premixed = false,
  }) => {
    for (final section in _sections)
      if (!_skip(section.id, playSleep, leaveAsleep, premixed))
        for (final event in section.events)
          if (event.resource case final key?) key,
  };

  /// The published plan is ordered by semantic dependency. Only durations
  /// change when read in a new voice. A speech-end anchor includes the source
  /// event's pause; event-end additionally respects its transition duration.
  List<PersonalPlacement> place(
    Map<String, int> measured, {
    bool playSleep = true,
    bool leaveAsleep = false,
    ({String key, int frames})? premixed,
  }) {
    if (premixed != null && !supportsPremixedPreparation) {
      throw const FormatException(
        'Record the preparation for this function to keep its guided exercises in order.',
      );
    }
    if (leaveAsleep && !playSleep) {
      throw const FormatException('Leave asleep requires the sleep stage.');
    }
    final output = <PersonalPlacement>[];
    final seen =
        <String, ({int start, int speech, int pause, int transition})>{};
    final omitted = <String>{};
    String? prior;
    var voiceAvailable = 0;
    for (final section in _sections) {
      if (_skip(section.id, playSleep, leaveAsleep, premixed != null)) {
        omitted.addAll(section.events.map((e) => e.id));
        continue;
      }
      if (section.id == 'open' && premixed != null) {
        if (premixed.frames <= 0 ||
            voiceAvailable + premixed.frames > timelineMaxFrames) {
          throw const FormatException(
            'The selected premixed preparation cannot fit.',
          );
        }
        const id = 'app.premixed-preparation';
        final start = voiceAvailable;
        voiceAvailable += premixed.frames;
        seen[id] = (
          start: start,
          speech: premixed.frames,
          pause: 0,
          transition: 0,
        );
        prior = id;
        output.add((
          section: id,
          event: id,
          resource: premixed.key,
          semantic: null,
          start: start,
          speechFrames: premixed.frames,
          end: voiceAvailable,
          gain: 1,
        ));
      }
      for (final event in section.events) {
        final after = omitted.contains(event.after)
            ? seen[prior]
            : seen[event.after];
        if ((seen.isEmpty ? event.after != null : after == null) ||
            seen.containsKey(event.id)) {
          throw const FormatException(
            'The Personal Function plan has broken timing links.',
          );
        }
        final start = after == null
            ? 0
            : after.start +
                  event.offset +
                  switch (event.anchor) {
                    'speech-end' => after.speech + after.pause,
                    'event-end' =>
                      math.max(after.speech, after.transition) + after.pause,
                    _ => 0,
                  };
        final key = event.resource;
        final frames = key == null ? 0 : measured[key];
        if (frames == null || (key != null && frames <= 0)) {
          throw const FormatException('A required spoken take is missing.');
        }
        final end =
            start + math.max(frames, event.transition).toInt() + event.pause;
        if (end > timelineMaxFrames || (frames > 0 && start < voiceAvailable)) {
          throw const FormatException(
            'The recorded takes overlap or exceed the timeline limit.',
          );
        }
        if (frames > 0) voiceAvailable = start + frames + event.pause;
        prior = event.id;
        seen[event.id] = (
          start: start,
          speech: frames,
          pause: event.pause,
          transition: event.transition,
        );
        output.add((
          section: section.id,
          event: event.id,
          resource: key,
          semantic: event.semantic,
          start: start,
          speechFrames: frames,
          end: end,
          gain: section.gain,
        ));
      }
    }
    return List.unmodifiable(output);
  }
}

class PersonalFunctionCatalog {
  PersonalFunctionCatalog.decode(String source) {
    final data = _object(jsonDecode(source));
    if (data['schemaVersion'] != 1 ||
        data['locale'] != 'en-US' ||
        _object(data['template'])['id'] != 'OCF-TPL-SESSION-HPLUS-LOCKED-008') {
      throw const FormatException(
        'This Personal Function template is unsupported.',
      );
    }
    upstream = _requiredText(data['upstreamCommit']);
    functions = List.unmodifiable(
      _rows(
        data['functions'],
        64,
      ).map((r) => PersonalFunctionPlan.fromJson(_object(r))),
    );
    prompts = Map.unmodifiable({
      for (final e in _object(data['prompts']).entries)
        e.key: PersonalPromptRow.fromJson(e.key, 'en-US', _object(e.value)),
    });
    if (functions.map((f) => f.id).toSet().length != functions.length ||
        functions.any(
          (f) =>
              !prompts.keys.toSet().containsAll(f.promptKeys) ||
              !f.promptKeys.containsAll(f.slots.values),
        )) {
      throw const FormatException(
        'The bundled Personal Function prompts are incomplete.',
      );
    }
  }

  /// Joins one pinned draft to the current native template's event structure.
  /// Timing is determined from measured takes, never from the English audio.
  /// This internal catalog is not selected by normal playback or locale settings.
  static PersonalFunctionCatalog spanishNutriciaPreview({
    required List<int> canonicalBytes,
    required List<int> scriptBytes,
  }) {
    const timingDigest =
        'fbd4553eab68d4988d7d77342c2fa47ef35e220cc15d05b6df0a26f624f7ce8c';
    if (canonicalBytes.length > 2 * 1024 * 1024 ||
        sha256.convert(canonicalBytes).toString() != timingDigest) {
      throw const FormatException(
        'Unexpected native timing template snapshot.',
      );
    }
    final canonical = PersonalFunctionCatalog.decode(
      utf8.decode(canonicalBytes),
    );
    const functionId = 'OCF-BOD-010';
    final script = CompleteTextPreview.read(
      scriptBytes,
      expectedDigest: nativeScriptPreviewDigest,
    );
    final plan = canonical.functions
        .where((f) => f.id == functionId)
        .firstOrNull;
    if (plan == null ||
        canonical.upstream != '971dcbba822ff1070de304b70ce35e037aa3efb4') {
      throw const FormatException(
        'Unexpected native timing template snapshot.',
      );
    }
    final bindings = [
      for (final section in plan._sections)
        for (final event in section.events)
          if (event.resource case final key?)
            (id: event.id, section: section.id, key: key),
    ];
    if (bindings.length != script.events.length) {
      throw const FormatException('The Spanish draft is incomplete.');
    }
    final prompts = <String, PersonalPromptRow>{};
    for (var i = 0; i < bindings.length; i++) {
      final binding = bindings[i];
      final row = script.events[i];
      if ((id: row.id, section: row.section, key: row.key) != binding ||
          canonical.prompts[row.key]?.text == row.text ||
          (prompts.containsKey(row.key) &&
              prompts[row.key]!.text != row.text)) {
        throw const FormatException(
          'The Spanish draft does not match the native plan.',
        );
      }
      prompts.putIfAbsent(
        row.key,
        () => PersonalPromptRow.fromJson(row.key, 'es', {
          'revision': sha256.convert(utf8.encode(row.text)).toString(),
          'text': row.text,
        }),
      );
    }
    return PersonalFunctionCatalog._(
      nativeScriptPreviewSourceRevision,
      List.unmodifiable([plan]),
      Map.unmodifiable(prompts),
    );
  }

  /// Reuses the exact pinned native event structure. Only verified draft
  /// titles/prompts are substituted; take keys remain isolated by locale.
  static PersonalFunctionCatalog localizedCatalogPreview({
    required List<int> canonicalBytes,
    required FunctionCatalogPreview preview,
  }) {
    if (canonicalBytes.length > 2 * 1024 * 1024 ||
        sha256.convert(canonicalBytes).toString() != preview.timingSha256) {
      throw const FormatException(
        'Unexpected native timing template snapshot.',
      );
    }
    final canonical = PersonalFunctionCatalog.decode(
      utf8.decode(canonicalBytes),
    );
    final plans = <PersonalFunctionPlan>[];
    final prompts = <String, PersonalPromptRow>{};
    for (final plan in canonical.functions) {
      if (!preview.canSelfRecord(plan.id)) continue;
      final guide = preview.function(plan.id);
      for (final key in plan.promptKeys) {
        final text = preview.prompts[key];
        if (text == null ||
            text.trim() == canonical.prompts[key]?.text.trim()) {
          throw const FormatException(
            'Incomplete localized recording prompts.',
          );
        }
        prompts.putIfAbsent(
          key,
          () => PersonalPromptRow.fromJson(key, preview.locale, {
            'revision': sha256.convert(utf8.encode(text)).toString(),
            'text': text,
          }),
        );
      }
      plans.add(PersonalFunctionPlan._withTitle(plan, guide.title));
    }
    if (plans.isEmpty) {
      throw const FormatException('No verified localized recording drafts.');
    }
    return PersonalFunctionCatalog._(
      preview.revision,
      List.unmodifiable(plans),
      Map.unmodifiable(prompts),
    );
  }

  PersonalFunctionCatalog._(this.upstream, this.functions, this.prompts);

  late final String upstream;
  late final List<PersonalFunctionPlan> functions;
  late final Map<String, PersonalPromptRow> prompts;
}
