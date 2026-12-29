// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'paths_model.dart';

/// Source-reviewed cue record for an exact authorized audio encoding. No
/// inference from titles, sibling encodings, preview weights or duration.
class PathsRecordingCue {
  const PathsRecordingCue(this.slot, this.startMs, this.endMs);
  final String slot;
  final int startMs, endMs;
}

class VerifiedPathsRecordingTrack {
  VerifiedPathsRecordingTrack._(
    this.assetId,
    this.assetSha,
    this.publicationSha,
    this.cueReceiptSha,
    this.durationMs,
    this.cues,
  );
  final String assetId, assetSha, publicationSha, cueReceiptSha;
  final int durationMs;
  final List<PathsRecordingCue> cues;
  static final _digest = RegExp(r'^[a-f0-9]{64}$');
  factory VerifiedPathsRecordingTrack.decodeReviewed(String raw) {
    if (utf8.encode(raw).length > pathsMaxBytes)
      throw const FormatException('Cue receipt too large');
    final x = jsonDecode(raw);
    if (x is! Map<String, dynamic> ||
        x.length != 7 ||
        x.keys.toSet().difference({
          'schema',
          'assetId',
          'assetSha',
          'publicationManifestSha',
          'sourceCueReceiptSha',
          'durationMs',
          'cues',
        }).isNotEmpty ||
        x['schema'] != 1)
      throw const FormatException('Invalid Paths cue receipt');
    final id = x['assetId'],
        hash = x['assetSha'],
        pub = x['publicationManifestSha'],
        receipt = x['sourceCueReceiptSha'],
        duration = x['durationMs'],
        rows = x['cues'];
    if (id is! String ||
        !id.startsWith('asset-') ||
        !_digest.hasMatch(id.substring(6)) ||
        hash is! String ||
        !_digest.hasMatch(hash) ||
        pub is! String ||
        !_digest.hasMatch(pub) ||
        receipt is! String ||
        !_digest.hasMatch(receipt) ||
        duration is! int ||
        duration <= 0 ||
        duration > 86400000 ||
        rows is! List ||
        rows.isEmpty ||
        rows.length > 512)
      throw const FormatException('Invalid Paths cue identity');
    final out = <PathsRecordingCue>[];
    var previous = 0;
    for (final row in rows) {
      if (row is! Map<String, dynamic> ||
          row.length != 3 ||
          row.keys.toSet().difference({'slot', 'startMs', 'endMs'}).isNotEmpty)
        throw const FormatException('Invalid Paths cue');
      final slot = row['slot'], start = row['startMs'], end = row['endMs'];
      if (slot is! String ||
          slot == 'free' ||
          !pathsSlots.contains(slot) ||
          start is! int ||
          end is! int ||
          start < previous ||
          end <= start ||
          end > duration)
        throw const FormatException('Invalid Paths cue bounds');
      out.add(PathsRecordingCue(slot, start, end));
      previous = end;
    }
    return VerifiedPathsRecordingTrack._(
      id,
      hash,
      pub,
      receipt,
      duration,
      List.unmodifiable(out),
    );
  }
  bool matches({
    required String exactAssetId,
    required String exactAssetSha,
    required String manifestSha,
    required int exactDurationMs,
  }) =>
      assetId == exactAssetId &&
      assetSha == exactAssetSha &&
      publicationSha == manifestSha &&
      durationMs == exactDurationMs;

  /// Native session time is emitted unchanged, including manual seeks. Gaps
  /// produce no linked frame. Actual playback is never affected.
  ({String slot, double absoluteSeconds, bool running})? frame(
    int positionMs, {
    required bool playing,
  }) {
    if (positionMs < 0 || positionMs >= durationMs) return null;
    for (final cue in cues) {
      if (positionMs < cue.startMs) return null;
      if (positionMs < cue.endMs)
        return (
          slot: cue.slot,
          absoluteSeconds: positionMs / 1000,
          running: playing,
        );
    }
    return null;
  }
}

/// No actual recording timing receipt has been supplied for Paths. Keep this
/// held until exact audio bytes, publication identity and reviewed cue receipt
/// can be bound together. Preview map weights are not admitted here.
const reviewedPathsRecordingTracks = <String>[];
