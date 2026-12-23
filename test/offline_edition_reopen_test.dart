// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/offline_editions.dart';
import 'package:ocf_preview/offline_editions_page.dart';
import 'package:ocf_preview/official.dart';

import 'offline_editions_test.dart' show recording;

const mp3 = OfficialRecordingFormat.mp3;
const flac = OfficialRecordingFormat.flac;
const currentRevision = '1234567890abcdef';
const olderRevision = '0123456789abcdef';
const audioBytes = [11, 22, 33, 44];

OfflineEdition syntheticPack() => OfflineEdition([
  OfficialAudio.fromJson({
    ...recording('1', audioBytes).toJson(),
    'stableVoiceId': 'fixture',
    'flacEncoding': {
      'filename': 'fixture.flac',
      'assetId': 'asset-${'a' * 64}',
      'sha256': sha256.convert(audioBytes).toString(),
      'bytes': audioBytes.length,
    },
  }),
]);

(File, File) install(
  Directory root,
  OfflineEdition pack,
  OfficialRecordingFormat format, {
  String? revision,
}) {
  final folder = OfflineEditionStore(root).directory(pack);
  final audio = OfficialTransfer.editionAudioPath(
    folder,
    pack.recordings.single,
    format: format,
  );
  audio.parent.createSync(recursive: true);
  audio.writeAsBytesSync(audioBytes);
  final receipt = OfficialTransfer.editionReadyPath(folder, format);
  receipt.writeAsStringSync(
    jsonEncode({
      'schema': 1,
      'tag': pack.tag,
      'edition': pack.version,
      'manifestSha256': pack.manifest,
      'smartRevision': revision,
      'assets': pack.assetIds,
      if (format == flac) ...{
        'recordingFormat': 'flac',
        'encodingAssets': [pack.recordings.single.encoding(flac)!.assetId],
      },
    }),
  );
  return (audio, receipt);
}

Future<void> tickUntil(WidgetTester tester, Finder target) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 100 && target.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pump(const Duration(milliseconds: 20));
    }
  });
  expect(target, findsWidgets);
}

