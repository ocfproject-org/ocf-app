// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/clip_page.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

Uint8List _tone() {
  const rate = 48000, samples = rate, data = samples * 2;
  final body = ByteData(44 + data);
  void tag(int at, String s) {
    for (var n = 0; n < s.length; n++) {
      body.setUint8(at + n, s.codeUnitAt(n));
    }
  }

  void small(int at, int n) => body.setUint16(at, n, Endian.little);
  void big(int at, int n) => body.setUint32(at, n, Endian.little);
  tag(0, 'RIFF');
  big(4, 36 + data);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  big(16, 16);
  small(20, 1);
  small(22, 1);
  big(24, rate);
  big(28, rate * 2);
  small(32, 2);
  small(34, 16);
  tag(36, 'data');
  big(40, data);
  for (var n = 0; n < samples; n++) {
    body.setInt16(
      44 + 2 * n,
      (2000 * math.sin(n * .06)).round(),
      Endian.little,
    );
  }
  return body.buffer.asUint8List();
}

Future<void> _reveal(WidgetTester tester, Finder target) async {
  if (target.hitTestable().evaluate().isNotEmpty) return;
  final list = find.byKey(const PageStorageKey('trim-portrait'));
  final scroller = tester
      .state<ScrollableState>(
        find.descendant(of: list, matching: find.byType(Scrollable)).first,
      )
      .position;
  scroller.jumpTo(0);
  await tester.pumpAndSettle();
  for (var i = 0; i < 65 && target.hitTestable().evaluate().isEmpty; i++) {
    scroller.jumpTo(math.min(scroller.pixels + 95, scroller.maxScrollExtent));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
}

void main() {
  for (final locale in _locales) {
    testWidgets(
      'real trim keeps original and writes only confirmed exact excerpt: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(395, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = Directory.systemTemp.createTempSync('ocf-clip-locale-');
        addTearDown(() => root.deleteSync(recursive: true));
        final data = _tone();
        final source = File('${root.path}/Fixture.wav')..writeAsBytesSync(data);
        final library = ManagedLibrary(Directory('${root.path}/library'));
        final engine = NativeEngine();
        addTearDown(engine.dispose);
        final copy = await AppLocalizations.delegate.load(locale);
        LocalAudio? saved;
        final launch = find.text('Open');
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
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  child: const Text('Open'),
                  onPressed: () async {
                    saved = await Navigator.of(context).push<LocalAudio>(
                      MaterialPageRoute(
                        builder: (_) => ClipPage(
                          library: library,
                          source: (
                            path: source.path,
                            title: 'Fixture.wav',
                            seconds: 1.0,
                            role: MediaRole.signalBed,
                          ),
                          engine: engine,
                          trimCopy: true,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.tap(launch);
        await tester.pumpAndSettle();
        expect(find.widgetWithText(AppBar, copy.clipTrim), findsOneWidget);
        final precise = find.text(copy.clipPrecise);
        await _reveal(tester, precise);
        await tester.tap(precise);
        await tester.pumpAndSettle();
        final start = find.widgetWithText(TextField, copy.clipStart);
        final end = find.widgetWithText(TextField, copy.clipEnd);
        final save = find.text(copy.clipSaveTrim);
        Future<void> entry(Finder target, String value) async {
          await _reveal(tester, target);
          await tester.enterText(target, value);
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
        }

        await entry(start, '0.7');
        await entry(end, '0.3');
        await _reveal(tester, save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        final invalid = find.text(copy.clipInvalidRange);
        await _reveal(tester, invalid);
        expect(saved, isNull);
        expect(library.root.existsSync(), isFalse);
        await entry(start, '0.1');
        final details = find.text(copy.clipDetails);
        await _reveal(tester, details);
        await tester.tap(details);
        await tester.pumpAndSettle();
        final name = find.widgetWithText(TextField, copy.clipExcerptName);
        await _reveal(tester, name);
        expect(
          tester.widget<TextField>(name).controller!.text,
          'Fixture excerpt',
        );
        await entry(name, 'Exact excerpt Ω');
        await _reveal(tester, save);
        await tester.runAsync(() async {
          await tester.tap(save);
          for (var i = 0; i < 250 && saved == null; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 20));
          }
        });
        await tester.pumpAndSettle();
        expect(saved?.title, 'Exact excerpt Ω.wav');
        expect(saved?.seconds, closeTo(.2, .001));
        expect(saved?.origin, MediaOrigin.excerpt);
        expect(saved?.role, MediaRole.signalBed);
        expect(source.readAsBytesSync(), data);
        expect(await tester.runAsync(library.list), hasLength(1));
        expect(tester.takeException(), isNull);
      },
      skip: Platform.environment['OCF_TEST_CLIP_LOCALES'] != '1',
    );
  }
}
