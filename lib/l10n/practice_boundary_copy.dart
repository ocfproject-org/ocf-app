// SPDX-License-Identifier: Apache-2.0
import '../library_action_issue.dart';
import 'app_localizations.dart';
import 'library_copy.dart';

bool _hasPracticeTranslation(AppLocalizations copy) =>
    const {'es', 'pt_BR', 'pt-BR', 'fr', 'zh_Hans', 'zh-Hans'}.contains(copy.localeName);

/// Translate only the built-in category IDs. User labels and English sources
/// remain exactly as supplied; persistence and filtering still use the IDs.
String practiceCategoryLabel(
  AppLocalizations copy,
  String id,
  String fallback,
) {
  if (!_hasPracticeTranslation(copy)) return fallback;
  return switch (id) {
    'letting-go' => copy.practiceCategoryLettingGo,
    'self-kindness' => copy.practiceCategorySelfKindness,
    'confidence' => copy.practiceCategoryConfidence,
    'calm' => copy.practiceCategoryCalm,
    'purpose' => copy.practiceCategoryPurpose,
    'gratitude' => copy.practiceCategoryGratitude,
    'connection' => copy.practiceCategoryConnection,
    'creativity' => copy.practiceCategoryCreativity,
    'follow-through' => copy.practiceCategoryFollowThrough,
    'learning' => copy.practiceCategoryLearning,
    'work' => copy.practiceCategoryWork,
    'perspective' => copy.practiceCategoryPerspective,
    _ => fallback,
  };
}

String? _practiceBoundaryError(AppLocalizations copy, FormatException error) {
  return switch (error.message) {
    'Saved website data is unreadable; nothing changed.' =>
      copy.prSavedDataUnreadable,
    'The saved website library has reached its size limit.' =>
      copy.prSavedLibraryLimit,
    _ => null,
  };
}

String affirmationEditorError(AppLocalizations copy, FormatException error) {
  if (!_hasPracticeTranslation(copy)) return error.message;
  return switch (error.message) {
    'Enter an affirmation from 1 to 500 characters and a valid category.' =>
      copy.prInvalidDraft,
    'The personal affirmation library is full.' => copy.prLibraryFull,
    'This affirmation no longer exists.' => copy.prNoLongerExists,
    _ => _practiceBoundaryError(copy, error) ?? copy.prSaveFailed,
  };
}

String morningRoutineError(AppLocalizations copy, FormatException error) {
  if (!_hasPracticeTranslation(copy)) return error.message;
  return switch (error.message) {
    'Your routine changed elsewhere. Reopen the editor before saving.' =>
      copy.mrRoutineChanged,
    'Your morning affirmations changed elsewhere. Reopen the editor before saving.' =>
      copy.mrAffirmationsChanged,
    _ => _practiceBoundaryError(copy, error) ?? copy.mrSaveError,
  };
}

String affirmationTrackError(AppLocalizations copy, FormatException error) {
  if (!_hasPracticeTranslation(copy)) return error.message;
  if (error is LibraryActionException) return libraryActionMessage(copy, error);
  final message = error.message;
  if (message == copy.atChooseVoiceAndBed ||
      message == copy.affirmationRecorderEmptyMorning) {
    return message;
  }
  return switch (message) {
    'Choose an affirmation recording.' => copy.atChooseAffirmationRecording,
    'Choose a sound bed or ambience recording.' => copy.atChooseSoundBed,
    'Use a name between 1 and 120 characters.' => copy.pfInvalidName,
    'Set audio levels between zero and 100%.' => copy.pfInvalidLevels,
    'Restore the missing audio before saving this session.' =>
      copy.atRestoreMissingAudio,
    'An identical saved session already exists. No sessions or shortcuts were changed.' =>
      copy.atIdenticalSession,
    'This session recipe is too large.' => copy.atRecipeTooLarge,
    'Saved session storage is unavailable.' => copy.atSessionStorageUnavailable,
    'Add a block before saving this session.' => copy.atAddBlockBeforeSave,
    'Track saved, but it could not be pinned. You can add it from My Morning.' =>
      copy.atSavedNotPinned,
    _ => _practiceBoundaryError(copy, error) ?? copy.atFailed,
  };
}
