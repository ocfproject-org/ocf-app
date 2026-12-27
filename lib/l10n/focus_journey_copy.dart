// SPDX-License-Identifier: Apache-2.0
import 'app_localizations.dart';
import '../journey_narration.dart';
import 'playback_copy.dart';

class FocusJourneyCopy {
  const FocusJourneyCopy(this.copy);
  final AppLocalizations copy;

  String countPrompt(int from, int to) => journeyCountWords(copy.localeName, from, to);

  String label(String key, String fallback) {
    if (key.startsWith('preset.')) {
      return PlaybackCopy(copy).focusPreset(key.substring(7), fallback);
    }
    return switch (key) {
      'focus' => copy.fjFocus,
      'invalidFields' => copy.fjInvalidFields,
      'localBed' => copy.fjLocalBed,
      'operationFailed' => copy.fjOperationFailed,
      'preparationFailed' => copy.fjPreparationFailed,
      'invalidTime' => copy.fjInvalidTime,
      'choose' => copy.fjChoose,
      'preparationChoice' => copy.fjPreparationChoice,
      'preparationMode' => copy.fjPreparationMode,
      'guided' => copy.fjGuided,
      'silent' => copy.fjSilent,
      'resolveShared' => copy.fjResolveShared,
      'sharedUnavailable' => copy.fjSharedUnavailable,
      'recordLocal' => copy.fjRecordLocal,
      'needsNarration' => copy.fjNeedsNarration,
      'missingNarration' => copy.fjMissingNarration,
      'localNarration' => copy.fjLocalNarration,
      'guidedDuration' => copy.fjGuidedDuration,
      'fitDuration' => copy.segFit,
      'countTitle' => copy.fjCountTitle,
      'countHelp' => copy.fjCountHelp,
      'countWording' => copy.fjCountWording,
      'countWait' => copy.fjCountWait,
      'countPairChanged' => copy.fjCountPairChanged,
      'countIntervalConflict' => copy.fjCountIntervalConflict,
      'countMissing' => copy.fjCountMissing,
      'countTooShort' => copy.fjCountTooShort,
      'countAdded' => copy.fjCountAdded,
      'durationSeconds' => copy.fjDurationSeconds,
      'notSaved' => copy.fjNotSaved,
      'unavailableBed' => copy.fjUnavailableBed,
      'moveEarlier' => copy.fjMoveEarlier,
      'moveLater' => copy.fjMoveLater,
      'removeHold' => copy.fjRemoveHold,
      'level' => copy.fjLevel,
      'sleep20' => copy.fjSleep20,
      'noCatalogBed' => copy.fjNoCatalogBed,
      'bed' => copy.fjBed,
      'experimentalAccept' => copy.fjExperimentalAccept,
      'preparationBed' => copy.fjPreparationBed,
      'preparationBedHelp' => copy.fjPreparationBedHelp,
      'pickNarrationFile' => copy.fjPickNarrationFile,
      'pickBedFile' => copy.fjPickBedFile,
      'preparationFileHelp' => copy.fjPreparationFileHelp,
      'bedSources' => copy.fjBedSources,
      'narrationLibrary' => copy.fjNarrationLibrary,
      'bedGain' => copy.fjBedGain,
      'sweepNoAwakeJoin' => copy.fjSweepNoAwakeJoin,
      'sweepShortJoin' => copy.fjSweepShortJoin,
      'sweepOverlap' => copy.fjSweepOverlap,
      'sweepReviewBlocked' => copy.fjSweepReviewBlocked,
      'useRegularTransition' => copy.fjUseRegularTransition,
      'useRegularTransitions' => copy.fjUseRegularTransitions,
      'legacySelected' => copy.fjLegacySelected,
      'legacySourceHelp' => copy.fjLegacySourceHelp,
      'clearNarration' => copy.fjClearNarration,
      'clearBed' => copy.fjClearBed,
      'matchingCatalogAudio' => copy.fjMatchingCatalogAudio,
      'useVerifiedPreset' => copy.fjUseVerifiedPreset,
      'prepDurationFit' => copy.fjPrepDurationFit,
      'holdReviewSource' => copy.fjHoldReviewSource,
      'sweep' => copy.fjSweep,
      'sweepEligibility' => copy.fjSweepEligibility,
      'holdSeconds' => copy.fjHoldSeconds,
      'limit' => copy.fjLimit,
      'fade' => copy.fjFade,
      'background' => copy.fjBackground,
      'globalBackgroundHelp' => copy.timelineBackgroundHelp,
      'none' => copy.fjNone,
      'transitionCue' => copy.fjTransitionCue,
      'ending' => copy.fjEnding,
      'endingUnchanged' => copy.fjEndingUnchanged,
      'leaveAsleep' => copy.fjLeaveAsleep,
      'wakeC1' => copy.fjWakeC1,
      'wakingSeconds' => copy.fjWakingSeconds,
      'title' => copy.fjTitle,
      'name' => copy.fjName,
      'nameRequired' => copy.fjNameRequired,
      'preparation' => copy.fjPreparation,
      'preparationHelp' => copy.fjPreparationHelp,
      'progression' => copy.fjProgression,
      'target' => copy.fjTarget,
      'useProgression' => copy.fjUseProgression,
      'addHold' => copy.fjAddHold,
      'customLevel' => copy.fjCustomLevel,
      'addCustomHold' => copy.fjAddCustomHold,
      'saveDraft' => copy.fjSaveDraft,
      'review' => copy.fjReview,
      'reviewReady' => copy.fjReviewReady,
      'secondsUnit' => copy.fjSecondsUnit,
      'total' => copy.fjTotal,
      'continue' => copy.fjContinue,
      'journeysTitle' => copy.fjJourneysTitle,
      'newJourney' => copy.fjNewJourney,
      'importJourney' => copy.fjImportJourney,
      'exportJourney' => copy.fjExportJourney,
      'removeJourney' => copy.fjRemoveJourney,
      'confirmRemove' => copy.fjConfirmRemove,
      'emptyJourneys' => copy.fjEmptyJourneys,
      'saveImported' => copy.fjSaveImported,
      'importReview' => copy.fjImportReview,
      'localReferencesOnly' => copy.fjLocalReferencesOnly,
      'saved' => copy.fjSaved,
      'exported' => copy.fjExported,
      'cancelled' => copy.fjCancelled,
      'invalidRecipe' => copy.fjInvalidRecipe,
      'sourceVerificationFailed' => copy.fjSourceVerificationFailed,
      'sharedChoiceUnavailable' => copy.fjSharedChoiceUnavailable,
      'reviewInvalid' => copy.fjReviewInvalid,
      'fileType' => copy.fjFileType,
      'cueAllJoins' => copy.fjCueAllJoins,
      'part.body-comfort' => copy.fjPartBodyComfort,
      'part.preparation' => copy.fjPartPreparation,
      'part.relaxation' => copy.fjPartRelaxation,
      'part.resonant-tuning' => copy.fjPartResonantTuning,
      'part.energy-ball' => copy.fjPartEnergyBall,
      'part.focus-ten' => copy.fjPartFocusTen,
      'option.full' => copy.fjOptionFull,
      'option.short' => copy.fjOptionShort,
      'option.reminder' => copy.fjOptionReminder,
      'option.off' => copy.fjOptionOff,
      'background.white' => copy.fjBackgroundWhite,
      'background.pink' => copy.fjBackgroundPink,
      'background.brown' => copy.fjBackgroundBrown,
      'background.rain' => copy.fjBackgroundRain,
      'background.ocean' => copy.fjBackgroundOcean,
      'background.sweepingPink' => copy.quickSweepingPinkNoise,
      'background.rainFieldV1' => copy.quickRainField,
      'background.oceanFieldV1' => copy.quickOceanField,
      'background.seaFieldV1' => copy.quickSeaField,
      'endFade' => copy.timelineEndFadeLabel,
      'endFadeHelp' => copy.timelineEndFadeHelp,

      'cue.chime' => copy.fjCueChime,
      'cue.gong' => copy.fjCueGong,
      // Unknown internal IDs never become visible untranslated text.
      _ => copy.fjReviewInvalid,
    };
  }