void main() {
  test(
    'stale Smart revision keeps only valid exact-edition originals ready',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-edition-proof');
      addTearDown(() => root.delete(recursive: true));
      final pack = syntheticPack();
      final store = OfflineEditionStore(root);
      final (audio, receipt) = install(
        root,
        pack,
        flac,
        revision: olderRevision,
      );
      expect(
        (await store.verifiedOriginals(pack, format: flac))?.smartRevision,
        olderRevision,
      );
      expect(
        await store.isReady(pack, smartRevision: currentRevision, format: flac),
        isFalse,
      );
      final originalReceipt = await receipt.readAsString();
      await receipt.writeAsString(
        originalReceipt.replaceFirst(pack.manifest, '0' * 64),
      );
      expect(await store.verifiedOriginals(pack, format: flac), isNull);
      await receipt.writeAsString(originalReceipt);
      await audio.delete();
      expect(await store.verifiedOriginals(pack, format: flac), isNull);
    },
  );

  for (final (installed, preferred) in [(flac, mp3), (mp3, flac)]) {
    testWidgets(
      'reopen recognizes installed ${installed.label}; other format remains actionable',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(560, 950);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final root = Directory.systemTemp.createTempSync('ocf-edition-reopen');
        addTearDown(() => root.deleteSync(recursive: true));
        final pack = syntheticPack();
        final (audio, receipt) = install(root, pack, installed);
        final existingReceipt = receipt.readAsStringSync();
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
                        preferredFormat: preferred,
                        hasSmartPlay: (_) => false,
                        supplementFor: (_, _, _) => null,
                        environment: () async =>
                            fail('Opening must not inspect network'),
                        createTransfer: () =>
                            fail('Opening must not start a transfer'),
                      ),
                    ),
                  ),
                  child: const Text('Open whole edition'),
                ),
              ),
            ),
          ),
        );
        Future<void> open() async {
          await tester.runAsync(() async {
            await tester.tap(find.text('Open whole edition'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));
          });
          await tickUntil(tester, find.text('Downloaded and verified.'));
          expect(find.text(installed.label), findsWidgets);
          expect(find.text('Download this edition'), findsNothing);
          expect(find.text('Resume or repair edition'), findsNothing);
          expect(find.text('Remove edition 0.3.0?'), findsOneWidget);
        }

        await open();
        final format = find.byType(
          DropdownButtonFormField<OfficialRecordingFormat>,
        );
        await tester.tap(format);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.text(preferred.label).hitTestable());
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 450));
        });
        await tickUntil(tester, find.text('Download this edition'));
        expect(find.text('Downloaded and verified.'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await open();
        expect(
          await tester.runAsync(() => receipt.readAsString()),
          existingReceipt,
        );
        expect(audio.readAsBytesSync(), audioBytes);
        await tester.runAsync(
          () => HttpOverrides.runZoned(() async {
            final playable = await OfficialTransfer.resolveVerifiedOfflineFile(
              root,
              pack.recordings.single,
              format: installed,
            );
            expect(await playable?.readAsBytes(), audioBytes);
          }, createHttpClient: (_) => throw StateError('Network denied')),
        );
        expect(
          await tester.runAsync(
            () => OfflineEditionStore(root).pendingDownload(),
          ),
          isNull,
        );
      },
    );
  }

  testWidgets(
    'originals remain ready; transcripts and outdated Smart can be added separately',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(560, 1080);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final root = Directory.systemTemp.createTempSync(
        'ocf-edition-extras-reopen',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      final pack = syntheticPack();
      final (audio, receipt) = install(
        root,
        pack,
        flac,
        revision: olderRevision,
      );
      final existingReceipt = receipt.readAsStringSync();
      final transcript = File(
        '${receipt.parent.path}/synthetic-transcript.txt',
      );
      var sidecarFetches = 0;
      var environmentChecks = 0;
      var online = false;
      await tester.runAsync(
        () => tester.pumpWidget(
          MaterialApp(
            home: OfflineEditionsPage(
              root: root,
              packs: [pack],
              preferredFormat: flac,
              hasSmartPlay: (_) => true,
              smartRevisionFor: (_) => currentRevision,
              environment: () async {
                environmentChecks++;
                return (available: null, validated: online, unmetered: true);
              },
              supplementFor: (_, _, include) => OfflineEditionSupplement(
                revision: include ? currentRevision : null,
                bytes: 10,
                quickVerify: (_) async => transcript.exists(),
                quickVerifySmart: include ? (_) async => true : null,
                fetch: (_, beforeFile, progress) async {
                  if (include)
                    fail('Adding transcripts must not fetch Smart Play');
                  sidecarFetches++;
                  await beforeFile();
                  await transcript.writeAsString('local text');
                  progress(10);
                },
                verify: (_) async => expect(await transcript.exists(), isTrue),
                cancel: () {},
              ),
              export: (_, _, {required onProgress}) async =>
                  fail('Opening and adding text must not export'),
            ),
          ),
        ),
      );
      final addText = find.text('Add available transcripts');
      await tickUntil(tester, addText);
      expect(
        find.text('Original recordings already downloaded.'),
        findsOneWidget,
      );
      final copy = find.widgetWithText(FilledButton, 'Copy FLAC recordings to a folder');
      final remove = find.widgetWithText(OutlinedButton, 'Remove edition 0.3.0?');
      expect(tester.widget<FilledButton>(copy).onPressed, isNotNull);
      expect(tester.widget<OutlinedButton>(remove).onPressed, isNotNull);
      expect(find.text('Download this edition'), findsNothing);
      expect(find.text('Resume or repair edition'), findsNothing);
      expect(sidecarFetches, 0);
      expect(environmentChecks, 0);

      final toggle = find.text('Include Smart Play');
      await tester.runAsync(() async {
        await tester.tap(toggle);
        await tester.pump();
      });
      await tickUntil(tester, find.text('Add Smart Play'));
      expect(addText, findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(addText.hitTestable());
        await tester.pump();
      });
      await tickUntil(tester, find.text(
        'Connect to a network with internet access to continue.',
      ));
      final transcriptRetry = find.widgetWithText(
        FilledButton, 'Resume transcript download',
      );
      await tickUntil(tester, transcriptRetry);
      expect(tester.widget<FilledButton>(copy).onPressed, isNull);
      expect(tester.widget<OutlinedButton>(remove).onPressed, isNull);
      expect(sidecarFetches, 0);
      expect(find.text('Resume or repair edition'), findsNothing);
      // Smart stays checked but a named transcript-only retry must not fetch it.
      online = true;
      await tester.runAsync(() => tester.tap(transcriptRetry));
      await tickUntil(tester, find.text('Transcripts are available offline.'));
      expect(sidecarFetches, 1);
      expect(receipt.readAsStringSync(), existingReceipt);
      expect(audio.readAsBytesSync(), audioBytes);
      expect(
        await tester.runAsync(
          () => OfflineEditionStore(root).pendingDownload(),
        ),
        isNull,
      );
      // The job reports verified transcripts before its service teardown
      // and asynchronous edition reload finish. Add Smart Play was already
      // visible before the transfer, so wait for the refreshed controls.
      await tester.runAsync(() async {
        for (var i = 0; i < 100; i++) {
          if (addText.evaluate().isEmpty &&
              copy.evaluate().length == 1 &&
              remove.evaluate().length == 1 &&
              tester.widget<FilledButton>(copy).onPressed != null &&
              tester.widget<OutlinedButton>(remove).onPressed != null) {
            return;
          }
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      await tickUntil(tester, find.text('Add Smart Play'));
      expect(addText, findsNothing);
      expect(tester.widget<FilledButton>(copy).onPressed, isNotNull);
      expect(tester.widget<OutlinedButton>(remove).onPressed, isNotNull);
    },
  );

  testWidgets('parked Smart Play requires its exact visible options', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final root = Directory.systemTemp.createTempSync('ocf-smart-plan-');
    addTearDown(() => root.deleteSync(recursive: true));
    final pack = syntheticPack();
    final (audio, receipt) = install(root, pack, flac);
    final original = audio.readAsBytesSync();
    final originalReceipt = receipt.readAsBytesSync();
    var outbound = 0;
    final offline = find.text('Connect to a network with internet access to continue.');
    await tester.pumpWidget(MaterialApp(home: OfflineEditionsPage(
      root: root,
      packs: [pack],
      preferredFormat: flac,
      hasSmartPlay: (_) => true,
      smartRevisionFor: (_) => currentRevision,
      environment: () async {
        outbound++;
        return (available: null, validated: false, unmetered: false);
      },
      supplementFor: (_, _, include) => OfflineEditionSupplement(
        revision: include ? currentRevision : null,
        bytes: 10,
        quickVerify: (_) async => true,
        quickVerifySmart: (_) async => false,
        fetch: (_, _, _) async => fail('An offline test must not fetch Smart data'),
        verify: (_) async {},
        cancel: () {},
      ),
    )));
    final toggle = find.widgetWithText(CheckboxListTile, 'Include Smart Play');
    final add = find.widgetWithText(FilledButton, 'Add Smart Play');
    await tickUntil(tester, find.text('Downloaded and verified.'));
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tickUntil(tester, add);
    await tester.tap(add);
    await tickUntil(tester, offline);
    expect(outbound, 1);
    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pump();
    final restore = find.widgetWithText(
      OutlinedButton, 'Restore paused download options',
    );
    final blocked = find.widgetWithText(FilledButton, 'Download this edition');
    await tickUntil(tester, restore);
    expect(tester.widget<FilledButton>(blocked).onPressed, isNull);
    await tester.tap(blocked, warnIfMissed: false);
    expect(outbound, 1);
    await tickUntil(tester, find.byWidgetPredicate(
      (widget) => widget is OutlinedButton && widget.onPressed != null &&
          widget.child is Text &&
          (widget.child! as Text).data == 'Restore paused download options',
    ));
    await tester.tap(restore);
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(toggle).value, isTrue);
    expect(outbound, 1);
    expect(audio.readAsBytesSync(), original);
    expect(receipt.readAsBytesSync(), originalReceipt);
  });
}
