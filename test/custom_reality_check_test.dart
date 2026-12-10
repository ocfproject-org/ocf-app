// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../lib/custom_reality_check.dart';
import '../lib/reminder_platform.dart';
import '../lib/reminder_schedule.dart';

void main() {
  test(
    'custom check has a non-personal stable ID and bounded single-line text',
    () {
      final check = CustomRealityCheck.create(
        title: '  My special watch ',
        prompt: ' Look at the seconds hand. ',
      );
      expect(CustomRealityCheck.identifier.hasMatch(check.id), isTrue);
      expect(check.title, 'My special watch');
      expect(
        CustomRealityCheck.fromJson(check.toJson()).prompt,
        'Look at the seconds hand.',
      );
      expect(
        () =>
            CustomRealityCheck(id: check.id, title: 'Name', prompt: 'One\nTwo'),
        throwsFormatException,
      );
      expect(
        () => CustomRealityCheck(id: check.id, title: '   ', prompt: 'Hint'),
        throwsFormatException,
      );
      expect(
        () =>
            CustomRealityCheck(id: check.id, title: 'Name', prompt: 'x' * 161),
        throwsFormatException,
      );
    },
  );

  test('selected and unselected custom text round-trip locally, queue carries IDs only', () async {
    final active = CustomRealityCheck.create(
      title: 'My hidden token',
      prompt: 'Turn it over and see what changed.',
    );
    final other = CustomRealityCheck.create(
      title: 'Another check',
      prompt: 'Did the color change?',
    );
    final root = await Directory.systemTemp.createTemp('ocf-custom-check-test');
    addTearDown(() => root.delete(recursive: true));
    final store = LocalReminderRules(root);
    final rule = ReminderRule.hourly(
      id: 'reality',
      window: ReminderWindow.fromMinutes(540, 720),
      enabled: true,
      realitySelection: RealitySelection.withCustom(
        [active.id, RealityCheckType.readTwice.name],
        RealityDelivery.shuffleTwo,
        catalog: [active, other],
      ),
    );
    await store.save([rule]);
    final restored = (await store.load()).single;
    expect(restored.realitySelection!.ids, [active.id, 'readTwice']);
    expect(
      restored.realitySelection!.custom.keys,
      containsAll([active.id, other.id]),
    );
    expect(
      restored.realitySelection!.expandedPreview([active.id]),
      active.prompt,
    );
    expect(restored.realityType, RealityCheckType.readTwice);
    final events = buildReminderQueue([restored], DateTime(2026, 12, 6, 8));
    expect(events, isNotEmpty);
    expect(events.first['realityTypes'], [active.id, 'readTwice']);
    expect(jsonEncode(events), isNot(contains(active.prompt)));
    expect(jsonEncode(events), isNot(contains(active.title)));
    expect(restored.toJson()['customRealityChecks'], isNotNull);
  });

  test('custom-only mode preserves real prompt and rejects missing IDs', () {
    final check = CustomRealityCheck.create(
      title: 'Watch face',
      prompt: 'Check the numbers.',
    );
    final selection = RealitySelection.withCustom(
      [check.id],
      RealityDelivery.together,
      catalog: [check],
    );
    expect(selection.legacy, RealityCheckType.standard);
    expect(selection.expandedPreview(selection.ids), 'Check the numbers.');
    expect(selection.wire['realityTypes'], [check.id]);
    expect(
      () => RealitySelection.withCustom([check.id], RealityDelivery.together),
      throwsFormatException,
    );
  });
}
