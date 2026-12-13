// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/practice_settings.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

void main() {
  const locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];
  for (final locale in locales) {
    testWidgets(
      'practice controls fit at 200% and clearing preserves Learned: $locale',
      (tester) async {
        final copy = await AppLocalizations.delegate.load(locale);
        final root = Directory.systemTemp.createTempSync(
          'ocf-practice-settings-',
        );
        addTearDown(() => root.deleteSync(recursive: true));
        final store = WebBackupStore(root);
        final offer = OfficialAudio.browse(
          File('assets/catalog/catalog.json').readAsBytesSync(),
        ).first;
        final changes = ValueNotifier(0);
        addTearDown(changes.dispose);
        tester.view.physicalSize = const Size(320, 620);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        Future<void> waitFor(bool Function() done) async {
          await tester.runAsync(() async {
            for (var i = 0; i < 90 && !done(); i++) {
              await Future<void>.delayed(const Duration(milliseconds: 20));
              await tester.pump(const Duration(milliseconds: 30));
            }
          });
          expect(done(), isTrue);
          expect(tester.takeException(), isNull);
        }

        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: locales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(
              body: ListView(
                children: [PracticeSettings(store: store, changes: changes)],
              ),
            ),
          ),
        );
        expect(find.text(copy.settingsCopyPracticeTitle), findsOneWidget);
        final control = find.widgetWithText(
          SwitchListTile,
          copy.settingsCopyPracticeCount,
        );
        await waitFor(
          () => tester.widget<SwitchListTile>(control).onChanged != null,
        );
        expect(tester.widget<SwitchListTile>(control).value, isFalse);
        await tester.tap(control);
        await waitFor(() => tester.widget<SwitchListTile>(control).value);
        late String consent;
        await tester.runAsync(() async {
          consent = nativePracticeConsent(await store.load())!;
          await store.setRecordingLearned(offer, true);
          await store.recordPracticeCompletion(
            offer,
            eventId: '00000000000000000000000000000001',
            consent: consent,
          );
          changes.value++;
        });
        final clear = find.text(copy.settingsCopyPracticeClear);
        await waitFor(() => clear.evaluate().isNotEmpty);
        await tester.ensureVisible(clear);
        await tester.pumpAndSettle();
        await tester.tap(clear);
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.cancel));
        await tester.pumpAndSettle();
        expect(clear, findsOneWidget);
        await tester.tap(clear);
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.settingsCopyPracticeClearAction));
        await tester.pumpAndSettle();
        await waitFor(() => clear.evaluate().isEmpty);
        await tester.runAsync(() async {
          await store.recordPracticeCompletion(
            offer,
            eventId: '00000000000000000000000000000002',
            consent: consent,
          );
          final data = await store.load();
          expect(nativePracticeEvents(data), isEmpty);
          expect(nativeLearnedRows(data), hasLength(1));
          expect(nativePracticeConsent(data), isNot(consent));
        });
        await tester.ensureVisible(control);
        await tester.pumpAndSettle();
        await tester.tap(control);
        await waitFor(() => !tester.widget<SwitchListTile>(control).value);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
