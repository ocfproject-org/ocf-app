// SPDX-License-Identifier: Apache-2.0
enum StorageActionIssue {
  stopPlaybackTransfer,
  stopPlaybackBeforeClear,
  playbackStarted,
  chooseOutsideCurrent,
  cancelPendingTarget,
  targetUnavailable,
}

/// A user-facing storage condition with the original diagnostic text intact.
class StorageActionException extends FormatException {
  const StorageActionException(this.issue, String message) : super(message);
  final StorageActionIssue issue;
}
