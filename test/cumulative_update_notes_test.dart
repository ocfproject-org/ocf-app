// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/direct_update_notes.dart';

const history = '''
# OCF app changelog
## Unreleased
- Future
## 0.1.0-alpha.339
- Future
## 0.1.0-alpha.338
Test release.
Installation and updates
- Maintenance release. No user-facing app changes.
## 0.1.0-alpha.337
- Fix playback
## 0.1.0-alpha.336
- Fix playback
## 0.1.0-alpha.335
- Already installed
''';
String bodyFor(String data) {
  final source = 'a' * 40;
  final previous = 'b' * 40;
  final public =
      '# OCF App 0.1.0-alpha.338\n\nTest release.\n\n## Installation and updates\n- Maintenance release. No user-facing app changes.\n\nSource: $source\nPrevious release source: $previous\n';
  final publicSha = sha256.convert(utf8.encode(public));
  final bytes = utf8.encode(data);
  final digest = sha256.convert(bytes);
  return '$public\n## Desktop downloads\n\n<!-- ocf-release-plan:v1 v0.1.0-alpha.338 $source $previous $publicSha $digest -->\n<!-- ocf-bundled-changelog:v1 ${base64.encode(zlib.encode(bytes))} -->';
}

void main() {
  test(
    'actual published .338 includes its skipped .310, .316 and .318 chapters',
    () {
      final raw = File('test/fixtures/release-body-alpha338.txt')
          .readAsStringSync();
      final verified = verifiedPublishedReleaseHistory('v0.1.0-alpha.338', raw);
      expect(verified, isNotNull);
      final selected = updateHistory(
        'v0.1.0-alpha.338',
        '0.1.0-alpha.303',
        verified,
      );
      expect(selected.complete, isTrue);
      expect(
        selected.changes.map((entry) => entry.version),
        containsAll(['0.1.0-alpha.310', '0.1.0-alpha.316', '0.1.0-alpha.318']),
      );
    },
  );
  test('verified history selects only skipped changes and preserves repeat chapters', () {
    final verified = verifiedPublishedReleaseHistory(
      'v0.1.0-alpha.338',
      bodyFor(history),
    );
    expect(verified, history);
    final selected = updateHistory(
      'v0.1.0-alpha.338',
      '0.1.0-alpha.335',
      verified,
    );
    expect(selected.complete, isTrue);
    expect(selected.changes.map((c) => c.version), ['0.1.0-alpha.336']);
    expect(selected.other.map((c) => c.version), [
      '0.1.0-alpha.338',
      '0.1.0-alpha.337',
    ]);
  });
  test(
    'missing baseline and invalid snapshot never claim complete history',
    () {
      expect(
        updateHistory('v0.1.0-alpha.338', '0.1.0-alpha.334', history).complete,
        isFalse,
      );
      expect(
        verifiedPublishedReleaseHistory('v0.1.0-alpha.339', bodyFor(history)),
        isNull,
      );
      expect(
        verifiedPublishedReleaseHistory(
          'v0.1.0-alpha.338',
          bodyFor(history).replaceFirst('No user-facing', 'No real'),
        ),
        isNull,
      );
      expect(
        verifiedPublishedReleaseHistory(
          'v0.1.0-alpha.338',
          bodyFor(history + ('x' * 1048576)),
        ),
        isNull,
      );
    },
  );
}
