// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/guided_visual_zh.dart';
import 'package:ocf_preview/visual_practice_labs.dart';

void main() {
  test('all inherited four-language visual copy has explicit Chinese text', () {
    const files = [
      'visual_practice_labs', 'visual_practice_modules', 'visual_practice_help',
      'visual_practice_centers', 'energy_bar_labs', 'stillwater_labs', 'main',
    ];
    final literal = RegExp(r'''(?<!\w)(?:t|copy\.t)\(\s*(['"])((?:\\.|(?!\1).)*?)\1\s*,''', dotAll: true);
    final english = <String>{};
    for (final file in files) {
      final text = File('lib/$file.dart').readAsStringSync();
      english.addAll(literal.allMatches(text).map((m) => m.group(2)!));
    }
    expect(english, guidedVisualChinese.keys.toSet());
    const copy = VisualPracticeCopy('zh');
    for (final key in english) {
      final translated = copy.t(key, 'es', 'pt', 'fr');
      expect(translated, isNot(key));
      expect(translated, contains(RegExp(r'[\u4e00-\u9fff]')));
    }
    expect(copy.title, '视觉练习');
  });
}
