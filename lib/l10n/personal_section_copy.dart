// SPDX-License-Identifier: Apache-2.0
import 'app_localizations.dart';

/// Labels only newly assembled blocks. Saved and custom titles stay untouched.
String? personalSectionTitle(AppLocalizations copy, String sectionId) =>
    switch (sectionId) {
      'function-opener' => copy.pfBlockOpener,
      'body-comfort' => copy.pfBlockSettleIn,
      'transmutation-box' => copy.pfBlockTransmutationBox,
      'relaxation' => copy.pfBlockRelaxation,
      'focus-ten' => copy.pfBlockFocusTen,
      'resonant-tuning' => copy.pfBlockResonantTuning,
      'guided-practice' => copy.pfBlockGuidedPractice,
      'open' => copy.pfBlockOpenFocusEleven,
      'focus11-body' => copy.pfBlockFunctionPractice,
      'close' => copy.pfBlockReturnToFocusTen,
      'focus10-hold' => copy.pfBlockFocusTenRest,
      'focus20-enter' => copy.pfBlockEnterFocusTwenty,
      'sleep20-body' => copy.pfBlockQuietRepetitions,
      'focus20-close' => copy.pfBlockLeaveFocusTwenty,
      'return' => copy.pfBlockWakingReturn,
      'function-closer' => copy.pfBlockCloser,
      'session-complete' => copy.pfBlockFinish,
      'app.premixed-preparation' => copy.pfBlockPremixedPreparation,
      _ => null,
    };
