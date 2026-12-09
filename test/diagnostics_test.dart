// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/about.dart';
import 'package:ocf_preview/diagnostics.dart';
import 'package:ocf_preview/diagnostic_screenshot.dart';
import 'package:ocf_preview/diagnostics_page.dart';

void main() {
  late Directory root;
  late DiagnosticsLog log;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-diagnostics-test-');
    log = DiagnosticsLog(() async => root);
  });

  tearDown(() => root.delete(recursive: true));

  test('writes only known codes and source categories and clears after reopen', () async {
    log.record(
      DiagnosticEvent.officialDetailDisclosureStateFailed,
      stack: StackTrace.fromString(
        '#0 Private user note (package:ocf_preview/official_page.dart:81:20)\n'
        '#1 Alice (/home/private/secret.doc:21:3)\n'
        '#2 api key https://private.test/?token=secret\n'
        '#3 Other (package:flutter/src/widgets/framework.dart:15:3)',
      ),
    );
    final entries = (await log.snapshot()).entries;
    expect(entries.single.summary, contains('state-type-mismatch'));
    expect(entries.single.summary, contains('frames: officialPage, framework'));
    final file = File('${root.path}/events-v1.log');
    expect(
      await file.readAsString(),
      'officialDetailDisclosureStateFailed|officialPage|framework\n',
    );
    await file.writeAsString(
      'officialDetailsFailed|private token\nurl:https://private.test\n',
      mode: FileMode.append,
    );
    final reopened = DiagnosticsLog(() async => root);
    expect(
      (await reopened.snapshot()).entries.single.summary,
      entries.single.summary,
    );
    expect(await reopened.clear(), isTrue);
    expect((await log.snapshot()).entries, isEmpty);
    expect(await file.exists(), isFalse);
  });

  test(
    'official playback stages preserve only allowlisted failure categories',
    () async {
      log.record(DiagnosticEvent.officialPlaybackFailed);
      log.recordOfficialPlaybackFailure(
        OfficialPlaybackStage.fetchTemporary,
        const HttpException('secret signature', uri: null),
      );
      log.recordOfficialPlaybackFailure(
        OfficialPlaybackStage.verifyCached,
        const FileSystemException('secret local data', '/home/private/session'),
      );
      log.recordOfficialPlaybackFailure(
        OfficialPlaybackStage.startNative,
        StateError('secret native message'),
        stack: StackTrace.fromString(
          '#0 secret text (package:ocf_preview/main.dart:20:2)\n',
        ),
      );
      log.recordOfficialPlaybackFailure(
        OfficialPlaybackStage.presentPlayer,
        _DoNotStringify(),
      );
      final snapshot = await log.snapshot();
      expect(snapshot.entries.map((entry) => entry.summary), [
        'official-detail / playback / failed · stage: presentPlayer, category: other',
        'official-detail / playback / failed · stage: startNative, category: state · frames: appShell',
        'official-detail / playback / failed · stage: verifyCached, category: storage',
        'official-detail / playback / failed · stage: fetchTemporary, category: http',
        'official-detail / playback / failed',
      ]);
      final file = File('${root.path}/events-v1.log');
      final raw = await file.readAsString();
      expect(raw, isNot(contains('secret')));
      expect(raw, isNot(contains('/home/private')));
      expect(
        raw,
        contains('officialPlaybackFailed|stage:fetchTemporary|kind:http'),
      );
      await file.writeAsString(
        'officialPlaybackFailed|stage:fetchTemporary|kind:private\n'
        'officialPlaybackFailed|stage:fetchTemporary\n'
        'officialPlaybackFailed|stage:private|kind:other\n'
        'officialPlaybackRequested|stage:fetchTemporary|kind:http\n'
        'officialPlaybackFailed|stage:fetchTemporary|kind:http|kind:other\n',
        mode: FileMode.append,
      );
      final reopened = await DiagnosticsLog(() async => root).snapshot();
      expect(
        reopened.entries.map((entry) => entry.summary),
        snapshot.entries.map((entry) => entry.summary),
      );
    },
  );

  test(
    'rotation and viewer are bounded; log unavailability keeps safe events',
    () async {
      for (var batch = 0; batch < 40; batch++) {
        for (var i = 0; i < 20; i++) {
          log.record(DiagnosticEvent.officialDetailDisclosureStateFailed);
        }
        await log.snapshot();
      }
      final snapshot = await log.snapshot();
      expect(snapshot.entries, hasLength(DiagnosticsLog.maxEntries));
      final files = await root.list().toList();
      expect(files, hasLength(2));
      for (final file in files.cast<File>()) {
        expect(
          await file.length(),
          lessThanOrEqualTo(DiagnosticsLog.maxFileBytes),
        );
      }
      final unavailable = DiagnosticsLog(
        () async => throw const FileSystemException('private path'),
      );
      unavailable.record(DiagnosticEvent.officialDetailsFailed);
      final fallback = await unavailable.snapshot();
      expect(fallback.diskAvailable, isFalse);
      expect(
        fallback.entries.single.summary,
        'official-detail / render / failed',
      );
    },
  );

  testWidgets('About opens and clears the native log', (tester) async {
    await tester.runAsync(() async {
      log.record(DiagnosticEvent.officialEditionMissing);
      await log.snapshot();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              AppBuildInfoCard(
                diagnostics: log,
                load: () async =>
                    const AppBuildInfo(version: '0.1.0-alpha.98', number: '98'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _openAndWait(tester, 'App diagnostics', 'Recent app events');
    expect(find.text('official-detail / edition / missing'), findsOneWidget);
    await _openAndWait(
      tester,
      'Clear diagnostics',
      'No diagnostic events yet.',
    );
    expect(find.text('official-detail / edition / missing'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'reviews exact text, including changed note or opt-in device, with explicit handoffs only',
    (tester) async {
      final launched = <Uri>[];
      final copied = <String>[];
      var modelReads = 0;
      await tester.runAsync(() async {
        log.record(DiagnosticEvent.officialDetailsRequested);
        await log.snapshot();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: DiagnosticsPage(
            log: log,
            version: '0.1.0-alpha.98',
            buildNumber: '98',
            launch: (uri) async {
              launched.add(uri);
              return true;
            },
            copy: (report) async => copied.add(report),
            readDevice: () async {
              modelReads++;
              return 'Example Phone';
            },
          ),
        ),
      );
      await _wait(tester, 'Review issue report');
      await _openAndWait(tester, 'Review issue report', 'Report text');
      String report() => tester
          .widget<SelectableText>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is SelectableText &&
                  (widget.data?.contains('Architecture:') ?? false),
            ),
          )
          .data!;
      expect(report(), contains('OCF version: 0.1.0-alpha.98 (build 98)'));
      final platform = Platform.isWindows ? 'Windows' : Platform.isMacOS ? 'macOS' : 'Linux';
      expect(report(), contains('OS: $platform '));
      expect(report(), contains('official-detail / open / requested'));
      expect(report(), isNot(contains('Example Phone')));
      expect(modelReads, 0);
      expect(launched, isEmpty);
      expect(copied, isEmpty);

      await tester.enterText(find.byType(TextField), 'Open any official title');
      await tester.pumpAndSettle();
      expect(report(), contains('Open any official title'));
      await tester.enterText(find.byType(TextField), 'Open the detail view');
      await tester.pumpAndSettle();
      expect(report(), isNot(contains('Open any official title')));
      expect(report(), contains('Open the detail view'));
      await tester.tap(find.text('Include device make/model'));
      await tester.pumpAndSettle();
      expect(modelReads, 1);
      expect(report(), contains('Device make/model: Example Phone'));
      final expected = report();

      await _tapVisible(tester, 'Copy report');
      expect(copied, [expected]);
      expect(launched, isEmpty);
      await _tapVisible(tester, 'Open email draft');
      expect(launched.single.scheme, 'mailto');
      expect(launched.single.path, 'ocf-app@ocfproject.org');
      expect(launched.single.queryParameters['body'], expected);
      await _tapVisible(tester, 'Open GitHub draft');
      expect(launched.last.host, 'github.com');
      expect(launched.last.path, '/ocfproject-org/ocf-app/issues/new');
      expect(
        launched.last.queryParameters['body'],
        contains('Paste the report'),
      );
      expect(launched.last.toString(), isNot(contains('Example')));
      expect(
        launched.last.queryParameters['body'],
        isNot(contains('Open the detail view')),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _openAndWait(tester, 'Review issue report', 'Report text');
      expect(report(), isNot(contains('Example Phone')));
      expect(report(), isNot(contains('Open the detail view')));
      expect(
        (await tester.runAsync(log.snapshot))?.entries.single.summary,
        'official-detail / open / requested',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'screenshot shares only after an explicit tap and removal clears attachment',
    (tester) async {
      final calls = <Uri>[];
      final shares = <({String report, Uint8List? png})>[];
      var picks = 0;
      final png = await tester.runAsync(() async {
        final recorder = ui.PictureRecorder();
        ui.Canvas(recorder)
            .drawColor(const Color(0xff227733), ui.BlendMode.src);
        final picture = recorder.endRecording();
        final image = await picture.toImage(6, 8);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        picture.dispose();
        return _withPngText(
          bytes!.buffer.asUint8List(),
          'Comment\u0000synthetic private metadata',
        );
      });
      await tester.pumpWidget(
        MaterialApp(
          home: DiagnosticsPage(
            log: log,
            pickScreenshot: () async {
              picks++;
              return png;
            },
            launch: (uri) async {
              calls.add(uri);
              return true;
            },
            copy: (_) async => fail('copy should not be automatic'),
            shareOnDevice: (report, png) async {
              shares.add((report: report, png: png));
              return true;
            },
          ),
        ),
      );
      await _wait(tester, 'Review issue report');
      await _openAndWait(tester, 'Review issue report', 'Report text');
      expect(picks, 0);
      expect(shares, isEmpty);
      final report = tester
          .widget<SelectableText>(
            find.byWidgetPredicate(
              (widget) =>
                  widget is SelectableText &&
                  (widget.data?.contains('Architecture:') ?? false),
            ),
          )
          .data;
      expect(find.byType(RawImage), findsNothing);
      await _show(tester, 'Preview a screenshot');
      await _openAndWait(tester, 'Preview a screenshot', 'Remove screenshot');
      expect(picks, 1);
      expect(calls, isEmpty);
      expect(find.byType(RawImage), findsOneWidget);
      final preview = tester.widget<RawImage>(find.byType(RawImage)).image!;
      expect(preview.width, 6);
      final previewPixels = await tester.runAsync(() => preview.toByteData());
      expect(latin1.decode(png!), contains('synthetic private metadata'));
      expect(shares, isEmpty);
      await _tapVisible(tester, 'Open email draft');
      expect(calls.single.queryParameters['body'], report);
      expect(shares, isEmpty);
      await _show(tester, 'Share on this device');
      await _openAndWait(
        tester,
        'Share on this device',
        'Android share sheet opened.',
      );
      expect(shares.single.report, report);
      expect(shares.single.png, isNotNull);
      final sharedImage = await tester.runAsync(
        () => decodeDiagnosticScreenshot(shares.single.png!),
      );
      expect(sharedImage?.width, 6);
      expect(sharedImage?.height, 8);
      expect(
        latin1.decode(shares.single.png!),
        isNot(contains('synthetic private metadata')),
      );
      final sharedPixels = await tester.runAsync(
        () => sharedImage!.toByteData(),
      );
      expect(
        sharedPixels?.buffer.asUint8List(),
        previewPixels?.buffer.asUint8List(),
      );
      sharedImage?.dispose();
      for (
        var i = 0;
        i < 15 &&
            find.text('Remove screenshot').hitTestable().evaluate().isEmpty;
        i++
      ) {
        await tester.drag(find.byType(ListView), const Offset(0, 100));
        await tester.pumpAndSettle();
      }
      await _tapVisible(tester, 'Remove screenshot');
      expect(find.byType(RawImage), findsNothing);
      await _show(tester, 'Share on this device');
      await _openAndWait(
        tester,
        'Share on this device',
        'Android share sheet opened.',
      );
      expect(shares, hasLength(2));
      expect(shares.last.report, report);
      expect(shares.last.png, isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _openAndWait(tester, 'Review issue report', 'Report text');
      expect(find.byType(RawImage), findsNothing);
      expect(picks, 1);
      expect(await tester.runAsync(() => root.list().toList()), isEmpty);
    },
  );

  test('screenshot decoder rejects non-image bytes', () async {
    await expectLater(
      decodeDiagnosticScreenshot(Uint8List.fromList([80, 75, 3, 4])),
      throwsFormatException,
    );
  });

  testWidgets('renders a readable fallback without raw error details', (
    tester,
  ) async {
    await tester.pumpWidget(const DiagnosticRenderFallback());
    expect(
      find.textContaining('This screen could not finish loading'),
      findsOneWidget,
    );
    expect(find.textContaining('diagnostics'), findsOneWidget);
  });
}

Future<void> _wait(WidgetTester tester, String label) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      if (find.text(label).evaluate().isNotEmpty) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  });
  await tester.pumpAndSettle();
  expect(find.text(label), findsOneWidget);
}

Future<void> _openAndWait(
  WidgetTester tester,
  String button,
  String result,
) async {
  await tester.runAsync(() async {
    await tester.tap(find.text(button));
    await tester.pump();
  });
  await _wait(tester, result);
}

Future<void> _show(WidgetTester tester, String label) async {
  final target = find.text(label);
  for (var i = 0; i < 30 && target.hitTestable().evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView), const Offset(0, -120));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
}

Future<void> _tapVisible(WidgetTester tester, String label) async {
  await _show(tester, label);
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

Uint8List _withPngText(Uint8List png, String text) {
  final data = latin1.encode(text);
  final typeAndData = [...ascii.encode('tEXt'), ...data];
  var crc = 0xffffffff;
  for (final byte in typeAndData) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc >> 1) ^ ((crc & 1) == 1 ? 0xedb88320 : 0);
    }
  }
  return Uint8List.fromList([
    ...png.take(png.length - 12), // before IEND
    ...(ByteData(4)..setUint32(0, data.length)).buffer.asUint8List(),
    ...typeAndData,
    ...(ByteData(4)..setUint32(0, crc ^ 0xffffffff)).buffer.asUint8List(),
    ...png.skip(png.length - 12),
  ]);
}

final class _DoNotStringify {
  @override
  String toString() =>
      throw StateError('Diagnostic exceptions must not be stringified');
}
