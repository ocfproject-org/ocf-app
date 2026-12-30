// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'official.dart';
import 'reviewed_preparation_cues.dart';

/// Distinguish heart-centered sphere from crown/outside-body REBAL.
enum RecordingVisualScene { conversionBox, energyBall, rebal, energyBar, livingBodyMap, chakras, settle, relaxation, resonantTuning, focusTen }

/// An exact, independently authored/verified phase of one recording.
/// Gaps are deliberately unsupported (no visual is inferred or extrapolated).
class RecordingVisualCue {
  const RecordingVisualCue(this.scene, this.phase, this.startMs, this.endMs);
  final RecordingVisualScene scene;
  final String phase;
  final int startMs, endMs;

  double progressAt(int positionMs) =>
      ((positionMs - startMs) / (endMs - startMs)).clamp(0, 1).toDouble();
}

class VerifiedRecordingVisualCues {
  VerifiedRecordingVisualCues._({
    required this.assetId,
    required this.assetSha,
    required this.publicationManifestSha,
    required this.sourceCueReceiptSha,
    required this.durationMs,
    required this.cues,
  });

  final String assetId, assetSha, publicationManifestSha, sourceCueReceiptSha;
  final int durationMs;
  final List<RecordingVisualCue> cues;
  static final _digest = RegExp(r'^[a-f0-9]{64}$');
  static final _phase = RegExp(r'^[a-z0-9-]{1,48}$');

  /// Only a bounded exact source-controlled record is accepted. A receipt
  /// digest identifies the reviewed cue source; callers must admit that
  /// receipt before adding a bundled record. Never accept user/web guesses.
  factory VerifiedRecordingVisualCues.decodeReviewed(String raw) {
    if (raw.length > 64 * 1024) throw const FormatException('Cue manifest limit');
    final v = jsonDecode(raw);
    if (v is! Map<String, dynamic> || v.keys.toSet().difference({
      'schema', 'assetId', 'assetSha', 'publicationManifestSha',
      'sourceCueReceiptSha', 'durationMs', 'cues',
    }).isNotEmpty || v.length != 7 || v['schema'] != 1) {
      throw const FormatException('Cue manifest shape');
    }
    final id = v['assetId'], hash = v['assetSha'], publication = v['publicationManifestSha'],
        source = v['sourceCueReceiptSha'], duration = v['durationMs'], rows = v['cues'];
    if (id is! String || !id.startsWith('asset-') || !_digest.hasMatch(id.substring(6)) ||
        hash is! String || !_digest.hasMatch(hash) || publication is! String ||
        !_digest.hasMatch(publication) || source is! String || !_digest.hasMatch(source) ||
        duration is! int || duration <= 0 || duration > 24 * 60 * 60 * 1000 ||
        rows is! List || rows.isEmpty || rows.length > 512) {
      throw const FormatException('Cue manifest identity');
    }
    final cues = <RecordingVisualCue>[];
    var prior = 0;
    for (final row in rows) {
      if (row is! Map<String, dynamic> || row.length != 4 ||
          row.keys.toSet().difference({'scene', 'phase', 'startMs', 'endMs'}).isNotEmpty) {
        throw const FormatException('Visual phase shape');
      }
      final scene = row['scene'], phase = row['phase'], start = row['startMs'], end = row['endMs'];
      if (scene is! String || phase is! String || !_phase.hasMatch(phase) ||
          start is! int || end is! int || start < prior || end <= start || end > duration) {
        throw const FormatException('Visual phase bounds');
      }
      final type = RecordingVisualScene.values.where((s) => s.name == scene).firstOrNull;
      if (type == null) throw const FormatException('Unknown visual scene');
      cues.add(RecordingVisualCue(type, phase, start, end));
      prior = end;
    }
    return VerifiedRecordingVisualCues._(assetId: id, assetSha: hash,
      publicationManifestSha: publication, sourceCueReceiptSha: source,
      durationMs: duration, cues: List.unmodifiable(cues));
  }

  /// The *selected encoding's* verified bytes and manifest must match. A
  /// logical title/voice/duration or MP3/FLAC sibling is not interchangeable.
  bool matches({required String exactAssetId, required String exactAssetSha,
      required String manifestSha, required int exactDurationMs}) =>
      assetId == exactAssetId && assetSha == exactAssetSha &&
      publicationManifestSha == manifestSha && durationMs == exactDurationMs;

