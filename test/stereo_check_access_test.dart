// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/listening_help.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/stereo_check.dart';
import 'package:ocf_preview/stereo_check_access.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';

class _PreparingLibrary extends ManagedLibrary {
  _PreparingLibrary(super.root);
  Completer<void>? hold;
  @override
  Future<List<LocalAudio>> list() async {
    await hold?.future;
    return super.list();
  }
}

Future<File> _silentFixture(Directory root) async {
  const frames = 48000;
  final b = ByteData(44 + frames * 4);
  void text(int at, String value) {
    for (final (i, v) in value.codeUnits.indexed) {
      b.setUint8(at + i, v);
    }
  }

  text(0, 'RIFF');
  b.setUint32(4, b.lengthInBytes - 8, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 2, Endian.little);
  b.setUint32(24, 48000, Endian.little);
  b.setUint32(28, 192000, Endian.little);
  b.setUint16(32, 4, Endian.little);
  b.setUint16(34, 16, Endian.little);
  text(36, 'data');
  b.setUint32(40, frames * 4, Endian.little);
  return File('${root.path}/silence.wav').writeAsBytes(b.buffer.asUint8List());
}

StereoCheckAccess stateFor(PlaybackState state, {bool preparing = false}) =>
    stereoCheckAccessFor(hasEngine: true, preparing: preparing, state: state);

