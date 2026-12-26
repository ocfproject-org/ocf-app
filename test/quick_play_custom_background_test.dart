// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/level_slider.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/quick_play.dart';

const source = LocalAudio(
  'source',
  'wav',
  'Fixture source',
  MediaRole.signalBed,
  4,
);
const background = LocalAudio(
  'background',
  'wav',
  'Fixture background',
  MediaRole.ambience,
  1,
);

class _Lease extends QuickPlayFileLease {
  _Lease(LocalAudio audio) : super.readOnly(audio, '/fixture.wav');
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
void main() {
  test('custom stereo file and source use independent gains and loops, even same Library file', () {
    final request = QuickPlayRequest(
      source: source,
      loop: true,
      background: QuickBackground.customFile,
      backgroundFile: source,
      backgroundGain: 1,
      primaryGain: .25,
      durationSeconds: 3600,
      endAt: null,
    );
    expect(request.customBackground, same(source));
    expect(request.hasFileBackground, isTrue);
    expect(request.repeatFileBackground, isTrue);
    expect(request.nativeGains, [.25, 1, 0, 0]);
    expect(request.audioTimeLimit, 3600);
    final once = QuickPlayRequest(
      source: source,
      loop: false,
      background: QuickBackground.customFile,
      backgroundFile: background,
      loopBackground: false,
      backgroundGain: 1,
      primaryGain: .25,
      durationSeconds: 3600,
      endAt: null,
    );
    expect(once.repeatFileBackground, isFalse);
    expect(once.audioTimeLimit, 4);
    expect(once.nativeGains, [.25, 1, 0, 0]);
    final disabled = QuickPlayRequest(
      source: source,
      loop: true,
      background: QuickBackground.none,
      primaryGain: 0,
      backgroundGain: 1,
      durationSeconds: null,
      endAt: null,
    );
    expect(disabled.hasBackground, isFalse);
    expect(disabled.repeatFileBackground, isFalse);
    expect(disabled.nativeGains, [1, 0, 0, 0]);
  });

  test('Only the app-local subtitle identifies the custom background', () {
    const title = 'SyntheticBackgroundPrivateName-QA.wav';
    for (final locale in const [
      Locale('en'),
      Locale('es'),
      Locale('pt'),
      Locale('pt', 'BR'),
      Locale('fr'),
    ]) {
      final copy = lookupAppLocalizations(locale);
      final custom = QuickBackground.customFile;
      expect(
        custom.appendTo(copy.quickPlay, copy, customTitle: title),
        '${copy.quickPlay} · $title',
      );
      expect(
        custom.systemSubtitle(copy.quickPlay, copy),
        '${copy.quickPlay} · ${copy.quickCustomBackground}',
      );
      expect(
        custom.systemSubtitle(copy.quickPlay, copy),
        isNot(contains(title)),
      );
      expect(
        QuickBackground.rain.systemSubtitle(copy.quickPlay, copy),
        '${copy.quickPlay} · ${copy.quickRain}',
      );
      expect(
        QuickBackground.none.systemSubtitle(copy.quickPlay, copy),
        copy.quickPlay,
      );
    }
  });

  for (final locale in const [
    Locale('en'),
    Locale('es'),
    Locale('pt'),
    Locale('pt', 'BR'),
    Locale('fr'),
  ]) {
    testWidgets('Custom background route labels/loop/clear in $locale', (
      tester,
    ) async {
      final copy = lookupAppLocalizations(locale);
      await tester.binding.setSurfaceSize(const Size(365, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      QuickPlayRequest? result;
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<QuickPlayRequest>(
                  MaterialPageRoute(
                    builder: (_) => QuickPlayPage(
                      media: [source, background],
                      focusPicker: (choose) => TextButton(
                        onPressed: () => choose(source),
                        child: const Text('Fixture picker'),
                      ),
                      pickExternalAudio: () async => null,
                    ),
                  ),
                );
              },
              child: const Text('Open test route'),
            ),
          ),
        ),
      );
      Future<void> tap(Finder finder) async {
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
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Open test route'));
      await tap(_sourceAction(copy.audioSourcePresets));
      await tap(find.text('Fixture picker'));
      // A custom background cannot become selected without actual audio.
      expect(find.byKey(const ValueKey('quick-primary-level')), findsNothing);
      await tap(_sourceAction(copy.audioSourceLibrary, background: true));
      await tap(find.text(background.title).last);
      expect(
        _sourceAction(copy.audioSourceRemove, background: true),
        findsOneWidget,
      );
      await tap(_sourceAction(copy.audioSourceRemove, background: true));
      expect(
        _sourceAction(copy.audioSourceRemove, background: true),
        findsNothing,
      );
      expect(find.byKey(const ValueKey('quick-primary-level')), findsNothing);
      await tap(_sourceAction(copy.audioSourceLibrary, background: true));
      // Intentionally choose the same saved source as both main and background.
      await tap(find.text(source.title).last);
      await tap(find.text(copy.quickUntilStopped));
      final loop = find.widgetWithText(
        SwitchListTile,
        copy.quickLoopBackground,
      );
      await tester.ensureVisible(loop);
      expect(tester.widget<SwitchListTile>(loop).value, isTrue);
      await tap(loop);
      expect(tester.widget<SwitchListTile>(loop).value, isFalse);
      final primaryLevel = find.byKey(const ValueKey('quick-primary-level'));
      final backgroundLevel = find.byKey(
        const ValueKey('quick-background-level'),
      );
      if (primaryLevel.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          primaryLevel,
          -180,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tester.ensureVisible(primaryLevel);
      expect(tester.widget<LevelSlider>(primaryLevel).value, 1);
      tester.widget<LevelSlider>(primaryLevel).onChanged!(.25);
      await tester.pumpAndSettle();
      if (backgroundLevel.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          backgroundLevel,
          180,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tester.ensureVisible(backgroundLevel);
      tester.widget<LevelSlider>(backgroundLevel).onChanged!(1);
      await tester.pumpAndSettle();
      await tap(find.text(copy.quickStart));
      expect(result?.source, same(source));
      expect(result?.customBackground, same(source));
      expect(result?.nativeGains, [.25, 1, 0, 0]);
      expect(result?.repeatFileBackground, isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Both direct picker leases transfer independently; cancel and clear release only selected background',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final primary = _Lease(source),
          first = _Lease(background),
          replacement = _Lease(background),
          finalBackground = _Lease(background);
      final selections = <QuickPlayFileLease?>[
        primary,
        first,
        null,
        replacement,
        finalBackground,
      ];
      var count = 0;
      QuickPlayRequest? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<QuickPlayRequest>(
                  MaterialPageRoute(
                    builder: (_) => QuickPlayPage(
                      media: [source, background],
                      focusPicker: (_) => const SizedBox(),
                      pickExternalAudio: () async => selections[count++],
                    ),
                  ),
                );
              },
              child: const Text('Open test route'),
            ),
          ),
        ),
      );
      Future<void> tap(String label, {bool last = false}) async {
        final finder = last ? find.text(label).last : find.text(label);
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap('Open test route');
      Future<void> chooseFile(bool background) async {
        final target = _sourceAction('Choose file', background: background);
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await chooseFile(false);
      await chooseFile(true);
      await chooseFile(true); // cancel
      expect(first.closes, 0);
      expect(primary.closes, 0);
      await chooseFile(true); // replace
      expect(first.closes, 1);
      expect(primary.closes, 0);
      final clear = _sourceAction('Remove audio', background: true);
      await tester.ensureVisible(clear);
      await tester.pumpAndSettle();
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(replacement.closes, 1);
      expect(primary.closes, 0);
      await chooseFile(true);
      await tap('Start playback');
      expect(result?.externalFile, same(primary));
      expect(result?.backgroundExternalFile, same(finalBackground));
      expect(primary.closes, 0);
      expect(finalBackground.closes, 0);
      await primary.close();
      await finalBackground.close();
      expect(primary.closes, 1);
      expect(finalBackground.closes, 1);
    },
  );

