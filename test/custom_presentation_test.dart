// SPDX-License-Identifier: Apache-2.0
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/custom_presentation.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'custom cover and details reflect the resolved mix and keep paths private',
    () async {
      final draft = MixDraft();
      draft.repeats[0] = true;
      draft.muted[3] = true;
      final mix = CustomPresentation.fromMix('Focus and reflection', draft, [
        LocalAudio(
          'a' * 64,
          'wav',
          'River',
          MediaRole.ambience,
          40,
          null,
          '/private/file.wav',
        ),
        null,
        null,
      ], 95);
      expect(mix.layers, [
        'Background: River · loops',
        'Noise: pink noise (muted)',
      ]);
      expect(mix.coverSubtitle, '2 audio layers');
      expect(mix.timerLabel, 'Sleep timer: 1:35');
      final image = (await mix.makeCover())!;
      final header = ByteData.sublistView(image);
      expect(header.getUint32(0), 0x89504e47);
      expect(header.getUint32(16), 512);
      expect(header.getUint32(20), 512);
      final other = CustomPresentation.fromMix('Another session', draft, [
        null,
        null,
        null,
      ], 0);
      expect(other.timerLabel, isNull);
      expect(await other.makeCover(), isNot(image));
    },
  );
}
