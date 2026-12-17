// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/template_origin.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

void main() {
  final origin = TemplateOrigin.fromJson({
    'title': 'Synthetic function',
    'functionId': 'OCF-BOD-001',
    'edition': '0.3.0',
    'locale': 'en-US',
    'assetId': 'asset-${'a' * 64}',
    'renderRevision': 'b' * 40,
    'manifestSha': 'c' * 64,
  });
  SessionTimeline timeline(List<double> gains, {bool templated = true}) =>
      SessionTimeline(
        title: 'Synthetic personal session',
        templateOrigin: templated ? origin : null,
        blocks: [
          SessionSegment(
            title: 'Synthetic bed and voice',
            bedKey: '${'d' * 64}.wav',
            fixedFrames: timelineRate,
            voices: [
              for (final gain in gains)
                SegmentVoice('${'e' * 64}.wav', 0, gain),
            ],
          ),
        ],
      );

  test('Create identity survives recipe JSON without official provenance',
      () {
    final original = timeline([.25], templated: false);
    final before = original.toJson();
    final withIdentity = <String, Object?>{
      ...before,
      'personalFunctionId': 'OCF-BOD-003',
    };
    final saved = SessionTimeline.fromJson(withIdentity);
    expect(saved.templateOrigin, isNull);
    expect(saved.toJson(), withIdentity);
    expect(saved.toJson()['schemaVersion'], before['schemaVersion']);
    expect(personalFunctionCompletionCandidate(saved, stopFrames: 0),
        'OCF-BOD-003');
    expect(personalFunctionCompletionCandidate(saved, stopFrames: 1),
        isNull);
    expect(SessionTimeline.fromJson(before).practicedFunctionId, isNull);
    expect(
      () => SessionTimeline.fromJson({...withIdentity, 'personalFunctionId': 'bogus'}),
      throwsFormatException,
    );
    expect(
      () => SessionTimeline.fromJson({
        ...timeline([.25]).toJson(),
        'personalFunctionId': 'OCF-BOD-003',
      }),
      throwsFormatException,
    );
  });

  test('silent narration does not earn completion credit', () {
    for (final gains in [
      <double>[],
      [0.0],
      [0.0, 0.0],
    ]) {
      expect(
        personalFunctionCompletionCandidate(timeline(gains), stopFrames: 0),
        isNull,
      );
    }
  });

  test('enabled voice is eligible only in an uncapped function timeline', () {
    final personal = timeline([0.0, .25]);
    expect(
      personalFunctionCompletionCandidate(personal, stopFrames: 0),
      origin.functionId,
    );
    expect(
      personalFunctionCompletionCandidate(personal, stopFrames: timelineRate),
      isNull,
    );
    expect(
      personalFunctionCompletionCandidate(
        timeline([.25], templated: false),
        stopFrames: 0,
      ),
      isNull,
    );
  });
}
