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
}
