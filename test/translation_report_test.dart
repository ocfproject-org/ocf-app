// SPDX-License-Identifier: Apache-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/translation_report.dart';

void main() {
  test('only matching provisional locales and public surface references qualify', () {
    for (final (locale, resolved, provisional, id, surface) in [
      ('en-US', 'en-US', true, 'OCF-FND-001', TranslationSurface.guide),
      ('es', 'es', false, 'OCF-FND-001', TranslationSurface.guide),
      ('es', null, true, 'OCF-FND-001', TranslationSurface.guide),
      ('es', 'pt-BR', true, 'OCF-FND-001', TranslationSurface.readingScript),
      ('pt-BR', 'pt', true, 'OCF-FND-001', TranslationSurface.guide),
      ('pt-PT', 'pt-PT', true, 'OCF-FND-001', TranslationSurface.guide),
      ('es', 'es', true, 'user filename.wav', TranslationSurface.guide),
      ('es', 'es', true, 'OCF-FND-001', TranslationSurface.help),
      ('es', 'es', true, 'preparation-learning', TranslationSurface.guide),
      ('es', 'es', true, 'listening-help', TranslationSurface.guideIndex),
      ('es', 'es', true, 'function-guide-index', TranslationSurface.helpDirectory),
      ('es', null, true, 'listening-help', TranslationSurface.helpDirectory),
      ('pt-BR', 'es', true, 'function-guide-index', TranslationSurface.guideIndex),
      ('en', 'en', true, 'listening-help', TranslationSurface.helpDirectory),
      ('es', 'es', false, 'function-guide-index', TranslationSurface.guideIndex),
    ]) {
      expect(TranslationReviewScope.forView(
        locale: locale,
        resolvedLocale: resolved,
        provisional: provisional,
        contextId: id,
        surface: surface,
      ), isNull);
    }
  });

  for (final locale in const [Locale('es'), Locale('pt', 'BR')]) {
    final tag = locale.toLanguageTag();
    final copy = lookupAppLocalizations(locale);
    TranslationReviewScope scope(TranslationSurface surface) =>
        TranslationReviewScope.forView(
          locale: tag,
          resolvedLocale: tag,
          provisional: true,
          contextId: 'OCF-FND-001',
          surface: surface,
        )!;

    test('same public function distinguishes guide and script: $tag', () {
      final guide = scope(TranslationSurface.guide).template(copy, '0.1.0-alpha.248');
      final script = scope(TranslationSurface.readingScript).template(copy, '0.1.0-alpha.248');
      expect(guide, contains('function-guide'));
      expect(script, guide.replaceFirst('function-guide', 'reading-script'));
      expect(guide, endsWith('${copy.translationReportCorrection}:\n'));
      expect(scope(TranslationSurface.guide).template(copy, 'private/path'), isNot(contains('private/path')));
    });

    testWidgets('report previews and opens destinations only after explicit action: $tag', (t) async {
      final report = scope(TranslationSurface.guide);
      var loads = 0;
      final opens = <Uri>[];
      final copies = <String>[];
      await t.pumpWidget(MaterialApp(
        locale: locale,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: TranslationReportEntry(
          scope: report,
          loadBuild: () async {
            loads++;
            return const AppBuildInfo(
              version: '0.1.0-alpha.248',
              number: 'private build',
              dateUtc: 'do not include',
            );
          },
          launch: (uri) async {
            opens.add(uri);
            return false;
          },
          copy: (value) async => copies.add(value),
        )),
      ));
      await t.pumpAndSettle();
      expect(loads, 0);
      await t.tap(find.text(copy.translationReportReport));
      await t.pumpAndSettle();
      expect(loads, 1);
      expect(opens, isEmpty);
      expect(copies, isEmpty);
      final template = report.template(copy, '0.1.0-alpha.248');
      expect(find.widgetWithText(SelectableText, template), findsOneWidget);
      expect(template, contains(tag));
      expect(template, contains('OCF-FND-001'));
      expect(template, isNot(contains('private build')));
      expect(template, isNot(contains('do not include')));
      await t.tap(find.text(copy.translationReportDraftButton));
      await t.pumpAndSettle();
      expect(opens.single.scheme, 'mailto');
      expect(opens.single.path, 'ocf-app@ocfproject.org');
      expect(opens.single.queryParameters['body'], template);
      expect(find.text(copy.translationReportEmailFailure), findsOneWidget);
      await t.tap(find.text(copy.translationReportCopyButton));
      await t.pumpAndSettle();
      expect(copies.single, template);
      expect(find.text(copy.translationReportCopied), findsOneWidget);
      await t.tap(find.text(copy.translationReportDiscordButton));
      await t.pumpAndSettle();
      expect(opens.last.toString(), 'https://discord.gg/kxW8bKbqr');
      expect(opens.last.hasQuery, isFalse);
      expect(copies.length, 1);
      expect(find.text(copy.translationReportDiscordFailure), findsOneWidget);
    });
  }
}
