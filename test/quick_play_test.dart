// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/app_localizations_en.dart';
import 'package:ocf_preview/l10n/app_localizations_fr.dart';
import 'package:ocf_preview/level_slider.dart';
import 'package:ocf_preview/l10n/app_localizations_es.dart';
import 'package:ocf_preview/l10n/app_localizations_pt.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/quick_play.dart';

final _focus = LocalAudio(
  'a' * 64,
  'flac',
  'Focus 12 · Farfield',
  MediaRole.signalBed,
  1200,
);
final _file = LocalAudio(
  'b' * 64,
  'wav',
  'Short file',
  MediaRole.completeRecording,
  7.25,
);

class _ObservedFile extends QuickPlayFileLease {
  _ObservedFile() : super.readOnly(_file, '/synthetic.wav');
  int closes = 0;

  @override
  Future<void> close() async => closes++;
}

Finder _sourceAction(String label, {bool background = false}) =>
    find.descendant(
      of: find.byKey(
        ValueKey(
          background ? 'quick-background-source' : 'quick-primary-source',
        ),
      ),
      matching: find.text(label),
    );
Future<void> _tapQuick(
  WidgetTester tester,
  Finder finder, {
  bool settle = true,
}) async {
  if (finder.evaluate().isEmpty) {
    try {
      await tester.scrollUntilVisible(
        finder,
        180,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 20,
      );
    } on StateError {
      await tester.scrollUntilVisible(
        finder,
        -180,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 40,
      );
    }
  }
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  if (settle)
    await tester.pumpAndSettle();
  else
    await tester.pump();
}

