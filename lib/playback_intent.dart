// SPDX-License-Identifier: Apache-2.0
import 'engine.dart';

/// Recheck the authoritative state after platform audio focus is granted.
/// A stale Resume must never become a new playback start.
Future<void> commitPlaybackWhenReady({
  required Future<int?> ready,
  required PlaybackState requestedFrom,
  required bool Function() isMounted,
  required PlaybackState Function() engineState,
  required void Function(int? token) start,
  required void Function() resume,
}) async {
  final token = await ready;
  if (!isMounted() || engineState() != requestedFrom) return;
  switch (requestedFrom) {
    case PlaybackState.paused:
      resume();
    case PlaybackState.stopped:
    case PlaybackState.expired:
    case PlaybackState.failed:
      start(token);
    case PlaybackState.playing:
      return;
  }
}
