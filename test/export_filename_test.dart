// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/export_filename.dart';

void main() {
  test('session filenames preserve the title on both export types', () {
    expect(
      sessionExportFilename('Focus 11 • Evening', zip: false),
      'Focus 11 • Evening.json',
    );
    expect(sessionExportFilename('  Focus 10  ', zip: true), 'Focus 10.zip');
  });
  test('titles cannot become paths, device names, or overlong filenames', () {
    expect(
      sessionExportFilename('../F10: focus? / bed', zip: true),
      '_F10_ focus_ _ bed.zip',
    );
    expect(sessionExportFilename('NUL.txt', zip: false), 'OCF NUL.txt.json');
    expect(sessionExportFilename('.....', zip: true), 'OCF session.zip');
    expect(
      utf8.encode(sessionExportFilename('🌀' * 120, zip: true)).length,
      lessThanOrEqualTo(184),
    );
  });
}
