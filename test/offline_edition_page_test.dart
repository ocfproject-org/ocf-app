// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/l10n/app_localizations.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/offline_edition_content.dart';
import 'package:ocf_preview/offline_editions.dart';
import 'package:ocf_preview/offline_editions_page.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_audio_export.dart';
import 'package:ocf_preview/official_function_guide.dart';
import 'package:ocf_preview/smart.dart';

import 'offline_editions_test.dart' show firstBytes, recording;

class _ControlledEditionTransfer implements OfficialTransfer {
  final finish = Completer<void>();
  bool cancelled = false;
  int downloads = 0;
  void Function(int, int)? reportProgress;

  @override
  Future<void> verifyEditionManifest(
    List<OfficialAudio> offers, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async {}

  @override
  Future<File> downloadVerifiedEditionRecording(
    Directory root,
    Directory edition,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
    void Function(int, int)? progress,
  }) async {
    downloads++;
    reportProgress = progress;
    progress?.call(2, firstBytes.length);
    await finish.future;
    if (cancelled) throw const TransferCancelled();
    final file = OfficialTransfer.editionAudioPath(
      edition,
      asset,
      format: format,
    );
    await file.parent.create(recursive: true);
    return file.writeAsBytes(firstBytes);
  }

  @override
  void cancel() {
    cancelled = true;
    if (!finish.isCompleted) finish.complete();
  }

