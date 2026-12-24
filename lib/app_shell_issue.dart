// SPDX-License-Identifier: Apache-2.0

enum AppShellIssueKind {
  nativeAudioUnavailable,
  welcomeChoiceNotSaved,
  personalLearnedWriteFailed,
  officialLearnedWriteFailed,
  storageInUse,
  storageOpenFailed,
  dataLocationUnreadable,
  dataFolderUnavailable,
  dataFolderCopied,
  dataFolderSwitchFailed,
  workingMixTimingInvalid,
  workingMixSaveFailed,
}

/// Stable UI identifier and optional literal system path. The English message
/// remains available to existing desktop callers and technical reporting.
class AppShellIssue {
  const AppShellIssue(this.kind, {this.path, this.originalEnglish});
  final AppShellIssueKind kind;
  final String? path;
  final String? originalEnglish;

  String get english =>
      originalEnglish ??
      switch (kind) {
        AppShellIssueKind.nativeAudioUnavailable =>
          'Native audio is unavailable on this build.',
        AppShellIssueKind.welcomeChoiceNotSaved =>
          'Could not save your choice. Try again.',
        AppShellIssueKind.personalLearnedWriteFailed =>
          'Could not save learned progress for this function.',
        AppShellIssueKind.officialLearnedWriteFailed =>
          'Could not mark the completed recording learned locally.',
        AppShellIssueKind.storageInUse =>
          'OCF storage is already open in another window. Use that window or close it first.',
        AppShellIssueKind.storageOpenFailed =>
          'Local audio storage could not be opened.',
        AppShellIssueKind.dataLocationUnreadable =>
          'The app data location record is unreadable.',
        AppShellIssueKind.dataFolderUnavailable =>
          'App data folder unavailable: $path. Reconnect its drive and restart OCF.',
        AppShellIssueKind.dataFolderCopied =>
          'App data copied. Your previous folder was kept at $path.',
        AppShellIssueKind.dataFolderSwitchFailed =>
          'Could not switch app data folders. OCF is still using $path. Check the destination and restart, or cancel the change.',
        AppShellIssueKind.workingMixTimingInvalid =>
          'Check the spoken clip timing before saving.',
        AppShellIssueKind.workingMixSaveFailed => 'Could not save the mix.',
      };
}

class AppShellFormatException extends FormatException {
  AppShellFormatException(this.issue) : super(issue.english);
  final AppShellIssue issue;
}

/// The exact operation is unchanged; this boundary records only the user-facing
/// failure category. Unexpected store errors still never escape the transport.
Future<AppShellIssue?> writeAppShellLearning(
  Future<void> Function() storeWrite,
  AppShellIssueKind kind,
) async {
  assert(
    kind == AppShellIssueKind.personalLearnedWriteFailed ||
        kind == AppShellIssueKind.officialLearnedWriteFailed,
  );
  try {
    await storeWrite();
    return null;
  } catch (_) {
    return AppShellIssue(kind);
  }
}
