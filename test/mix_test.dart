// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/mix.dart';

void main() {
  test(
    'Mix keeps portable audio IDs, gains, repeat gap and timer after reopen',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-mix');
      try {
        final mix = MixDraft()
          ..noise = NoiseColor.brown
          ..offset = 1.25
          ..gap = 9.5
          ..ambienceCrossfade = .2
          ..timer = 300
          ..fade = true
          ..master = .3;
        mix.files[2] = '${'a' * 64}.flac';
        mix.repeats[2] = true;
        mix.muted[3] = true;
        await mix.save(root);
        final saved = (await MixDraft.load(root))!;
        expect(saved.encode(), mix.encode());
        expect(saved.loopMask, 4);
        expect(saved.gain(3), 0);
        expect(saved.gains[3], closeTo(.35, .001));
      } finally {
        await root.delete(recursive: true);
      }
    },
  );

  test('Malformed paths, non-finite values and unsupported mix versions stop import', () {
    final data = MixDraft().encode();
    expect(
      () => MixDraft.decode({...data, 'schemaVersion': 2}),
      throwsFormatException,
    );
    expect(
      () => MixDraft.decode({...data, 'speechGapSeconds': double.nan}),
      throwsFormatException,
    );
    expect(
      () => MixDraft.decode({
        ...data,
        'sources': [null, '../personal.wav', null],
      }),
      throwsFormatException,
    );
  });
}
