// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_page.dart';

class _RealNetwork extends HttpOverrides {
  HttpClient create() => super.createHttpClient(null);
}

void main() {
  testWidgets(
    'Windows short view downloads official FLAC and Play reopens it offline',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('ocf-live-flac-');
      final engine = NativeEngine(independent: true);
      addTearDown(engine.dispose);
      addTearDown(() => root.deleteSync(recursive: true));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(420, 450);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final network = _RealNetwork();
      var offline = false;
      var opened = false;
      String? path;
      OfficialAudio? offer;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.windows),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: OfficialPage(
            library: ManagedLibrary(root),
            engine: engine,
            createTransfer: () {
              final client = network.create();
              if (offline) {
                client.findProxy = (_) => throw StateError('Network blocked');
              }
              return OfficialTransfer(client: client);
            },
            playVerifiedOfficial: (selected, selectedPath, _) {
              offer = selected;
              path = selectedPath;
              // Exercise the bundled native decoder without requiring a hosted
              // Windows audio endpoint or sending sound to an output device.
              if (NativeEngine.fileDuration(selectedPath, inspect: true) <
                  1700) {
                throw StateError('The pinned recording did not decode.');
              }
            },
            onStarted: (_, _, {temporary, metadataToken}) {
              expect(temporary, isNull);
              opened = true;
            },
          ),
        ),
      );
      final search = find.byType(TextFormField);
      final short = const Duration(seconds: 15);
      final budget = const Duration(minutes: 3);

      Future<void> until(bool Function() ready, Duration timeout) async {
        final end = DateTime.now().add(timeout);
        while (!ready() && DateTime.now().isBefore(end)) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
          await tester.pump(const Duration(milliseconds: 30));
        }
        expect(ready(), isTrue);
      }

      await tester.runAsync(() async {
        await until(() => search.evaluate().isNotEmpty, short);
        await tester.enterText(search, 'OCF-FND-001');
        await tester.pumpAndSettle();
        final title = find.text('Access to Energy').hitTestable();
        for (var i = 0; i < 60 && title.evaluate().isEmpty; i++) {
          await tester.drag(find.byType(ListView), const Offset(0, -115));
          await tester.pumpAndSettle();
        }
        await tester.tap(title);
        final keep = find.widgetWithText(OutlinedButton, 'Keep FLAC offline');
        await until(() => keep.hitTestable().evaluate().isNotEmpty, short);
        await tester.tap(keep);
        final progress = find.byType(LinearProgressIndicator);
        await until(() => progress.hitTestable().evaluate().isNotEmpty, short);
        expect(
          tester.getTopLeft(progress).dy,
          greaterThan(tester.getBottomLeft(keep).dy),
        );
        final offlinePlay = find.widgetWithText(
          FilledButton,
          'Play offline recording',
        );
        await until(
          () => offlinePlay.hitTestable().evaluate().isNotEmpty,
          budget,
        );
        offline = true;
        await tester.tap(offlinePlay);
        await until(() => opened, short);
        expect(offer?.functionId, 'OCF-FND-001');
        expect(offer?.tag, 'audio-0.3.0');
        final file = File(path!);
        expect(await file.length(), 89811714);
        expect(
          (await sha256.bind(file.openRead()).first).toString(),
          '413a958e494a601e4e3a7602cb875c7fdf79d4cf06b7ada1a97aae060e499da6',
        );
      });
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: Platform.environment['OCF_TEST_LIVE_OFFICIAL_FLAC'] != '1',
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
