// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/custom_presentation.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/playback_copy.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/now_playing.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/quick_play.dart';
import 'package:ocf_preview/smart.dart';
import 'package:ocf_preview/smart_choice_store.dart';
import 'package:ocf_preview/smart_default_settings.dart';
import 'package:ocf_preview/smart_page.dart';

import 'offline_editions_test.dart' show firstBytes, recording;

class _EmptyLibrary extends ManagedLibrary {
  _EmptyLibrary(super.root);

  @override
  Future<List<LocalAudio>> list() async => [];
}

Widget _app(Locale locale, Widget page) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    ...GlobalMaterialLocalizations.delegates,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: page,
);

const _controlRows = [
  ('preparation', 'Transmutation Box', 'full', ['reminder']),
  ('relaxation', 'Relaxation', 'full', ['short']),
  ('resonant-tuning', 'Resonant Tuning', 'off', ['full', 'reminder']),
  ('energy-ball', 'Energy Ball', 'off', ['reminder']),
  ('affirmation', 'Affirmation', 'full', ['off', 'reminder']),
  ('return', 'Waking Return', 'full', ['short']),
];

void main() {
  const es = Locale('es');
  const ptBr = Locale('pt', 'BR');

  test(
    'all published Smart Play controls, options and shared clips resolve',
    () {
      final expected = {
        es: [
          'Caja de transmutación',
          'Relajación',
          'Afinación resonante',
          'Bola de energía',
          'Afirmación',
          'Retorno a la vigilia',
        ],
        ptBr: [
          'Caixa de transmutação',
          'Relaxamento',
          'Sintonia ressonante',
          'Bola de energia',
          'Afirmação',
          'Retorno à vigília',
        ],
      };
      for (final entry in expected.entries) {
        final words = PlaybackCopy(lookupAppLocalizations(entry.key));
        for (final (i, (id, english, original, options))
            in _controlRows.indexed) {
          final control = words.smartControl(id, english: english);
          expect(control, entry.value[i]);
          for (final option in [original, ...options]) {
            expect(words.smartOption(option), isNot(smartSlugLabel(option)));
          }
          for (final option in options.where((x) => x != 'off')) {
            expect(
              words.sharedSource('$id-$option'),
              '$control · ${words.smartOption(option)}',
            );
          }
        }
      }
      final english = PlaybackCopy(lookupAppLocalizations(const Locale('en')));
      for (final (id, title, original, _) in _controlRows) {
        expect(english.smartControl(id, english: title), title);
        expect(
          english.smartOriginal(original),
          'Original (${smartSlugLabel(original)})',
        );
      }
      expect(
        english.smartVerifySource('energy-ball-reminder'),
        'Verifying energy-ball-reminder…',
      );
    },
  );

  for (final locale in [es, ptBr]) {
    final isEs = locale == es;
    final copy = lookupAppLocalizations(locale);
    final words = PlaybackCopy(copy);
    final relaxation = isEs ? 'Relajación' : 'Relaxamento';
    final short = isEs ? 'Versión breve' : 'Versão curta';

    testWidgets(
      '${locale.toLanguageTag()} Smart choices dropdown, default, and retry',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 920));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync('ocf-smart-locale');
        addTearDown(() => root.deleteSync(recursive: true));
        final offer = recording('1', firstBytes);
        final loaded = Completer<SmartCatalog>();
        final catalog = SmartCatalog('fixture', {}, {
          offer.functionId: {
            'controls': [
              for (final (id, label, original, options) in _controlRows)
                {
                  'control': id,
                  'name': label,
                  'original': original,
                  'options': {
                    for (final option in options) option: <String, dynamic>{},
                  },
                },
            ],
          },
        });
        final retryCatalog = Completer<SmartCatalog>();
        var loadCount = 0;
        await tester.pumpWidget(
          _app(
            locale,
            SmartPage(
              root: root,
              offer: offer,
              displayTitle: (_) => 'Título localizado',
              onStarted: (_, _, {metadataToken, temporary}) =>
                  fail('Changing choices should not start playback.'),
              playVerifiedSmart: (_, _) => fail('Should not start audio.'),
              loadCatalogForTest: () =>
                  loadCount++ == 0 ? loaded.future : retryCatalog.future,
            ),
          ),
        );
        expect(find.text(words.smartLoading), findsOneWidget);
        loaded.completeError(const FormatException('fixture'));
        await tester.pumpAndSettle();
        expect(find.text(words.smartVerifyFailed), findsOneWidget);
        await tester.tap(find.text(words.smartRetry));
        await tester.pump();
        expect(find.text(words.smartLoading), findsOneWidget);
        await tester.runAsync(() async {
          retryCatalog.complete(catalog);
          for (
            var i = 0;
            i < 100 && find.text(relaxation).evaluate().isEmpty;
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 20));
          }
        });
        expect(find.text('Smart Play: Título localizado'), findsOneWidget);
        expect(find.text(relaxation), findsOneWidget);
        expect(find.text('Relaxation'), findsNothing);
        final second = find.byType(DropdownButtonFormField<String>).at(1);
        await tester.tap(second);
        await tester.pumpAndSettle();
        expect(find.text(short), findsOneWidget);
        await tester.tap(find.text(short).last);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text(copy.smartDefaultUse), 220);
        await tester.runAsync(() async {
          await tester.tap(find.text(copy.smartDefaultUse));
          for (
            var i = 0;
            i < 100 && find.text(copy.smartDefaultSaved).evaluate().isEmpty;
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 20));
          }
          expect(await SmartChoiceStore.appDefault(root).load(), {
            'relaxation': 'short',
          });
        });
        expect(find.text(copy.smartDefaultSaved), findsOneWidget);
        await tester.runAsync(() async {
          await tester.pumpWidget(
            _app(locale, SmartDefaultSettings(root: root)),
          );
          for (
            var i = 0;
            i < 100 && find.text('$relaxation: $short').evaluate().isEmpty;
            i++
          ) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 20));
          }
        });
        expect(find.text('$relaxation: $short'), findsOneWidget);
        expect(find.text('Relaxation: Short'), findsNothing);
      },
    );

    testWidgets(
      '${locale.toLanguageTag()} Quick Play routes to localized preset search',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 860));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync('ocf-quick-locale');
        addTearDown(() => root.deleteSync(recursive: true));
        final queue = QuickPresetDownloads(android: false);
        addTearDown(queue.dispose);
        final catalog = (await tester.runAsync(loadQuickPlayFocusBeds))!;
        final english = lookupAppLocalizations(const Locale('en'));
        expect(
          catalog.map((bed) => bed.displayTitle(english)),
          catalog.map((bed) => bed.title),
        );
        for (final bed in catalog) {
          final id = bed.preset?.id;
          if (id == null || id == 'focus-3') continue;
          expect(bed.displayTitle(copy), isNot(bed.title), reason: id);
        }
        final concentration = catalog.singleWhere(
          (bed) => bed.preset?.id == 'concentration',
        );
        expect(
          concentration.displaySelectionTitle(copy, 'My preset'),
          'My preset',
        );
        expect(
          concentration.displaySelectionTitle(english, concentration.title),
          concentration.title,
        );
        await tester.pumpWidget(
          _app(
            locale,
            QuickPlayPage(
              media: const [],
              focusPicker: (choose) => OfficialFocusBedButton(
                library: _EmptyLibrary(root),
                load: () async => catalog,
                pickerLabel: copy.quickPresetPicker,
                searchable: true,
                quickDownloads: queue,
                onSelected: (bed, audio) => choose(audio, bed: bed),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final start = find.text(copy.quickStart);
        await tester.scrollUntilVisible(start, 140, scrollable: find.byType(Scrollable).first);
        await tester.ensureVisible(start);
        await tester.pumpAndSettle();
        await tester.tap(start.hitTestable());
        await tester.pumpAndSettle();
        final validation = find.text(copy.quickChooseSource);
        if (validation.evaluate().isEmpty) {
          await tester.scrollUntilVisible(validation, 140, scrollable: find.byType(Scrollable).first);
        }
        expect(validation, findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(copy.quickEndAt),
          140,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text(copy.quickEndAt));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text(copy.quickPickTime),
          140,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text(copy.quickPickTime));
        await tester.pumpAndSettle();
        final time = find.byType(TimePickerDialog);
        expect(time, findsOneWidget);
        final dialogCopy = MaterialLocalizations.of(tester.element(time));
        expect(find.text(dialogCopy.timePickerDialHelpText), findsOneWidget);
        expect(dialogCopy.timePickerDialHelpText, isNot('Select time'));
        await tester.tap(find.text(dialogCopy.cancelButtonLabel));
        await tester.pumpAndSettle();
        final primaryPresets = find.descendant(
          of: find.byKey(const ValueKey('quick-primary-source')),
          matching: find.widgetWithText(OutlinedButton, copy.audioSourcePresets),
        );
        await tester.scrollUntilVisible(
          primaryPresets,
          -140,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(primaryPresets);
        await tester.pumpAndSettle();
        await tester.tap(primaryPresets.hitTestable());
        await tester.pumpAndSettle();
        final catalogPicker = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(copy.quickPresetPicker),
        );
        await tester.ensureVisible(catalogPicker);
        await tester.tap(catalogPicker.hitTestable());
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'concentra');
        await tester.pumpAndSettle();
        final name = isEs
            ? 'Concentración · Farfield'
            : 'Concentração · Farfield';
        expect(find.text(name), findsOneWidget);
        expect(find.text('Concentration · Farfield'), findsNothing);
        await tester.enterText(find.byType(TextField), 'Focus 12');
        await tester.pumpAndSettle();
        expect(find.text('Focus 12 · Farfield'), findsOneWidget);
        expect(find.text('Focus 12 · Variante MSS · Farfield'), findsOneWidget);
      },
    );

    testWidgets(
      '${locale.toLanguageTag()} Now Playing details preserve user titles',
      (tester) async {
        final mix = MixDraft()..repeats[0] = true;
        mix.muted[3] = true;
        final session = CustomPresentation.fromMix('Personal title', mix, [
          LocalAudio(
            'a' * 64,
            'wav',
            'My unmodified source',
            MediaRole.ambience,
            40,
          ),
          null,
          null,
        ], 95);
        await tester.pumpWidget(
          _app(
            locale,
            Scaffold(
              body: NowPlayingPanel(
                title: session.title,
                mode: copy.customMix,
                paused: true,
                preparing: false,
                remaining: 60,
                volume: 1,
                onVolume: (_) {},
                onToggle: () {},
                onStop: () {},
                onNewSession: () {},
                details: session.layersFor(copy),
              ),
            ),
          ),
        );
        await tester.scrollUntilVisible(find.text(copy.playerDetails), 160);
        await tester.tap(find.text(copy.playerDetails));
        await tester.pumpAndSettle();
        expect(find.text('Personal title'), findsOneWidget);
        expect(
          find.text(
            isEs
                ? 'Fondo: My unmodified source · se repite'
                : 'Fundo: My unmodified source · em repetição',
          ),
          findsOneWidget,
        );
        expect(
          find.text('Background: My unmodified source · loops'),
          findsNothing,
        );
        expect(find.byTooltip(copy.playerResume), findsOneWidget);
      },
    );
  }
}
