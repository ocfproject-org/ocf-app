// SPDX-License-Identifier: Apache-2.0
import '../custom_function_authoring_page.dart';
import '../custom_function_recipe.dart';
import '../custom_function_setup_page.dart';
import '../custom_function_starter.dart';
import '../personal_prompt_labels.dart';
import 'app_localizations.dart';
import 'personal_section_copy.dart';

class CustomFunctionCopy {
  const CustomFunctionCopy(this.copy);
  final AppLocalizations copy;

  String slot(CustomFunctionSlot slot) => switch (slot) {
    CustomFunctionSlot.opener => copy.pfOpener,
    CustomFunctionSlot.body => copy.pfBody,
    CustomFunctionSlot.closer => copy.pfCloser,
  };

  String section(String id) =>
      personalSectionTitle(copy, id) ?? copy.cfOrderedSections;

  String prompt(CustomFunctionRecordingPrompt prompt, {required int number}) =>
      prompt.slot == null
      ? (localizedPersonalPromptLabel(
              copy,
              prompt.identity.resource.split('.').skip(2).join(' '),
            ) ??
            copy.sharedVoicePromptNumber(number))
      : slot(prompt.slot!);

  String authoring(CustomFunctionAuthoringText key) => switch (key) {
    CustomFunctionAuthoringText.pageTitle => copy.cfTitle,
    CustomFunctionAuthoringText.notOfficial => copy.cfCommunity,
    CustomFunctionAuthoringText.name => copy.cfName,
    CustomFunctionAuthoringText.description => copy.cfDescription,
    CustomFunctionAuthoringText.opener => copy.pfOpener,
    CustomFunctionAuthoringText.body => copy.pfBody,
    CustomFunctionAuthoringText.closer => copy.pfCloser,
    CustomFunctionAuthoringText.cues => copy.cfCues,
    CustomFunctionAuthoringText.addCue => copy.cfAddCue,
    CustomFunctionAuthoringText.removeCue => copy.cfRemoveCue,
    CustomFunctionAuthoringText.cueRole => copy.cfCueRole,
    CustomFunctionAuthoringText.displayCue => copy.cfDisplayCue,
    CustomFunctionAuthoringText.spokenCue => copy.cfSpokenCue,
    CustomFunctionAuthoringText.pronunciation => copy.cfPronunciation,
    CustomFunctionAuthoringText.usedIn => copy.cfUsedIn,
    CustomFunctionAuthoringText.review => copy.cfReview,
    CustomFunctionAuthoringText.orderedSections => copy.cfOrderedSections,
    CustomFunctionAuthoringText.edit => copy.cfEdit,
    CustomFunctionAuthoringText.save => copy.cfSave,
    CustomFunctionAuthoringText.share => copy.cfExport,
    CustomFunctionAuthoringText.saved => copy.cfRecipeSaved,
    CustomFunctionAuthoringText.shared => copy.cfRecipeExported,
    CustomFunctionAuthoringText.invalidDraft => copy.cfInvalidDraft,
    CustomFunctionAuthoringText.saveFailed => copy.cfSaveFailed,
    CustomFunctionAuthoringText.shareFailed => copy.cfFileFailed,
    CustomFunctionAuthoringText.shareCancelled => copy.fjCancelled,
  };

  String setup(CustomFunctionSetupText key) => switch (key) {
    CustomFunctionSetupText.pageTitle => copy.cfPrepare,
    CustomFunctionSetupText.notOfficial => copy.cfCommunity,
    CustomFunctionSetupText.saveRecipe => copy.cfSave,
    CustomFunctionSetupText.saveRevision => copy.cfSaveRevision,
    CustomFunctionSetupText.recipeSaved => copy.cfAlreadySaved,
    CustomFunctionSetupText.saveBeforeRecording => copy.cfSaveBeforeRecording,
    CustomFunctionSetupText.ready => copy.pfAcceptedTake,
    CustomFunctionSetupText.missing => copy.pfNeedsTake,
    CustomFunctionSetupText.invalidRecording => copy.cfInvalidTake,
    CustomFunctionSetupText.record => copy.pfOpenRecorder,
    CustomFunctionSetupText.refresh => copy.cfRefresh,
    CustomFunctionSetupText.focus10 => copy.pfFocusBed(10),
    CustomFunctionSetupText.focus11 => copy.pfFocusBed(11),
    CustomFunctionSetupText.ending => copy.pfEnding,
    CustomFunctionSetupText.waking => copy.pfSleepWake,
    CustomFunctionSetupText.wakingWithoutSleep => copy.pfWakeOnly,
    CustomFunctionSetupText.leaveAsleep => copy.pfLeaveAsleep,
    CustomFunctionSetupText.confirmSleepCloser => copy.pfSleepConfirm,
    CustomFunctionSetupText.assemble => copy.pfReview,
    CustomFunctionSetupText.loadingFailed => copy.pfLoadFailed,
    CustomFunctionSetupText.saveFailed => copy.cfSaveFailed,
    CustomFunctionSetupText.recordFailed => copy.sharedVoiceRecordFailed,
    CustomFunctionSetupText.assemblyFailed => copy.pfChooseOptions,
  };
}
