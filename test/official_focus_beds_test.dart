// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/download_completion_notice.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/local_storage.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/tv_presentation.dart';

Map<String, Object> _row(int level) => {
  'level': level,
  'tag': 'focus-beds-0.3.0',
  'bytes': 2000000,
  'sha256': 'a' * 64,
  'seconds': 1200,
};
String _catalog(List<Map<String, Object>> beds) =>
    jsonEncode({'schema': 1, 'beds': beds});

class _EmptyLibrary extends ManagedLibrary {
  _EmptyLibrary([this.items = const []]) : super(Directory.systemTemp);

  final List<LocalAudio> items;

  @override
  Future<List<LocalAudio>> list() async => items;
}

const _locales = [Locale('en'), Locale('es'), Locale('pt', 'BR')];

Widget _localized(Locale locale, Widget screen) => MaterialApp(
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
  home: Scaffold(body: screen),
);

void main() {
  testWidgets('TV preset search releases D-pad focus and selects the filtered result', (tester) async {
    await tester.binding.setSurfaceSize(const Size(960, 540));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final beds = OfficialFocusBed.decode(_catalog([_row(3), _row(10), _row(11)]));
    final queue = QuickPresetDownloads(android: false);
    addTearDown(queue.dispose);
    final downloaded = <int>[];
    final saved = <LocalAudio>[];
    await tester.pumpWidget(MaterialApp(
      builder: (_, child) => TelevisionPresentation(child: child!),
      home: Scaffold(body: Center(child: OfficialFocusBedButton(
        library: _EmptyLibrary(saved),
        searchable: true,
        quickDownloads: queue,
        load: () async => beds,
        onSelected: (_, _) {},
        save: (bed, _, __) async {
          downloaded.add(bed.level);
          final item = LocalAudio(bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200);
          saved.add(item);
          return item;
        },
      ))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose an official Focus bed'));
    await tester.pumpAndSettle();
    final field = find.byType(TextField);
    final editor = tester.widget<EditableText>(find.byType(EditableText));
    await tester.tap(field);
    await tester.enterText(field, 'Focus 11');
    await tester.pumpAndSettle();
    expect(editor.focusNode.hasFocus, isTrue);
    expect(find.text(beds.last.title), findsOneWidget);
    expect(find.text(beds.first.title), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(editor.focusNode.hasFocus, isFalse, reason: 'Down must leave the editor');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(editor.focusNode.hasFocus, isFalse, reason: 'Up returns to the nonediting search stop');
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(editor.focusNode.hasFocus, isTrue, reason: 'Select explicitly begins search editing');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(editor.focusNode.hasFocus, isFalse, reason: 'IME Search must leave the editor');
    expect(downloaded, isEmpty, reason: 'Moving focus must not activate downloads');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.select);
    await tester.pumpAndSettle();
    expect(downloaded, [11], reason: 'D-pad selects only the filtered row, not bulk');
    expect(tester.takeException(), isNull);
  });

  testWidgets('named Quick Play download remains active when the picker closes',
      (tester) async {
    final beds = OfficialFocusBed.decode(_catalog([_row(10)]));
    final bed = beds.single;
    final queue = QuickPresetDownloads(android: false);
    addTearDown(queue.dispose);
    final saved = <LocalAudio>[];
    final gate = Completer<void>();
    var picked = 0;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: [
      QuickPresetDownloadStatus(downloads: queue, showResult: true),
      OfficialFocusBedButton(
        library: _EmptyLibrary(saved),
        load: () async => beds,
        quickDownloads: queue,
        searchable: true,
        onSelected: (_, _) => picked++,
        save: (bed, transfer, progress) async {
          progress(1, 2);
          await gate.future;
          expect(transfer.cancelled, isFalse);
          final item = LocalAudio(
            bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200,
          );
          saved.add(item);
          return item;
        },
      ),
    ]))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose an official Focus bed'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(bed.title));
    await tester.pump();
    expect(find.text('Downloading ${bed.title} (1 of 1)'), findsOneWidget);
    expect(queue.progress, .5);
    await expectLater(
      officialCacheAccess.clear(() async => fail('cleanup must not start')),
      throwsA(isA<Exception>()),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(queue.busy, isTrue);
    expect(find.text('Downloading ${bed.title} (1 of 1)'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(saved, hasLength(1));
    expect(picked, 0);
    expect(find.text('Saved for offline use: ${bed.title}'), findsOneWidget);
  });

  testWidgets('an active queued download does not block searching or using a verified saved bed',
      (tester) async {
    final root = Directory.systemTemp.createTempSync('ocf-focus-active-');
    addTearDown(() => root.deleteSync(recursive: true));
    final bytes = [0x66, 0x4c, 0x61, 0x43, 1, 2, 3];
    final beds = OfficialFocusBed.decode(_catalog([
      {..._row(10), 'sha256': sha256.convert(bytes).toString(), 'bytes': bytes.length},
      _row(11),
    ]));
    final saved = beds.first;
    final missing = beds.last;
    final library = ManagedLibrary(root);
    final media = Directory('${root.path}/media')..createSync();
    final item = LocalAudio(saved.sha, 'flac', saved.title, MediaRole.signalBed, 1200);
    final audio = File('${media.path}/${saved.key}')..writeAsBytesSync(bytes);
    File('${audio.path}.json').writeAsStringSync(jsonEncode(item.toJson()));
    final queue = QuickPresetDownloads(android: false);
    addTearDown(queue.dispose);
    final gate = Completer<void>();
    OfficialFocusBed? selected;
    // Disk-backed library reads and checksum verification run in real time.
    // Wait for observable UI/selection state rather than a fixed scheduler delay.
    Future<void> driveUntil(bool Function() ready) async {
      final deadline = Stopwatch()..start();
      while (!ready() && deadline.elapsed < const Duration(seconds: 5)) {
        await tester.pump(const Duration(milliseconds: 30));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(ready(), isTrue, reason: 'expected asynchronous operation did not finish');
    }

    final choose = find.text('Choose an official Focus bed');
    final savedTile = find.widgetWithText(ListTile, saved.title);
    final missingTile = find.widgetWithText(ListTile, missing.title);
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Column(children: [
        QuickPresetDownloadStatus(downloads: queue, showResult: true),
        OfficialFocusBedButton(
          library: library, quickDownloads: queue, searchable: true,
          load: () async => beds,
          onSelected: (bed, _) => selected = bed,
          save: (bed, transfer, progress) async {
            progress(1, 2);
            await gate.future;
            expect(transfer.cancelled, isFalse);
            return LocalAudio(bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200);
          },
        ),
      ]))));
      await driveUntil(() => choose.evaluate().isNotEmpty);
    });
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(choose);
      await driveUntil(() => missingTile.hitTestable().evaluate().isNotEmpty);
    });
    await tester.pumpAndSettle();
    await tester.tap(missingTile);
    await tester.pump();
    expect(queue.busy, isTrue);
    final search = find.byType(TextField);
    expect(tester.widget<TextField>(search).enabled, isTrue);
    await tester.enterText(search, saved.title);
    await tester.pump();
    expect(savedTile, findsOneWidget);
    expect(tester.widget<ListTile>(savedTile).enabled, isTrue);
    expect(find.descendant(of: savedTile, matching: find.byIcon(Icons.check_circle_outline)), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(savedTile);
      await driveUntil(() => selected != null);
    });
    await tester.pumpAndSettle();
    expect(selected, saved);
    expect(queue.busy, isTrue);
    gate.complete();
    await tester.pumpAndSettle();
    expect(selected, saved, reason: 'download completion must not replace the selection');
    expect(find.text('Saved for offline use: ${missing.title}'), findsOneWidget);
  });

  for (final cancelA in [false, true]) {
    test('explicit Focus queue deduplicates and drains FIFO; cancel active: $cancelA', () async {
      final [a, b, d] = OfficialFocusBed.decode(_catalog([
        _row(10),
        {..._row(11), 'sha256': 'b' * 64},
        {..._row(12), 'sha256': 'd' * 64},
      ]));
      final copy = lookupAppLocalizations(const Locale('en'));
      final starts = <OfficialFocusBed>[];
      final completions = <String>[];
      final aStarted = Completer<void>();
      final releaseA = Completer<void>();
      final drained = Completer<void>();
      final queue = QuickPresetDownloads(android: false,
          onCompleted: (message) => completions.add(message(copy)));
      addTearDown(queue.dispose);
      queue.addListener(() {
        if (!queue.busy && starts.contains(d) && !drained.isCompleted) drained.complete();
      });
      Future<LocalAudio> save(OfficialFocusBed bed, OfficialTransfer transfer,
          void Function(int, int) progress) async {
        starts.add(bed);
        progress(1, 2);
        if (bed == a) {
          aStarted.complete();
          await releaseA.future;
          if (transfer.cancelled) throw const TransferCancelled();
        }
        progress(2, 2);
        return LocalAudio(bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200);
      }
      queue.enqueue(a, save, copy);
      await aStarted.future;
      queue.enqueue(b, save, copy);
      queue.enqueue(b, save, copy);
      queue.enqueue(d, save, copy);
      expect(queue.pendingBeds, [b, d]);
      expect(starts, [a]);
      if (cancelA) queue.cancel();
      releaseA.complete();
      await drained.future;
      expect(starts, [a, b, d]);
      expect(queue.pendingBeds, isEmpty);
      expect(completions, [
        if (!cancelA) 'Saved for offline use: ${a.title}',
        'Saved for offline use: ${b.title}',
        'Saved for offline use: ${d.title}',
      ]);
    });
  }

  testWidgets('completion appears on the current route and dismisses on the next', (tester) async {
    late BuildContext home;
    final bed = OfficialFocusBed.decode(_catalog([_row(10)])).single;
    final copy = lookupAppLocalizations(const Locale('en'));
    final completion = DownloadCompletionNotice();
    addTearDown(completion.dismiss);
    final queue = QuickPresetDownloads(
      android: false,
      onCompleted: (notice) => completion.show(notice(copy)),
    );
    addTearDown(queue.dispose);
    final gate = Completer<void>();
    await tester.pumpWidget(MaterialApp(navigatorObservers: [completion], home: Scaffold(body: Builder(
      builder: (context) {
        home = context;
        return QuickPresetDownloadStatus(downloads: queue, showResult: true);
      },
    ))));
    final task = queue.download([bed], (bed, _, progress) async {
      progress(1, 2);
      await gate.future;
      return LocalAudio(bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200);
    }, copy, batch: false);
    await tester.pump();
    unawaited(Navigator.of(home).push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('Different screen')),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Different screen'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    await task;
    expect(queue.result, isNull, reason: 'do not duplicate the global cue inline');
    expect(find.text('Saved for offline use: ${bed.title}'), findsOneWidget);
    unawaited(Navigator.of(home).push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('Another screen')),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Another screen'), findsOneWidget);
    expect(find.text('Saved for offline use: ${bed.title}'), findsNothing);
    Navigator.of(home).pop();
    await tester.pumpAndSettle();
    expect(find.text('Saved for offline use: ${bed.title}'), findsNothing);
  });

  test('a cache hit alone does not advertise a new download', () async {
    final bed = OfficialFocusBed.decode(_catalog([_row(10)])).single;
    final queue = QuickPresetDownloads(android: false);
    addTearDown(queue.dispose);
    final item = LocalAudio(bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200);
    expect(await queue.download(
      [bed], (_, _, _) async => item,
      lookupAppLocalizations(const Locale('en')), batch: false,
    ), item);
    expect(queue.result, isNull);
  });

  testWidgets('bulk confirmation skips saved and duplicate presets',
      (tester) async {
    final beds = OfficialFocusBed.decode(_catalog([
      _row(10), {..._row(11), 'sha256': 'b' * 64},
      {..._row(12), 'sha256': 'b' * 64}, {..._row(15), 'sha256': 'c' * 64},
    ]));
    final queue = QuickPresetDownloads(android: false);
    addTearDown(queue.dispose);
    final saved = <LocalAudio>[
      LocalAudio(beds.first.sha, 'flac', 'Previously saved', MediaRole.signalBed, 1200),
    ];
    final seen = <int>[];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: OfficialFocusBedButton(
      library: _EmptyLibrary(saved), quickDownloads: queue,
      searchable: true, load: () async => beds,
      onSelected: (_, _) => fail('Bulk should not choose playback'),
      save: (bed, transfer, progress) async {
        seen.add(bed.level);
        progress(1, 1);
        final item = LocalAudio(bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200);
        saved.add(item);
        return item;
      },
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose an official Focus bed'));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Download missing presets'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('Download 2 missing presets?'), findsOneWidget);
    expect(seen, isEmpty);
    await tester.runAsync(() async {
      await tester.tap(find.widgetWithText(FilledButton, 'Download missing presets'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(seen, [11, 15]);
    expect(find.text('Saved 2 presets for offline use.'), findsOneWidget);
  });

  testWidgets('Android foreground notification receives the preset and percentage',
      (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      ManagedLibrary.channel,
      (call) async {
        calls.add(call);
        return switch (call.method) {
          'startOfficialPackDownloadService' => 'test-token',
          'officialPackDownloadServiceRunning' => true,
          _ => null,
        };
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      ManagedLibrary.channel, null,
    ));
    final bed = OfficialFocusBed.decode(_catalog([_row(10)])).single;
    final queue = QuickPresetDownloads(android: true);
    addTearDown(queue.dispose);
    final finish = Completer<void>();
    late OfficialTransfer activeTransfer;
    late void Function(int, int) reportProgress;
    final task = queue.download([bed], (bed, transfer, progress) async {
      activeTransfer = transfer;
      reportProgress = progress;
      progress(1, 2);
      await finish.future;
      return LocalAudio(bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200);
    }, lookupAppLocalizations(const Locale('en')), batch: false);
    await tester.pump();
    final spanish = lookupAppLocalizations(const Locale('es'));
    queue.updateNotificationCopy(spanish);
    await tester.pump();
    expect(calls.last.method, 'progressOfficialPackDownloadService');
    expect(calls.last.arguments['token'], 'test-token');
    expect(calls.last.arguments['title'], spanish.quickPlay);
    expect(calls.last.arguments['status'], spanish.quickPresetDownloading(bed.displayTitle(spanish), 1, 1));
    expect(calls.last.arguments['percent'], 50);
    final sent = calls.length;
    queue.updateNotificationCopy(spanish);
    await tester.pump();
    expect(calls.length, sent);
    final portuguese = lookupAppLocalizations(const Locale('pt', 'BR'));
    queue.updateNotificationCopy(portuguese);
    await tester.pump();
    expect(calls.last.arguments['title'], portuguese.quickPlay);
    expect(calls.last.arguments['status'], portuguese.quickPresetDownloading(bed.displayTitle(portuguese), 1, 1));
    expect(calls.last.arguments['percent'], 50);
    // Drive the saved transfer's actual progress callback from the test's
    // zone, outside pump: the queue catches errors from the save callback,
    // so matchers inside that callback can be mistaken for transfer failures.
    expect(queue.busy, isTrue);
    expect(activeTransfer.cancelled, isFalse);
    final beforeProgress = calls.length;
    reportProgress(3, 4);
    await tester.pump();
    expect(queue.busy, isTrue);
    expect(queue.progress, .75);
    final updates = calls.skip(beforeProgress).toList();
    expect(updates.where((call) => call.method == 'startOfficialPackDownloadService' ||
        call.method == 'stopOfficialPackDownloadService'), isEmpty);
    final update = updates.singleWhere((call) => call.method == 'progressOfficialPackDownloadService');
    expect(update.arguments['token'], 'test-token');
    expect(update.arguments['title'], portuguese.quickPlay);
    expect(update.arguments['status'], portuguese.quickPresetDownloading(bed.displayTitle(portuguese), 1, 1));
    expect(update.arguments['percent'], 75);
    final english = lookupAppLocalizations(const Locale('en'));
    queue.updateNotificationCopy(english);
    await tester.pump();
    expect(calls.last.arguments['title'], english.quickPlay);
    expect(calls.last.arguments['status'], english.quickPresetDownloading(bed.displayTitle(english), 1, 1));
    expect(calls.last.arguments['percent'], 75);
    expect(calls.where((c) => c.method == 'startOfficialPackDownloadService'), hasLength(1));
    finish.complete();
    await tester.pump();
    await task;
    expect(calls.first.method, 'startOfficialPackDownloadService');
    expect(calls.first.arguments['status'], contains(bed.title));
    expect(calls.any((c) => c.method == 'progressOfficialPackDownloadService' &&
        c.arguments['percent'] == 50 && c.arguments['status'].toString().contains(bed.title)), isTrue);
    expect(calls.last.method, 'stopOfficialPackDownloadService');
    final stopped = calls.length;
    queue.updateNotificationCopy(portuguese);
    await tester.pump();
    expect(calls.length, stopped);
  });

  testWidgets('preset notification refreshes a pending service start and queued request', (tester) async {
    final calls = <MethodCall>[];
    final nativeStart = Completer<String>();
    final channel = tester.binding.defaultBinaryMessenger;
    var starts = 0;
    channel.setMockMethodCallHandler(ManagedLibrary.channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'startOfficialPackDownloadService' => ++starts == 1 ? nativeStart.future : 'next-token',
        'officialPackDownloadServiceRunning' => true,
        _ => null,
      };
    });
    addTearDown(() => channel.setMockMethodCallHandler(ManagedLibrary.channel, null));
    final [first, next] = OfficialFocusBed.decode(_catalog([_row(10), {..._row(11), 'sha256': 'b' * 64}]));
    final queue = QuickPresetDownloads(android: true);
    addTearDown(queue.dispose);
    final english = lookupAppLocalizations(const Locale('en'));
    final portuguese = lookupAppLocalizations(const Locale('pt', 'BR'));
    final finishFirst = Completer<void>();
    final finishNext = Completer<void>();
    Future<LocalAudio> save(OfficialFocusBed bed, OfficialTransfer transfer, void Function(int, int) progress) async {
      progress(1, 2);
      await (bed == first ? finishFirst : finishNext).future;
      expect(transfer.cancelled, isFalse);
      return LocalAudio(bed.sha, 'flac', bed.title, MediaRole.signalBed, 1200);
    }
    final active = queue.download([first], save, english, batch: false);
    queue.enqueue(next, save, english);
    await tester.pump();
    queue.updateNotificationCopy(portuguese);
    await tester.pump();
    expect(calls.where((c) => c.method == 'progressOfficialPackDownloadService'), isEmpty);
    nativeStart.complete('first-token');
    await tester.pump();
    expect(calls.any((c) => c.method == 'progressOfficialPackDownloadService' &&
        c.arguments['token'] == 'first-token' && c.arguments['title'] == portuguese.quickPlay), isTrue);
    finishFirst.complete();
    await tester.pump();
    await active;
    await tester.pump();
    final second = calls.where((c) => c.method == 'startOfficialPackDownloadService').last;
    expect(starts, 2);
    expect(second.arguments['title'], portuguese.quickPlay);
    expect(second.arguments['status'], portuguese.quickPresetDownloading(next.displayTitle(portuguese), 1, 1));
    finishNext.complete();
    await tester.pumpAndSettle();
    expect(queue.busy, isFalse);
  });

  test(
    'catalog sorts unique levels, deriving immutable first-party URLs only',
    () {
      final beds = OfficialFocusBed.decode(_catalog([_row(21), _row(10)]));
      expect(beds.map((bed) => bed.level), [10, 21]);
      expect(
        beds.first.url.toString(),
        'https://github.com/ocfproject-org/open-consciousness-functions-audio/releases/download/focus-beds-0.3.0/ocf-focus-10-farfield.flac',
      );
      for (final unsafe in [
        [_row(10), _row(10)],
        [
          {..._row(10), 'tag': '../latest'},
        ],
        [
          {..._row(10), 'sha256': '0'},
        ],
        [
          {..._row(10), 'bytes': -1},
        ],
        [
          {..._row(10), 'url': 'https://invalid.example/file.flac'},
        ],
      ]) {
        expect(
          () => OfficialFocusBed.decode(_catalog(unsafe)),
          throwsFormatException,
        );
      }
    },
  );

  test(
    'reuse verifies existing audio without downloading or copying it',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-focus-saved-');
      addTearDown(() => root.delete(recursive: true));
      final bytes = [0x66, 0x4c, 0x61, 0x43, 1, 2, 3];
      final bed = OfficialFocusBed.decode(
        _catalog([
          {
            ..._row(10),
            'sha256': sha256.convert(bytes).toString(),
            'bytes': bytes.length,
          },
        ]),
      ).single;
      final library = ManagedLibrary(root);
      final media = await Directory('${root.path}/media').create();
      final installed = LocalAudio(
        bed.sha,
        'flac',
        bed.title,
        MediaRole.signalBed,
        1200,
      );
      final audio = await File('${media.path}/${bed.key}').writeAsBytes(bytes);
      await File('${audio.path}.json')
          .writeAsString(jsonEncode(installed.toJson()));

      // Each new library instance represents a fresh app launch. No transfer
      // progress or staging must occur when the exact bytes are cached.
      final alreadySaved = await findInstalledOfficialFocusBed(library, bed);
      expect(alreadySaved?.key, bed.key);
      final restarted = ManagedLibrary(root);
      final transfer = OfficialTransfer();
      addTearDown(transfer.close);
      var progress = 0;
      final selected = await installOfficialFocusBed(
        restarted,
        bed,
        transfer,
        (_, _) => progress++,
      );
      expect(selected.key, bed.key);
      expect(restarted.pathOf(selected), audio.path);
      expect(progress, 0);
      expect(await Directory('${root.path}/intake').exists(), isFalse);

      await audio.writeAsBytes([...bytes.take(bytes.length - 1), 4]);
      await expectLater(
        findInstalledOfficialFocusBed(restarted, bed),
        throwsFormatException,
      );
      expect(await audio.readAsBytes(), [...bytes.take(bytes.length - 1), 4]);
    },
  );

  for (final (locale, choose, saved, corrupt) in const [
    (
      Locale('en'),
      'Choose an official Focus bed',
      '20 min · Saved in Library · works offline',
      'The Library copy changed. Remove it from Library before downloading again.',
    ),
    (
      Locale('es'),
      'Elegir un fondo oficial de Foco',
      '20 min · Guardado en la biblioteca · sin conexión',
      'La copia de la biblioteca cambió. Elimínala de la biblioteca antes de descargarla de nuevo.',
    ),
    (
      Locale('pt', 'BR'),
      'Escolher uma base oficial de Foco',
      '20 min · Salva na biblioteca · funciona sem internet',
      'A cópia da biblioteca foi alterada. Remova-a da biblioteca antes de baixar novamente.',
    ),
  ]) {
    testWidgets(
      'reuse the same cached file after reopening, then reject altered bytes: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final root = (await tester.runAsync(
          () => Directory.systemTemp.createTemp('ocf-focus-picker-offline-'),
        ))!;
        addTearDown(() => root.delete(recursive: true));
        final library = ManagedLibrary(root);
        final bytes = [102, 76, 97, 67, 1, 2, 3, 4];
        final hash = sha256.convert(bytes).toString();
        final bed = OfficialFocusBed.decode(
          _catalog([
            {..._row(10), 'bytes': bytes.length, 'sha256': hash},
          ]),
        ).single;
        final metadata = LocalAudio(
          hash,
          'flac',
          bed.title,
          MediaRole.signalBed,
          1200,
        );
        final file = File(library.pathOf(metadata));
        await tester.runAsync(() async {
          await file.parent.create();
          await file.writeAsBytes(bytes);
          await File('${file.path}.json')
              .writeAsString(jsonEncode(metadata.toJson()));
        });
        final selected = <String>[];
        var transfers = 0;
        await tester.pumpWidget(
          _localized(
            locale,
            OfficialFocusBedButton(
              library: library,
              load: () async => [bed],
              save: (_, _, _) async {
                transfers++;
                throw StateError('Transfer path called offline');
              },
              onSelected: (_, item) => selected.add(library.pathOf(item)),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Advance real disk I/O separately from Flutter's fake test clock.
        Future<void> driveUntil(bool Function() ready) async {
          final watch = Stopwatch()..start();
          while (!ready() && watch.elapsed < const Duration(seconds: 5)) {
            await tester.pump(const Duration(milliseconds: 30));
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
        }

        final savedLabel = find.text(saved);
        final tile = find.text('Focus 10 · Farfield');
        Future<void> revealSaved() async {
          var attempts = 0;
          await driveUntil(
            () => tile.hitTestable().evaluate().isNotEmpty || ++attempts > 15,
          );
          await _scrollTo(tester, tile);
          expect(savedLabel, findsOneWidget);
        }

        for (var i = 0; i < 2; i++) {
          await tester.runAsync(() async {
            await tester.tap(find.text(choose));
            await revealSaved();
          });
          expect(savedLabel, findsOneWidget);
          await tester.pumpAndSettle();
          await tester.runAsync(() async {
            await tester.tap(tile);
            await driveUntil(() => selected.length > i);
          });
          await tester.pumpAndSettle();
          expect(selected, List.filled(i + 1, file.path));
        }
        final revised = [...bytes.take(bytes.length - 1), 0];
        await tester.runAsync(() => file.writeAsBytes(revised));
        await tester.runAsync(() async {
          await tester.tap(find.text(choose));
          await revealSaved();
        });
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(tile);
          await driveUntil(() => find.text(corrupt).evaluate().isNotEmpty);
        });
        await tester.pumpAndSettle();
        expect(find.text(corrupt), findsOneWidget);
        expect(selected, List.filled(2, file.path));
        expect(transfers, 0);
        expect(await tester.runAsync(file.readAsBytes), revised);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('picker distinguishes saved Focus beds from fresh downloads', (
    tester,
  ) async {
    final beds = OfficialFocusBed.decode(
      _catalog([
        _row(10),
        {..._row(21), 'sha256': 'b' * 64},
      ]),
    );
    final saved = LocalAudio(
      beds.first.sha,
      'flac',
      'Renamed locally',
      MediaRole.signalBed,
      1200,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OfficialFocusBedButton(
            library: _EmptyLibrary([saved]),
            load: () async => beds,
            onSelected: (_, _) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose an official Focus bed'));
    await tester.pumpAndSettle();
    expect(
      find.text('20 min · Saved in Library · works offline'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    expect(find.text('20 min · 2.0 MB'), findsOneWidget);
  });

  testWidgets(
    'template choice filters by level; download is explicit and selects saved audio',
    (tester) async {
      final beds = OfficialFocusBed.decode(_catalog([_row(10), _row(11)]));
      var requests = 0;
      LocalAudio? selection;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OfficialFocusBedButton(
              library: _EmptyLibrary(),
              level: 11,
              load: () async => beds,
              onSelected: (bed, item) {
                expect(bed.level, 11);
                selection = item;
              },
              save: (bed, transfer, progress) async {
                requests++;
                expect(bed.level, 11);
                return LocalAudio(
                  bed.sha,
                  'flac',
                  bed.title,
                  MediaRole.signalBed,
                  1200,
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(requests, 0);
      await tester.tap(find.text('Choose the official Focus 11 bed'));
      await tester.pumpAndSettle();
      expect(requests, 0);
      expect(find.text('Focus 10 · Farfield'), findsNothing);
      expect(find.text('20 min · 2.0 MB'), findsOneWidget);
      await tester.tap(find.text('Focus 11 · Farfield'));
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(selection?.key, beds.last.key);
      expect(selection?.role, MediaRole.signalBed);
    },
  );

  testWidgets(
    'timeline picker lists all offered levels, cancel leaves selection alone',
    (tester) async {
      final beds = OfficialFocusBed.decode(_catalog([_row(10), _row(21)]));
      final pending = Completer<LocalAudio>();
      OfficialTransfer? transfer;
      var selections = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OfficialFocusBedButton(
              library: _EmptyLibrary(),
              load: () async => beds,
              onSelected: (_, _) => selections++,
              save: (bed, active, progress) {
                transfer = active;
                return pending.future;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose an official Focus bed'));
      await tester.pumpAndSettle();
      expect(find.text('Focus 10 · Farfield'), findsOneWidget);
      await tester.tap(find.text('Focus 21 · Farfield'));
      await tester.pump();
      await tester.tap(find.text('Cancel download'));
      expect(transfer?.cancelled, true);
      pending.completeError(const TransferCancelled());
      await tester.pumpAndSettle();
      expect(find.text('Download canceled. You can retry.'), findsOneWidget);
      expect(selections, 0);
    },
  );

  for (final locale in const [Locale('es'), Locale('pt', 'BR')]) {
    testWidgets(
      'localized download cancellation and checksum failure: $locale',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final copy = await AppLocalizations.delegate.load(locale);
        final bed = OfficialFocusBed.decode(_catalog([_row(10)])).single;
        late Completer<LocalAudio> pending;
        OfficialTransfer? transfer;
        void Function(int, int)? report;
        var selected = 0;
        await tester.pumpWidget(
          _localized(
            locale,
            OfficialFocusBedButton(
              library: _EmptyLibrary(),
              load: () async => [bed],
              onSelected: (_, _) => selected++,
              save: (_, active, progress) {
                transfer = active;
                report = progress;
                pending = Completer<LocalAudio>();
                return pending.future;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(copy.ofbedChoose));
        await tester.pumpAndSettle();
        expect(find.text(copy.ofbedTitle), findsOneWidget);
        await _scrollTo(tester, find.text(bed.title));
        await tester.tap(find.text(bed.title));
        report!(50, 100);
        await tester.pump();
        final progress = tester.widget<LinearProgressIndicator>(
          find.byWidgetPredicate(
            (widget) =>
                widget is LinearProgressIndicator &&
                widget.semanticsLabel == copy.ofbedDownloading,
          ),
        );
        expect(progress.value, .5);
        expect(progress.semanticsLabel, copy.ofbedDownloading);
        await _scrollTo(tester, find.text(copy.ofbedCancel), backwards: true);
        await tester.tap(find.text(copy.ofbedCancel));
        expect(transfer!.cancelled, isTrue);
        pending.completeError(const TransferCancelled());
        await tester.pumpAndSettle();
        expect(find.text(copy.ofbedCanceled), findsOneWidget);
        await _scrollTo(tester, find.text(bed.title));
        await tester.tap(find.text(bed.title));
        report!(100, 100);
        await tester.pump();
        expect(
          tester
              .widget<TextButton>(
                find.widgetWithText(TextButton, copy.ofbedVerifying),
              )
              .onPressed,
          isNull,
        );
        pending.completeError(
          const FormatException(
            'The download checksum did not match. Nothing was installed.',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(copy.ofbedBadDigest), findsOneWidget);
        expect(selected, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

Future<void> _scrollTo(
  WidgetTester tester,
  Finder target, {
  bool backwards = false,
}) async {
  for (var n = 0; n < 20 && target.hitTestable().evaluate().isEmpty; n++) {
    await tester.drag(
      find.byType(ListView).first,
      Offset(0, backwards ? 120 : -120),
    );
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(target.hitTestable(), findsOneWidget);
}
