// SPDX-License-Identifier: Apache-2.0
import '../library_action_issue.dart';
import '../media.dart';
import 'app_localizations.dart';

String libraryRoleName(AppLocalizations copy, MediaRole role) => switch (role) {
  MediaRole.ambience => copy.libraryRoleAmbience,
  MediaRole.narration => copy.libraryRoleNarration,
  MediaRole.affirmation => copy.libraryRoleAffirmation,
  MediaRole.signalBed => copy.libraryRoleSignalBed,
  MediaRole.completeRecording => copy.libraryRoleComplete,
};

String libraryActionMessage(AppLocalizations copy, FormatException error) {
  if (error is! LibraryActionException) return error.message;
  return switch (error.issue) {
    LibraryActionIssue.nameLimit => copy.libraryNameLimit,
    LibraryActionIssue.protectedRename => copy.libraryImportedRenameGuard,
    LibraryActionIssue.recordingUnavailable => copy.libraryRecordingUnavailable,
    LibraryActionIssue.metadataMismatch =>
      copy.libraryRecordingMetadataMismatch,
    LibraryActionIssue.chooseFormat => copy.libraryChooseAudioFormat,
    LibraryActionIssue.unsupportedEncoding => copy.libraryUnsupportedEncoding,
    LibraryActionIssue.insufficientAudioStorage => copy.audioImportStorage,
    LibraryActionIssue.audioRoleMismatch => copy.audioImportRoleMismatch,
    LibraryActionIssue.localCopyChanged => copy.libraryLocalCopyChanged,
    LibraryActionIssue.androidPickerRetry => copy.libraryAndroidPickerRetry,
    LibraryActionIssue.televisionPickerUnavailable =>
      copy.libraryTelevisionPickerUnavailable,
    LibraryActionIssue.protectedAudio => copy.libraryProtectedAudioGuard,
    LibraryActionIssue.reopenBeforeDelete => copy.libraryReopenBeforeDelete,
    LibraryActionIssue.referenceVerification =>
      copy.libraryVerifyReferencesFailed,
  };
}
