// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show SemanticsAction;

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/level_slider.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/playback_copy.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

void main() {
  test('English local action and all timer choices stay exact', () {
    final words = PlaybackCopy(lookupAppLocalizations(_locales.first));
    expect(words.localPlay, 'Play');
    expect(words.localSleepTimer, 'Sleep timer');
    expect(words.localNoiseColor, 'Sound type');
    expect(
      [
        for (final seconds in [
          0,
          10,
          60,
          300,
          900,
          1800,
          3600,
          10800,
          28800,
          1,
          123,
        ])
          words.localTimerChoice(seconds),
      ],
      [
        'Off',
        '10 seconds (test)',
        '1 minute',
        '5 minutes',
        '15 minutes',
        '30 minutes',
        '1 hour',
        '3 hours',
        '8 hours',
        '1 seconds',
        '123 seconds',
      ],
    );
  });

  for (final locale in _locales) {
    final copy = lookupAppLocalizations(locale);
    final words = PlaybackCopy(copy);
    testWidgets(
      '${locale.toLanguageTag()}: Library WAV and Create open localized local controls',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 840));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync(
          'ocf-local-playback-locale',
        );
        addTearDown(() => root.deleteSync(recursive: true));
        final welcome = LocalWelcomeStore(root: root);
        final stereoTip = LocalStereoPromptStore(root: root);
        const title = 'Retained WAV Ω';
        await tester.runAsync(() async {
          final blob = await rootBundle.load(
            'assets/starter/stereo-reference.wav',
          );
          final wav = blob.buffer.asUint8List(
            blob.offsetInBytes,
            blob.lengthInBytes,
          );
          final item = LocalAudio(
            sha256.convert(wav).toString(),
            'wav',
            title,
            MediaRole.ambience,
            5,
          );
          final media = Directory('${root.path}/media')..createSync();
          File('${media.path}/${item.key}').writeAsBytesSync(wav);
          File('${media.path}/${item.key}.json')
              .writeAsStringSync(jsonEncode(item.toJson()));
          await welcome.dismiss();
          await stereoTip.dismiss();
          final page = ListeningPage(
            openLibrary: () async => ManagedLibrary(root),
            welcome: welcome,
            stereoPrompt: stereoTip,
            themeMode: ThemeMode.system,
            onThemeChanged: null,
          );
          await tester.pumpWidget(
            MaterialApp(
              locale: locale,
              supportedLocales: _locales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!,
              ),
              home: page,
            ),
          );
          final ready = find.widgetWithText(FilledButton, copy.browseOfficial);
          for (var i = 0; i < 100; i++) {
            if (ready.evaluate().isNotEmpty &&
                tester.widget<FilledButton>(ready).onPressed != null)
              break;
            await Future<void>.delayed(const Duration(milliseconds: 15));
            await tester.pump();
          }
          expect(tester.widget<FilledButton>(ready).onPressed, isNotNull);
        });
        Future<void> reveal(Finder finder, [double delta = 250]) async {
          await tester.scrollUntilVisible(
            finder,
            delta,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
        }

        await tester.tap(find.text(copy.tabLibrary).last);
        await tester.pumpAndSettle();
        await reveal(find.text(title));
        await tester.tap(find.text(title).hitTestable());
        await tester.pumpAndSettle();
        expect(find.widgetWithText(AppBar, copy.localPlayback), findsOneWidget);
        await reveal(find.text(words.localSource));
        expect(find.text(title), findsWidgets);
        final source = find.byType(DropdownButtonFormField<String>);
        await reveal(source);
        await tester.tap(source.hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.text(words.localGenerated).last);
        await tester.pumpAndSettle();
        await reveal(find.text(words.localNoiseColor));
        final noise = find.byWidgetPredicate(
          (widget) =>
              widget is DropdownButtonFormField &&
              widget.decoration.labelText == words.localNoiseColor,
        );
        await reveal(noise);
        await tester.tap(noise.hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.quickBrownNoise).last);
        await tester.pumpAndSettle();
        for (final label in [copy.quickRain, copy.quickOcean]) {
          await reveal(noise);
          await tester.tap(noise.hitTestable());
          await tester.pumpAndSettle();
          await tester.tap(find.text(label).last);
          await tester.pumpAndSettle();
          expect(find.text(label), findsWidgets);
        }
        await reveal(find.text(words.localSleepTimer));
        expect(find.text(words.localOff), findsOneWidget);
        final timer = find.byType(DropdownButtonFormField<int>);
        await reveal(timer);
        await tester.tap(timer.hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.playerMinutes(15)).last);
        await tester.pumpAndSettle();
        await reveal(find.text(copy.playerTimerHelp));
        expect(find.text(copy.playerTimerHelp), findsOneWidget);
        await reveal(find.byType(LevelSlider));
        expect(find.text(copy.playerLevel('40%')), findsOneWidget);
        final semantics = tester.ensureSemantics();
        try {
          await tester.pump();
          final volume = tester
              .getSemantics(find.bySemanticsLabel(copy.playerVolume))
              .getSemanticsData();
          expect(volume.value, copy.playerPercentSpoken(40));
          expect(volume.hasAction(SemanticsAction.increase), isTrue);
          expect(volume.hasAction(SemanticsAction.decrease), isTrue);
        } finally {
          semantics.dispose();
        }
        await reveal(find.text(copy.playerVolumeHelp));
        expect(find.text(copy.playerVolumeHelp), findsOneWidget);
        final play = find.widgetWithText(FilledButton, words.localPlay);
        await reveal(play);
        expect(tester.widget<FilledButton>(play).onPressed, isNotNull);
        await tester.tap(
          find.byTooltip(copy.backToDestination(copy.tabLibrary)),
        );
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        await tester.tap(find.text(copy.tabCreate).last);
        await tester.pumpAndSettle();
        await reveal(find.text(copy.playLocal));
        await tester.tap(find.text(copy.playLocal));
        await tester.pumpAndSettle();
        expect(find.widgetWithText(AppBar, copy.localPlayback), findsOneWidget);
        // The same setup storage key restores its former (lower) scroll offset.
        await reveal(find.text(words.localSleepTimer), -180);
        expect(find.text(copy.playerMinutes(15)), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
      skip: Platform.environment['OCF_TEST_NATIVE_LAYOUT'] != '1',
    );
  }
}
