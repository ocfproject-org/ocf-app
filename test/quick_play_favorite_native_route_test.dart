// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:ffi' show DynamicLibrary;

import 'package:crypto/crypto.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/audio_source_chooser.dart';
import 'package:ocf_preview/level_slider.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_import.dart';
import 'package:ocf_preview/native_backup_selection.dart';
import 'package:ocf_preview/quick_play.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/web_backup_store.dart';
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
      env['OCF_QUICK_FAVORITE_NATIVE'] == '1' &&
      (env['XDG_DATA_HOME'] ?? '').startsWith(
        '/tmp/ocf-quick-favorites-native.',
      ) &&
      (env['XDG_CONFIG_HOME'] ?? '').startsWith(
        '/tmp/ocf-quick-favorites-native.',
      );
  testWidgets(
    'actual app saves explicit temporary audio copies, cold reopens and plays, restores selective archive',
    (tester) async {
      expect(
        DynamicLibrary.open('${env['LD_LIBRARY_PATH']}/libocf_engine.so')
            .providesSymbol('ocf_test_resume_output'),
        isTrue,
        reason: 'Never start a physical audio device.',
      );
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(480, 1050);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      tester.binding.platformDispatcher.localesTestValue = [const Locale('en')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);
      final capture = env['OCF_QUICK_FAVORITE_CAPTURE'];
      final brightness = env['OCF_QUICK_FAVORITE_LIGHT'] == '1'
          ? Brightness.light
          : Brightness.dark;
      tester.binding.platformDispatcher.platformBrightnessTestValue =
          brightness;
      addTearDown(
        tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
      );
      if (capture != null) {
        await tester.runAsync(() async {
          final font = env['OCF_QUICK_FAVORITE_FONTS']!;
          for (final family in ['Roboto', 'Ahem', 'MaterialIcons']) {
            final filename = family == 'MaterialIcons'
                ? 'MaterialIcons-Regular.otf'
                : 'Roboto-Regular.ttf';
            await (FontLoader(family)..addFont(
                  File('$font/$filename')
                      .readAsBytes()
                      .then(ByteData.sublistView),
                ))
                .load();
          }
        });
      }
      final boundary = GlobalKey();
      Future<void> captureScreen(String name) async {
        if (capture == null) return;
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() async {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await render.toImage(pixelRatio: 1);
          try {
            await File('$capture/$name-${brightness.name}.png').writeAsBytes(
              (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
                  .asUint8List(),
              flush: true,
            );
          } finally {
            image.dispose();
          }
        });
      }

      final fixture = Directory(env['OCF_QUICK_FAVORITE_FIXTURE']!);
      final useOfficial = env['OCF_QUICK_FAVORITE_OFFICIAL'] == '1';
      final useM4a = env['OCF_QUICK_FAVORITE_M4A'] == '1';
      final primary = File(
        '${fixture.path}/primary.${useOfficial
            ? 'flac'
            : useM4a
            ? 'm4a'
            : 'wav'}',
      );
      final background = File(
        '${fixture.path}/background.${useM4a ? 'm4a' : 'wav'}',
      );
      final primaryTitle = primary.uri.pathSegments.last;
      final backgroundTitle = background.uri.pathSegments.last;
      final originals = [
        primary.readAsBytesSync(),
        background.readAsBytesSync(),
      ];
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      if (useOfficial) {
        const catalog = 'assets/focus/official-beds.json';
        const presets = 'assets/focus/farfield-presets.json';
        final bundled = {
          catalog: utf8.encode(
            jsonEncode({
              'schema': 1,
              'beds': [
                {
                  'level': 12,
                  'tag': 'focus-beds-0.0.1',
                  'bytes': originals[0].length,
                  'sha256': sha256.convert(originals[0]).toString(),
                  'seconds': 4,
                },
              ],
            }),
          ),
          presets: utf8.encode('{}'),
        };
        rootBundle.clear();
        messenger.setMockMessageHandler('flutter/assets', (message) async {
          if (message == null) return null;
          final key = utf8.decode(
            message.buffer.asUint8List(
              message.offsetInBytes,
              message.lengthInBytes,
            ),
          );
          if (bundled[key] case final bytes?)
            return ByteData.sublistView(Uint8List.fromList(bytes));
          if (!key.startsWith('assets/') && key != 'CHANGELOG.md') return null;
          final file = File(key);
          return file.existsSync()
              ? ByteData.sublistView(file.readAsBytesSync())
              : null;
        });
        addTearDown(() {
          rootBundle.clear();
          messenger.setMockMessageHandler('flutter/assets', null);
        });
      }
      const picker =
          'dev.flutter.pigeon.file_selector_linux.FileSelectorApi.showFileChooser';
      var picks = 0;
      final invalidCompressed = File('${fixture.path}/invalid-compressed.m4a')
        ..writeAsBytesSync([1, 2, 3, 4, 5, 6, 7, 8]);
      final pickerResults = <List<String>>[
        if (!useOfficial) [primary.path],
        [background.path],
        [],
        [invalidCompressed.path],
        [background.path],
      ];
      messenger.setMockMessageHandler(
        picker,
        (_) async => const StandardMessageCodec().encodeMessage([
          pickerResults[picks++],
        ]),
      );
      addTearDown(() => messenger.setMockMessageHandler(picker, null));
      late ManagedLibrary library;
      late NativeEngine engine;
      final expectedNormalized = <String>{};
      await tester.runAsync(() async {
        library = await ManagedLibrary.open();
        expect(library.root.path, startsWith(env['XDG_DATA_HOME']!));
        await LocalStereoPromptStore(root: library.root).dismiss();
        expect(await library.list(), isEmpty);
        if (useM4a) {
          for (final input in [primary, background]) {
            final lease = await library.quickPlayDesktopFile(
              input,
              input.uri.pathSegments.last,
            );
            try {
              expect(lease.audio.extension, 'wav');
              expect(lease.audio.title, input.uri.pathSegments.last);
              final digest = sha256
                  .convert(await File(lease.path).readAsBytes())
                  .toString();
              expectedNormalized.add('$digest.wav');
            } finally {
              await lease.close();
            }
          }
          expect(await library.list(), isEmpty);
        }
        if (useOfficial)
          await library.importFile(
            primary,
            'Focus 12 · Farfield.flac',
            MediaRole.signalBed,
          );
      });
      Future<void> waitFor(bool Function() ready, String step) async {
        for (var i = 0; i < 220 && !ready(); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 12)),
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
        await tester.pump(const Duration(milliseconds: 450));
      }

      Future<void> mount() async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: OcfPreview(
              welcome: const _DismissedWelcome(),
              createEngine: () => engine = NativeEngine(),
            ),
          ),
        );
        await waitFor(
          () =>
              find
                      .widgetWithText(OutlinedButton, 'Quick Play')
                      .evaluate()
                      .length ==
                  1 &&
              tester
                      .widget<OutlinedButton>(
                        find.widgetWithText(OutlinedButton, 'Quick Play'),
                      )
                      .onPressed !=
                  null,
          'Play home ready',
        );
      }

      Finder sourceButton(String label, {bool background = false}) =>
          find.descendant(
            of: find.byKey(
              ValueKey(
                background ? 'quick-background-source' : 'quick-primary-source',
              ),
            ),
            matching: find.widgetWithText(OutlinedButton, label),
          );
      await mount();
      await tap(find.widgetWithText(OutlinedButton, 'Quick Play'));
      if (useOfficial) {
        await tap(sourceButton('Presets'));
        await tap(find.text('Choose a Focus bed or Farfield preset'));
        await tap(find.text('Focus 12 · Farfield'));
        await waitFor(
          () => find.byType(QuickPlayPage).evaluate().length == 1,
          'Selected verified official bed',
        );
      } else {
        await tap(sourceButton('Choose file'));
        await waitFor(
          () => find.text(primaryTitle).evaluate().length == 1,
          'Selected transient primary',
        );
      }
      await tap(sourceButton('Choose file', background: true));
      await waitFor(
        () => find.text(backgroundTitle).evaluate().length == 1,
        'Selected transient background',
      );
      final primaryChooser = find.byKey(const ValueKey('quick-primary-source'));
      final backgroundChooser = find.byKey(
        const ValueKey('quick-background-source'),
      );
      final primarySelected = tester
          .widget<AudioSourceChooser<Object>>(primaryChooser)
          .selection!;
      final backgroundSelected = tester
          .widget<AudioSourceChooser<Object>>(backgroundChooser)
          .selection!;
      if (!useOfficial) {
        expect(primarySelected.title, primaryTitle);
        expect(primarySelected.kind, AudioSourceKind.file);
        expect(
          find.descendant(
            of: primaryChooser,
            matching: find.text(primaryTitle),
          ),
          findsOneWidget,
        );
      }
      expect(backgroundSelected.title, backgroundTitle);
      expect(backgroundSelected.kind, AudioSourceKind.file);
      expect(
        find.descendant(
          of: backgroundChooser,
          matching: find.text(backgroundTitle),
        ),
        findsOneWidget,
      );

      await tester.runAsync(() async {
        expect((await library.list()).length, useOfficial ? 1 : 0);
        expect(
          await WebBackupStore(library.root).quickPlayFavorites(),
          isEmpty,
        );
      });
      final level = find.byKey(const ValueKey('quick-primary-level'));
      final bgLevel = find.byKey(const ValueKey('quick-background-level'));
      await tester.scrollUntilVisible(
        level,
        160,
        scrollable: find
            .descendant(
              of: find.byType(QuickPlayPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(
        tester.getTopLeft(level).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(primaryChooser).dy),
      );
      expect(
        tester.getTopLeft(backgroundChooser).dy,
        greaterThan(tester.getTopLeft(level).dy),
      );
      expect(
        tester.getTopLeft(bgLevel).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(backgroundChooser).dy),
      );
      tester.widget<LevelSlider>(level).onChanged!(.4);
      await tester.pump();
      tester.widget<LevelSlider>(bgLevel).onChanged!(.7);
      await tester.pump();
      final originalBackgroundChoice = tester
          .widget<AudioSourceChooser<Object>>(backgroundChooser)
          .selection!;
      final backgroundButton = sourceButton('Choose file', background: true);
      await tap(backgroundButton);
      await waitFor(
        () =>
            picks == (useOfficial ? 2 : 3) &&
            tester.widget<OutlinedButton>(backgroundButton).onPressed != null,
        'Native picker cancel',
      );
      expect(
        tester
            .widget<AudioSourceChooser<Object>>(backgroundChooser)
            .selection!
            .value,
        same(originalBackgroundChoice.value),
      );
      await tap(backgroundButton);
      final copy = lookupAppLocalizations(const Locale('en'));
      await waitFor(
        () =>
            find
                .descendant(
                  of: backgroundChooser,
                  matching: find.text(copy.libraryUnsupportedEncoding),
                )
                .evaluate()
                .length ==
            1,
        'Localized decode rejection',
      );
      expect(
        tester
            .widget<AudioSourceChooser<Object>>(backgroundChooser)
            .selection!
            .value,
        same(originalBackgroundChoice.value),
      );
      expect(tester.widget<LevelSlider>(level).value, .4);
      expect(tester.widget<LevelSlider>(bgLevel).value, .7);
      await tap(backgroundButton);
      await waitFor(
        () =>
            picks == pickerResults.length &&
            tester
                    .widget<AudioSourceChooser<Object>>(backgroundChooser)
                    .selection!
                    .value !=
                originalBackgroundChoice.value &&
            find
                .descendant(
                  of: backgroundChooser,
                  matching: find.text(copy.libraryUnsupportedEncoding),
                )
                .evaluate()
                .isEmpty,
        'Explicit replacement after failure',
      );
      expect(
        tester
            .widget<AudioSourceChooser<Object>>(backgroundChooser)
            .selection!
            .title,
        backgroundTitle,
      );
      await tap(find.widgetWithText(SwitchListTile, 'Loop background audio'));
      final save = find.byKey(const ValueKey('quick-save-favorite'));
      await captureScreen('quick-favorite-setup');
      await tap(save);
      await captureScreen('quick-favorite-confirm');
      expect(
        find.textContaining('copies the selected external audio'),
        findsOneWidget,
      );
      await tap(find.text('Cancel'));
      await tester.runAsync(() async {
        expect((await library.list()).length, useOfficial ? 1 : 0);
        expect(
          await WebBackupStore(library.root).quickPlayFavorites(),
          isEmpty,
        );
      });
      final liveExternal = env['OCF_QUICK_FAVORITE_LIVE_EXTERNAL'] == '1';
      if (liveExternal) {
        await tap(find.text('Start playback'));
        await waitFor(
          () =>
              engine.state == PlaybackState.playing &&
              find.text('Now playing').evaluate().length == 1,
          'Transient native playback',
        );
        await tap(find.byKey(const ValueKey('quick-player-save-favorite')));
        expect(
          find.textContaining('copies the selected external audio'),
          findsOneWidget,
        );
        // Simulate a transport stop while the naming dialog is open. Keep
        // ownership of temporary selected files until save or cancel.
        engine.stop();
        await waitFor(
          () =>
              engine.state == PlaybackState.stopped &&
              find.text('Now playing').evaluate().isEmpty,
          'Stopped under favorite dialog',
        );
      } else {
        await tap(save);
      }
      await tester.enterText(
        find.byType(TextFormField).last,
        'Evening Quick Play',
      );
      await tap(find.widgetWithText(FilledButton, 'Save to Favorites'));
      await waitFor(
        () => find.text('Quick Play favorite saved.').evaluate().length == 1,
        'Saved explicit copies',
      );
      expect(engine.state, PlaybackState.stopped);
      late String id;
      await tester.runAsync(() async {
        final saved = (await WebBackupStore(
          library.root,
        ).quickPlayFavorites()).single;
        id = saved.id;
        expect(saved.focusSource, useOfficial);
        expect(saved.primaryGain, .4);
        expect(saved.backgroundGain, .7);
        expect(saved.loopBackground, isFalse);
        expect(saved.durationSeconds, 3600);
        if (useM4a) {
          expect(saved.mediaKeys, expectedNormalized);
          final records = await library.list();
          expect(records.map((row) => row.extension), everyElement('wav'));
          expect(
            records.map((row) => row.title),
            unorderedEquals([primaryTitle, backgroundTitle]),
          );
          final intake = Directory('${library.root.path}/quick-play-intake');
          // Playback stopped under the naming dialog, so owned normalized
          // WAV leases must remain through save and retire immediately after.
          if (liveExternal) {
            for (
              var i = 0;
              i < 40 && (await intake.list().toList()).isNotEmpty;
              i++
            ) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
            }
            expect(await intake.list().toList(), isEmpty);
          }
        }
        expect(
          (await library.list()).map((row) => row.key).toSet(),
          saved.mediaKeys,
        );
        expect(await MorningSessionStore(library).list(), isEmpty);
        expect(await primary.readAsBytes(), originals[0]);
        expect(await background.readAsBytes(), originals[1]);
        // Original provider files are deliberately removed in private fixtures.
        await primary.delete();
        await background.delete();
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      if (useM4a) {
        final intake = Directory('${library.root.path}/quick-play-intake');
        await waitFor(
          () => !intake.existsSync() || intake.listSync().isEmpty,
          'Normalized picker files retired before cold reopen',
        );
      }
      rootBundle.clear();
      await mount();
      await tap(find.widgetWithText(OutlinedButton, 'Favorites'));
      await waitFor(
        () => find.byKey(ValueKey('favorite-quick-$id')).evaluate().length == 1,
        'Favorite list loaded',
      );
      await captureScreen('quick-favorite-list');
      await tap(find.byKey(ValueKey('favorite-quick-$id')));
      expect(engine.state, PlaybackState.stopped);
      await waitFor(
        () => find.byType(QuickPlayPage).evaluate().length == 1,
        'Favorite review loaded',
      );
      await tester.scrollUntilVisible(
        level,
        160,
        scrollable: find
            .descendant(
              of: find.byType(QuickPlayPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.widget<LevelSlider>(level).value, .4);
      expect(tester.widget<LevelSlider>(bgLevel).value, .7);
      expect(
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Loop background audio'),
            )
            .value,
        isFalse,
      );
      await tap(find.text('Start playback'));
      await waitFor(
        () =>
            engine.state == PlaybackState.playing &&
            find.text('Now playing').evaluate().length == 1,
        'Native favorite playback',
      );
      expect(find.text('Quick Play · $backgroundTitle'), findsOneWidget);
      // Actual paced-null playback must keep advancing, without reinitializing
      // transport or clock, as each independently live level is changed.
      final playingEngine = engine;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1600)),
      );
      await tester.pump();
      final beforeGain = engine.remaining;
      expect(beforeGain, lessThan(3600));
      expect(engine.state, PlaybackState.playing);
      await tester.ensureVisible(level);
      tester.widget<LevelSlider>(level).onChanged!(.55);
      await tester.pump();
      expect(engine.state, PlaybackState.playing);
      expect(engine.remaining, lessThanOrEqualTo(beforeGain + .01));
      tester.widget<LevelSlider>(bgLevel).onChanged!(.72);
      await tester.pump();
      expect(engine.state, PlaybackState.playing);
      expect(engine.remaining, lessThanOrEqualTo(beforeGain + .01));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1100)),
      );
      await tester.pump();
      expect(identical(engine, playingEngine), isTrue);
      expect(engine.state, PlaybackState.playing);
      expect(engine.remaining, lessThan(beforeGain));
      await tester.runAsync(
        () async => expect(await MorningSessionStore(library).list(), isEmpty),
      );
      await captureScreen('quick-favorite-player');
      await tap(find.byKey(const ValueKey('quick-player-save-favorite')));
      await tester.enterText(
        find.byType(TextFormField).last,
        'Live adjusted levels',
      );
      await tap(find.widgetWithText(FilledButton, 'Save to Favorites'));
      await waitFor(
        () =>
            find
                    .byKey(const ValueKey('quick-player-save-favorite'))
                    .evaluate()
                    .length ==
                1 &&
            tester
                    .widget<IconButton>(
                      find.byKey(const ValueKey('quick-player-save-favorite')),
                    )
                    .onPressed !=
                null,
        'Live favorite saved',
      );
      late String liveId;
      await tester.runAsync(() async {
        final rows = await WebBackupStore(library.root).quickPlayFavorites();
        expect(rows.length, 2);
        final live = rows.singleWhere(
          (row) => row.name == 'Live adjusted levels',
        );
        liveId = live.id;
        expect(live.primaryGain, .55);
        expect(live.backgroundGain, .72);
        expect(live.durationSeconds, 3600);
        expect(live.loopBackground, isFalse);
        expect(
          (await library.list()).map((row) => row.key).toSet(),
          live.mediaKeys,
        );
      });
      expect(engine.state, PlaybackState.playing);
      await tap(find.byTooltip('Stop'));
      await waitFor(() => engine.state == PlaybackState.stopped, 'Native stop');
      final favoriteRow = find.byKey(ValueKey('favorite-quick-$id'));
      await waitFor(
        () =>
            favoriteRow.evaluate().length == 1 &&
            tester.widget<ListTile>(favoriteRow).onTap != null &&
            find.byKey(ValueKey('favorite-quick-$liveId')).evaluate().length ==
                1,
        'Favorites reload completed',
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        // Selective sessions backup includes source/background dependencies, even
        // though no timeline or saved mix was created.
        // Let the closed Favorites route finish its final asynchronous reload.
        await Future<void>.delayed(const Duration(milliseconds: 300));
        final scratch = await Directory.systemTemp.createTemp(
          'ocf-quick-favorites-backup-',
        );
        try {
          final work = await Directory('${scratch.path}/work').create();
          final target = await Directory('${scratch.path}/target').create();
          final backup = await prepareNativeBackup(
            source: library.root,
            workParent: work,
            categories: {BackupCategory.sessions},
            inspectAudio: (path) async =>
                NativeEngine.fileDuration(path, inspect: true),
          );
          try {
            final restore = await prepareSelectedNativeRestore(
              archive: backup.file,
              target: target,
              workParent: work,
              categories: {BackupCategory.sessions},
              inspectAudio: (path) async =>
                  NativeEngine.fileDuration(path, inspect: true),
            );
            try {
              await restore.apply();
            } finally {
              await restore.dispose();
            }
          } finally {
            await backup.dispose();
          }
          final restoredRows = await WebBackupStore(target)
              .quickPlayFavorites();
          expect(
            restoredRows.map((row) => row.id),
            unorderedEquals([id, liveId]),
          );
          final restored = restoredRows.singleWhere((row) => row.id == id);
          expect(
            restoredRows.singleWhere((row) => row.id == liveId).primaryGain,
            .55,
          );
          expect(restored.id, id);
          expect(restored.focusSource, useOfficial);
          expect(
            (await ManagedLibrary(target).list()).map((row) => row.key).toSet(),
            restored.mediaKeys,
          );
        } catch (error, stack) {
          // Preserve the failing stage and stack in native acceptance logs.
          // ignore: avoid_print
          print('Quick favorite archive failure: $error\n$stack');
          rethrow;
        } finally {
          await scratch.delete(recursive: true);
        }
      });
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
    skip: !isolated,
  );
}
