// SPDX-License-Identifier: Apache-2.0
import '../official_audio_export.dart';
import 'app_localizations.dart';

/// Transport/native issue text is not an app string or safe troubleshooting
/// detail to echo. Preserve counts and filesystem names as user data.
String officialCopyStatus(
  AppLocalizations strings,
  OfficialAudioExportResult result,
) {
  if (result.issue != null || result.filenames.isEmpty) {
    return strings.officialStatusCopyPartial(result.filenames.length);
  }
  if (result.filenames.length == 1) {
    return strings.officialStatusCopyOne(
      result.filenames.single,
      result.destination,
    );
  }
  return strings.officialStatusCopyMany(
    result.filenames.length,
    result.destination,
  );
}
