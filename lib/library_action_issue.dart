// SPDX-License-Identifier: Apache-2.0
enum LibraryActionIssue {
  nameLimit,
  protectedRename,
  recordingUnavailable,
  metadataMismatch,
  chooseFormat,
  unsupportedEncoding,
  insufficientAudioStorage,
  audioRoleMismatch,
  localCopyChanged,
  androidPickerRetry,
  televisionPickerUnavailable,
  protectedAudio,
  reopenBeforeDelete,
  referenceVerification,
}

/// An app-owned condition; preserve the original FormatException diagnostic.
class LibraryActionException extends FormatException {
  const LibraryActionException(this.issue, String message) : super(message);
  final LibraryActionIssue issue;
}