  @override
  void close() {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'edition FIFO parks the head, rejects duplicates and keeps its checkpoint',
    (tester) async {
      final root = Directory.systemTemp.createTempSync('ocf-edition-fifo-');
      addTearDown(() => root.deleteSync(recursive: true));
      await tester.binding.setSurfaceSize(const Size(800, 1500));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final first = OfflineEdition([recording('1', firstBytes)]);
      final next = OfflineEdition([
        recording('2', firstBytes, version: '0.4.0'),
      ]);
      final transfers = <_ControlledEditionTransfer>[];
      var unmetered = true;
      Future<void> until(bool Function() ready) async {
        await tester.runAsync(() async {
          for (var i = 0; i < 300 && !ready(); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 16));
          }
        });
        expect(ready(), isTrue);
      }

      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(
            home: OfflineEditionsPage(
              root: root,
              packs: [first, next],
              supplementFor: (_, _, _) => null,
              hasSmartPlay: (_) => false,
              showAndroidMeteredOptionForTest: true,
              environment: () async =>
                  (available: null, validated: true, unmetered: unmetered),
              createTransfer: () {
                final transfer = _ControlledEditionTransfer();
                transfers.add(transfer);
                return transfer;
              },
            ),
          ),
        ),
      );
      final start = find.text('Download this edition');
      await until(() => start.hitTestable().evaluate().isNotEmpty);
      await tester.runAsync(() => tester.tap(start));
      await until(
        () => transfers.length == 1 && transfers.first.downloads == 1,
      );
      final selector = find.byType(DropdownButtonFormField<OfflineEdition>);
      await tester.tap(selector);
      final nextOption = find.text(next.version).last;
      // The live transfer can animate continuously. Wait for the dropdown
      // route we need rather than waiting for the entire UI to go idle.
      await tester.pump(const Duration(milliseconds: 400));
      expect(nextOption.hitTestable(), findsOneWidget);
      await tester.runAsync(() => tester.tap(nextOption));
      await tester.pump(const Duration(milliseconds: 400));
      final queue = find.widgetWithText(OutlinedButton, 'Queue download');
      bool enabled() =>
          queue.evaluate().isNotEmpty &&
          tester.widget<OutlinedButton>(queue).onPressed != null;
      await until(enabled);
      await tester.runAsync(() => tester.tap(queue));
      await until(() => !enabled());
      expect(transfers, hasLength(1));
      await tester.runAsync(() => tester.tap(find.text('Pause download')));
      await until(() => find.textContaining('Paused.').evaluate().isNotEmpty);
      expect(transfers, hasLength(1));
      final store = OfflineEditionStore(root);
      expect((await tester.runAsync(store.pendingDownload))?.tag, first.tag);
      final resume = find.widgetWithText(
        FilledButton,
        'Resume or repair edition',
      );
      await until(() => resume.evaluate().isNotEmpty);
      expect(tester.widget<FilledButton>(resume).onPressed, isNull);
      await tester.tap(selector);
      final firstOption = find.text(first.version).last;
      await tester.pump(const Duration(milliseconds: 400));
      expect(firstOption.hitTestable(), findsOneWidget);
      await tester.runAsync(() => tester.tap(firstOption));
      await tester.pump(const Duration(milliseconds: 400));
      await until(() => resume.evaluate().isNotEmpty &&
          tester.widget<FilledButton>(resume).onPressed != null);
      final metered = find.widgetWithText(
        SwitchListTile,
        'Allow a metered download',
      );
      await tester.ensureVisible(metered);
      await tester.tap(metered);
      await tester.pump();
      expect(tester.widget<SwitchListTile>(metered).value, isTrue);
      unmetered = false;
      await tester.runAsync(() => tester.tap(resume));
      await until(() => transfers.length == 2 && transfers.last.downloads == 1);
      transfers.last.finish.complete();
      // Refusal can occur before a durable checkpoint exists.
      final waitingRetry = find.widgetWithText(FilledButton, 'Download this edition');
      await until(() => transfers.length == 3 &&
          waitingRetry.evaluate().isNotEmpty &&
          tester.widget<FilledButton>(waitingRetry).onPressed == null);
      expect(transfers.last.downloads, 0, reason: 'the waiting request has not consented');

      final enabledSelector = find.byWidgetPredicate(
        (w) => w is DropdownButton<OfflineEdition> && w.onChanged != null,
      );
      await until(() => enabledSelector.evaluate().isNotEmpty);
      await tester.ensureVisible(enabledSelector);
      await tester.tap(enabledSelector);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.runAsync(() => tester.tap(find.text(next.version).last));
      await until(() => find.text(
        'Use an unmetered network or choose Allow a metered download.',
      ).evaluate().isNotEmpty);
      expect(tester.widget<SwitchListTile>(metered).value, isFalse);
      expect(transfers.last.downloads, 0);
      await tester.ensureVisible(metered);
      await tester.tap(metered);
      await tester.pump();
      await tester.runAsync(() => tester.tap(waitingRetry));
      await until(() => transfers.length == 4 && transfers.last.downloads == 1);
      transfers.last.finish.complete();
      await until(() => find.textContaining('ready').evaluate().isNotEmpty);
      expect(await tester.runAsync(() => store.isReady(first)), isTrue);
      expect(await tester.runAsync(() => store.isReady(next)), isTrue);
    },
  );

  for (final finishElsewhere in [false, true]) {
    testWidgets(
      finishElsewhere
          ? 'Back leaves the edition running with one silent completion notice'
          : 'Back leaves the active edition job running; reopen and pause it',
      (tester) async {
        final root = Directory.systemTemp.createTempSync('ocf-edition-route');
        addTearDown(() => root.deleteSync(recursive: true));
        final pack = OfflineEdition([recording('1', firstBytes)]);
        final transfer = _ControlledEditionTransfer();
        var starts = 0;
        final calls = <MethodCall>[];
        final channel = tester.binding.defaultBinaryMessenger;
        channel.setMockMethodCallHandler(ManagedLibrary.channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'startOfficialPackDownloadService' => 'edition-token',
            'officialPackDownloadServiceRunning' => true,
            _ => null,
          };
        });
        addTearDown(() => channel.setMockMethodCallHandler(ManagedLibrary.channel, null));
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => OfflineEditionsPage(
                        root: root,
                        packs: [pack],
                        supplementFor: (_, _, _) => null,
                        hasSmartPlay: (_) => false,
                        androidBackgroundForTest: true,
                        environment: () async =>
                            (available: null, validated: true, unmetered: true),
                        createTransfer: () {
                          starts++;
                          return transfer;
                        },
                      ),
                    ),
                  ),
                  child: const Text('Open editions'),
                ),
              ),
            ),
          ),
        );
        Future<void> until(Finder finder) async {
          await tester.runAsync(() async {
            for (var i = 0; i < 120 && finder.evaluate().isEmpty; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              await tester.pump(const Duration(milliseconds: 20));
            }
          });
          expect(finder, findsOneWidget);
        }

        Future<void> tap(Finder finder) => tester.runAsync(() async {
          await tester.tap(finder);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 450));
        });
        final open = find.text('Open editions');
        final download = find.text('Download this edition');
        final pause = find.text('Pause download');
        await tap(open);
        await until(download);
        await tap(download);
        await until(find.text('50%'));
        await tester.pageBack();
        await tester.pumpAndSettle();
        await until(open.hitTestable());
        expect(transfer.cancelled, isFalse);
        expect(transfer.downloads, 1);
        expect(find.byType(SnackBar), findsNothing);
        final spanish = lookupAppLocalizations(const Locale('es'));
        final portuguese = lookupAppLocalizations(const Locale('pt', 'BR'));
        final english = lookupAppLocalizations(const Locale('en'));
        final previous = calls.lastWhere((call) => call.method == 'progressOfficialPackDownloadService');
        refreshOfflineEditionNotificationCopy(spanish);
        await tester.pump();
        final updated = calls.lastWhere((call) => call.method == 'progressOfficialPackDownloadService');
        expect(updated.arguments['token'], 'edition-token');
        expect(updated.arguments['title'], spanish.offlineEditionTitle);
        expect(updated.arguments['status'], isNot(previous.arguments['status']));
        expect(updated.arguments['percent'], previous.arguments['percent']);
        expect(updated.arguments['percent'], 50);
        refreshOfflineEditionNotificationCopy(portuguese);
        await tester.pump();
        expect(calls.last.arguments['title'], portuguese.offlineEditionTitle);
        expect(calls.last.arguments['percent'], 50);
        refreshOfflineEditionNotificationCopy(english);
        await tester.pump();
        expect(calls.last.arguments['title'], english.offlineEditionTitle);
        expect(calls.last.arguments['status'], previous.arguments['status']);
        expect(calls.last.arguments['percent'], 50);
        expect(calls.where((call) => call.method == 'startOfficialPackDownloadService'), hasLength(1));
        expect(transfer.cancelled, isFalse);
        expect(transfer.downloads, 1);
        if (finishElsewhere) {
          await tester.runAsync(() async => transfer.finish.complete());
          final notice = find.byType(SnackBar);
          await until(notice);
          expect(
            tester.widget<SnackBar>(notice).content,
            isA<Text>().having(
              (text) => text.data,
              'edition',
              contains('0.3.0'),
            ),
          );
          expect(find.text('Open editions').hitTestable(), findsOneWidget);
          expect(
            await tester.runAsync(
              () => OfflineEditionStore(root).isReady(pack),
            ),
            isTrue,
          );
          expect(starts, 1);
          expect(calls.last.method, 'stopOfficialPackDownloadService');
          final afterCompletion = calls.length;
          refreshOfflineEditionNotificationCopy(portuguese);
          await tester.pump();
          expect(calls.length, afterCompletion);
          return;
        }
        await tap(open);
        await until(find.text('50%'));
        expect(starts, 1);
        await tap(pause);
        await until(find.textContaining('Paused.'));
        expect(transfer.cancelled, isTrue);
        expect(calls.last.method, 'stopOfficialPackDownloadService');
        final afterPause = calls.length;
        refreshOfflineEditionNotificationCopy(portuguese);
        await tester.pump();
        expect(calls.length, afterPause);
        expect(
          await tester.runAsync(
            () => OfflineEditionStore(root).pendingDownload(),
          ),
          isNotNull,
        );
      },
    );
  }

  test(
    'network watcher does not interrupt checksums, but rearms for extras',
    () async {
      final watch = EditionNetworkWatch();
      final errors = <Object>[];
      final failure = StateError('No network');
      final delayed = Completer<void>();
      final old = watch.poll(() => delayed.future, errors.add);
      watch.checkFilesLocally();
      var probes = 0;
      Future<void> offline() async {
        probes++;
        throw failure;
      }

      await watch.poll(offline, errors.add);
      expect(probes, 0);
      watch.requireConnection();
      delayed.completeError(failure);
      await old;
      expect(errors, isEmpty);
      await watch.poll(offline, errors.add);
      expect(probes, 1);
      expect(errors, [failure]);
    },
  );

  for (final size in [const Size(800, 1100), const Size(1024, 540)]) {
    testWidgets(
      'edition progress stays visible at ${size.width} × ${size.height}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final root = Directory.systemTemp.createTempSync(
          'ocf-edition-progress',
        );
        addTearDown(() => root.deleteSync(recursive: true));
        final pack = OfflineEdition([recording('1', firstBytes)]);
        final transfers = <_ControlledEditionTransfer>[];
        var unmetered = false;
        final button = find.text('Download this edition');
        final pause = find.text('Pause download');
        final progress = find.byKey(const ValueKey('offline-edition-progress'));
        final actions = find.byKey(const ValueKey('offline-edition-actions'));
        final reason = find.textContaining('Use an unmetered network');
        Future<void> waitFor(bool Function() done) async {
          await tester.runAsync(() async {
            for (var i = 0; i < 300 && !done(); i++) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              await tester.pump(const Duration(milliseconds: 16));
            }
          });
          expect(done(), isTrue);
        }

        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(size.height < 600 ? 2 : 1),
                ),
                child: child!,
              ),
              home: OfflineEditionsPage(
                root: root,
                packs: [pack],
                supplementFor: (_, _, _) => null,
                hasSmartPlay: (_) => false,
                environment: () async =>
                    (available: null, validated: true, unmetered: unmetered),
                createTransfer: () {
                  final transfer = _ControlledEditionTransfer();
                  transfers.add(transfer);
                  return transfer;
                },
              ),
            ),
          );
        });
        bool downloadReady() {
          final buttons = find.widgetWithText(
            FilledButton,
            'Download this edition',
          );
          return buttons.evaluate().length == 1 &&
              tester.widget<FilledButton>(buttons).onPressed != null;
        }

        await waitFor(downloadReady);
        await tester.runAsync(() => tester.tap(button));
        await waitFor(() => reason.evaluate().isNotEmpty);
        expect(transfers.single.downloads, 0);
        expect(progress, findsNothing);
        expect(
          find.descendant(of: actions, matching: reason).hitTestable(),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.error_outline), findsOneWidget);

        unmetered = true;
        // The message can render before the original transfer has finished
        // cleanup and reloaded its state. Wait for a real user action.
        await waitFor(downloadReady);
        await tester.runAsync(() => tester.tap(button));
        await waitFor(
          () =>
              progress.evaluate().isNotEmpty &&
              tester.widget<LinearProgressIndicator>(progress).value == 0.5,
        );
        expect(button, findsNothing);
        expect(find.text('50%'), findsOneWidget);
        expect(reason, findsNothing);
        expect(pause.hitTestable(), findsOneWidget);
        expect(
          tester.getRect(progress).bottom,
          lessThan(tester.getRect(pause).top),
        );
        final bar = tester.getRect(progress);
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pump();
        expect(tester.getRect(progress), bar);
        expect(pause.hitTestable(), findsOneWidget);

        transfers.last.reportProgress!(firstBytes.length, firstBytes.length);
        await tester.pump();
        expect(tester.widget<LinearProgressIndicator>(progress).value, .99);
        expect(find.text('100%'), findsNothing);
        expect(
          await tester.runAsync(() => OfflineEditionStore(root).isReady(pack)),
          isFalse,
        );

        await tester.runAsync(() => tester.tap(pause));
        await waitFor(
          () => find.textContaining('Paused.').evaluate().isNotEmpty,
        );
        expect(transfers.last.cancelled, isTrue);
        expect(progress, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'reopen offers Resume for the exact edition, FLAC and Smart Play',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 1100);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final root = Directory.systemTemp.createTempSync('ocf-edition-selection');
      addTearDown(() => root.deleteSync(recursive: true));
      final packs = OfflineEdition.fromCatalog(
        OfficialAudio.browse(
          File('assets/catalog/catalog.json').readAsBytesSync(),
        ),
      );
      final selected = packs.first;
      final alternative = packs[1];
      const revision = '1234567890abcdef';
      const format = OfficialRecordingFormat.flac;
      final transfer = _ControlledEditionTransfer();
      var checks = 0;
      final store = OfflineEditionStore(root);
      final selection = (
        tag: selected.tag,
        manifest: selected.manifest,
        format: format,
        smartRevision: revision,
        focusBeds: false,
      );
      await tester.runAsync(() async {
        await store.rememberDownload(selection);
        expect(await OfflineEditionStore(root).pendingDownload(), selection);
        await tester.pumpWidget(
          MaterialApp(
            home: OfflineEditionsPage(
              root: root,
              packs: [alternative, selected],
              preferredFormat: OfficialRecordingFormat.mp3,
              smartRevisionFor: (_) => revision,
              supplementFor: (_, _, includeSmartPlay) => includeSmartPlay
                  ? OfflineEditionSupplement(
                      revision: revision,
                      bytes: 4,
                      fetch: (_, _, _) async =>
                          fail('Must not transfer on metered'),
                      verify: (_) async {},
                      cancel: () {},
                    )
                  : null,
              hasSmartPlay: (_) => true,
              environment: () async {
                checks++;
                return (available: null, validated: true, unmetered: false);
              },
              createTransfer: () => transfer,
            ),
          ),
        );
        for (var i = 0; i < 100; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
          if (find.text('Resume or repair edition').evaluate().isNotEmpty &&
              tester
                      .widget<FilledButton>(
                        find.widgetWithText(
                          FilledButton,
                          'Resume or repair edition',
                        ),
                      )
                      .onPressed !=
                  null)
            break;
        }
      });
      expect(find.text(selected.version), findsWidgets);
      expect(find.text(format.label), findsWidgets);
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
      );
      expect(checks, 0);
      final resume = find.text('Resume or repair edition');
      expect(resume.hitTestable(), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(resume);
        for (var i = 0; i < 80 && checks == 0; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
        await tester.pump();
      });
      expect(checks, 1);
      expect(transfer.downloads, 0);
      expect(find.textContaining('Use an unmetered network'), findsOneWidget);
      await tester.runAsync(() async {
        expect(await store.pendingDownload(), selection);
        await store.removeDownload(selected.tag);
        expect(await store.pendingDownload(), isNull);
      });
    },
  );

  testWidgets(
    'whole-edition chooser shows scope without starting any transfer',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(420, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final rows = OfficialAudio.browse(
        File('assets/catalog/catalog.json').readAsBytesSync(),
      );
      final fixtures = OfflineEdition.fromCatalog([
        for (final row in rows)
          if (row.edition == '0.2.0')
            OfficialAudio.fromJson(row.toJson()..remove('flacEncoding'))
          else
            row,
      ]);
      final guides = OfficialFunctionGuides.read(
        File('assets/catalog/function-guides.json').readAsStringSync(),
      );
      final root = Directory.systemTemp.createTempSync('ocf-edition-chooser');
      addTearDown(() => root.deleteSync(recursive: true));
      int environmentReads = 0;
      final recent = fixtures.firstWhere((item) => item.version == '0.3.0');
      final content = offlineEditionContent(
        recent,
        guides,
        format: OfficialRecordingFormat.flac,
        includeSmartPlay: true,
      );
      expect(content, isNotNull);
      expect(content!.revision, isNotNull);
      final reuse = SmartOfflineOriginals(recent.recordings);
      expect(reuse.bytes, 4853512559);
      expect(
        recent.recordingBytes(OfficialRecordingFormat.flac) + content.bytes,
        5059750355,
      );
      final row = recent.recordings.firstWhere(smartEdition);
      final data = row.toJson();
      final encoding = data['flacEncoding']! as Map<String, Object?>;
      final different = OfficialAudio.fromJson({
        ...data,
        'flacEncoding': {...encoding, 'sha256': '0' * 64},
      });
      expect(SmartOfflineOriginals([different]).bytes, 0);
      final mp3Content = offlineEditionContent(
        recent,
        guides,
        format: OfficialRecordingFormat.mp3,
        includeSmartPlay: true,
      )!;
      expect(mp3Content.revision, isNull);
      expect(
        mp3Content.bytes,
        content.bytes + reuse.bytes - smartOfflineEstimate('0.3.0')!.totalBytes,
      );
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: OfflineEditionsPage(
              root: root,
              packs: fixtures,
              preferredFormat: OfficialRecordingFormat.flac,
              supplementFor: (pack, format, includeSmartPlay) =>
                  offlineEditionContent(
                    pack,
                    guides,
                    format: format,
                    includeSmartPlay: includeSmartPlay,
                  ),
              smartRevisionFor: (pack) => smartOfflineRevision(pack.version),
              hasSmartPlay: (pack) => pack.recordings.any(smartEdition),
              environment: () async {
                environmentReads++;
                return (available: 0, validated: false, unmetered: false);
              },
            ),
          ),
        );
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump();
        }
      });
      expect(
        find.textContaining('60 original recordings (FLAC)'),
        findsOneWidget,
      );
      final checkbox = find.widgetWithText(
        CheckboxListTile,
        'Include Smart Play',
      );
      expect(tester.widget<CheckboxListTile>(checkbox).value, isFalse);
      expect(
        find.textContaining('Total package size · 4.61 GiB'),
        findsOneWidget,
      );
      expect(find.textContaining('Smart Play and transcripts ·'), findsNothing);
      Future<void> toggleSmart() async {
        await tester.runAsync(() async {
          await tester.ensureVisible(checkbox);
          await tester.tap(checkbox);
          for (var i = 0; i < 20; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 16));
          }
        });
        await tester.pumpAndSettle();
      }

      await toggleSmart();
      expect(tester.widget<CheckboxListTile>(checkbox).value, isTrue);
      expect(
        find.textContaining('Smart Play and transcripts ·'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Total package size · 4.71 GiB'),
        findsOneWidget,
      );
      await toggleSmart();
      expect(tester.widget<CheckboxListTile>(checkbox).value, isFalse);
      expect(
        find.textContaining('Total package size · 4.61 GiB'),
        findsOneWidget,
      );
      await toggleSmart();
      expect(find.text('Download this edition'), findsOneWidget);
      expect(environmentReads, 0);
      Future<void> chooseFormat(String label) async {
        await tester.runAsync(() async {
          final format = find.byType(DropdownButton<OfficialRecordingFormat>);
          await tester.ensureVisible(format);
          await tester.tap(format);
          await tester.pumpAndSettle();
          await tester.tap(find.text(label).last);
          for (var i = 0; i < 20; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump(const Duration(milliseconds: 16));
          }
        });
        await tester.pumpAndSettle();
      }

      await chooseFormat('MP3');
      expect(checkbox, findsNothing);
      expect(
        find.textContaining('60 original recordings (MP3) · 3.68 GiB'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Total package size · 3.68 GiB'),
        findsOneWidget,
      );
      expect(
        find.textContaining('No FLAC Smart Play files will be downloaded.'),
        findsOneWidget,
      );
      expect(find.textContaining('Smart Play and transcripts ·'), findsNothing);
      await chooseFormat('FLAC');

      await tester.runAsync(() async {
        final selector = find.byType(DropdownButton<OfflineEdition>);
        await tester.ensureVisible(selector);
        await tester.tap(selector);
        await tester.pumpAndSettle();
        await tester.tap(find.text('0.2.0').last);
        for (var i = 0; i < 20; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
      });
      await tester.pumpAndSettle();
      expect(
        find.textContaining('FLAC is not available for every recording'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Download this edition'),
            )
            .onPressed,
        isNull,
      );
      await chooseFormat('MP3');
      expect(
        find.textContaining('59 original recordings (MP3)'),
        findsOneWidget,
      );
      expect(
        find.text('This edition has no supported Smart Play download.'),
        findsOneWidget,
      );
      expect(environmentReads, 0);
    },
  );

  testWidgets('adding Smart Play never disables copying ready FLAC originals', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(600, 1200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final offer = OfficialAudio.browse(
      File('assets/catalog/catalog.json').readAsBytesSync(),
    ).firstWhere(smartEdition);
    final tinyOriginal = OfficialAudio.fromJson({
      ...offer.toJson(),
      'flacEncoding': {
        ...(offer.toJson()['flacEncoding']! as Map<String, Object?>),
        'bytes': 4,
        'sha256': sha256.convert(utf8.encode('fLaC')).toString(),
      },
    });
    final pack = OfflineEdition([tinyOriginal]);
    const format = OfficialRecordingFormat.flac;
    final root = Directory.systemTemp.createTempSync('ocf-edition-add-smart');
    addTearDown(() => root.deleteSync(recursive: true));
    final folder = OfflineEditionStore(root).directory(pack);
    final audio = OfficialTransfer.editionAudioPath(
      folder,
      tinyOriginal,
      format: format,
    );
    audio.parent.createSync(recursive: true);
    audio.writeAsStringSync('fLaC');
    OfficialTransfer.editionReadyPath(folder, format).writeAsStringSync(
      jsonEncode({
        'schema': 1,
        'tag': pack.tag,
        'edition': pack.version,
        'manifestSha256': pack.manifest,
        'smartRevision': null,
        'assets': pack.assetIds,
        'recordingFormat': 'flac',
        'encodingAssets': [tinyOriginal.encoding(format)!.assetId],
      }),
    );
    const revision = '1234567890abcdef';
    final extra = OfflineEditionSupplement(
      revision: revision,
      bytes: 4,
      fetch: (_, _, _) async => fail('Toggling must not download anything'),
      verify: (_) async {},
      cancel: () {},
    );
    final destination = Directory.systemTemp.createTempSync(
      'ocf-edition-copy-destination',
    );
    addTearDown(() => destination.deleteSync(recursive: true));
    var copies = 0;
    final finishFirstCopy = Completer<void>();
    Future<void> settleIO() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: OfflineEditionsPage(
            root: root,
            packs: [pack],
            preferredFormat: format,
            supplementFor: (_, _, include) => include ? extra : null,
            smartRevisionFor: (_) => revision,
            hasSmartPlay: (_) => true,
            export: (recordings, selectedFormat, {required onProgress}) async {
              expect(recordings.single.assetId, tinyOriginal.assetId);
              expect(selectedFormat, format);
              copies++;
              final result = await exportOfflineOfficialRecordings(
                root,
                recordings,
                format: selectedFormat,
                onProgress: onProgress,
                chooseDesktopFolder: () async => destination.path,
              );
              if (copies == 1) await finishFirstCopy.future;
              return result;
            },
          ),
        ),
      );
      await settleIO();
    });
    final toggle = find.widgetWithText(CheckboxListTile, 'Include Smart Play');
    await tester.runAsync(() async {
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await settleIO();
    });
    expect(find.widgetWithText(FilledButton, 'Add Smart Play'), findsOneWidget);
    final copy = find.widgetWithText(
      FilledButton,
      'Copy FLAC recordings to a folder',
    );
    await tester.runAsync(() async {
      await tester.ensureVisible(copy);
      await tester.pump();
      expect(copy.hitTestable(), findsOneWidget);
      await tester.tap(copy);
      await settleIO();
    });
    expect(copies, 1);
    expect(find.text('Copying recordings: 0 of 1 verified'), findsOneWidget);
    expect(tester.widget<FilledButton>(copy).onPressed, isNull);
    await tester.runAsync(() async {
      finishFirstCopy.complete();
      await settleIO();
    });
    expect(find.text('Copying recordings: 0 of 1 verified'), findsNothing);
    final exported = destination.listSync().whereType<File>().single;
    expect(exported.path, endsWith('.flac'));
    expect(exported.readAsStringSync(), 'fLaC');
    expect(audio.readAsStringSync(), 'fLaC');
    expect(find.widgetWithText(FilledButton, 'Add Smart Play'), findsOneWidget);

    // Readiness uses stored length. Export still verifies the digest and
    // reports a source problem rather than suggesting the folder is full.
    audio.writeAsStringSync('bad!');
    await tester.runAsync(() async {
      await tester.ensureVisible(copy);
      await tester.pump();
      expect(copy.hitTestable(), findsOneWidget);
      await tester.tap(copy);
      await settleIO();
    });
    expect(copies, 2);
    expect(
      find.text(
        'Could not verify the saved FLAC. Download it again before copying.',
      ),
      findsOneWidget,
    );
    expect(destination.listSync().whereType<File>().length, 1);
    expect(exported.readAsStringSync(), 'fLaC');
  });

  testWidgets(
    'older local edition can be removed even after leaving the catalog',
    (tester) async {
      final root = Directory.systemTemp.createTempSync(
        'ocf-edition-remove-widget-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final old = OfficialTransfer.editionPath(root, 'audio-0.1.0');
      final recent = OfficialTransfer.editionPath(root, 'audio-0.3.0');
      old.createSync(recursive: true);
      recent.createSync(recursive: true);
      final custom = File('${root.path}/session-timeline.json')
        ..writeAsStringSync('keep');
      await tester.runAsync(() async {
        await tester.pumpWidget(
          MaterialApp(
            home: OfflineEditionsPage(
              root: root,
              packs: const [],
              supplementFor: (_, _, _) => null,
              hasSmartPlay: (_) => false,
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 100));
        await tester.pump();
      });
      expect(find.text('Downloaded editions'), findsOneWidget);
      final remove = find.widgetWithText(
        OutlinedButton,
        'Remove edition 0.1.0?',
      );
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Your custom sessions, templates, voice recordings',
        ),
        findsOneWidget,
      );
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(FilledButton, 'Remove edition'));
        for (var i = 0; i < 300 && (old.existsSync() ||
            remove.evaluate().isNotEmpty); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 16));
        }
      });
      await tester.pumpAndSettle();
      expect(remove, findsNothing);
      expect(find.text('Remove edition 0.3.0?'), findsOneWidget);
      expect(old.existsSync(), isFalse);
      expect(recent.existsSync(), isTrue);
      expect(custom.readAsStringSync(), 'keep');
    },
  );

  for (final fixture in [
    (
      locale: const Locale('es'),
      title: 'Descargar una edición sin conexión',
      download: 'Descargar esta edición',
      count: '60 grabaciones originales (MP3)',
      failed: 'Conéctate a una red con acceso a internet para continuar.',
    ),
    (
      locale: const Locale('pt', 'BR'),
      title: 'Baixar uma edição offline',
      download: 'Baixar esta edição',
      count: '60 gravações originais (MP3)',
      failed: 'Conecte-se a uma rede com acesso à internet para continuar.',
    ),
  ]) {
    testWidgets(
      'draft locale ${fixture.locale} renders edition and network recovery',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(403, 880);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final pack = OfflineEdition.fromCatalog(
          OfficialAudio.browse(
            File('assets/catalog/catalog.json').readAsBytesSync(),
          ),
        ).firstWhere((item) => item.version == '0.3.0');
        final root = Directory.systemTemp.createTempSync('ocf-edition-draft');
        addTearDown(() => root.deleteSync(recursive: true));
        var checks = 0;
        await tester.runAsync(() async {
          await tester.pumpWidget(
            MaterialApp(
              locale: fixture.locale,
              supportedLocales: const [Locale('es'), Locale('pt', 'BR')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              home: OfflineEditionsPage(
                root: root,
                packs: [pack],
                supplementFor: (_, _, _) => null,
                hasSmartPlay: (_) => false,
                environment: () async {
                  checks++;
                  return (available: null, validated: false, unmetered: false);
                },
              ),
            ),
          );
          for (var i = 0; i < 20; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
          final button = find.text(fixture.download);
          await tester.ensureVisible(button);
          expect(find.text(fixture.title), findsOneWidget);
          expect(find.text('0.3.0'), findsOneWidget);
          final inventory = tester.widget<Text>(
            find.textContaining(fixture.count),
          );
          expect(inventory.data, matches(RegExp(r'\d+,\d+ (GiB|MiB)')));
          expect(checks, 0);
          await tester.tap(button);
          for (var i = 0; i < 60 && checks == 0; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await tester.pump();
          }
          await tester.pump();
        });
        expect(checks, 1);
        expect(find.text(fixture.failed), findsOneWidget);
        expect(root.listSync(), isEmpty);
      },
    );
  }
}