  testWidgets(
    'identical transient lease shared by both sources is retired exactly once',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final lease = _Lease(source);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => QuickPlayPage(
                    media: const [],
                    focusPicker: (_) => const SizedBox(),
                    pickExternalAudio: () async => lease,
                  ),
                ),
              ),
              child: const Text('Open test route'),
            ),
          ),
        ),
      );
      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Open test route'));
      await tap(_sourceAction('Choose file'));
      await tap(_sourceAction('Choose file', background: true));
      await tap(_sourceAction('Remove audio', background: true));
      expect(lease.closes, 0);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(lease.closes, 1);
    },
  );

  testWidgets(
    'Late custom chooser result after route cancellation is released',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final late = Completer<QuickPlayFileLease?>();
      final file = _Lease(background);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(
                  builder: (_) => QuickPlayPage(
                    media: [],
                    focusPicker: (_) => const SizedBox(),
                    pickExternalAudio: () => late.future,
                  ),
                ),
              ),
              child: const Text('Open test route'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open test route'));
      await tester.pumpAndSettle();
      final chooser = _sourceAction('Choose file', background: true);
      await tester.ensureVisible(chooser);
      await tester.tap(chooser);
      await tester.pump();
      await tester.pageBack();
      await tester.pumpAndSettle();
      late.complete(file);
      await tester.pumpAndSettle();
      expect(file.closes, 1);
    },
  );

  test('Android, iOS, and macOS can hold two owned transient layers and close either independently', () async {
    final root = await Directory.systemTemp.createTemp('ocf-dual-quick-');
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final original = await File('${root.path}/original.wav')
        .writeAsBytes([42, 9]);
    Future<double> inspect(String path) async =>
        (await File(path).length()) > 0 ? 4 : 0;
    final android = await Directory('${root.path}/intake').create();
    final ios = await Directory('${root.path}/apple-intake').create();
    Future<QuickPlayFileLease> androidLease(int i) async {
      final f = await File('${android.path}/ocf-qa-$i.wav')
          .writeAsBytes([42, 9]);
      return library.quickPlayAndroidIntake({
        'path': f.path,
        'name': 'Fixture.wav',
      }, inspect: inspect);
    }

    Future<QuickPlayFileLease> iosLease(int i) async {
      final f = await File(
        '${ios.path}/ocf-12345678-1234-1234-1234-123456789ab$i.wav',
      ).writeAsBytes([42, 9]);
      return (await library.quickPlayIOSIntake({
        'path': f.path,
        'name': 'Fixture.wav',
      }, inspect: inspect))!;
    }

    for (final pair in [
      (await androidLease(1), await androidLease(2)),
      (await iosLease(1), await iosLease(2)),
      (
        await library.quickPlayMacOSScopedFile(
          original,
          'Fixture.wav',
          inspect: inspect,
        ),
        await library.quickPlayMacOSScopedFile(
          original,
          'Fixture.wav',
          inspect: inspect,
        ),
      ),
    ]) {
      expect(pair.$1.path, isNot(pair.$2.path));
      await pair.$2.close();
      expect(await File(pair.$2.path).exists(), isFalse);
      expect(await File(pair.$1.path).readAsBytes(), [42, 9]);
      await pair.$1.close();
      expect(await File(pair.$1.path).exists(), isFalse);
      expect(await original.readAsBytes(), [42, 9]);
      expect(await library.list(), isEmpty);
    }
  });
}
