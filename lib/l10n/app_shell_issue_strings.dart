// SPDX-License-Identifier: Apache-2.0
import '../app_shell_issue.dart';
import 'app_localizations.dart';

/// Resolve stable feedback at display time so switching locales also updates
/// an existing notice. Caller-owned strings retain their existing behavior.
String? appShellFeedback(AppLocalizations copy, Object? feedback) {
  if (feedback == null || feedback is String) return feedback as String?;
  final issue = feedback as AppShellIssue;
  // Unclassified format failures preserve the previous English message.
  if (copy.localeName == 'en' && issue.originalEnglish != null) {
    return issue.originalEnglish;
  }
  final path = issue.path ?? 'null';
  return switch (issue.kind) {
    AppShellIssueKind.nativeAudioUnavailable =>
      copy.shellNativeAudioUnavailable,
    AppShellIssueKind.welcomeChoiceNotSaved =>
      copy.shellWelcomeChoiceNotSaved,
    AppShellIssueKind.personalLearnedWriteFailed =>
      copy.shellPersonalLearnedWriteFailed,
    AppShellIssueKind.officialLearnedWriteFailed =>
      copy.shellOfficialLearnedWriteFailed,
    AppShellIssueKind.storageInUse =>
      copy.shellStorageInUse,
    AppShellIssueKind.storageOpenFailed =>
      copy.shellStorageOpenFailed,
    AppShellIssueKind.dataLocationUnreadable =>
      copy.shellDataLocationUnreadable,
    AppShellIssueKind.dataFolderUnavailable =>
      copy.shellDataFolderUnavailable(path),
    AppShellIssueKind.dataFolderCopied =>
      copy.shellDataFolderCopied(path),
    AppShellIssueKind.dataFolderSwitchFailed =>
      copy.shellDataFolderSwitchFailed(path),
    AppShellIssueKind.workingMixTimingInvalid => copy.workingMixTimingInvalid,
    AppShellIssueKind.workingMixSaveFailed => copy.workingMixSaveFailed,
  };
}
