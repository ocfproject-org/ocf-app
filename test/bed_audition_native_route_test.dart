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
      env['OCF_BED_AUDITION_ROUTE'] == '1' &&
      (env['XDG_DATA_HOME'] ?? '').startsWith('/tmp/ocf-bed-audition.') &&
      (env['XDG_CONFIG_HOME'] ?? '').startsWith('/tmp/ocf-bed-audition.');
  testWidgets(
    'real Quick Play cached Focus picker audibly auditions and keeps the main native engine idle',
    (tester) async {
      final path = env['LD_LIBRARY_PATH']!;
      expect(
        DynamicLibrary.open('$path/libocf_engine.so')
            .providesSymbol('ocf_test_resume_output'),
        isTrue,
        reason: 'Never start a physical audio device.',
      );
      final capture = env['OCF_BED_AUDITION_CAPTURE'];
      if (capture != null) {
        await tester.runAsync(() async {
          final folder = env['OCF_BED_AUDITION_FONTS']!;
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

      final fixture = Directory(env['OCF_BED_AUDITION_FIXTURES']!);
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
                'seconds': 60,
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
        () => quick.evaluate().length == 1 &&
            tester.widget<OutlinedButton>(quick).onPressed != null,
        'Quick Play ready',
      );
      await tap(quick);
      expect(find.byType(QuickPlayPage), findsOneWidget);
      final presetsButton = find.descendant(
        of: find.byKey(const ValueKey('quick-primary-source')),
        matching: find.text('Presets'),
      );
      await tap(presetsButton);
      await tap(find.text('Choose a Focus bed or Farfield preset'));
      final bed = find.text('Focus 12 · Farfield');
      await waitFor(() => bed.evaluate().length == 1, 'cached bed appears');
      await saveCapture('focus-bed-audition-picker');
      await tap(find.text('Preview saved bed (up to 30 seconds)'));
      await waitFor(() => find.text('Pause audition').evaluate().length == 1,
          'verified real preview started');
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('Pause audition'), findsOneWidget,
          reason: 'the independent engine remains playing through its native monitor');
      expect(engine.state, PlaybackState.stopped, reason: 'no session playback was started');
      await saveCapture('focus-bed-audition-playing');
      await tap(find.text('Pause audition'));
      expect(find.text('Resume audition'), findsOneWidget);
      await tap(find.text('Resume audition'));
      expect(find.text('Pause audition'), findsOneWidget);
      await tap(bed);
      await waitFor(() => find.byType(QuickPlayPage).evaluate().length == 1 &&
          find.text('Start playback').evaluate().length == 1, 'returned cached source');
      expect(engine.state, PlaybackState.stopped);
      expect(find.text('Now playing'), findsNothing);
      expect(find.text('Pause audition'), findsNothing);
      expect(await tester.runAsync(() => library.inspect()), hasLength(1));
      expect(await tester.runAsync(draft.exists), isFalse);
      await tap(find.text('Start playback'));
      await waitFor(() => engine.state == PlaybackState.playing &&
          find.text('Now playing').evaluate().length == 1,
          'independent selected source starts only when requested');
      final stop = find.byTooltip('Stop');
      await tap(stop);
      expect(engine.state, PlaybackState.stopped);
      await tester.pumpWidget(const SizedBox());
    },
    skip: !isolated,
  );
}
