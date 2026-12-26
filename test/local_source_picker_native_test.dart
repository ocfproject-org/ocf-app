// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/l10n/playback_copy.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/now_playing.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';

void main() {
  testWidgets(
    'actual Create playback opens temporary file, cancels and plays with native lease lifetime',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync(
        'ocf-local-picker-native-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final library = ManagedLibrary(root);
      final welcome = LocalWelcomeStore(root: root);
      final stereo = LocalStereoPromptStore(root: root);
      late final NativeEngine engine;
      final leases = <QuickPlayFileLease>[];
      final fixture = File('${root.path}/source.wav');
      await tester.runAsync(() async {
        await welcome.dismiss();
        await stereo.dismiss();
        final blob = await rootBundle.load(
          'assets/starter/stereo-reference.wav',
        );
        final raw = blob.buffer.asUint8List(
          blob.offsetInBytes,
          blob.lengthInBytes,
        );
        // Repeat the project's one-second synthetic reference fixture, not a
        // protected recording; keep a real long enough non-looping playback.
        final samples = raw.sublist(44);
        final wave = Uint8List(44 + samples.length * 8);
        wave.setRange(0, 44, raw);
        for (var i = 0; i < 8; i++) {
          wave.setRange(
            44 + i * samples.length,
            44 + (i + 1) * samples.length,
            samples,
          );
        }
        final header = ByteData.sublistView(wave);
        header.setUint32(4, wave.length - 8, Endian.little);
        header.setUint32(40, wave.length - 44, Endian.little);
        await fixture.writeAsBytes(wave);
      });
      final copy = await AppLocalizations.delegate.load(const Locale('en'));
      final words = PlaybackCopy(copy);

      Future<void> waitFor(bool Function() ready, String note) async {
        for (var i = 0; i < 200 && !ready(); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }
        expect(ready(), isTrue, reason: note);
      }

      Future<void> tap(Finder finder) async {
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            finder,
            180,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
        await tester.pumpAndSettle();
        expect(finder.hitTestable(), findsOneWidget);
        await tester.tap(finder.hitTestable());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: ListeningPage(
            createEngine: () => engine = NativeEngine(independent: true),
            openLibrary: () async => library,
            pickLocalAudio: () async {
              final lease = await library.quickPlayMacOSScopedFile(
                fixture,
                'Transient exact WAV.wav',
              );
              leases.add(lease);
              return lease;
            },
            welcome: welcome,
            stereoPrompt: stereo,
            themeMode: ThemeMode.system,
            onThemeChanged: null,
          ),
        ),
      );
      final ready = find.widgetWithText(FilledButton, copy.browseOfficial);
      await waitFor(
        () =>
            ready.evaluate().isNotEmpty &&
            tester.widget<FilledButton>(ready).onPressed != null,
        'app initial ready',
      );
      await tap(find.text(copy.tabCreate).last);
      await tap(find.text(copy.playLocal));
      final file = find.widgetWithText(
        OutlinedButton,
        copy.audioSourceChooseFile,
      );
      await tap(file);
      await waitFor(
        () =>
            leases.length == 1 &&
            find.text('Transient exact WAV.wav').evaluate().isNotEmpty,
        'first actual picker selected',
      );
      expect(File(leases.single.path).existsSync(), isTrue);
      expect(await tester.runAsync(library.list), isEmpty);
      await tap(find.byTooltip(copy.backToDestination(copy.tabCreate)));
      await waitFor(
        () => !File(leases.single.path).existsSync(),
        'cancel retires owned lease',
      );
      await tap(find.text(copy.playLocal));
      await tap(file);
      await waitFor(
        () =>
            leases.length == 2 &&
            find.text('Transient exact WAV.wav').evaluate().isNotEmpty,
        'second actual picker selected',
      );
      final activePath = leases.last.path;
      expect(File(activePath).existsSync(), isTrue);
      final nativeTap = engine.openLabsVisualAudio();
      nativeTap.enable(true);
      try {
        await tap(find.widgetWithText(FilledButton, words.localPlay));
        await waitFor(
          () => engine.state == PlaybackState.playing,
          'native playback started',
        );
        await waitFor(
          () => engine.trackElapsed > 0,
          'actual selected file advances clock',
        );
        var audible = false;
        for (var i = 0; i < 100 && !audible; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)),
          );
          audible =
              nativeTap.read()?.any((sample) => sample.abs() > 0.00001) ??
              false;
        }
        expect(audible, isTrue);
        expect(File(activePath).existsSync(), isTrue);
        await waitFor(
          () => find
              .descendant(
                of: find.byType(NowPlayingPanel),
                matching: find.byTooltip(copy.clipPause),
              )
              .evaluate()
              .isNotEmpty,
          'Now playing opened',
        );
        await tap(
          find.descendant(
            of: find.byType(NowPlayingPanel),
            matching: find.byTooltip(copy.clipPause),
          ),
        );
        expect(engine.state, PlaybackState.paused);
        expect(File(activePath).existsSync(), isTrue);
        await tap(
          find.descendant(
            of: find.byType(NowPlayingPanel),
            matching: find.byTooltip(copy.playerResume),
          ),
        );
        expect(engine.state, PlaybackState.playing);
        await tap(
          find.descendant(
            of: find.byType(NowPlayingPanel),
            matching: find.byTooltip(copy.stop),
          ),
        );
        await waitFor(
          () =>
              engine.state == PlaybackState.stopped &&
              !File(activePath).existsSync(),
          'stop retires lease',
        );
        expect(await tester.runAsync(library.list), isEmpty);
        expect(fixture.existsSync(), isTrue);
        expect(tester.takeException(), isNull);
      } finally {
        nativeTap.dispose();
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
    skip: Platform.environment['OCF_FADE_PACED_NULL'] != '1',
  );
}
