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
  test(
    'new library defaults on but an existing or explicit Off is preserved',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-count-default-');
      addTearDown(() => root.delete(recursive: true));
      final fresh = WebBackupStore(
        await Directory('${root.path}/fresh').create(),
      );
      final legacy = WebBackupStore(
        await Directory('${root.path}/legacy').create(),
      );
      final explicitOff = WebBackupStore(
        await Directory('${root.path}/explicit').create(),
      );
      final offer = OfficialAudio.browse(
        File('assets/catalog/catalog.json').readAsBytesSync(),
      ).first;

      await Future.wait([
        fresh.initializePracticeCountingDefault(),
        fresh.initializePracticeCountingDefault(),
      ]);
      final generation = nativePracticeConsent(await fresh.load());
      expect(generation, isNotNull);
      await fresh.initializePracticeCountingDefault();
      expect(nativePracticeConsent(await fresh.load()), generation);
      for (var i = 1; i <= 2; i++) {
        await fresh.completeOfficialPlayback(
          offer,
          eventId: i.toRadixString(16).padLeft(32, '0'),
          consent: generation,
        );
      }
      expect(nativePracticeEvents(await fresh.load()), hasLength(2));

      // Old versions encoded Off by removing the token from an existing file.
      await legacy.setRecordingLearned(offer, true);
      expect(nativePracticeConsent(await legacy.load()), isNull);
      await legacy.initializePracticeCountingDefault();
      expect(nativePracticeConsent(await legacy.load()), isNull);
      expect(nativeLearnedRows(await legacy.load()), hasLength(1));

      await explicitOff.setPracticeCounting(false);
      expect(
        File('${explicitOff.root.path}/website-library.json').existsSync(),
        isTrue,
      );
      await explicitOff.initializePracticeCountingDefault();
      expect(nativePracticeConsent(await explicitOff.load()), isNull);

      await fresh.setPracticeCounting(false);
      final reopened = WebBackupStore(fresh.root);
      await reopened.initializePracticeCountingDefault();
      expect(nativePracticeConsent(await reopened.load()), isNull);
      await reopened.completeOfficialPlayback(
        offer,
        eventId: '3'.padLeft(32, '0'),
        consent: generation,
      );
      expect(nativePracticeEvents(await reopened.load()), hasLength(2));
    },
  );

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
        await tester.runAsync(store.initializePracticeCountingDefault);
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
        expect(tester.widget<SwitchListTile>(control).value, isTrue);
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
        await tester.runAsync(() async {
          await WebBackupStore(root).initializePracticeCountingDefault();
          expect(nativePracticeConsent(await store.load()), isNull);
        });
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
