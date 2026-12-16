// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/l10n/app_localizations_en.dart';
import 'package:ocf_preview/l10n/app_localizations_es.dart';
import 'package:ocf_preview/l10n/app_localizations_pt.dart';
import 'package:ocf_preview/l10n/official_copy_strings.dart';
import 'package:ocf_preview/official_audio_export.dart';

void main() {
  const folder = '/storage/Música & OCF';
  const filename = 'Nutricia - 0.3.0 - en-US - Mike.flac';

  test('copy receipts translate the UI without replacing real filenames', () {
    final item = OfficialAudioExportResult(
      destination: folder,
      filenames: [filename],
    );
    expect(
      officialCopyStatus(AppLocalizationsEn(), item),
      'Copied $filename to $folder.',
    );
    expect(
      officialCopyStatus(AppLocalizationsEs(), item),
      'Se copió $filename en $folder.',
    );
    expect(
      officialCopyStatus(AppLocalizationsPtBr(), item),
      '$filename foi copiado para $folder.',
    );
  });

  test('bulk FLAC receipt names recordings, not MP3', () {
    final result = OfficialAudioExportResult(
      destination: folder,
      filenames: [filename, 'Focus.flac'],
    );
    expect(officialCopyStatus(AppLocalizationsEn(), result),
        'Copied 2 recordings to $folder.');
    expect(officialCopyStatus(AppLocalizationsEs(), result),
        'Se copiaron 2 grabaciones en $folder.');
    expect(officialCopyStatus(AppLocalizationsPtBr(), result),
        '2 gravações foram copiadas para $folder.');
  });

  test('partial copies warn about leftovers without echoing native errors', () {
    const rawIssue = 'Example untranslated native storage error';
    final item = OfficialAudioExportResult(
      destination: folder,
      filenames: [filename, 'Preparation Learning.mp3'],
      issue: rawIssue,
    );
    for (final (strings, prefix, warning) in [
      (AppLocalizationsEn(), '2 copied', 'An incomplete file may remain'),
      (AppLocalizationsEs(), 'Se copiaron 2', 'archivo incompleto'),
      (AppLocalizationsPtBr(), 'Foram copiados 2', 'arquivo incompleto'),
    ]) {
      final status = officialCopyStatus(strings, item);
      expect(status, startsWith(prefix));
      expect(status, contains(warning));
      expect(status, isNot(contains(rawIssue)));
      expect(status, isNot(contains(folder)));
    }
  });
}