  String validation(String message) {
    if (message.startsWith('The count prompt no longer matches')) return copy.fjCountPairChanged;
    if (message.startsWith('Turn off the interval reminder')) return copy.fjCountIntervalConflict;
    if (message.startsWith('Choose or record ordinary local narration')) return copy.fjCountMissing;
    if (message.startsWith('Extend this hold so the count prompt')) return copy.fjCountTooShort;

    if (message.startsWith('End fade must be'))
      return copy.timelineEndFadeRange;
    if (message.startsWith('End fade is longer'))
      return copy.timelineEndFadeLong;
    if (message.startsWith('End fade overlaps a waking'))
      return copy.timelineEndFadeSignalOverlap;
    if (message.startsWith('End fade overlaps a transition'))
      return copy.timelineEndFadeTransitionOverlap;
    final missingBed = RegExp(
      r'^Choose the exact Focus ([0-9]+) bed before playing',
    ).firstMatch(message);
    if (missingBed != null) return copy.fjMissingBed(int.parse(missingBed[1]!));
    final missingNarration = RegExp(
      r'^Choose or record guided narration for (.*), or explicitly select silence or omit it',
    ).firstMatch(message);
    if (missingNarration != null)
      return copy.fjMissingNarrationFor(missingNarration[1]!);
    if (message.startsWith('Increase the duration'))
      return copy.fjPrepDurationFit;
    if (message.startsWith('The sweep after')) return copy.fjReviewInvalid;
    if (message.contains('needs 30 seconds before the join'))
      return copy.fjSweepShortJoin;
    if (message.contains('needs a next hold')) return copy.fjSweepNoAwakeJoin;
    if (message.startsWith('Restore the') ||
        message.startsWith('The selected local') ||
        message.startsWith('An audio source'))
      return copy.fjSourceVerificationFailed;
    return copy.fjReviewInvalid;
  }
}
