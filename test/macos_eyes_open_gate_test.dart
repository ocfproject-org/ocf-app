// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/labs_projectm_session.dart';

void main() {
  test(
    'macOS Eyes Open is explicitly gated on an active OCF audio session',
    () {
      bool visible({
        bool mac = true,
        bool flag = true,
        bool audio = true,
        bool playback = true,
      }) => canShowEyesOpen(
        isAndroid: false,
        isMacOS: mac,
        hasAudioEngine: audio,
        hasPlayback: playback,
        enabled: true,
        macOSEnabled: flag,
      );
      expect(visible(), isTrue);
      expect(visible(mac: false), isFalse);
      expect(visible(flag: false), isFalse);
      expect(visible(audio: false), isFalse);
      expect(visible(playback: false), isFalse);
      expect(
        canShowEyesOpen(
          isAndroid: true,
          hasAudioEngine: true,
          hasPlayback: true,
          enabled: false,
          macOSEnabled: true,
        ),
        isFalse,
      );
    },
  );

  test('Linux and Android opt-in remain independent of the macOS gate', () {
    for (final platform in ['android', 'linux']) {
      final isAndroid = platform == 'android';
      for (final hasAudio in [false, true]) {
        for (final playing in [false, true]) {
          expect(
            canShowEyesOpen(
              isAndroid: isAndroid,
              hasLinuxBackend: !isAndroid,
              hasAudioEngine: hasAudio,
              hasPlayback: playing,
              enabled: isAndroid,
              macOSEnabled: false,
            ),
            hasAudio && playing,
          );
        }
      }
    }
  });
}
