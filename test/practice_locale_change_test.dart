// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/practice_reader.dart';

void main() {
  testWidgets('open My Morning replaces old locale and ignores late catalog', (
    tester,
  ) async {
    final lateSpanish = Completer<PracticeCatalog>();
    final selected = ValueNotifier(const Locale('en'));
    addTearDown(selected.dispose);
    const id = 'public:sample';
    PracticeCatalog catalog(String text) => (
      categories: {'calm': 'Calm'},
      lines: [
        {'id': id, 'text': text, 'category': 'calm'},
      ],
    );
    await tester.pumpWidget(
      ValueListenableBuilder(
        valueListenable: selected,
        builder: (_, locale, _) => MaterialApp(
          locale: locale,
          supportedLocales: const [
            Locale('en'),
            Locale('es'),
            Locale('pt', 'BR'),
          ],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Builder(
            builder: (context) => PracticeReader(
              destination: PracticeReaderDestination.morning,
              loadLibrary: () async => {
                'favorites': [id],
              },
              loadCatalog: () async {
                final locale = Localizations.localeOf(context);
                if (locale.languageCode == 'es') return lateSpanish.future;
                return catalog(
                  locale.languageCode == 'pt'
                      ? 'Texto brasileiro.'
                      : 'English source.',
                );
              },
              importBackup: () async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('English source.'), findsOneWidget);
    selected.value = const Locale('es');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('English source.'), findsNothing);
    selected.value = const Locale('pt', 'BR');
    await tester.pumpAndSettle();
    expect(find.text('Texto brasileiro.'), findsOneWidget);
    lateSpanish.complete(catalog('Texto español tardío.'));
    await tester.pumpAndSettle();
    expect(find.text('Texto español tardío.'), findsNothing);
    expect(find.text('Texto brasileiro.'), findsOneWidget);
  });
}
