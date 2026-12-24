// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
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
import 'package:ocf_preview/l10n/app_localizations.dart';

void main() {
  late Directory root;
  late DiagnosticsLog log;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocf-diagnostics-test-');
    log = DiagnosticsLog(() async => root);
    expect(await log.setEnabled(true), isTrue);
  });

  tearDown(() => root.delete(recursive: true));

  test('default off on fresh and legacy installs, persistent opt-in and revoke', () async {
    final fresh = await Directory.systemTemp.createTemp('ocf-optin-test-');
    addTearDown(() => fresh.delete(recursive: true));
    final directory = Directory('${fresh.path}/diagnostics');
    final first = DiagnosticsLog(() async => directory);
    await first.initialize();
    first.record(DiagnosticEvent.officialDetailsFailed);
    expect(first.enabled, isFalse);
    expect((await first.snapshot()).entries, isEmpty);
    expect(await directory.exists(), isFalse);
    await directory.create();
    final legacy = File('${directory.path}/events-v1.log');
    await legacy.writeAsString('officialDetailsFailed\n');
    final upgrade = DiagnosticsLog(() async => directory);
    await upgrade.initialize();
    expect(upgrade.enabled, isFalse);
    expect((await upgrade.snapshot()).entries, isEmpty);
    expect(await upgrade.setEnabled(true), isTrue);
    expect((await upgrade.snapshot()).entries, isEmpty);
    upgrade.record(DiagnosticEvent.officialDetailsRequested);
    expect((await upgrade.snapshot()).entries.single.summary, contains('requested'));
    final reopened = DiagnosticsLog(() async => directory);
    await reopened.initialize();
    expect(reopened.enabled, isTrue);
    expect(await reopened.setEnabled(false), isTrue);
    reopened.record(DiagnosticEvent.officialDetailsFailed);
    expect((await reopened.snapshot()).entries, isEmpty);
    final off = DiagnosticsLog(() async => directory);
    await off.initialize();
    expect(off.enabled, isFalse);
    expect((await off.snapshot()).entries, isEmpty);
    expect(await legacy.exists(), isTrue);
    expect(await off.clear(), isTrue);
    expect(await legacy.exists(), isFalse);
  });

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
    final file = File('${root.path}/events-v2.log');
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
      final files = (await root.list().toList()).where((file) => file.path.contains("events-v2")).toList();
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
      expect(await unavailable.setEnabled(true), isFalse);
      unavailable.record(DiagnosticEvent.officialDetailsFailed);
      final fallback = await unavailable.snapshot();
      expect(unavailable.enabled, isFalse);
      expect(fallback.entries, isEmpty);
    },
  );

  test('Android exit summaries allow only bounded app-only fields', () {
    expect(
      summarizeAndroidExitHistory([
        {
          'code': 'native-crash',
          'ageMinutes': 2,
          'signal': 11,
          'description': 'private file path or raw trace',
        },
        {'code': 'unknown private exception', 'ageMinutes': 2},
        {'code': 'anr', 'ageMinutes': -1},
        {'code': 'low-memory', 'ageMinutes': 10081},
        {'code': 'managed-crash', 'ageMinutes': 5, 'signal': 11},
        {'code': 'signaled', 'ageMinutes': 5, 'signal': 65},
        {'code': 'anr', 'ageMinutes': 3},
        {'code': 'low-memory', 'ageMinutes': 4},
        {'code': 'managed-crash', 'ageMinutes': 5},
      ]),
      [
        'native-crash; age-min=2; signal=11',
        'anr; age-min=3',
        'low-memory; age-min=4',
      ],
    );
    expect(summarizeAndroidExitHistory([]), isEmpty);
    expect(
      summarizeAndroidExitHistory([
        null,
        'raw report',
        {'code': 'anr'},
      ]),
      isEmpty,
    );
  });

  testWidgets('revoking consent discards an in-flight reviewed exit result', (tester) async {
    final pending = Completer<List<Object?>?>();
    var reads = 0;
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: DiagnosticsPage(log: log, readExitHistory: () {
          reads++;
          return pending.future;
        }),
      ));
    });
    await _wait(tester, 'Review issue report');
    await tester.runAsync(() async {
      await tester.tap(find.text('Review issue report'));
      await tester.pump();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(reads, 1);
      expect(await log.setEnabled(false), isTrue);
      pending.complete([{'code': 'native-crash', 'ageMinutes': 0, 'signal': 11}]);
      await tester.pump();
    });
    await _wait(tester, 'Diagnostics were turned off. This report is no longer available.');
    expect(find.byType(SelectableText), findsNothing);
    expect(find.text('Copy report'), findsNothing);
  });

  testWidgets('review is disabled until explicit opt-in and disables on revoke', (tester) async {
    var reads = 0;
    await tester.runAsync(() async {
      expect(await log.setEnabled(false), isTrue);
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: DiagnosticsPage(
          log: log,
          readExitHistory: () async {
            reads++;
            return [];
          },
        ),
      ));
      for (var i = 0; i < 60; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await tester.pump();
        if (find.byType(SwitchListTile).evaluate().isNotEmpty) break;
      }
    });
    await tester.pumpAndSettle();
    final optIn = find.widgetWithText(SwitchListTile, 'Enable diagnostics');
    final review = find.widgetWithText(FilledButton, 'Review issue report');
    expect(tester.widget<SwitchListTile>(optIn).value, isFalse);
    expect(tester.widget<FilledButton>(review).onPressed, isNull);
    expect(reads, 0);
    Future<void> toggle() async {
      await tester.runAsync(() async {
        await tester.tap(optIn);
        await tester.pump();
        for (var i = 0; i < 60; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
          await tester.pump();
          if (optIn.evaluate().isNotEmpty &&
              tester.widget<SwitchListTile>(optIn).onChanged != null) break;
        }
      });
      await tester.pumpAndSettle();
    }
    await toggle();
    expect(tester.widget<SwitchListTile>(optIn).value, isTrue);
    expect(tester.widget<FilledButton>(review).onPressed, isNotNull);
    expect(reads, 0);
    await toggle();
    expect(tester.widget<SwitchListTile>(optIn).value, isFalse);
    expect(tester.widget<FilledButton>(review).onPressed, isNull);
    expect(reads, 0);
  });

  for (final locale in const [Locale('es'), Locale('pt', 'BR')]) {
    testWidgets('localized diagnostics remain review-only at 200%: $locale', (
      tester,
    ) async {
      final copied = <String>[];
      final launched = <Uri>[];
      var modelReads = 0;
      var exitReads = 0;
      await tester.binding.setSurfaceSize(const Size(420, 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.runAsync(() async {
        log.record(DiagnosticEvent.officialDetailsRequested);
        await log.snapshot();
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            supportedLocales: const [
              Locale('en'),
              Locale('es'),
              Locale('pt', 'BR'),
            ],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: DiagnosticsPage(
              log: log,
              version: '0.1.0-alpha.98',
              buildNumber: '98',
              launch: (uri) async {
                launched.add(uri);
                return true;
              },
              copy: (text) async => copied.add(text),
              readDevice: () async {
                modelReads++;
                return 'Synthetic device';
              },
              readExitHistory: () async {
                exitReads++;
                return [
                  {
                    'code': 'native-crash',
                    'ageMinutes': 6,
                    'signal': 11,
                    'description': 'private trace',
                  },
                ];
              },
            ),
          ),
        );
        for (var i = 0; i < 60; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
          await tester.pump();
          if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
        }
      });
      await tester.pumpAndSettle();
      final copy = await AppLocalizations.delegate.load(locale);
      expect(find.widgetWithText(AppBar, copy.diagTitle), findsOneWidget);
      expect(exitReads, 0);
      await _show(tester, copy.diagReview);
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(FilledButton, copy.diagReview));
        await tester.pump();
        for (var i = 0; i < 60; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 5));
          await tester.pump(const Duration(milliseconds: 25));
          if (find.byType(TextField).evaluate().isNotEmpty) break;
        }
      });
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, copy.diagReview), findsOneWidget);
      expect(modelReads, 0);
      expect(exitReads, 1);
      expect(launched, isEmpty);
      expect(copied, isEmpty);
      await _show(tester, copy.diagReportText);
      final reportWidget = find.byWidgetPredicate(
        (w) =>
            w is SelectableText &&
            (w.data?.contains(copy.maintenanceDiagArch('')) ?? false),
      );
      await tester.scrollUntilVisible(
        reportWidget,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      final report = tester.widget<SelectableText>(reportWidget).data!;
      expect(report, contains(copy.diagAndroidExitHeading));
      expect(report, contains('native-crash; age-min=6; signal=11'));
      expect(report, isNot(contains('private trace')));
      expect(
        report,
        contains(
          locale.languageCode == 'es'
              ? 'Versión de OCF: 0.1.0-alpha.98 (compilación 98)'
              : 'Versão do OCF: 0.1.0-alpha.98 (build 98)',
        ),
      );
      expect(report, isNot(contains('What happened:')));
      expect(report, contains(copy.maintenanceDiagWhatHappened));
      expect(report, contains(copy.maintenanceDiagWhatExpected));
      expect(report, contains(copy.maintenanceDiagSteps));
      expect(report, contains(copy.maintenanceDiagRecent));
      expect(report, contains('official-detail / open / requested'));
      expect(report, isNot(contains('Synthetic device')));
      await _tapVisible(tester, copy.diagCopy);
      expect(copied, [report]);
      expect(launched, isEmpty);
      expect(modelReads, 0);

      // The exact reviewed localized text is handed off only by a user tap.
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      // InputDecoration text is painted as a label, not a tappable button.
      // Locate the actual editable control and assert its localized label.
      final noteField = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == copy.diagNoteLabel,
      );
      await tester.scrollUntilVisible(
        noteField,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(noteField);
      await tester.pumpAndSettle();
      expect(noteField.hitTestable(), findsOneWidget);
      await tester.enterText(noteField, 'Synthetic private note');
      await tester.pumpAndSettle();
      await _tapVisible(tester, copy.diagIncludeModel);
      expect(modelReads, 1);
      await tester.scrollUntilVisible(
        reportWidget,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      final reviewed = tester.widget<SelectableText>(reportWidget).data!;
      expect(reviewed, contains(copy.maintenanceDiagNote('Synthetic private note')));
      expect(reviewed, contains(copy.maintenanceDiagDevice('Synthetic device')));
      expect(reviewed, isNot(contains('Device make/model:')));
      await _tapVisible(tester, copy.diagEmail);
      expect(launched.single.scheme, 'mailto');
      expect(launched.single.path, 'ocf-app@ocfproject.org');
      expect(launched.single.queryParameters['subject'], copy.maintenanceDiagSubject);
      expect(launched.single.queryParameters['body'], reviewed);
      await _tapVisible(tester, copy.diagGithub);
      expect(launched.last.host, 'github.com');
      expect(launched.last.queryParameters['title'], copy.maintenanceDiagSubject);
      expect(launched.last.queryParameters['body'], copy.maintenanceDiagGitHubBody);
      expect(launched.last.toString(), isNot(contains('Synthetic')));
      expect(tester.takeException(), isNull);
    });
  }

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
      expect(report(), contains('OS: Linux '));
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
      expect((await tester.runAsync(() => root.list().toList()))?.map((f) => f.path.split(Platform.pathSeparator).last), ['consent-v1']);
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
  // The longer reviewed report can occupy the entire viewport at 200%.
  // Advance the actual list scroll position rather than dragging over its
  // selectable text (which may consume a test gesture as text selection).
  final position = tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  for (var i = 0; i < 60 && target.hitTestable().evaluate().isEmpty; i++) {
    final next = (position.pixels + 120).clamp(0.0, position.maxScrollExtent);
    if (next == position.pixels) {
      // A previous user action may still have a snackbar covering the last
      // buttons. Let its real timeout expire, then require the hit test.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      break;
    }
    position.jumpTo(next);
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
