// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/guided_playback.dart';
import 'package:ocf_preview/energy_ball_cycle.dart';
import 'package:ocf_preview/guided_native_practice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/visual_recording_cues.dart';
import 'package:ocf_preview/reviewed_preparation_cues.dart';

void main() {
  final a = 'a' * 64, b = 'b' * 64, c = 'c' * 64, d = 'd' * 64;
  Map<String, Object> fixture() => {
    'schema': 1, 'assetId': 'asset-$a', 'assetSha': b,
    'publicationManifestSha': c, 'sourceCueReceiptSha': d,
    'durationMs': 12000, 'cues': [
      {'scene':'energyBall','phase':'heart','startMs':2000,'endMs':4000},
      {'scene':'rebal','phase':'circulate','startMs':6500,'endMs':10000},
    ],
  };
  test('exact recording identity, explicit gaps and absolute native seek position', () {
    final map = VerifiedRecordingVisualCues.decodeReviewed(jsonEncode(fixture()));
    expect(map.matches(exactAssetId:'asset-$a', exactAssetSha:b, manifestSha:c, exactDurationMs:12000), true);
    expect(map.matches(exactAssetId:'asset-$a', exactAssetSha:a, manifestSha:c, exactDurationMs:12000), false);
    expect(map.at(0), isNull);
    expect(map.at(3000)!.scene, RecordingVisualScene.energyBall);
    expect(map.at(3000)!.progressAt(3000), .5);
    expect(map.at(5000), isNull);
    expect(map.at(8000)!.scene, RecordingVisualScene.rebal);
    expect(map.at(3000)!.scene, RecordingVisualScene.energyBall);
    expect(map.at(12000), isNull);
    expect(reviewedRecordingVisualCueRecords, hasLength(2));
  });
  test('real published catalog exact both encodings, receipt and actual phase boundaries', () {
    final offers = OfficialAudio.browse(File('assets/catalog/catalog.json').readAsBytesSync());
    final offer = offers.singleWhere((o) => o.functionId == 'OCF-EXP-007' && o.edition == '0.3.0');
    final receipt = sha256.convert(File('docs/visual-recording-energy-ball-receipt.json').readAsBytesSync()).toString();
    for (final fmt in OfficialRecordingFormat.values) {
      final record = reviewedRecordingCuesFor(offer, fmt)!;
      final legacy = reviewedRecordingVisualCueRecords.map(VerifiedRecordingVisualCues.decodeReviewed).singleWhere((r) => r.assetId == record.assetId);
      expect(legacy.sourceCueReceiptSha, receipt);
      final reviewed = jsonDecode(File('docs/visual-recording-energy-ball-receipt.json').readAsStringSync());
      expect(legacy.cues.map((c) => {'scene':c.scene.name,'phase':c.phase,'startMs':c.startMs,'endMs':c.endMs}).toList(), reviewed['rows']);
      expect(record.sourceCueReceiptSha, reviewedPreparationCueReceiptSha);
      expect(record.assetId, offer.encoding(fmt)!.assetId);
      expect(record.assetSha, offer.encoding(fmt)!.sha);
      expect(record.durationMs, fmt == OfficialRecordingFormat.flac ? 2198537 : 2198570);
      final plan = GuidedPlaybackPlan.fromRecording(record);
      expect(plan.trackClock, isTrue);
      expect(plan.at(8), isNull);
      expect(plan.at(49.480)!.recordingPhase, 'open');
      expect(plan.at(75.520)!.recordingPhase, 'place');
      expect(plan.at(119.880)!.recordingPhase, 'close');
      expect(plan.at(146.080), isNull);
      expect(plan.at(678.519)!.recordingPhase, 'heart');
      expect(plan.at(705.969)!.ballPosition(705.969), EnergyBallCycle.expandStartMs);
      expect(plan.at(709)!.ballPosition(709), lessThan(plan.at(718)!.ballPosition(718)));
      expect(plan.at(757.309)!.recordingPhase, 'circulate');
      expect(plan.at(978)!.recordingPhase, 'optional-withdraw');
      expect(plan.at(978)!.ballPosition(978), greaterThan(EnergyBallCycle.withdrawStartMs));
      expect(plan.at(989)!.recordingPhase, 'optional-hold');
      expect(plan.at(989)!.ballPosition(989), EnergyBallCycle.retainStartMs);
      expect(plan.at(1232)!.recordingPhase, 'circulate');
      expect(plan.at(1236)!.recordingPhase, 'entry');
      expect(plan.at(155)!.slot, 'part.relaxation');
      expect(plan.at(500)!.slot, 'part.resonant-tuning');
      expect(plan.at(1400), isNull);
      expect(plan.at(678.519)!.recordingPhase, 'heart'); // backwards seek
      expect(plan.at(2200), isNull);
    }
    expect(reviewedRecordingCuesFor(offers.firstWhere((o) => o.functionId != 'OCF-EXP-007'), OfficialRecordingFormat.mp3), isNotNull);
    final proofChanged = OfficialAudio.fromJson({...offer.toJson(), 'sha256': 'a' * 64});
    expect(reviewedRecordingCuesFor(proofChanged, OfficialRecordingFormat.mp3), isNull);
    for (final count in [1, 4, 12]) {
      expect(guidedRecordingBoxPosition('open', 0, count), 0);
      expect(guidedRecordingBoxPosition('open', 1, count), guidedRecordingBoxPosition('place', 0, count));
      expect(guidedRecordingBoxPosition('place', 1, count), guidedRecordingBoxPosition('close', 0, count));
      expect(guidedRecordingBoxPosition('close', 1, count), 1);
    }
  });
  test('all 178 catalog sessions bind both independent encodings to exact preparation receipt', () {
    final file = File('docs/visual-recording-preparation-receipt.json');
    expect(sha256.convert(file.readAsBytesSync()).toString(), reviewedPreparationCueReceiptSha);
    final rows = (jsonDecode(file.readAsStringSync())['sessions'] as List).cast<Map<String,dynamic>>();
    expect(rows, hasLength(178));
    final byAsset = { for(final row in rows) for(final asset in (row['assets'] as List)) asset[0]: row };
    final offers = OfficialAudio.browse(File('assets/catalog/catalog.json').readAsBytesSync());
    var n=0;
    for(final offer in offers) {
      for(final format in OfficialRecordingFormat.values) {
        final encoding = offer.encoding(format);
        if (encoding == null) continue;
        final row = byAsset[encoding.assetId];
        if (row == null) continue;
        final record = reviewedRecordingCuesFor(offer, format)!;
        expect(record.cues.map((c) => {'scene':c.scene.name,'phase':c.phase,'startMs':c.startMs,'endMs':c.endMs}).toList(), row['cues']);
        final scenes=record.cues.map((c)=>c.scene).toSet();
        expect(scenes, containsAll([RecordingVisualScene.settle,RecordingVisualScene.conversionBox,RecordingVisualScene.relaxation,RecordingVisualScene.focusTen]));
        if(row['specialEnergyBallReview'] != true) expect(scenes, isNot(contains(RecordingVisualScene.resonantTuning)));
        n++;
      }
    }
    expect(n,356);
  });
  test('reviewed relaxation holds each actual body region until next cue, both encodings', () {
    final rows = (jsonDecode(File('docs/visual-recording-preparation-receipt.json')
        .readAsStringSync())['sessions'] as List).cast<Map<String,dynamic>>();
    final preparation = rows.singleWhere((r) =>
        r['functionId'] == null && r['tag'] == 'audio-0.3.0');
    final offers = OfficialAudio.browse(File('assets/catalog/catalog.json').readAsBytesSync());
    final expected = <int, String>{
      173940: 'overview', 229220: 'face', 256300: 'jaw-neck',
      284940: 'shoulders', 311980: 'arms', 341100: 'chest',
      369420: 'abdomen-back', 395260: 'hips-thighs',
      420940: 'lower-legs-feet', 446020: 'overview',
      453580: 'face', 455700: 'shoulders', 457860: 'overview',
    };
    final allAssets = {for(final r in rows) for(final a in (r['assets'] as List)) a[0]: r};
    var checked = 0;
    for(final offer in offers) {
      for(final fmt in OfficialRecordingFormat.values) {
        final asset = offer.encoding(fmt);
        if(asset == null) continue;
        final row = allAssets[asset.assetId];
        if(row == null) continue;
        final record = reviewedRecordingCuesFor(offer, fmt)!;
        final plan = GuidedPlaybackPlan.fromRecording(record);
        final relax = record.cues.where((c) => c.scene == RecordingVisualScene.relaxation).toList();
        expect(relax.length, greaterThanOrEqualTo(10));
        for (final cue in relax.reversed) {
          expect(cue.phase, startsWith('relax-'));
          expect(plan.at(cue.startMs / 1000)!.recordingPhase, cue.phase);
          expect(plan.at((cue.endMs - 1) / 1000)!.recordingPhase, cue.phase);
        }
        if (identical(row, preparation)) {
          expect({for(final c in relax) c.startMs: c.phase},
              {for(final e in expected.entries) e.key: 'relax-${e.value}'});
          expect(plan.at(229.219)!.recordingPhase, 'relax-overview');
          expect(plan.at(229.220)!.recordingPhase, 'relax-face');
          expect(plan.at(420.940)!.recordingPhase, 'relax-lower-legs-feet');
          expect(plan.at(229.225)!.recordingPhase, 'relax-face'); // backward seek
        }
        checked++;
      }
    }
    expect(checked, 356);
  });
  test('reject unbound, out-of-range, unknown or overlapping positions', () {
    for (final bad in [
      {...fixture(), 'sourceCueReceiptSha': ''},
      {...fixture(), 'cues': [{'scene':'energyBall','phase':'heart','startMs':5000,'endMs':13000}]},
      {...fixture(), 'cues': [{'scene':'unknown','phase':'x','startMs':0,'endMs':1}]},
      {...fixture(), 'cues': [{'scene':'energyBar','phase':'x','startMs':0,'endMs':100},
        {'scene':'conversionBox','phase':'x','startMs':90,'endMs':200}]},
    ]) {
      expect(() => VerifiedRecordingVisualCues.decodeReviewed(jsonEncode(bad)), throwsFormatException);
    }
  });
}
