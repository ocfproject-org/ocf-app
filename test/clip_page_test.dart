// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:ui' show SemanticsAction;

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/clip_page.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/export_filename.dart';
import 'package:ocf_preview/media.dart';

void main() {
  test('clip range accepts seconds, minutes and hours without ambiguity', () {
    expect(clipTime(' 1:30.5 '), 90.5);
    expect(clipTime('1:02:03'), 3723);
    expect(clipTime('0.25'), .25);
    for (final invalid in ['NaN', '-2', '1:60', '0:61:03', '1::03']) {
      expect(clipTime(invalid), isNull);
    }
  });

  test('excerpt exports suggest a safe WAV basename', () {
    expect(clipWavFilename('First 10 seconds'), 'First 10 seconds.wav');
    expect(clipWavFilename('Échantillon.WAV'), 'Échantillon.wav');
    expect(clipWavFilename('../CON'), '_CON.wav');
    expect(clipWavFilename('NUL'), 'OCF NUL.wav');
  });

  final fixtures = Platform.environment['OCF_MEDIA_FIXTURES'];

  for (final configuration in [
    (size: const Size(390, 770), brightness: Brightness.dark),
    (size: const Size(845, 390), brightness: Brightness.light),
  ]) {
    testWidgets(
      'trim fields do not restore the expansion flag as a scroll offset: ${configuration.brightness}',
      (tester) async {
        tester.view.physicalSize = configuration.size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final engine = NativeEngine();
        addTearDown(engine.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: ocfTheme(configuration.brightness),
            home: ClipPage(
              library: ManagedLibrary(Directory.systemTemp),
              source: (
                path: '$fixtures/test.wav',
                title: 'Long audio',
                seconds: 1800.0,
                role: MediaRole.signalBed,
              ),
              engine: engine,
            ),
          ),
        );
        await tester.pumpAndSettle();
        Finder pane() =>
            find.byType(Scrollable).at(configuration.size.width > 600 ? 1 : 0);
        Future<void> reveal(Finder target) async {
          if (target.evaluate().isEmpty) {
            await tester.scrollUntilVisible(target, 55, scrollable: pane());
          } else {
            await tester.ensureVisible(target);
          }
          await tester.pumpAndSettle();
        }

        final precise = find.text('Precise times');
        await reveal(precise);
        for (var i = 0; i < 2; i++) {
          await tester.tap(precise);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(EditableText), findsWidgets);
          final field = find.widgetWithText(TextField, 'Start time');
          await reveal(field);
          await tester.enterText(field, '15:16.327616');
          await tester.testTextInput.receiveAction(TextInputAction.done);
          await tester.pumpAndSettle();
          await reveal(precise);
          await tester.tap(precise);
          await tester.pumpAndSettle();
        }
        final details = find.text('Excerpt details');
        await reveal(details);
        await tester.tap(details);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final name = find.widgetWithText(TextField, 'Excerpt name');
        await reveal(name);
        expect(tester.getSize(name).height, lessThan(100));
        await tester.enterText(name, 'My trimmed bed');
        await tester.pumpAndSettle();
        expect(find.text('My trimmed bed'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
      skip: fixtures == null,
    );
  }
  testWidgets('clip transport and precise playhead have accessible names', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.binding.setSurfaceSize(const Size(1200, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ClipPage(
            source: (
              path: '$fixtures/test.wav',
              title: 'Synthetic bed',
              seconds: 120.0,
              role: MediaRole.signalBed,
            ),
            library: ManagedLibrary(Directory.systemTemp),
            engine: engine,
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in [
        'Play from playhead',
        'Zoom in around playhead',
        'Zoom out around playhead',
        'Help: trimming audio',
        'More timeline tools',
      ]) {
        final control = find.bySemanticsLabel(label);
        expect(control, findsOneWidget);
        expect(
          tester
              .getSemantics(control)
              .getSemanticsData()
              .hasAction(SemanticsAction.tap),
          isTrue,
        );
      }
      await tester.tap(find.byTooltip('Help: trimming audio'));
      await tester.pumpAndSettle();
      expect(
        find.text('Trim audio without editing the original'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Back to previous help page'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Precise times'));
      await tester.pumpAndSettle();
      final position = find.bySemanticsLabel('Playhead position');
      expect(position, findsOneWidget);
      expect(
        tester
            .getSemantics(position)
            .getSemanticsData()
            .hasAction(SemanticsAction.increase),
        isTrue,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    } finally {
      semantics.dispose();
    }
  }, skip: fixtures == null);

  test(
    'extracting WAV, FLAC and MP3 preserves sources and saves only the range',
    () async {
      final dir = await Directory.systemTemp.createTemp('ocf-clip-test-');
      try {
        final library = ManagedLibrary(dir);
        for (final format in ['wav', 'flac', 'mp3']) {
          final file = File('$fixtures/test.$format');
          final before = await sha256.bind(file.openRead()).first;
          final extracted = File('${dir.path}/$format.wav');
          await NativeEngine.extractClipInBackground(
            file.path,
            extracted.path,
            .25,
            .65,
          );
          expect(
            NativeEngine.fileDuration(extracted.path, inspect: true),
            closeTo(.4, 1 / 48000),
          );
          expect(await sha256.bind(file.openRead()).first, before);
          final saved = await library.importFile(
            extracted,
            '$format excerpt.wav',
            MediaRole.signalBed,
            origin: MediaOrigin.excerpt,
          );
          expect(saved.origin, MediaOrigin.excerpt);
          expect(saved.role, MediaRole.signalBed);
          expect(saved.seconds, closeTo(.4, 1 / 48000));
          final rejected = File('${dir.path}/bad-$format.wav');
          expect(
            () => NativeEngine.extractClip(file.path, rejected.path, .9, 90),
            throwsFormatException,
          );
          expect(await rejected.exists(), isFalse);
        }
        expect(await library.list(), isNotEmpty);
      } finally {
        await dir.delete(recursive: true);
      }
    },
    skip: fixtures == null
        ? 'Run with native library and synthetic fixtures.'
        : false,
  );
}
