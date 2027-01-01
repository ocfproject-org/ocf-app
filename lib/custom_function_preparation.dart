// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';

import 'custom_function_practice.dart';
import 'engine.dart';
import 'bed_audition.dart';
import 'focus_journey.dart';
import 'journey_narration.dart';
import 'focus_journey_setup.dart';
import 'focus_journey_shared_preparation.dart';
import 'l10n/focus_journey_copy.dart';
import 'l10n/strings.dart';
import 'media.dart';
import 'audio_sources/private_picker.dart';
import 'official_focus_beds.dart';
import 'personal_draft_catalog.dart';
import 'personal_plan.dart';
import 'personal_takes.dart';
import 'recording.dart';
import 'shared_voice_setup.dart';
import 'template_preparation.dart';

/// The custom function uses the same reusable ordered editor and exact timing
/// as Focus journey. An explicit preparation-only mode never generates a hold
/// or modifies the standard portable function recipe.
Future<CustomFunctionPractice?> openCustomFunctionPreparation(
  BuildContext context, {
  required NativeEngine engine,
  required CustomFunctionPractice practice,
  required String timingSource,
  required PersonalDraftLoader? draftLoader,
  BedAuditionSettings? bedAudition,
}) async {
  final library = practice.library;
  final locale = practice.recipe.locale;
  final index = PersonalTakeIndex(library.root);
  final active = await loadPersonalRecordingCatalog(
    PersonalFunctionCatalog.decode(timingSource),
    locale: locale,
    loader: draftLoader,
  );
  final neutral = FocusJourneySharedPreparation(
    timingSource: timingSource,
    active: active,
    locale: locale,
  );

  final neutralPrompts = <TakePrompt>{
    for (final part in PreparationPart.values)
      for (final option in part.options)
        for (final prompt
            in neutral.prompts((part: part, option: option)) ??
                const <PersonalPromptRow>[])
          prompt.identity(),
  };
  Future<
    ({Map<String, LocalAudio> media, Map<TakePrompt, AcceptedTake> accepted})
  >
  sources() async {
    final media = <String, LocalAudio>{};
    final repeated = <String>{};
    for (final item in await library.list()) {
      if (media.containsKey(item.key)) repeated.add(item.key);
      media[item.key] = item;
    }
    for (final key in repeated) {
      media.remove(key);
    }
    final accepted = <TakePrompt, AcceptedTake>{};
    final verified = <String, bool>{};
    for (final row in (await index.entries()).entries) {
      if (!neutralPrompts.contains(row.key) ||
          media[row.value.audio]?.role != MediaRole.narration)
        continue;
      if (!verified.containsKey(row.value.audio)) {
        try {
          await verifyTakeMedia(library.root, row.value.audio);
          verified[row.value.audio] = true;
        } on Exception {
          verified[row.value.audio] = false;
        }
      }
      if (verified[row.value.audio] == true) accepted[row.key] = row.value;
    }
    return (media: media, accepted: accepted);
  }

  final initial = await sources();
  final awaitedTakeKeys = (await index.entries()).values
      .map((take) => take.audio)
      .toSet();
  var plan = practice.preparation ?? PreparationPlan.full();
  if (practice.preparation == null) {
    for (final step in plan.steps) {
      final ready = neutral.readyStep(
        step.selection,
        initial.accepted,
        initial.media,
      );
      if (ready != null) plan = plan.withStep(ready);
    }
  }
  final catalog = FocusJourneyBedCatalog(await loadTimelineFocusBeds());
  if (!context.mounted) return null;
  final c = ocfStrings(context);
  final words = FocusJourneyCopy(c);
  final seed = FocusJourneyDraft.starter(
    title: practice.recipe.title,
    target: 10,
    catalog: catalog,
  );

  Future<JourneyPreparationUpdate?> shared(
    BuildContext pageContext,
    PreparationStep wanted,
  ) async {
    final prompts = neutral.prompts(wanted.selection);
    if (prompts == null) return null;
    await Navigator.of(pageContext).push<void>(
      MaterialPageRoute(
        builder: (_) => SharedVoiceSetupPage(
          load: () async {
            final current = await sources();
            return (
              prompts: prompts,
              ready: {
                for (final prompt in prompts)
                  if (current.accepted.containsKey(prompt.identity()))
                    prompt.identity(),
              },
            );
          },
          record: (recordContext, prompt) async {
            final title = sharedVoiceDisplayLabel(
              recordContext,
              prompt,
              prompts.indexOf(prompt) + 1,
            );
            await Navigator.of(recordContext).push<LocalAudio>(
              MaterialPageRoute(
                builder: (_) => RecordingPage(
                  library: library,
                  engine: engine,
                  guidedDisplayName: title,
                  guided: (
                    name: title,
                    wording: prompt.text,
                    prompt: prompt.identity(),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    final current = await sources();
    if (!pageContext.mounted) return null;
    final ready = neutral.readyStep(
      wanted.selection,
      current.accepted,
      current.media,
    );
    if (ready == null) {
      ScaffoldMessenger.of(pageContext)
          .showSnackBar(SnackBar(content: Text(c.fjSharedChoiceUnavailable)));
      return null;
    }
    return (
      step: ready,
      library: current.media,
      shared: neutral.bindings(current.accepted, current.media),
    );
  }

  Future<JourneyPreparationUpdate?> record(
    BuildContext pageContext,
    PreparationStep wanted,
  ) async {
    final recording = await localPreparationReading(pageContext, wanted);
    if (!pageContext.mounted) return null;
    final item = await Navigator.of(pageContext).push<LocalAudio>(
      MaterialPageRoute(
        builder: (_) => RecordingPage(
          library: library, engine: engine,
          localNarrationOnly: true,
          guidedDisplayName: recording.name,
          readingNotes: recording.notes,
          readingPrompt: recording.wording,
          readingLocale: recording.locale,
        ),
      ),
    );
    if (item == null || !pageContext.mounted) return null;
    if (item.role != MediaRole.narration)
      throw const FormatException('Choose local narration.');
    final current = await sources();
    return (
      step: PreparationStep(
        part: wanted.part,
        option: wanted.option,
        mode: PreparationMode.guided,
        durationFrames: wanted.durationFrames,
        clips: [PreparationClip(audioKey: item.key)],
      ),
      library: current.media,
      shared: neutral.bindings(current.accepted, current.media),
    );
  }

  return Navigator.of(context).push<CustomFunctionPractice>(
    MaterialPageRoute(
      settings: const RouteSettings(name: 'create/custom-function/preparation'),
      builder: (pageContext) => FocusJourneySetupPage(
        initial: FocusJourneyDraft(
          title: seed.title,
          preparation: plan,
          holds: seed.holds,
        ),
        catalog: catalog,
        library: initial.media,
        bedAudition: bedAudition,
        canAuditionBed: library.isStandalone,
        resolveBedAudition: (key, origin, {required signalOnly}) {
          final pinned = origin == JourneyBedOrigin.catalog
              ? catalog.availableLevels.expand(catalog.choicesFor)
                  .where((bed) => bed.key == key).firstOrNull
              : null;
          if (origin == JourneyBedOrigin.catalog && pinned == null) {
            throw const FormatException('Unknown Focus bed.');
          }
          return verifyStandaloneBedForAudition(library, key,
              pinned: pinned, signalOnly: signalOnly);
        },
        shared: neutral.bindings(initial.accepted, initial.media),
        acceptedTakeKeys: (awaitedTakeKeys),
        preparationOnly: true,
        requiredGuided: const {PreparationPart.focusTen},
        copy: (key, fallback) => switch (key) {
          'title' => c.cfPreparationCustom,
          'preparationHelp' => c.cfPrepSessionOnly,
          'review' => c.cfPrepReview,
          'reviewReady' => c.cfPrepReady,
          'continue' => c.cfPrepUse,
          _ => words.label(key, fallback),
        },
        validationCopy: words.validation,
        supportsShared: neutral.supports,
        onResolveShared: (wanted) => shared(pageContext, wanted),
        onRecordLocal: (wanted) => record(pageContext, wanted),
        onPickSourceAudio:privateSourcePickerEnabled?(role)async{
          final audio=await pickManagedPrivateSource(pageContext,library,{role},audition:bedAudition);if(audio==null||!pageContext.mounted)return null;final current=await sources();return (audio:audio,library:current.media,shared:neutral.bindings(current.accepted,current.media));
        }:null,
        onPickAudio: (role) async {
          final audio = await library.pickAndImport(role);
          if (audio == null || !pageContext.mounted) return null;
          final current = await sources();
          return (
            audio: audio,
            library: current.media,
            shared: neutral.bindings(current.accepted, current.media),
          );
        },
        verifyPreparation: (selected) async {
          final verified = await practice
              .withPreparation(selected, neutral)
              .verifyPreparation(
                label: (part) => words.label('part.${part.id}', part.label),
              );
          return verified!.blocks;
        },
        onContinuePreparation: (selected) =>
            Navigator.of(pageContext)
                .pop(practice.withPreparation(selected, neutral)),
      ),
    ),
  );
}
