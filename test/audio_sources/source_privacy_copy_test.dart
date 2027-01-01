// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/audio_sources/source_privacy_copy.dart';
void main() {
  test('each supported Sources locale warns of direct provider metadata', () {
    final copies=['en','es','pt','fr','zh'].map(sourcePrivacyNotice).toList();
    expect(copies.toSet().length,5);
    for(final copy in copies) {
      expect(copy,contains('MEGA'));
      expect(copy,contains('mega.io/privacy'));
    }
    expect(sourcePrivacyNotice('en'),contains('may retain'));
    expect(sourcePrivacyNotice('xx'),sourcePrivacyNotice('en'));
  });
}
