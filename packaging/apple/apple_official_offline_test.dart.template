// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_page.dart';

const _enabled = bool.fromEnvironment('OCF_APPLE_HOSTED_PARITY');
const _sha = '413a958e494a601e4e3a7602cb875c7fdf79d4cf06b7ada1a97aae060e499da6';
const _source = 'b9bc478b1fecf527b1c855809364ee9235753c78';
const _bytes = 89811714;
const _format = OfficialRecordingFormat.flac;

class _DenyHttp extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)..findProxy = ((_) {
      throw const SocketException('Hosted offline parity: HTTP disabled');
    });
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Apple official UI: verified FLAC pin and cold offline play', (
    tester,
  ) async {
    if (!Platform.isIOS || !_enabled) {
      throw StateError('Run only in the hosted iPhone Simulator parity workflow.');
    }
    late ManagedLibrary library;
    late OfficialAudio recording;
    late File file;
    late File sentinel;
    late bool offline;
    await tester.runAsync(() async {
      library = await ManagedLibrary.open();
      sentinel = File('${library.root.path}/.ocf-simulator-offline-parity');
      offline = await sentinel.exists();
    });

    final existingOverride = HttpOverrides.current;
    HttpOverrides.global = offline ? _DenyHttp() : null;
    addTearDown(() => HttpOverrides.global = existingOverride);
    if (offline) {
      final deniedClient = HttpClient();
      try {
        await expectLater(
          deniedClient.getUrl(Uri.https('example.invalid')),
          throwsA(isA<SocketException>()),
        );
      } finally {
        deniedClient.close(force: true);
      }
    }
    await tester.runAsync(() async {
      final data = await rootBundle.load('assets/catalog/catalog.json');
      recording = (await OfficialAudio.browseInBackground(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      )).singleWhere((row) =>
          row.functionId == 'OCF-FND-001' &&
          row.edition == '0.3.0' &&
          row.encoding(_format)?.sha == _sha);
      final proof = recording.encoding(_format)!;
      expect(proof.bytes, _bytes);
      expect(recording.sourceCommit, _source);
      file = OfficialTransfer.pinnedPath(library.root, recording, format: _format);
      if (!offline) {
        expect(await file.exists(), isFalse);
        await sentinel.writeAsString('unrelated-fixture', flush: true);
      } else {
        expect(await sentinel.readAsString(), 'unrelated-fixture');
        expect(await file.length(), _bytes);
        expect(await OfficialTransfer.verifyEditionFile(file, recording, format: _format), isTrue);
        final verified = await OfficialTransfer.verifiedOfflineFile(
          library.root, recording, format: _format,
        );
        expect(verified.path, file.path);
        expect(NativeEngine.fileDuration(verified.path), closeTo(1743.4371, 0.2));
        debugPrint('OCF_APPLE_COLD_FILE_AND_ISOLATE_DECODE_PASS');
      }
    });

    final engine = NativeEngine()..setVolume(0.25);
    addTearDown(engine.dispose);
    if (!offline) {
      await tester.runAsync(() async {
        final folder = await library.root.createTemp('.ocf-hosted-flac-probe-');
        try {
          final fixture = File('${folder.path}/stereo.flac');
          await fixture.writeAsBytes(base64Decode(
            const String.fromEnvironment('OCF_APPLE_PROBE_FLAC'),
          ), flush: true);
          expect(NativeEngine.fileDuration(fixture.path, inspect: true), closeTo(2, 0.01));
          engine.playRecording(fixture.path, false, 0, 0);
          final clock = Stopwatch()..start();
          var advanced = false;
          while (clock.elapsed < const Duration(seconds: 15) && !engine.trackCompleted) {
            if (engine.trackElapsed >= 0.2 && engine.trackElapsed <= 1.95) advanced = true;
            await Future<void>.delayed(const Duration(milliseconds: 35));
          }
          expect(advanced, isTrue, reason: 'The real CoreAudio playback clock must advance.');
          expect(engine.trackCompleted, isTrue);
          expect(engine.takeWholeTrackReceipt(), isTrue);
          engine.stop();
          debugPrint('OCF_APPLE_SIM_COREAUDIO_SYNTHETIC_EOF_PASS');
        } finally {
          await folder.delete(recursive: true);
        }
      });
    }
    String? startedAsset;
    bool? startedTemporary;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: OfficialPage(
        library: library,
        engine: engine,
        onStarted: (offer, _, {temporary, metadataToken}) {
          startedAsset = offer.assetId;
          startedTemporary = temporary != null;
        },
      ),
    ));

    Future<void> until(bool Function() ready, String stage, {int seconds = 35}) async {
      await tester.runAsync(() async {
        final end = Stopwatch()..start();
        while (!ready() && end.elapsed < Duration(seconds: seconds)) {
          await Future<void>.delayed(const Duration(milliseconds: 60));
          await tester.pump(const Duration(milliseconds: 60));
        }
      });
      expect(ready(), isTrue, reason: 'OCF_APPLE wait: $stage');
    }

    final searches = find.byType(TextFormField);
    await until(() => searches.evaluate().isNotEmpty, 'catalog search');
    final search = searches.first;
    await tester.enterText(search, 'OCF-FND-001');
    FocusManager.instance.primaryFocus?.unfocus();
    final row = find.widgetWithText(ListTile, 'Access to Energy');
    await until(() => row.evaluate().isNotEmpty, 'exact recording row');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    if (!offline) {
      final keep = find.widgetWithText(OutlinedButton, 'Keep offline');
      await until(() => keep.evaluate().isNotEmpty && tester.widget<OutlinedButton>(keep).onPressed != null, 'Keep offline enabled');
      await tester.ensureVisible(keep);
      await tester.pumpAndSettle();
      await tester.tap(keep);
      final saved = find.text('FLAC saved for offline listening.');
      await until(() => saved.evaluate().isNotEmpty, 'FLAC pin completed', seconds: 160);
      await tester.runAsync(() async {
        expect(await file.length(), _bytes);
        expect(await OfficialTransfer.verifyEditionFile(file, recording, format: _format), isTrue);
      });
      binding.reportData = {
        'phase': 'pin',
        'syntheticClockAndEof': true,
        'sha256': _sha,
        'bytes': _bytes,
      };
      debugPrint('OCF_APPLE_OFFICIAL_PIN_PASS $_sha $_bytes');
    } else {
      final play = find.widgetWithText(FilledButton, 'Play');
      await until(() => play.evaluate().isNotEmpty && tester.widget<FilledButton>(play).onPressed != null, 'Play enabled without HTTP');
      await tester.ensureVisible(play);
      await tester.pumpAndSettle();
      expect(play.hitTestable(), findsOneWidget);
      await tester.tap(play);
      await tester.runAsync(() async {
        final clock = Stopwatch()..start();
        while (clock.elapsed < const Duration(seconds: 35) &&
            (startedAsset == null || engine.trackElapsed < 1)) {
          await Future<void>.delayed(const Duration(milliseconds: 80));
          await tester.pump();
        }
      });
      if (startedAsset == null || engine.trackElapsed < 1) {
        final visible = tester.widgetList<Text>(find.byType(Text))
            .map((text) => text.data)
            .whereType<String>()
            .where((data) => data.length < 130 &&
                RegExp(r'play|verif|download|prepar|flac', caseSensitive: false)
                    .hasMatch(data))
            .take(30)
            .join(' | ');
        debugPrint('OCF_APPLE_COLD_UI_FAIL started=${startedAsset != null} '
            'state=${engine.state.name} elapsed=${engine.trackElapsed} visible=$visible');
        await tester.runAsync(() async {
          try {
            engine.stop();
            engine.playRecording(file.path, false, 0, 0);
            final clock = Stopwatch()..start();
            while (engine.trackElapsed < 1 && clock.elapsed < const Duration(seconds: 10)) {
              await Future<void>.delayed(const Duration(milliseconds: 50));
            }
            debugPrint('OCF_APPLE_COLD_DIRECT_RESULT '
                'state=${engine.state.name} elapsed=${engine.trackElapsed}');
          } on Object catch (error) {
            debugPrint('OCF_APPLE_COLD_DIRECT_FAIL $error');
          }
        });
        fail('The actual Play offline control did not start verified playback.');
      }
      expect(startedAsset, recording.assetId);
      expect(startedTemporary, isFalse);
      expect(engine.trackDuration, closeTo(1743.4371, 0.2));
      engine.stop();
      await tester.runAsync(() async {
        expect(await sentinel.readAsString(), 'unrelated-fixture');
        expect(await OfficialTransfer.verifyEditionFile(file, recording, format: _format), isTrue);
        await file.delete();
        expect(await sentinel.readAsString(), 'unrelated-fixture');
        await sentinel.delete();
      });
      binding.reportData = {
        'phase': 'cold-offline',
        'networkDenied': true,
        'playbackClockAdvanced': true,
        'sha256': _sha,
        'bytes': _bytes,
      };
      debugPrint('OCF_APPLE_OFFICIAL_COLD_OFFLINE_CLOCK_PASS $_sha');
    }
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
