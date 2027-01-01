// SPDX-License-Identifier: Apache-2.0
import 'dart:math' as math;

import 'media.dart';
import 'guided_visual_slots.dart';
import 'personal_plan.dart';
import 'timeline.dart';
import 'template_origin.dart';

/// Converts a source-clock placement plan into editable native audio blocks.
/// Playback/export consume these same immutable content keys, not live take
/// index pointers. Offset continuity advances while reusing a local bed.
SessionTimeline assemblePersonalFunction({
  required PersonalFunctionPlan plan,
  required Map<String, LocalAudio> takes,
  required LocalAudio focus10,
  required LocalAudio focus11,
  required String title,
  String? Function(String sectionId)? sectionTitle,
  LocalAudio? premixedPreparation,
  TemplateOrigin? templateOrigin,
  bool playSleep = true,
  bool leaveAsleep = false,
  // Only explicitly independent custom plans may opt out of official learning
  // metadata. The default and official TemplateOrigin behavior are unchanged.
  bool includePersonalLearning = true,
  // Explicit independent dry guided preparation replacing the standard
  // sections after the opener, never prepended to the entire function.
  List<SessionSegment>? replacementPreparation,
  Map<String, LocalAudio> replacementMedia = const {},
}) {
  if (replacementPreparation != null &&
      (includePersonalLearning ||
          templateOrigin != null ||
          premixedPreparation != null ||
          replacementPreparation.isEmpty ||
          replacementPreparation.any(
            (block) =>
                block.bedKey != null ||
                block.focusLevel != null ||
                block.exitSignalFrames != null,
          ))) {
    throw const FormatException(
      'Choose a verified independent preparation for a custom function.',
    );
  }
  if (!includePersonalLearning &&
      (templateOrigin != null ||
          RegExp(
                r'^ocf\.custom\.[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$',
              ).stringMatch(plan.id) !=
              plan.id)) {
    throw const FormatException(
      'Only a custom function may omit official learning metadata.',
    );
  }
  for (final bed in [focus10, focus11]) {
    if (!const [MediaRole.signalBed, MediaRole.ambience].contains(bed.role) ||
        timelineFramesForSeconds(bed.seconds) == 0) {
      throw const FormatException(
        'Choose usable local sound beds for Focus 10 and 11.',
      );
    }
  }
  if (premixedPreparation != null &&
      premixedPreparation.role != MediaRole.completeRecording) {
    throw const FormatException('Choose a premixed preparation recording.');
  }
  final placements = plan.place(
    {
      for (final e in takes.entries)
        if (e.value.role == MediaRole.narration)
          e.key: timelineFramesForSeconds(e.value.seconds),
    },
    playSleep: playSleep,
    leaveAsleep: leaveAsleep,
    customPreparation: replacementPreparation != null,
    premixed: premixedPreparation == null
        ? null
        : (
            key: premixedPreparation.key,
            frames: timelineFramesForSeconds(premixedPreparation.seconds),
          ),
  );

  final blocks = <SessionSegment>[];
  final names = <String, String>{
    'function-opener': 'Opener',
    'body-comfort': 'Settle in',
    'transmutation-box': 'Transmutation Box',
    'relaxation': 'Relaxation',
    'focus-ten': 'Focus 10',
    'resonant-tuning': 'Resonant Tuning',
    'guided-practice': 'Guided practice',
    'open': 'Open Focus 11',
    'focus11-body': 'Focus 11: function practice',
    'close': 'Return to Focus 10',
    'focus10-hold': 'Focus 10 rest',
    'focus20-enter': 'Enter Focus 20',
    'sleep20-body': 'Focus 20: quiet repetitions',
    'focus20-close': 'Leave Focus 20',
    'return': 'Waking return',
    'function-closer': 'Closer',
    'session-complete': 'Finish',
  };
  String? lastBed;
  var lastOffset = 0;
  var cursor = 0;
  var insertedPreparation = false;
  for (var i = 0; i < placements.length;) {
    final first = placements[i];
    final section = first.section;
    if (section == 'open' &&
        replacementPreparation != null &&
        !insertedPreparation) {
      blocks.addAll(replacementPreparation);
      insertedPreparation = true;
      // These authored narration/silence blocks deliberately contain no
      // Focus bed. Restart that bed at the next canonical block.
      lastBed = null;
      lastOffset = 0;
    }
    final isPremixed = section == 'app.premixed-preparation';
    final sleep = PersonalFunctionPlan.sleep.contains(section);
    final eleven = const {'focus11-body', 'close'}.contains(section);
    final bed = isPremixed
        ? premixedPreparation!
        : eleven
        ? focus11
        : focus10;
    final frames = timelineFramesForSeconds(bed.seconds);
    var endIndex = i;
    var voiceCount = 0;
    while (endIndex < placements.length &&
        placements[endIndex].section == section) {
      if (placements[endIndex].resource != null &&
          !isPremixed &&
          ++voiceCount > timelineMaxVoices)
        break;
      endIndex++;
    }
    final end = endIndex < placements.length
        ? placements[endIndex].start
        : placements.skip(i).fold<int>(0, (value, e) => math.max(value, e.end));
    final length = end - cursor;
    final group = placements.sublist(i, endIndex);
    i = endIndex;
    if (length == 0 && group.every((e) => e.speechFrames == 0)) continue;
    if (length <= 0 ||
        group.any((e) => e.start < cursor || e.start + e.speechFrames > end)) {
      throw const FormatException(
        'A spoken line crosses an editable block boundary.',
      );
    }
    final offset = !isPremixed && bed.key == lastBed ? lastOffset : 0;
    final englishLabel = isPremixed ? 'Premixed preparation' : names[section];
    if (englishLabel == null)
      throw const FormatException('Unknown OCF session section.');
    final visualSlot = switch(section) {
      'body-comfort' => GuidedPreparationSlot.comfort,
      'transmutation-box' => GuidedPreparationSlot.box,
      'relaxation' => GuidedPreparationSlot.relaxation,
      'resonant-tuning' => GuidedPreparationSlot.tuning,
      'focus-ten' => GuidedPreparationSlot.focusTen,
      'guided-practice' when plan.id == 'OCF-EXP-007' => GuidedPreparationSlot.energyBall,
      _ => null,
    };
    blocks.add(
      withGuidedPreparationSlot(SessionSegment(
        title: sectionTitle?.call(section) ?? englishLabel,
        bedKey: bed.key,
        bedGain: isPremixed ? 1 : .30,
        bedOffsetFrames: offset,
        loopBed: !isPremixed,
        voices: isPremixed
            ? []
            : [
                for (final e in group)
                  if (e.resource case final key?)
                    SegmentVoice(takes[key]!.key, e.start - cursor, e.gain),
              ],
        fixedFrames: length,
        focusLevel: isPremixed
            ? null
            : sleep
            ? 20
            : eleven
            ? 11
            : 10,
      ), visualSlot),
    );
    lastBed = isPremixed ? null : bed.key;
    // A generated bed has no finite file loop or trim window. Adjacent
    // blocks reuse native synthesis state instead of seeking a file.
    lastOffset = bed is RealtimeFocusAudio ? 0 : (offset + length) % frames;
    cursor = end;
  }
  if (replacementPreparation != null && !insertedPreparation) {
    throw const FormatException('Missing custom preparation placement.');
  }
  final timeline = SessionTimeline(
    templateOrigin: templateOrigin,
    personalFunctionId: includePersonalLearning && templateOrigin == null
        ? plan.id
        : null,
    title: title,
    blocks: blocks,
    ending: leaveAsleep ? TimelineEnding.leaveAsleep : TimelineEnding.unchanged,
  );
  timeline.resolveDurations({
    ...replacementMedia,
    for (final take in takes.values) take.key: take,
    focus10.key: focus10,
    focus11.key: focus11,
    if (premixedPreparation != null)
      premixedPreparation.key: premixedPreparation,
  });
  return timeline;
}