  /// Playback can seek forward or backward; position is always native
  /// recording time, never a standalone visual-cycle counter.
  RecordingVisualCue? at(int positionMs) {
    if (positionMs < 0 || positionMs >= durationMs) return null;
    for (final cue in cues) {
      if (positionMs < cue.startMs) return null;
      if (positionMs < cue.endMs) return cue;
    }
    return null;
  }
}

/// Reviewed measured source captions: docs/visual-recording-energy-ball-receipt.json.
/// No title matching or arbitrary local recording inference.
const List<String> reviewedRecordingVisualCueRecords = [
  r'''{"schema":1,"assetId":"asset-dcc4f79302ede3577fe4701bfa97306dc80b9f4338e0f2c2e4da28b3cfd93975","assetSha":"40b31fb003354e375e7bdd5732d4ccfc14711f2c293a4722861c9840255ed655","publicationManifestSha":"d8570d6083d7253a47da93f3cc6a819c19c8e1af7a21d9f4024bb8286793bab0","sourceCueReceiptSha":"3b16548431a43817258a0664471592f53fb30ac401dd3994e8f78fd3cb49109c","durationMs":2198537,"cues":[{"scene":"conversionBox","phase":"open","startMs":49480,"endMs":75520},{"scene":"conversionBox","phase":"place","startMs":75520,"endMs":119880},{"scene":"conversionBox","phase":"close","startMs":119880,"endMs":146080},{"scene":"energyBall","phase":"heart","startMs":678519,"endMs":705969},{"scene":"energyBall","phase":"expand","startMs":705969,"endMs":722069},{"scene":"energyBall","phase":"surround","startMs":722069,"endMs":739019},{"scene":"energyBall","phase":"breath-expand","startMs":739019,"endMs":757309},{"scene":"energyBall","phase":"circulate","startMs":757309,"endMs":970819},{"scene":"energyBall","phase":"optional-withdraw","startMs":970819,"endMs":987019},{"scene":"energyBall","phase":"optional-expand","startMs":1006659,"endMs":1012419},{"scene":"energyBall","phase":"circulate","startMs":1016179,"endMs":1230998},{"scene":"energyBall","phase":"optional-expand","startMs":1435058,"endMs":1441458},{"scene":"energyBall","phase":"optional-withdraw","startMs":1467058,"endMs":1478818},{"scene":"energyBall","phase":"optional-expand","startMs":1507338,"endMs":1513738},{"scene":"energyBall","phase":"optional-withdraw","startMs":1539338,"endMs":1551098},{"scene":"energyBall","phase":"optional-expand","startMs":1864877,"endMs":1871277},{"scene":"energyBall","phase":"optional-withdraw","startMs":1896877,"endMs":1908637},{"scene":"energyBall","phase":"optional-expand","startMs":1982157,"endMs":1988557},{"scene":"energyBall","phase":"optional-withdraw","startMs":2014157,"endMs":2025917}]}''',
  r'''{"schema":1,"assetId":"asset-615be1781932ec6b097e383660a8c465a2a02ff86719397728c767f2ef8b6375","assetSha":"b8c0429502dd5e7f6f8e0f92cbdaad9efd6b2738cec0b8cdb47949ac902c12d3","publicationManifestSha":"d8570d6083d7253a47da93f3cc6a819c19c8e1af7a21d9f4024bb8286793bab0","sourceCueReceiptSha":"3b16548431a43817258a0664471592f53fb30ac401dd3994e8f78fd3cb49109c","durationMs":2198570,"cues":[{"scene":"conversionBox","phase":"open","startMs":49480,"endMs":75520},{"scene":"conversionBox","phase":"place","startMs":75520,"endMs":119880},{"scene":"conversionBox","phase":"close","startMs":119880,"endMs":146080},{"scene":"energyBall","phase":"heart","startMs":678519,"endMs":705969},{"scene":"energyBall","phase":"expand","startMs":705969,"endMs":722069},{"scene":"energyBall","phase":"surround","startMs":722069,"endMs":739019},{"scene":"energyBall","phase":"breath-expand","startMs":739019,"endMs":757309},{"scene":"energyBall","phase":"circulate","startMs":757309,"endMs":970819},{"scene":"energyBall","phase":"optional-withdraw","startMs":970819,"endMs":987019},{"scene":"energyBall","phase":"optional-expand","startMs":1006659,"endMs":1012419},{"scene":"energyBall","phase":"circulate","startMs":1016179,"endMs":1230998},{"scene":"energyBall","phase":"optional-expand","startMs":1435058,"endMs":1441458},{"scene":"energyBall","phase":"optional-withdraw","startMs":1467058,"endMs":1478818},{"scene":"energyBall","phase":"optional-expand","startMs":1507338,"endMs":1513738},{"scene":"energyBall","phase":"optional-withdraw","startMs":1539338,"endMs":1551098},{"scene":"energyBall","phase":"optional-expand","startMs":1864877,"endMs":1871277},{"scene":"energyBall","phase":"optional-withdraw","startMs":1896877,"endMs":1908637},{"scene":"energyBall","phase":"optional-expand","startMs":1982157,"endMs":1988557},{"scene":"energyBall","phase":"optional-withdraw","startMs":2014157,"endMs":2025917}]}''',
];

