// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/playback_intent.dart';

void main() {
  test(
    'system Stop during delayed Resume does not start the setup again',
    () async {
      var state = PlaybackState.paused;
      final audioFocus = Completer<int?>();
      final pending = commitPlaybackWhenReady(
        ready: audioFocus.future,
        requestedFrom: state,
        isMounted: () => true,
        engineState: () => state,
        start: (_) => fail('Resume must not start another session'),
        resume: () => fail('Stop superseded Resume'),
      );
      state = PlaybackState.stopped;
      audioFocus.complete(null);
      await pending;
    },
  );

  test(
    'a valid Resume resumes, and a valid new Play retains its token',
    () async {
      var resumes = 0;
      final tokens = <int?>[];
      for (final state in [PlaybackState.paused, PlaybackState.stopped]) {
        await commitPlaybackWhenReady(
          ready: Future.value(38),
          requestedFrom: state,
          isMounted: () => true,
          engineState: () => state,
          start: tokens.add,
          resume: () => resumes++,
        );
      }
      expect(resumes, 1);
      expect(tokens, [38]);
    },
  );

  test('completion after disposal never reads the freed engine', () async {
    await commitPlaybackWhenReady(
      ready: Future.value(13),
      requestedFrom: PlaybackState.stopped,
      isMounted: () => false,
      engineState: () => fail('Disposed engine'),
      start: (_) => fail('Disposed player'),
      resume: () => fail('Disposed player'),
    );
  });
}