void main() {
  testWidgets(
    'staged picker selection is released on Back, including late result',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 830));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final ready = _ObservedFile();
      final lateResult = _ObservedFile();
      final pending = Completer<QuickPlayFileLease?>();
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push<QuickPlayRequest>(
                MaterialPageRoute(
                  builder: (_) => QuickPlayPage(
                    media: [_file],
                    focusPicker: (_) => const SizedBox(),
                    pickExternalAudio: () async => switch (++calls) {
                      1 => ready,
                      2 => null,
                      _ => await pending.future,
                    },
                  ),
                ),
              ),
              child: const Text('Open Quick Play'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Quick Play'));
      await tester.pumpAndSettle();
      final open = _sourceAction('Choose file');
      await _tapQuick(tester, open);
      await _tapQuick(
        tester,
        open,
      ); // Picker cancel must keep the previous selection.
      expect(ready.closes, 0);
      await _tapQuick(tester, open, settle: false);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(ready.closes, 1);
      pending.complete(lateResult);
      await tester.pumpAndSettle();
      expect(lateResult.closes, 1);
    },
  );

  testWidgets(
    'Quick Play file choice returns to previous screen and releases an actual Apple private lease',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 830));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-apple-quick-ui-');
      addTearDown(() => root.deleteSync(recursive: true));
      final source = File('${root.path}/external.wav')
        ..writeAsBytesSync([1, 2, 3]);
      final library = ManagedLibrary(root);
      late QuickPlayFileLease lease;
      await tester.runAsync(() async {
        lease = await library.quickPlayMacOSScopedFile(
          source,
          'Selected.wav',
          inspect: (_) async => 4,
        );
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push<QuickPlayRequest>(
                MaterialPageRoute(
                  builder: (_) => QuickPlayPage(
                    media: const [],
                    focusPicker: (_) => const SizedBox(),
                    pickExternalAudio: () async => lease,
                  ),
                ),
              ),
              child: const Text('Open Quick Play'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Quick Play'));
      await tester.pumpAndSettle();
      await _tapQuick(tester, _sourceAction('Choose file'));
      expect(find.text('Selected.wav'), findsOneWidget);
      expect(File(lease.path).existsSync(), isTrue);
      await tester.runAsync(() async {
        await tester.pageBack();
        await tester.pumpAndSettle();
        for (var i = 0; i < 40 && await File(lease.path).exists(); ++i) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(await File(lease.path).exists(), isFalse);
        expect(await source.readAsBytes(), [1, 2, 3]);
        expect(await library.list(), isEmpty);
      });
    },
  );

  test(
    'Quick Play describes the selected layer without changing the source',
    () {
      final copy = AppLocalizationsEn();
      const names = [
        'No background',
        'Pink noise',
        'Brown noise',
        'White noise',
        'Rain',
        'Ocean surf',
        'Slow stereo-sweeping pink noise',
        'Rain (field recording, stereo)',
        'Ocean (field recording, stereo)',
        'Sea (field recording, mono)',
        'Custom background audio',
      ];
      for (final (background, name) in QuickBackground.values.indexed.map(
        (entry) => (entry.$2, names[entry.$1]),
      )) {
        expect(background.label(copy), name);
        expect(
          background.appendTo(copy.quickPlay, copy),
          background == QuickBackground.none
              ? 'Quick Play'
              : 'Quick Play · $name',
        );
      }
      for (final locale in [AppLocalizationsEs(), AppLocalizationsPtBr()]) {
        expect(
          QuickBackground.rain.appendTo(locale.quickPlay, locale),
          '${locale.quickPlay} · ${locale.quickRain}',
        );
        expect(
          QuickBackground.ocean.appendTo(locale.playing, locale),
          '${locale.playing} · ${locale.quickOcean}',
        );
      }
    },
  );

  for (final variant in [
    (const Locale('en'), AppLocalizationsEn()),
    (const Locale('es'), AppLocalizationsEs()),
    (const Locale('pt'), AppLocalizationsPt()),
    (const Locale('pt', 'BR'), AppLocalizationsPtBr()),
    (const Locale('fr'), AppLocalizationsFr()),
  ]) {
    testWidgets('Quick Play accessible independent levels in ${variant.$1}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(350, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final copy = variant.$2;
      await tester.pumpWidget(
        MaterialApp(
          locale: variant.$1,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: QuickPlayPage(
            media: [_file],
            focusPicker: (_) => const SizedBox(),
          ),
        ),
      );
      final key = find.byKey(const ValueKey('quick-primary-level'));
      expect(key, findsNothing);
      await _tapQuick(
        tester,
        _sourceAction(copy.audioSourcePresets, background: true),
      );
      await _tapQuick(tester, find.text(copy.quickPinkNoise).last);
      await tester.ensureVisible(key);
      expect(tester.widget<LevelSlider>(key).label, copy.quickFocusBedVolume);
      expect(tester.widget<LevelSlider>(key).value, 1);
      await _tapQuick(tester, _sourceAction(copy.audioSourceLibrary));
      await _tapQuick(tester, find.text(_file.title).last);
      await tester.ensureVisible(key);
      expect(tester.widget<LevelSlider>(key).label, copy.quickSourceVolume);
      expect(tester.takeException(), isNull);
    });
  }

  test('duration bounds and intended next wall time, including midnight', () {
    expect(quickPlayDurationSeconds('2', '30'), 9000);
    expect(quickPlayDurationSeconds('24', '0'), 86400);
    for (final (hours, minutes) in [
      ('24', '1'),
      ('', '0'),
      ('0', '0'),
      ('1', '60'),
      ('-1', '30'),
    ]) {
      expect(quickPlayDurationSeconds(hours, minutes), isNull);
    }
    expect(
      nextQuickPlayEnd(DateTime(2026, 12, 31, 23, 50), 0, 5),
      DateTime(2027, 1, 1, 0, 5),
    );
    expect(
      nextQuickPlayEnd(DateTime(2026, 12, 31, 16, 15), 18, 0),
      DateTime(2026, 12, 31, 18),
    );
  });

  test(
    'New York clock changes choose the next real minute within 24 hours',
    () {
      final beforeFirst = DateTime.utc(2027, 11, 7, 5, 15).toLocal();
      final between = DateTime.utc(2027, 11, 7, 5, 45).toLocal();
      expect(between.timeZoneOffset, const Duration(hours: -4));
      expect(
        nextQuickPlayEnd(beforeFirst, 1, 30)?.toUtc(),
        DateTime.utc(2027, 11, 7, 5, 30),
      );
      expect(
        nextQuickPlayEnd(between, 1, 30)?.toUtc(),
        DateTime.utc(2027, 11, 7, 6, 30),
      );
      final beforeFall = DateTime.utc(2027, 11, 6, 7, 1).toLocal();
      expect(nextQuickPlayEnd(beforeFall, 3, 0), isNull);
      final beforeSpring = DateTime.utc(2027, 3, 14, 6, 59).toLocal();
      expect(nextQuickPlayEnd(beforeSpring, 2, 30), isNull);
      expect(
        nextQuickPlayEnd(beforeSpring, 3, 0)?.toUtc(),
        DateTime.utc(2027, 3, 14, 7),
      );
    },
    skip: Platform.environment['TZ'] != 'America/New_York',
  );

  testWidgets(
    'two-hour Focus 12 + pink noise returns an unsaved loop request',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      QuickPlayRequest? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<QuickPlayRequest>(
                  MaterialPageRoute(
                    builder: (_) => QuickPlayPage(
                      media: [_file],
                      focusPicker: (select) => OutlinedButton(
                        onPressed: () => select(_focus),
                        child: const Text('Choose Focus 12'),
                      ),
                      pickExternalAudio: () async => null,
                    ),
                  ),
                );
              },
              child: const Text('Open Quick Play'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Quick Play'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Eyes Open'), findsNothing);
      await _tapQuick(tester, find.text('Start playback'));
      final missing = find.text('Choose a Focus bed or an audio file first.');
      if (missing.evaluate().isEmpty)
        await tester.scrollUntilVisible(
          missing,
          180,
          scrollable: find.byType(Scrollable).first,
        );
      expect(missing, findsOneWidget);
      await _tapQuick(tester, _sourceAction('Presets'));
      await _tapQuick(tester, find.text('Choose Focus 12'));
      await _tapQuick(tester, _sourceAction('Presets', background: true));
      await _tapQuick(tester, find.text('Pink noise').last);
      final sourceLevel = find.byKey(const ValueKey('quick-primary-level'));
      final backgroundLevel = find.byKey(
        const ValueKey('quick-background-level'),
      );
      expect(tester.widget<LevelSlider>(sourceLevel).value, 1.0);
      expect(tester.widget<LevelSlider>(backgroundLevel).value, .25);
      await tester.ensureVisible(sourceLevel);
      tester.widget<LevelSlider>(sourceLevel).onChanged!(.4);
      await tester.pumpAndSettle();
      expect(tester.widget<LevelSlider>(sourceLevel).value, .4);
      expect(tester.widget<LevelSlider>(backgroundLevel).value, .25);
      final hours = find.widgetWithText(TextField, 'Hours');
      await tester.ensureVisible(hours);
      await tester.enterText(hours, '2');
      await tester.pumpAndSettle();
      await _tapQuick(tester, find.text('Start playback'));
      expect(result?.source, same(_focus));
      expect(result?.background, QuickBackground.pink);
      expect(result?.nativeGains, [.4, 0.0, 0.0, .25]);
      expect(result?.isFocusSource, isTrue);
      expect(result?.loop, isTrue);
      expect(result?.audioTimeLimit, 7200);
    },
  );

  testWidgets('until stopped sends an untimed loop without a fade', (
    tester,
  ) async {
    QuickPlayRequest? result;
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<QuickPlayRequest>(
                MaterialPageRoute(
                  builder: (_) => QuickPlayPage(
                    media: [_file],
                    focusPicker: (select) => OutlinedButton(
                      onPressed: () => select(_focus),
                      child: const Text('Choose Focus 12'),
                    ),
                    pickExternalAudio: () async => null,
                  ),
                ),
              );
            },
            child: const Text('Open Quick Play'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Quick Play'));
    await tester.pumpAndSettle();
    await _tapQuick(tester, _sourceAction('Presets'));
    await _tapQuick(tester, find.text('Choose Focus 12'));
    final untilStopped = find.text('Until stopped');
    await tester.ensureVisible(untilStopped);
    await tester.tap(untilStopped);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Hours'), findsNothing);
    expect(find.text('Choose an end time'), findsNothing);
    await _tapQuick(tester, find.text('Loop audio'));
    expect(untilStopped, findsNothing);
    expect(find.widgetWithText(TextField, 'Hours'), findsOneWidget);
    await _tapQuick(tester, find.text('Loop audio'));
    await tester.ensureVisible(untilStopped);
    await tester.tap(untilStopped);
    await tester.pumpAndSettle();
    await _tapQuick(tester, find.text('Start playback'));
    expect(result?.source, same(_focus));
    expect(result?.loop, isTrue);
    expect(result?.durationSeconds, isNull);
    expect(result?.endAt, isNull);
    expect(result?.audioTimeLimit, 0);
    expect(result?.audioFadeSeconds, 0);
  });

  testWidgets('a file can play once with ocean until the chosen wall time', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 830));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    QuickPlayRequest? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<QuickPlayRequest>(
                MaterialPageRoute(
                  builder: (_) => QuickPlayPage(
                    media: const [],
                    focusPicker: (_) => const SizedBox(),
                    pickExternalAudio: () async =>
                        QuickPlayFileLease.readOnly(_file, '/unused.wav'),
                    now: () => DateTime(2026, 12, 17, 20, 0),
                    pickTime: (_, _) async =>
                        const TimeOfDay(hour: 21, minute: 30),
                  ),
                ),
              );
            },
            child: const Text('Open Quick Play'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Quick Play'));
    await tester.pumpAndSettle();
    await _tapQuick(tester, _sourceAction('Choose file'));
    await _tapQuick(tester, find.text('Loop audio'));
    await _tapQuick(tester, _sourceAction('Presets', background: true));
    await _tapQuick(tester, find.text('Ocean surf').last);
    await _tapQuick(tester, find.text('End at a time'));
    await _tapQuick(tester, find.text('Choose an end time'));
    await _tapQuick(tester, find.text('Start playback'));
    expect(result?.source, same(_file));
    expect(result?.externalFile?.path, '/unused.wav');
    expect(result?.loop, isFalse);
    expect(result?.endAt, DateTime(2026, 12, 17, 21, 30));
    expect(result?.audioTimeLimit, 7.25);
    expect(result?.background.asset, 'assets/ambience/ocean-surf.flac');
    expect(result?.nativeGains, [1.0, .25, 0.0, 0.0]);
    expect(result?.isFocusSource, isFalse);
  });
}
