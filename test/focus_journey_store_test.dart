// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/focus_journey.dart';
import 'package:ocf_preview/focus_journey_store.dart';
import 'package:ocf_preview/template_preparation.dart';
import 'package:ocf_preview/timeline.dart';

FocusJourneyDraft draft(String title, int seconds) => FocusJourneyDraft(
  title: title,
  preparation: PreparationPlan.full(),
  holds: [FocusJourneyHold(level: 18, durationFrames: seconds * timelineRate)],
);

void main() {
  test('saves unresolved editable drafts independently with stale-write protection', () async {
    final root = await Directory.systemTemp.createTemp('ocf-test-journeys-');
    addTearDown(() => root.delete(recursive: true));
    final store = FocusJourneyStore(root);
    expect(await store.list(), isEmpty);
    final first = await store.save(draft('Same name', 30));
    final second = await store.save(draft('Same name', 60));
    expect(first.id, isNot(second.id));
    final restarted = FocusJourneyStore(root);
    expect(
      (await restarted.load(first.id)).draft.toJson(),
      first.draft.toJson(),
    );
    final edited = await restarted.save(
      draft('Changed name', 90),
      previous: first,
    );
    expect(edited.id, first.id);
    expect(edited.revision, isNot(first.revision));
    expect(
      (await restarted.load(second.id)).draft.toJson(),
      second.draft.toJson(),
    );
    await expectLater(
      restarted.save(draft('STALE', 10), previous: first),
      throwsFormatException,
    );
    await expectLater(restarted.remove(first), throwsFormatException);
    await expectLater(restarted.load('../escape'), throwsFormatException);
    expect((await restarted.list()).map((v) => v.draft.title), [
      'Changed name',
      'Same name',
    ]);
    await restarted.remove(edited);
    expect((await restarted.list()).single.id, second.id);
  });

  test('explicit editable recipe export and review reading does not change the shelf', () async {
    final root = await Directory.systemTemp.createTemp(
      'ocf-test-journey-file-',
    );
    addTearDown(() => root.delete(recursive: true));
    final store = FocusJourneyStore(root);
    final original = draft('Export', 45);
    final output = File('${root.path}/journey.json');
    await writeFocusJourneyRecipe(output, original);
    final reviewed = await readFocusJourneyRecipe(output);
    expect(reviewed.toJson(), original.toJson());
    expect(await store.list(), isEmpty);
    final accepted = await store.save(reviewed);
    expect((await store.load(accepted.id)).draft.toJson(), original.toJson());
    await output.writeAsString('x' * (focusJourneyMaxBytes + 1));
    await expectLater(readFocusJourneyRecipe(output), throwsFormatException);
    await output.writeAsString('{"format":"org.ocfproject.session"}');
    await expectLater(readFocusJourneyRecipe(output), throwsFormatException);
    expect((await store.list()).single.id, accepted.id);
  });
}