void main() {
  test('idle/stopped, preparing, playing, paused, expired and failed match the existing native stereo guard', () {
    expect(stateFor(PlaybackState.stopped), StereoCheckAccess.ready);
    expect(
      stateFor(PlaybackState.stopped, preparing: true),
      StereoCheckAccess.busy,
    );
    expect(stateFor(PlaybackState.playing), StereoCheckAccess.busy);
    expect(stateFor(PlaybackState.paused), StereoCheckAccess.busy);
    expect(
      stateFor(PlaybackState.paused, preparing: true),
      StereoCheckAccess.busy,
    );
    expect(stateFor(PlaybackState.expired), StereoCheckAccess.ready);
    expect(stateFor(PlaybackState.failed), StereoCheckAccess.ready);
    expect(
      stereoCheckAccessFor(hasEngine: false, preparing: false, state: null),
      StereoCheckAccess.unavailable,
    );
  });

  for (final locale in [
    const Locale('en'),
    const Locale('es'),
    const Locale('pt', 'BR'),
    const Locale('fr'),
    const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hans'),
  ]) {
    testWidgets(
      'localized disabled busy explanation and safe ready entry in $locale',
      (t) async {
        final copy = await AppLocalizations.delegate.load(locale);
        int opened = 0;
        final access = ValueNotifier<StereoCheckAccess>(
          stateFor(PlaybackState.stopped),
        );
        addTearDown(access.dispose);
        await t.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: [locale],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: Scaffold(
              body: ValueListenableBuilder<StereoCheckAccess>(
                valueListenable: access,
                builder: (_, value, _) => StereoCheckEntry(
                  label: copy.stereoCheck,
                  access: value,
                  onOpen: () => opened++,
                ),
              ),
            ),
          ),
        );
        final button = find.widgetWithText(OutlinedButton, copy.stereoCheck);
        expect(t.widget<OutlinedButton>(button).onPressed, isNotNull);
        expect(find.text(copy.stereoCheckBusy), findsNothing);
        for (final busy in [
          stateFor(PlaybackState.stopped, preparing: true),
          stateFor(PlaybackState.playing),
          stateFor(PlaybackState.paused),
        ]) {
          access.value = busy;
          await t.pump();
          expect(t.widget<OutlinedButton>(button).onPressed, isNull);
          expect(find.text(copy.stereoCheckBusy), findsOneWidget);
          await t.tap(button);
          await t.pump();
          expect(opened, 0);
        }
        access.value = stateFor(PlaybackState.stopped);
        await t.pump();
        expect(t.widget<OutlinedButton>(button).onPressed, isNotNull);
        expect(find.text(copy.stereoCheckBusy), findsNothing);
        await t.tap(button);
        await t.pump();
        expect(opened, 1);
        access.value = StereoCheckAccess.unavailable;
        await t.pump();
        expect(t.widget<OutlinedButton>(button).onPressed, isNull);
        expect(find.text(copy.shellNativeAudioUnavailable), findsOneWidget);
        expect(find.text(copy.stereoCheckBusy), findsNothing);
      },
    );
  }

  testWidgets(
    'actual Quick Play preparation blocks stereo with explanation while primary engine is still stopped',
    (t) async {
      final fixture = Platform.environment['OCF_STEREO_ACCESS_NATIVE_FIXTURE']!;
      final root = Directory('$fixture/preparing')..createSync(recursive: true);
      final library = _PreparingLibrary(root);
      final welcome = LocalWelcomeStore(root: root);
      final stereo = LocalStereoPromptStore(root: root);
      late NativeEngine engine;
      t.view.physicalSize = const Size(480, 960);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(
        () => library.hold?.isCompleted == false
            ? library.hold!.complete()
            : null,
      );
      Future<void> until(bool Function() ready, String step) async {
        for (var i = 0; i < 160 && !ready(); i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await t.pump(const Duration(milliseconds: 30));
        }
        if (!ready())
          print(
            'Timed out $step: ${t.widgetList<Text>(find.byType(Text)).map((x) => x.data).whereType<String>().take(30).toList()}',
          );
        expect(ready(), isTrue, reason: step);
      }

      Future<void> tap(Finder finder) async {
        if (finder.evaluate().isEmpty)
          await t.scrollUntilVisible(
            finder,
            180,
            scrollable: find.byType(Scrollable).first,
          );
        await t.ensureVisible(finder);
        await t.pump();
        await t.tap(finder.hitTestable());
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
      }

      await t.runAsync(() async {
        await welcome.dismiss();
        await library.importFile(
          await _silentFixture(root),
          'Silent preparation fixture.wav',
          MediaRole.signalBed,
        );
        await t.pumpWidget(
          MaterialApp(
            home: ListeningPage(
              createEngine: () => engine = NativeEngine(independent: true),
              openLibrary: () async => library,
              themeMode: ThemeMode.system,
              onThemeChanged: null,
              welcome: welcome,
              stereoPrompt: stereo,
            ),
          ),
        );
      });
      final quick = find.widgetWithText(OutlinedButton, 'Quick Play');
      await until(
        () =>
            quick.evaluate().length == 1 &&
            t.widget<OutlinedButton>(quick).onPressed != null,
        'Quick Play ready',
      );
      await tap(quick);
      await tap(
        find.descendant(
          of: find.byKey(const ValueKey('quick-primary-source')),
          matching: find.text('Library'),
        ),
      );
      await until(
        () => find.text('Silent preparation fixture.wav').evaluate().isNotEmpty,
        'synthetic source available',
      );
      await tap(find.text('Silent preparation fixture.wav').last);
      await tap(find.text('Until stopped'));
      library.hold = Completer<void>();
      await tap(find.text('Start playback'));
      final tip = find.widgetWithText(TextButton, 'Check left and right audio');
      final hint = find.text('Stop the current session before testing stereo.');
      await until(
        () => tip.evaluate().length == 1 && hint.evaluate().isNotEmpty,
        'preparing on Play',
      );
      expect(engine.state, PlaybackState.stopped);
      expect(t.widget<TextButton>(tip).onPressed, isNull);
      await t.tap(tip);
      await t.pump();
      expect(find.byType(StereoCheckPage), findsNothing);
      expect(engine.state, PlaybackState.stopped);
      await tap(find.text('Settings').last);
      final settings = find.widgetWithText(OutlinedButton, 'Stereo check');
      await t.scrollUntilVisible(settings, 250);
      await t.pump();
      expect(t.widget<OutlinedButton>(settings).onPressed, isNull);
      expect(hint, findsOneWidget);
      library.hold!.complete();
      await until(
        () => engine.state == PlaybackState.playing,
        'normal prepared playback starts after release',
      );
      engine.stop();
      await t.pump(const Duration(milliseconds: 250));
      expect(engine.state, PlaybackState.stopped);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(t.takeException(), isNull);
    },
    skip: !(Platform.environment['OCF_STEREO_ACCESS_NATIVE_FIXTURE'] ?? '')
        .startsWith('/tmp/ocf-stereo-busy-ux.'),
  );

  testWidgets(
    'actual root Play tip, Settings, help directory and contextual Play help explain busy native session without altering it',
    (t) async {
      final fixture = Platform.environment['OCF_STEREO_ACCESS_NATIVE_FIXTURE']!;
      final root = Directory('$fixture/library')..createSync(recursive: true);
      final welcome = LocalWelcomeStore(root: root);
      final stereo = LocalStereoPromptStore(root: root);
      final library = ManagedLibrary(root);
      late NativeEngine engine;
      t.view.physicalSize = const Size(480, 960);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      Future<void> until(bool Function() ready, String step) async {
        for (var i = 0; i < 160 && !ready(); i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await t.pump(const Duration(milliseconds: 30));
        }
        if (!ready())
          print(
            'Timed out $step: ${t.widgetList<Text>(find.byType(Text)).map((x) => x.data).whereType<String>().take(30).toList()}',
          );
        expect(ready(), isTrue, reason: step);
      }

      Future<void> tap(Finder f, {double delta = 180}) async {
        if (f.evaluate().isEmpty)
          await t.scrollUntilVisible(
            f,
            delta,
            scrollable: find.byType(Scrollable).first,
          );
        await t.ensureVisible(f);
        await t.pump();
        await t.tap(f.hitTestable());
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
      }

      await t.runAsync(() async {
        await welcome.dismiss();
        await t.pumpWidget(
          MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: ListeningPage(
              createEngine: () => engine = NativeEngine(independent: true),
              openLibrary: () async => library,
              themeMode: ThemeMode.system,
              onThemeChanged: null,
              welcome: welcome,
              stereoPrompt: stereo,
            ),
          ),
        );
      });
      await until(
        () => find.text('Check left and right audio').evaluate().isNotEmpty,
        'Play tip',
      );
      final tip = find.widgetWithText(TextButton, 'Check left and right audio');
      final settings = find.widgetWithText(OutlinedButton, 'Stereo check');
      final help = find.widgetWithText(OutlinedButton, 'Open stereo check');
      final hint = find.text('Stop the current session before testing stereo.');
      expect(t.widget<TextButton>(tip).onPressed, isNotNull);
      expect(hint, findsNothing);
      // Nonmusical, muted paced-null fixture; not a private recording.
      engine.setVolume(0);
      engine.playNoise(NoiseColor.pink, 120, 0);
      await until(() => hint.evaluate().isNotEmpty, 'busy on Play');
      expect(t.widget<TextButton>(tip).onPressed, isNull);
      await t.tap(tip);
      await t.pump();
      expect(engine.state, PlaybackState.playing);
      expect(find.byType(StereoCheckPage), findsNothing);
      await tap(find.text('Settings').last);
      await t.scrollUntilVisible(settings, 250);
      await t.pump();
      expect(t.widget<OutlinedButton>(settings).onPressed, isNull);
      expect(hint, findsOneWidget);
      await t.tap(settings);
      await t.pump();
      expect(engine.state, PlaybackState.playing);
      await t.scrollUntilVisible(find.text('Listening help'), -250);
      await tap(find.text('Listening help'));
      final copy = lookupAppLocalizations(const Locale('en'));
      await until(
        () => find.text(appHelpGuides(copy).first.title).evaluate().isNotEmpty,
        'directory getting started',
      );
      await tap(find.widgetWithText(ListTile, appHelpGuides(copy).first.title));
      await until(
        () => help.evaluate().length == 1,
        'directory article action visible',
      );
      expect(t.widget<OutlinedButton>(help).onPressed, isNull);
      expect(hint, findsOneWidget);
      engine.pause();
      await until(() => engine.state == PlaybackState.paused, 'native paused');
      await t.pump(const Duration(milliseconds: 200));
      expect(t.widget<OutlinedButton>(help).onPressed, isNull);
      expect(hint, findsOneWidget);
      await t.tap(help);
      await t.pump();
      expect(engine.state, PlaybackState.paused);
      expect(find.byType(StereoCheckPage), findsNothing);
      engine.stop();
      await until(
        () => t.widget<OutlinedButton>(help).onPressed != null,
        'Help updates when stopped',
      );
      expect(hint, findsNothing);
      await tap(help);
      await until(
        () => find.byType(StereoCheckPage).evaluate().isNotEmpty,
        'idle help opens check',
      );
      expect(engine.state, PlaybackState.stopped);
      await tap(find.byTooltip(copy.stereoCheckBack));
      await t.pumpAndSettle();
      await tap(find.byTooltip(copy.helpBackArticle));
      await t.pumpAndSettle();
      await tap(find.byTooltip(copy.helpBackSettings));
      await t.pumpAndSettle();
      await tap(find.text('Play').last);
      engine.playNoise(NoiseColor.pink, 120, 0);
      engine.pause();
      await until(() => hint.evaluate().isNotEmpty, 'paused Play tip');
      expect(t.widget<TextButton>(tip).onPressed, isNull);
      await tap(find.byTooltip(copy.helpTopic(copy.helpTopicListen)));
      await until(
        () => help.evaluate().length == 1,
        'context help action visible',
      );
      await t.pumpAndSettle();
      expect(t.widget<OutlinedButton>(help).onPressed, isNull);
      expect(
        find.descendant(of: find.byType(StereoCheckEntry), matching: hint),
        findsOneWidget,
      );
      engine.stop();
      await until(
        () => t.widget<OutlinedButton>(help).onPressed != null,
        'context help updates after stop',
      );
      expect(hint, findsNothing);
      await tap(find.byTooltip(copy.helpBackArticle));
      await t.pumpAndSettle();
      expect(t.widget<TextButton>(tip).onPressed, isNotNull);
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(t.takeException(), isNull);
    },
    skip: !(Platform.environment['OCF_STEREO_ACCESS_NATIVE_FIXTURE'] ?? '')
        .startsWith('/tmp/ocf-stereo-busy-ux.'),
  );
}
