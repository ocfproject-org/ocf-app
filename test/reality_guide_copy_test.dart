// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/reality_practice.dart';

void main() {
  test('Reality Check guide keeps exact English and localizes all three tips', () {
    final en = realityGuideCopy('en');
    expect(en.question, 'Am I dreaming?');
    expect(en.choose, 'Choose check and reminders');
    expect(en.heading, 'Build the habit');
    expect(en.other, 'Other checks to try');
    expect(
      en.intro,
      'Pause and notice what you actually observe. Try a check only when it is safe to stop and pay attention.',
    );
    expect(en.tips, [
      (realityHabitHeading, realityHabitTip),
      (realityFlightHeading, realityFlightTip),
      (realityNightmareHeading, realityNightmareTip),
    ]);
    expect(realityGuideCopy('pt-PT'), en);
    final es = realityGuideCopy('es');
    final pt = realityGuideCopy('pt-BR');
    expect(es.question, '¿Estoy soñando?');
    expect(pt.question, 'Estou sonhando?');
    for (final copy in [es, pt]) {
      expect(copy.intro, isNot(en.intro));
      expect(copy.choose, isNot(en.choose));
      expect(copy.heading, isNot(en.heading));
      expect(copy.other, isNot(en.other));
      expect(copy.tips, hasLength(3));
      for (final (index, tip) in copy.tips.indexed) {
        expect(tip.$1, isNot(en.tips[index].$1));
        expect(tip.$2, isNot(en.tips[index].$2));
      }
    }
    expect(es.tips[1].$2, contains('no saltes'));
    expect(pt.tips[1].$2, contains('não pule'));
  });
}
