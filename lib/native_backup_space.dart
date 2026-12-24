// SPDX-License-Identifier: Apache-2.0

/// A storage shortfall is not a corrupt backup. Keep the verified review
/// available for retry, and let the current UI locale describe the remedy.
enum NativeBackupSpaceIssue {
  intake,
  selectedLimit,
  intakeUnavailable,
  selectedUnavailable,
  reviewUnavailable,
  restore,
}

final class NativeBackupSpaceException extends FormatException {
  const NativeBackupSpaceException.intake()
    : issue = NativeBackupSpaceIssue.intake,
      extraMiB = null,
      super('Not enough free space to prepare this backup. Free up space and try again.');

  const NativeBackupSpaceException.selectedLimit()
    : issue = NativeBackupSpaceIssue.selectedLimit,
      extraMiB = null,
      super('The selected backup files exceed the staging limit.');

  const NativeBackupSpaceException.intakeUnavailable()
    : issue = NativeBackupSpaceIssue.intakeUnavailable,
      extraMiB = null,
      super('Could not check space to prepare this backup.');

  const NativeBackupSpaceException.selectedUnavailable()
    : issue = NativeBackupSpaceIssue.selectedUnavailable,
      extraMiB = null,
      super('Could not check space to prepare the selected backup items.');

  const NativeBackupSpaceException.reviewUnavailable()
    : issue = NativeBackupSpaceIssue.reviewUnavailable,
      extraMiB = null,
      super('Could not check space to restore this backup. Try this review again.');

  NativeBackupSpaceException.restore(int additionalMiB)
    : issue = NativeBackupSpaceIssue.restore,
      extraMiB = additionalMiB,
      super(
        'Not enough free space to restore. Free at least $additionalMiB MiB, '
        'then retry this review. You do not need to open the backup again.',
      );

  final NativeBackupSpaceIssue issue;
  final int? extraMiB;
}
