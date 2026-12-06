// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_template_index.dart';
import 'package:ocf_preview/session_pack.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  final root = Platform.environment['OCF_PUBLIC_BROWSE_FIXTURES'];
  final index = OfficialTemplateIndex.decode(
    File('assets/personal/official-0.3.0.json').readAsStringSync(),
  );
  test(
    'all 59 published templates match asset, edition, and source revision',
    () async {
      final rows = OfficialAudio.browse(
        await File('$root/catalog.json').readAsBytes(),
      );
      final matched = rows.where((r) => index.originFor(r) != null).toList();
      expect(matched.length, 59);
      expect(
        matched.every((r) => r.edition == '0.3.0' && !r.isPreparation),
        isTrue,
      );
      final byRender = <String, OfficialAudio>{};
      for (final row in matched) {
        final origin = index.originFor(row)!;
        byRender[origin.renderRevision] = row;
      }
      expect(byRender.length, 3);
      for (final row in byRender.values) {
        final seed = index.select(row);
        expect(seed.catalog.upstream, seed.origin.renderRevision);
        expect(
          seed.catalog.functions.any((f) => f.id == row.functionId),
          isTrue,
        );
      }
      final original = matched.first;
      final inconsistent = OfficialAudio.fromJson({
        ...original.toJson(),
        'manifestSha256': '0' * 64,
      });
      expect(index.originFor(inconsistent), isNull);
    },
    skip: root == null,
  );

  test(
    'custom origin survives local timeline and portable JSON round trip',
    () async {
      final rows = OfficialAudio.browse(
        await File('$root/catalog.json').readAsBytes(),
      );
      final origin = index.originFor(
        rows.firstWhere((r) => index.originFor(r) != null),
      )!;
      final bed = LocalAudio(
        'a' * 64,
        'wav',
        'Separate bed',
        MediaRole.signalBed,
        30,
      );
      final timeline = SessionTimeline(
        title: 'My session',
        templateOrigin: origin,
        blocks: [
          SessionSegment(
            title: 'Body',
            bedKey: bed.key,
            voices: [],
            fixedFrames: 20 * timelineRate,
            exitSignalFrames: 3 * timelineRate,
          ),
        ],
      );
      final recipe = PackRecipe(
        timeline.title,
        MixDraft(),
        [bed],
        {},
        {},
        timeline,
      );
      final encoded = recipe.encode();
      expect(
        encoded['requiredCapabilities'],
        contains('ocf.timeline.official-template.v1'),
      );
      final roundtrip = PackRecipe.decode(encoded).timeline!;
      expect(roundtrip.templateOrigin!.toJson(), origin.toJson());
      expect(roundtrip.blocks.single.exitSignalFrames, 3 * timelineRate);
      final dir = await Directory.systemTemp.createTemp('ocf-origin-');
      try {
        await TimelineStore(dir).write(timeline, []);
        expect(
          (await TimelineStore(dir).read()).timeline.templateOrigin!.toJson(),
          origin.toJson(),
        );
      } finally {
        await dir.delete(recursive: true);
      }
    },
    skip: root == null,
  );
}
