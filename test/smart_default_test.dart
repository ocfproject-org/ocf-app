// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/smart.dart';
import 'package:ocf_preview/smart_choice_store.dart';
import 'package:ocf_preview/smart_default_settings.dart';
import 'package:ocf_preview/smart_page.dart';

import 'offline_editions_test.dart' show firstBytes, recording;

void main() {
  test(
    'portable settings select both overrides and default, not render cache',
    () {
      final choices = 'smart-play-settings/asset-${'a' * 64}.json';
      final paths = {
        choices,
        'smart-play-settings/default-v1.json',
        'smart-play-settings/unrelated.json',
        'smart-play-sources/render.flac',
      };
      Set<String> selected(Set<BackupCategory> kinds) =>
          selectNativeBackupPaths(
            paths,
            kinds,
            sessionMedia: {},
            voiceMedia: {},
          );
      expect(selected({BackupCategory.settings}), {
        choices,
        'smart-play-settings/default-v1.json',
      });
      expect(selected({BackupCategory.sessions}), isEmpty);
    },
  );

  test(
    'a corrupt preference is not confused with a saved Original override',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-smart-choices');
      addTearDown(() => root.delete(recursive: true));
      final asset = 'asset-${'a' * 64}';
      final store = SmartChoiceStore(root, asset);
      expect(await store.load(), isNull);
      await store.save({});
      expect(await SmartChoiceStore(root, asset).load(), isEmpty);
      final file = File('${root.path}/smart-play-settings/$asset.json');
      await file.writeAsString('{"relaxation":7}');
      expect(await store.load(), isNull);
    },
  );

  testWidgets(
    'Smart Play default and exact overrides survive reopening at 200% text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 1100);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final root = Directory.systemTemp.createTempSync('ocf-smart-settings');
      addTearDown(() => root.deleteSync(recursive: true));
      final offerA = recording('1', firstBytes);
      final offerB = recording('2', firstBytes);
      final offerC = recording('3', firstBytes);
      final offerD = recording('4', firstBytes);
      final catalog = SmartCatalog('ignored', {}, {
        for (final offer in [offerA, offerB, offerC, offerD])
          offer.functionId: {
            'controls': [
              {
                'control': 'relaxation',
                'name': 'Relaxation',
                'original': 'full',
                'options': <String, dynamic>{
                  if (offer != offerC) 'short': <String, dynamic>{},
                  'skip': <String, dynamic>{},
                },
              },
            ],
          },
      });

      Widget session(String id) {
        final offer = [
          offerA,
          offerB,
          offerC,
          offerD,
        ].singleWhere((item) => item.functionId == id);
        return SmartPage(
          root: root,
          offer: offer,
          onStarted: (_, _, {metadataToken, temporary}) =>
              fail('Saving a preference started audio.'),
          playVerifiedSmart: (_, _) =>
              fail('Saving a preference started audio.'),
          loadCatalogForTest: () async => catalog,
        );
      }

      Future<void> waitFor(Finder finder) async {
        await tester.runAsync(() async {
          for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 20));
          }
        });
        expect(
          finder,
          findsWidgets,
          reason: tester
              .widgetList<Text>(find.byType(Text))
              .map((item) => item.data)
              .join(' | '),
        );
      }

      Future<void> open(Widget child, String evidence) async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: child,
            ),
          );
        });
        await waitFor(find.text(evidence));
      }

      Future<void> tap(String label) async {
        final finder = find.text(label);
        await tester.scrollUntilVisible(
          finder,
          90,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(finder.hitTestable(), findsOneWidget);
        await tester.runAsync(() => tester.tap(finder.hitTestable()));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      Future<void> choose(String label) async {
        final dropdown = find.byType(DropdownButtonFormField<String>);
        await tester.ensureVisible(dropdown);
        await tester.pump();
        await tester.tap(dropdown);
        await tester.pumpAndSettle();
        final choice = find.text(label).hitTestable();
        expect(
          choice,
          findsOneWidget,
          reason: tester
              .widgetList<Text>(find.byType(Text))
              .map((item) => item.data)
              .join(' | '),
        );
        await tester.tap(choice);
        await tester.pumpAndSettle();
      }

      Future<FilledButton> playButton() async {
        final button = find.widgetWithText(
          FilledButton,
          'Play with these choices',
        );
        await tester.scrollUntilVisible(
          button,
          90,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pump();
        return tester.widget(button);
      }

      await open(session(offerA.functionId), 'Original (Full)');
      expect((await playButton()).onPressed, isNull);
      await choose('Short');
      expect((await playButton()).onPressed, isNotNull);
      await tap('Use as app default');
      await waitFor(find.text('App default saved. Nothing downloaded.'));
      expect(
        await tester.runAsync(
          () => SmartChoiceStore(root, offerA.assetId).load(),
        ),
        isNull,
      );

      await open(
        session(offerB.functionId),
        'Using the app default where available.',
      );
      expect(find.text('Short'), findsWidgets);
      expect((await playButton()).onPressed, isNotNull);
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isFalse,
      );
      await tester.runAsync(
        () =>
            SmartChoiceStore(root, offerB.assetId).save({'relaxation': 'skip'}),
      );
      await open(
        session(offerB.functionId),
        'This session has its own saved choices.',
      );
      expect(
        tester
            .widget<FormField<String>>(
              find.byType(DropdownButtonFormField<String>),
            )
            .initialValue,
        'skip',
      );
      await open(session(offerC.functionId), 'Original (Full)');
      expect(find.text('Using the app default where available.'), findsNothing);
      expect((await playButton()).onPressed, isNull);

      await open(
        session(offerD.functionId),
        'Using the app default where available.',
      );
      await choose('Original (Full)');
      expect((await playButton()).onPressed, isNull);
      await tap('Remember Original for this session');
      await waitFor(
        find.text(
          'Original saved for this session. Your app default is unchanged.',
        ),
      );
      await open(
        session(offerD.functionId),
        'This session has its own saved choices.',
      );
      expect((await playButton()).onPressed, isNull);
      await tap('Remove saved session choices');
      await waitFor(
        find.text(
          'Saved choices removed for this session. The app default applies where available.',
        ),
      );
      expect((await playButton()).onPressed, isNotNull);

      await open(SmartDefaultSettings(root: root), 'Relaxation: Short');
      await tap('Clear app default');
      await waitFor(
        find.text(
          'App default cleared. Individual session choices were not changed.',
        ),
      );
      await open(
        SmartDefaultSettings(root: root),
        'No app-wide choices are saved.',
      );
      await open(session(offerA.functionId), 'Original (Full)');
      expect((await playButton()).onPressed, isNull);
      await open(
        session(offerB.functionId),
        'This session has its own saved choices.',
      );
      expect(
        tester
            .widget<FormField<String>>(
              find.byType(DropdownButtonFormField<String>),
            )
            .initialValue,
        'skip',
      );
      expect(tester.takeException(), isNull);
    },
  );
}
