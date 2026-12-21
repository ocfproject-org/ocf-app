// SPDX-License-Identifier: Apache-2.0
import '../library_action_issue.dart';
import 'app_localizations.dart';
import 'library_copy.dart';

/// Translate known UI errors without changing their domain, diagnostic or
/// serialization identities. Non-English UI uses a safe contextual fallback.
String sessionUiError(AppLocalizations copy, String? message, String fallback) {
  if (copy.localeName == 'en') return message ?? fallback;
  return switch (message) {
    'Enter a session name.' => copy.sessionUiNeedName,
    'The system picker returned an unexpected file.' =>
      copy.sessionUiPickerFile,
    'Restore every source before exporting the current session.' =>
      copy.sessionUiRestoreSources,
    'Could not create the cover for this ZIP.' => copy.sessionUiZipCoverFailed,
    'Add a block to Play order before exporting audio.' =>
      copy.sessionUiAudioNeedBlock,
    'Could not prepare the session cover.' => copy.sessionUiCoverPrepareFailed,
    'A file already has that name. Choose a new name.' =>
      copy.sessionUiNameExists,
    'Choose a session JSON or ZIP.' => copy.sessionUiChoosePack,
    'Restore the missing audio to play this session.' =>
      copy.sessionUiMissingToPlay,
    'This saved session is missing.' => copy.sessionUiSavedMissing,
    'The player is not ready. Try again in a moment.' =>
      copy.sessionUiPlayerNotReady,
    'Add a source before saving this mix.' => copy.sessionUiNeedMixSource,
    'This session has protected imported files.' =>
      copy.sessionUiProtectedImport,
    'This session contains files that could not be safely removed.' =>
      copy.sessionUiUnsafeRemoval,
    'Saved session storage is unavailable.' => copy.sessionUiStorageUnavailable,
    'Saved session recipe is unavailable.' => copy.sessionUiRecipeUnavailable,
    'Unsupported OCF session recipe.' => copy.sessionUiUnsupportedRecipe,
    'Invalid OCF session recipe.' => copy.sessionUiInvalidRecipe,
    'Invalid or unsupported OCF session ZIP.' => copy.sessionUiInvalidZip,
    'Choose an image smaller than 8 MB.' => copy.sessionUiArtworkSize,
    'Choose a PNG or JPEG image under 8 MB.' => copy.sessionUiArtworkType,
    'An identical saved mix already exists. Change the name or mix settings.' =>
      copy.sessionUiSavedMixDuplicate,
    'Restore the missing audio before saving this session.' =>
      copy.timelineErrorNamedAudio,
    'Restore the saved cover artwork before editing this session.' =>
      copy.timelineErrorNamedCover,
    'This session recipe is too large.' => copy.timelineErrorNamedSize,
    'Saved session does not match its ID.' => copy.timelineErrorNamedIdentity,
    _ => fallback,
  };
}

/// Safe display adapters for the Library paths adjacent to the session editor.
String excerptOpenMessage(AppLocalizations copy, FormatException error) {
  if (error is LibraryActionException || copy.localeName == 'en') {
    return libraryActionMessage(copy, error);
  }
  return switch (error.message) {
    'This audio uses an unsupported encoding.' =>
      copy.libraryUnsupportedEncoding,
    _ => copy.libraryReadAudioFailed,
  };
}

String excerptPickerMessage(AppLocalizations copy, String? message) =>
    copy.localeName == 'en'
    ? message ?? copy.libraryOpenAudioFailed
    : copy.libraryOpenAudioFailed;

String bedSwapMessage(
  AppLocalizations copy,
  String message, {
  Iterable<String> titles = const [],
}) {
  if (copy.localeName == 'en' ||
      message == copy.workingTimelineChanged ||
      message == copy.savedBedSwapStopPlayback ||
      message == copy.libraryReferencedSessionStale) {
    return message;
  }
  if (message == 'The selected bed or saved session changed.') {
    return copy.sessionUiBedChanged;
  }
  for (final title in titles) {
    if (message == 'Restore the missing bed for “$title”.') {
      return copy.segMissingBed(title);
    }
    if (message == 'Restore the missing voice clip for “$title”.') {
      return copy.segMissingVoice(title);
    }
    if (message == 'The bed start or range is unavailable in “$title”.') {
      return copy.segBadBedRange(title);
    }
  }
  return sessionUiError(copy, message, copy.savedBedSwapFailed);
}
