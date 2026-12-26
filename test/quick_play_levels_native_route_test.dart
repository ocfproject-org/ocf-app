// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:ffi' show DynamicLibrary;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/level_slider.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/quick_play.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';

class _DismissedWelcome implements WelcomeStore {
  const _DismissedWelcome();
  @override
  Future<bool> isDismissed() async => true;
  @override
  Future<void> dismiss() async {}
}

void main() {
  final env = Platform.environment;
  final isolated =
      Platform.isLinux &&
      env['OCF_QUICK_LEVELS_ROUTE'] == '1' &&
      (env['XDG_DATA_HOME'] ?? '').startsWith('/tmp/ocf-quick-levels.') &&
      (env['XDG_CONFIG_HOME'] ?? '').startsWith('/tmp/ocf-quick-levels.');
  testWidgets(
    'actual Quick Play Focus and background levels reach native stereo PCM',
    (tester) async {
      final path = env['LD_LIBRARY_PATH']!;
      expect(
        DynamicLibrary.open('$path/libocf_engine.so')
            .providesSymbol('ocf_test_resume_output'),
        isTrue,
        reason: 'Never start a physical audio device.',
      );
      final capture = env['OCF_QUICK_LEVELS_CAPTURE'];
      if (capture != null) {
        await tester.runAsync(() async {
          final folder = env['OCF_QUICK_LEVELS_FONTS']!;
          await (FontLoader('Roboto')..addFont(
                File('$folder/Roboto-Regular.ttf')
                    .readAsBytes()
                    .then(ByteData.sublistView),
              ))
              .load();
          await (FontLoader('MaterialIcons')..addFont(
                File('$folder/MaterialIcons-Regular.otf')
                    .readAsBytes()
                    .then(ByteData.sublistView),
              ))
              .load();
          // Widget-test engine default; use actual readable text for captures.
          await (FontLoader('Ahem')..addFont(
                File('$folder/Roboto-Regular.ttf')
                    .readAsBytes()
                    .then(ByteData.sublistView),
              ))
              .load();
        });
      }
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(490, 950);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.localesTestValue = [const Locale('en')];
      dispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(dispatcher.clearLocalesTestValue);
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);

      final fixture = Directory(env['OCF_QUICK_LEVELS_FIXTURES']!);
      final primaryFile = File('${fixture.path}/primary.flac');
      final primary = primaryFile.readAsBytesSync();
      final background = File('${fixture.path}/background.flac')
          .readAsBytesSync();
      const catalog = 'assets/focus/official-beds.json';
      const presets = 'assets/focus/farfield-presets.json';
      const natural = 'assets/ambience/ocean-surf.flac';
      final bundle = {
        catalog: utf8.encode(
          jsonEncode({
            'schema': 1,
            'beds': [
              {
                'level': 12,
                'tag': 'focus-beds-0.0.1',
                'bytes': primary.length,
                'sha256': sha256.convert(primary).toString(),
                'seconds': 2,
              },
            ],
          }),
        ),
        presets: utf8.encode('{}'),
        natural: background,
      };
      for (final key in bundle.keys) {
        rootBundle.evict(key);
        addTearDown(() => rootBundle.evict(key));
      }
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        if (message == null) return null;
        final key = utf8.decode(
          message.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (bundle[key] case final bytes?)
          return ByteData.sublistView(Uint8List.fromList(bytes));
        // Normal static assets only; test substitutes precisely the synthetic
        // Focus catalog and a synthetic background file without network I/O.
        if (!key.startsWith('assets/') && key != 'CHANGELOG.md') return null;
        final file = File(key);
        return file.existsSync()
            ? ByteData.sublistView(file.readAsBytesSync())
            : null;
      });
      addTearDown(
        () => messenger.setMockMessageHandler('flutter/assets', null),
      );

      late ManagedLibrary library;
      late LocalAudio source;
      late NativeEngine engine;
      late File draft;
      await tester.runAsync(() async {
        library = await ManagedLibrary.open();
        expect(library.root.path, startsWith(env['XDG_DATA_HOME']!));
        source = await library.importFile(
          primaryFile,
          'Synthetic Focus 12.flac',
          MediaRole.signalBed,
        );
        await LocalStereoPromptStore(root: library.root).dismiss();
        draft = File('${library.root.path}/session-timeline.json');
        // Quick Play must not create a working timeline or a saved session.
        expect(await draft.exists(), isFalse);
        expect(await MorningSessionStore(library).list(), isEmpty);
      });

      final boundary = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: OcfPreview(
            welcome: const _DismissedWelcome(),
            createEngine: () => engine = NativeEngine(),
          ),
        ),
      );
      Future<void> waitFor(bool Function() ready, String step) async {
        for (var i = 0; i < 180 && !ready(); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 8)),
          );
          await tester.pump(const Duration(milliseconds: 25));
        }
        expect(ready(), isTrue, reason: step);
      }

      Future<void> tap(Finder finder) async {
        await waitFor(() => finder.evaluate().length == 1, 'Find $finder');
        await tester.ensureVisible(finder);
        await tester.pump();
        await waitFor(
          () => finder.hitTestable().evaluate().length == 1,
          'Hit $finder',
        );
        await tester.tap(finder.hitTestable());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 450));
      }

      final primaryLevel = find.byKey(const ValueKey('quick-primary-level'));
      final backgroundLevel = find.byKey(
        const ValueKey('quick-background-level'),
      );
      double level(Finder f) => tester.widget<LevelSlider>(f).value;
      Future<void> setLevel(Finder f, double value) async {
        await waitFor(() => f.evaluate().length == 1, 'level ready');
        await tester.ensureVisible(f);
        await tester.pump();
        tester.widget<LevelSlider>(f).onChanged!(value);
        await tester.pump();
      }

      Future<void> saveCapture(String name) async {
        if (capture == null) return;
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() async {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: 1);
          await File('$capture/$name.png').writeAsBytes(
            (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
                .asUint8List(),
          );
          image.dispose();
        });
      }

      final quick = find.widgetWithText(OutlinedButton, 'Quick Play');
      await waitFor(
        () =>
            quick.evaluate().length == 1 &&
            tester.widget<OutlinedButton>(quick).onPressed != null,
        'Quick Play ready',
      );
      Finder sourceAction(String label, {bool background = false}) =>
          find.descendant(
            of: find.byKey(
              ValueKey(
                background ? 'quick-background-source' : 'quick-primary-source',
              ),
            ),
            matching: find.text(label),
          );
      await tap(quick);
      expect(find.byType(QuickPlayPage), findsOneWidget);
      expect(primaryLevel, findsNothing);
      await tap(sourceAction('Presets'));
      await tap(find.text('Choose a Focus bed or Farfield preset'));
      await tap(find.text('Focus 12 · Farfield'));
      await waitFor(
        () => find.byType(QuickPlayPage).evaluate().length == 1,
        'returned verified cached Focus',
      );
      await tap(sourceAction('Presets', background: true));
      await tap(find.text('Ocean surf').last);
      expect(level(primaryLevel), 1);
      expect(level(backgroundLevel), .25);
      await setLevel(primaryLevel, .25);
      await setLevel(backgroundLevel, .8);
      await tap(find.text('Until stopped'));
      await saveCapture('quick-play-levels-setup');
      await tap(find.text('Start playback'));
      await waitFor(
        () =>
            engine.state == PlaybackState.playing &&
            find.text('Now playing').evaluate().length == 1,
        'native playing',
      );
      expect(level(primaryLevel), .25);
      expect(level(backgroundLevel), .8);
      final master = find.byWidgetPredicate(
        (w) => w is LevelSlider && w.label == 'Volume',
      );
      expect(level(master), .4);
      final pcm = engine.openLabsVisualAudio();
      Future<void> expectPcm(double p, double b, double m) async {
        // Exact constant stereo test vectors, not music. Independent background
        // remains .10 + .15 and source +.30 / -.20; full primary reserve fixed.
        final l = (.30 * p + .10 * b) * m / (1 + b);
        final r = (-.20 * p + .15 * b) * m / (1 + b);
        pcm.enable(false);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        pcm.enable(true);
        late Float32List actual;
        bool got = false;
        for (var i = 0; i < 20 && !got; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 35)),
          );
          final data = pcm.read();
          if (data != null &&
              data.length >= 32 &&
              (data[0] - l).abs() < .0003 &&
              (data[1] - r).abs() < .0003) {
            actual = data;
            got = true;
          }
        }
        expect(got, isTrue, reason: 'expected native PCM ($l, $r) at $p/$b/$m');
        for (var i = 0; i < actual.length; i += 2) {
          expect(actual[i], closeTo(l, .0003));
          expect(actual[i + 1], closeTo(r, .0003));
        }
      }

      try {
        await expectPcm(.25, .8, .4);
        await setLevel(master, .7);
        await setLevel(primaryLevel, .6);
        expect(level(backgroundLevel), .8);
        await expectPcm(.6, .8, .7);
        await tap(find.byTooltip('Pause'));
        await waitFor(
          () => engine.state == PlaybackState.paused,
          'native paused',
        );
        await setLevel(primaryLevel, 0);
        expect(level(backgroundLevel), .8);
        await tap(find.byTooltip('Back to browsing'));
        await tap(find.byTooltip('Open Now Playing'));
        expect(level(primaryLevel), 0);
        expect(level(backgroundLevel), .8);
        expect(level(master), .7);
        await tap(find.byTooltip('Resume'));
        await waitFor(
          () => engine.state == PlaybackState.playing,
          'native resumed',
        );
        await expectPcm(0, .8, .7);
        await setLevel(primaryLevel, .35);
        await expectPcm(.35, .8, .7);
        await saveCapture('quick-play-levels-player');
        pcm.dispose();
        await tap(find.byTooltip('Stop'));
        await waitFor(
          () => engine.state == PlaybackState.stopped,
          'native stopped',
        );
      } finally {
        pcm.dispose();
      }

      // Reopening a new ephemeral request starts at 100%; no background means
      // no source slider and no altered source-only native path.
      await tap(quick);
      expect(primaryLevel, findsNothing);
      await tap(sourceAction('Presets'));
      await tap(find.text('Choose a Focus bed or Farfield preset'));
      await tap(find.text('Focus 12 · Farfield'));
      await waitFor(
        () => find.byType(QuickPlayPage).evaluate().length == 1,
        'cached Focus again',
      );
      await tap(sourceAction('Presets', background: true));
      await tap(find.text('White noise').last);
      expect(level(primaryLevel), 1);
      expect(level(backgroundLevel), .25);
      await setLevel(primaryLevel, 0);
      await setLevel(backgroundLevel, .8);
      await tap(find.text('Until stopped'));
      await tap(find.text('Start playback'));
      await waitFor(
        () =>
            engine.state == PlaybackState.playing &&
            find.text('Now playing').evaluate().length == 1,
        'generated noise starts',
      );
      final noisePcm = engine.openLabsVisualAudio();
      Future<Float32List> sampleNoise() async {
        noisePcm.enable(false);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 140)),
        );
        noisePcm.enable(true);
        for (var i = 0; i < 15; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)),
          );
          final data = noisePcm.read();
          if (data != null && data.length >= 256) return data;
        }
        fail('native PCM did not arrive');
      }

      try {
        final noise = await sampleNoise();
        expect(noise.any((v) => v.abs() > .01), isTrue);
        expect(noise.toSet().length, greaterThan(32));
        await setLevel(backgroundLevel, 0);
        expect(level(primaryLevel), 0);
        expect((await sampleNoise()).every((v) => v.abs() < .0001), isTrue);
        await setLevel(primaryLevel, .5);
        final bed = await sampleNoise();
        for (var i = 0; i < bed.length; i += 2) {
          expect(bed[i], closeTo(.30 * .5 * .7, .0003));
          expect(bed[i + 1], closeTo(-.20 * .5 * .7, .0003));
        }
      } finally {
        noisePcm.dispose();
      }
      await tap(find.byTooltip('Stop'));
      await waitFor(
        () => engine.state == PlaybackState.stopped,
        'generated noise stopped',
      );
      // A source-only Quick Play must still use the old unity source path.
      await tap(quick);
      await tap(sourceAction('Presets'));
      await tap(find.text('Choose a Focus bed or Farfield preset'));
      await tap(find.text('Focus 12 · Farfield'));
      await waitFor(
        () => find.byType(QuickPlayPage).evaluate().length == 1,
        'cached Focus no background',
      );
      expect(primaryLevel, findsNothing);
      await tap(find.text('Until stopped'));
      await tap(find.text('Start playback'));
      await waitFor(
        () =>
            engine.state == PlaybackState.playing &&
            find.text('Now playing').evaluate().length == 1,
        'source-only starts',
      );
      expect(primaryLevel, findsNothing);
      final plain = engine.openLabsVisualAudio()..enable(true);
      try {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 150)),
        );
        final data = plain.read()!;
        expect(data.length, greaterThan(32));
        for (var i = 0; i < data.length; i += 2) {
          expect(data[i], closeTo(.30 * .7, .0003));
          expect(data[i + 1], closeTo(-.20 * .7, .0003));
        }
      } finally {
        plain.dispose();
      }
      await tap(find.byTooltip('Stop'));
      await waitFor(
        () => engine.state == PlaybackState.stopped,
        'source-only stopped',
      );
      await tester.runAsync(() async {
        expect(await MorningSessionStore(library).list(), isEmpty);
        expect(await draft.exists(), isFalse);
        expect((await library.list()).single.key, source.key);
        expect(
          sha256
              .convert(await File(library.pathOf(source)).readAsBytes())
              .toString(),
          sha256.convert(primary).toString(),
        );
      });
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    },
    skip: !isolated,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
