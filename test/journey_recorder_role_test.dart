// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/appearance.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/journey_narration.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/recording.dart';

void _syntheticCapture(String path) {
  const frames = 4800;
  final bytes = ByteData(44 + frames * 4);
  void text(int offset, String value) {
    for (final (i, code) in value.codeUnits.indexed)
      bytes.setUint8(offset + i, code);
  }

  text(0, 'RIFF');
  bytes.setUint32(4, bytes.lengthInBytes - 8, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little);
  bytes.setUint16(22, 2, Endian.little);
  bytes.setUint32(24, 48000, Endian.little);
  bytes.setUint32(28, 48000 * 4, Endian.little);
  bytes.setUint16(32, 4, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  text(36, 'data');
  bytes.setUint32(40, frames * 4, Endian.little);
  for (var i = 0; i < frames; i++) {
    bytes.setInt16(44 + i * 4, 300, Endian.little);
    bytes.setInt16(46 + i * 4, -200, Endian.little);
  }
  File(path).writeAsBytesSync(bytes.buffer.asUint8List());
}

void main() {
  final captureDir = Platform.environment['OCF_JOURNEY_CAPTURE_DIR'];
  final native = Platform.environment['OCF_TEST_NATIVE_LAYOUT'] == '1';
  testWidgets(
    'actual local count recorder keeps auto name, separate pacing, narration-only role and saves synthetic microphone fixture',
    (t) async {
      await t.binding.setSurfaceSize(const Size(480, 1000));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final root = Directory.systemTemp.createTempSync('ocf-journey-role-');
      addTearDown(() => root.deleteSync(recursive: true));
      final engine = NativeEngine(independent: true);
      addTearDown(engine.dispose);
      final lib = ManagedLibrary(root);
      final copy = lookupAppLocalizations(const Locale('en'));
      final boundary = GlobalKey();
      final fontPath = Platform.environment['OCF_JOURNEY_CAPTURE_FONT'];
      if (captureDir != null && fontPath != null)
        await t.runAsync(() async {
          final font = File(fontPath);
          final roboto = FontLoader('Roboto')
            ..addFont(font.readAsBytes().then(ByteData.sublistView));
          await roboto.load();
          final icons = FontLoader('MaterialIcons')
            ..addFont(
              File('${font.parent.path}/MaterialIcons-Regular.otf')
                  .readAsBytes()
                  .then(ByteData.sublistView),
            );
          await icons.load();
          final fallback = FontLoader('CaptureFallback')
            ..addFont(
              File(Platform.environment['OCF_JOURNEY_CAPTURE_FALLBACK_FONT']!)
                  .readAsBytes()
                  .then(ByteData.sublistView),
            );
          await fallback.load();
        });
      LocalAudio? result;
      final theme = ocfTheme(Brightness.dark);
      await t.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: captureDir == null
                ? theme
                : theme.copyWith(
                    textTheme: theme.textTheme.apply(
                      fontFamily: 'Roboto',
                      fontFamilyFallback: ['CaptureFallback'],
                    ),
                  ),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    result = await Navigator.of(context).push<LocalAudio>(
                      MaterialPageRoute(
                        builder: (_) => RecordingPage(
                          library: lib,
                          engine: engine,
                          localNarrationOnly: true,
                          guidedDisplayName: 'Focus 12 → 15',
                          readingPrompt: journeyCountWords('en', 12, 15),
                          readingNotes: copy.fjRecordCountPacing,
                          captureForTest: (
                            start: _syntheticCapture,
                            finish: () {},
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open count recording'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open count recording'));
      await t.pumpAndSettle();
      expect(find.text('Twelve. Thirteen. Fourteen. Fifteen.'), findsOneWidget);
      expect(find.byKey(const Key('guided-recording-notes')), findsOneWidget);
      final record = find.widgetWithText(FilledButton, copy.recRecord);
      await t.runAsync(() async {
        await t.tap(record);
        await Future<void>.delayed(const Duration(milliseconds: 80));
      });
      await t.pumpAndSettle();
      expect(find.text(copy.recRecordingLive), findsOneWidget);
      await t.tap(find.widgetWithText(FilledButton, copy.recStop));
      await t.pumpAndSettle();
      expect(find.text(copy.recIsAffirmation), findsNothing);
      expect(find.text(copy.recAffirmationNote), findsNothing);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        'Focus 12 → 15',
      );
      if (captureDir != null)
        await t.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 1);
          final bytes = (await image.toByteData(
            format: ui.ImageByteFormat.png,
          ))!.buffer.asUint8List();
          await File('$captureDir/journey-count-narration-source.png')
              .writeAsBytes(bytes, flush: true);
          image.dispose();
        });
      await t.runAsync(() async {
        await t.tap(find.widgetWithText(FilledButton, copy.recSave));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      for (var i = 0; i < 90 && result == null; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump(const Duration(milliseconds: 30));
      }
      expect(result, isNotNull);
      expect(result!.role, MediaRole.narration);
      expect(result!.origin, isNot(MediaOrigin.templateTake));
      final entries = await t.runAsync(lib.list);
      expect(entries!.single.role, MediaRole.narration);
      expect(t.takeException(), isNull);
    },
    skip: !native,
  );
}