/// Each generated row contains separately identified MP3 and FLAC siblings,
/// but only one reviewed measured caption sequence from that exact session.
/// Decode once, reject duplicates and keep the previous receipt separately.
final Map<String, ({VerifiedRecordingVisualCues record, String pair})> _reviewedPreparationByAsset =
    Map.unmodifiable({
      for (final entry in _decodePreparationCueRecords()) entry.record.assetId: entry,
    });

Iterable<({VerifiedRecordingVisualCues record, String pair})> _decodePreparationCueRecords() sync* {
  final seen = <String>{};
  for (final raw in reviewedPreparationCueRecords) {
    final row = jsonDecode(raw) as Map<String, dynamic>;
    final assets = row['assets'] as List;
    if (assets.length != 2 || assets.any((a) => a is! List || a.length != 3 || a[0] is! String)) {
      throw const FormatException('Preparation encoding count');
    }
    final pair = assets[0][0] as String;
    for (final asset in assets) {
      if (asset is! List || asset.length != 3 || asset[0] is! String ||
          !seen.add(asset[0] as String)) {
        throw const FormatException('Duplicate preparation asset');
      }
      yield (pair: pair, record: VerifiedRecordingVisualCues.decodeReviewed(jsonEncode({
        'schema': 1,
        'assetId': asset[0],
        'assetSha': asset[1],
        'publicationManifestSha': row['manifest'],
        'sourceCueReceiptSha': reviewedPreparationCueReceiptSha,
        'durationMs': asset[2],
        'cues': row['cues'],
      })));
    }
  }
}

VerifiedRecordingVisualCues? reviewedRecordingCuesFor(
  OfficialAudio offer, OfficialRecordingFormat format,
) {
  final selected = offer.encoding(format);
  if (selected == null || offer.durationSeconds == null) return null;
  // OfficialAudio carries the canonical MP3 duration even for FLAC playback.
  // Bind that canonical proof and the independently reviewed selected proof;
  // never reuse a sibling's map by title or duration alone.
  final canonical = _reviewedPreparationByAsset[offer.assetId];
  if (canonical != null) {
    if (!canonical.record.matches(exactAssetId: offer.assetId,
        exactAssetSha: offer.sha, manifestSha: offer.manifestSha,
        exactDurationMs: (offer.durationSeconds! * 1000).round())) return null;
    final proof = _reviewedPreparationByAsset[selected.assetId];
    if (proof != null && proof.pair == canonical.pair &&
        proof.record.assetSha == selected.sha &&
        proof.record.publicationManifestSha == offer.manifestSha) return proof.record;
    return null;
  }
  final records = reviewedRecordingVisualCueRecords.map(VerifiedRecordingVisualCues.decodeReviewed);
  if (!records.any((r) => r.matches(exactAssetId: offer.assetId,
      exactAssetSha: offer.sha, manifestSha: offer.manifestSha,
      exactDurationMs: (offer.durationSeconds! * 1000).round()))) return null;
  for (final r in records) {
    if (r.assetId == selected.assetId && r.assetSha == selected.sha &&
        r.publicationManifestSha == offer.manifestSha) return r;
  }
  return null;
}
