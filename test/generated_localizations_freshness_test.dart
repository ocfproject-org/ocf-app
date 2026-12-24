// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Flutter-generated locale files match the committed canonical inputs', () async {
    // Hosted UI verification has already run Flutter pub get/analyze, which
    // regenerate localization files with the pinned toolchain. Fail on any
    // drift before an installer build can reach its clean-checkout gate.
    final result = await Process.run('git', [
      'diff',
      '--exit-code',
      'HEAD',
      '--',
      'lib/l10n/app_localizations.dart',
      'lib/l10n/app_localizations_en.dart',
      'lib/l10n/app_localizations_es.dart',
      'lib/l10n/app_localizations_pt.dart',
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
  }, skip: Platform.environment['CI'] != 'true');
}
