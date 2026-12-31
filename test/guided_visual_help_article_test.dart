// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';

void main() {
  test('ordinary offline guided help has all five translated articles', () async {
    final definitions = [
      (const Locale('en'), 'Visual practice'),
      (const Locale('es'), 'Práctica visual'),
      (const Locale('pt','BR'), 'Prática visual'),
      (const Locale('fr'), 'Pratique visuelle'),
      (const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans'), '视觉练习'),
    ];
    final seen = <String>{};
    for (final (locale,title) in definitions) {
      final copy = await AppLocalizations.delegate.load(locale);
      final article = guidedVisualHelpArticle(copy);
      expect(article.id, 'app-guided-visual-practice');
      expect(article.title,title);
      expect(article.uri,isNull);
      expect(article.sections.map((s)=>s.id), ['guided-playback','visual-audio']);
      final body = article.sections.expand((s)=>s.blocks).map((b)=>b.text).join('\n');
      expect(body,isNotEmpty);
      expect(seen.add(body),isTrue);
      expect(article.sections.expand((s)=>s.blocks).expand((b)=>b.links),isEmpty);
      if (const bool.fromEnvironment('OCF_MAIN_GUIDED_VISUALS')) {
        expect(appHelpGuides(copy).singleWhere((a)=>a.id==article.id).title,title);
      } else {
        expect(appHelpGuides(copy).any((a)=>a.id==article.id),isFalse);
      }
    }
  });
}
