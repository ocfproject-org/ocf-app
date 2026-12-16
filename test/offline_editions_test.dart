// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/offline_editions.dart';
import 'package:ocf_preview/official.dart';

const firstBytes = [1, 2, 3, 4];
const secondBytes = [10, 20, 30, 40];

OfficialAudio recording(
  String idChar,
  List<int> data, {
  String version = '0.3.0',
}) => OfficialAudio(
  assetId: 'asset-${idChar * 64}',
  title: 'Fixture $idChar',
  functionId: 'OCF-FND-00$idChar',
  tag: 'audio-$version',
  edition: version,
  locale: 'en-US',
  voice: 'Original voice',
  sha: sha256.convert(data).toString(),
  bytes: data.length,
  filename: 'recording$idChar.mp3',
  sourceCommit: 'a' * 40,
  manifestSha: 'a' * 64,
);

class _SyntheticTransfer implements OfficialTransfer {
  final seen = <String>[];
  final formats = <OfficialRecordingFormat>[];
  List<int>? flacBytes;
  String? fail;
  List<String>? expected;
  @override
  Future<void> verifyEditionManifest(
    List<OfficialAudio> offers, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  }) async {
    expect(offers.map((item) => item.assetId).toList(), expected);
    formats.add(format);
  }

  @override
  Future<File> downloadVerifiedEditionRecording(
    Directory root,
    Directory edition,
    OfficialAudio asset, {
    OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
    void Function(int, int)? progress,
  }) async {
    seen.add(asset.assetId);
    if (asset.assetId == fail) throw const TransferCancelled();
    final f = OfficialTransfer.editionAudioPath(edition, asset, format: format);
    await f.parent.create(recursive: true);
    return f.writeAsBytes(
      format == OfficialRecordingFormat.flac
          ? flacBytes!
          : asset.assetId.endsWith('1')
          ? firstBytes
          : secondBytes,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'FLAC edition survives reload without replacing the MP3 edition files',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-flac-edition-');
      addTearDown(() => root.delete(recursive: true));
      const flac = OfficialRecordingFormat.flac,
          mp3 = OfficialRecordingFormat.mp3;
      const payload = [102, 76, 97, 67, 0, 1, 2];
      final a = OfficialAudio.fromJson({
        ...recording('1', firstBytes).toJson(),
        'stableVoiceId': 'fixture-voice',
        'flacEncoding': {
          'assetId': 'asset-${'2' * 64}',
          'sha256': sha256.convert(payload).toString(),
          'bytes': payload.length,
          'filename': 'fixture.flac',
        },
      });
      final pack = OfflineEdition([a]);
      final store = OfflineEditionStore(root);
      final transfer = _SyntheticTransfer()
        ..expected = [a.assetId]
        ..flacBytes = payload;
      final needed = <int>[];
      Future<void> fetch(
        OfficialRecordingFormat format, {
        OfflineEditionSupplement? supplement,
      }) => store.download(
        pack,
        originals: transfer,
        format: format,
        supplement: supplement,
        checkEnvironment: (bytes) async => needed.add(bytes),
        checkCancelled: () {},
        progress: (_, _, _) {},
      );
      expect(pack.recordingBytes(flac), payload.length);
      await fetch(flac);
      expect(needed, [payload.length, payload.length]);
      expect(transfer.formats, [flac]);
      expect(await store.isReady(pack, format: flac), isTrue);
      expect(await store.isReady(pack, format: mp3), isFalse);
      expect(
        await OfficialTransfer.availableOfflineFile(root, a, format: mp3),
        isNull,
      );
      final verified = await OfficialTransfer.resolveVerifiedOfflineFile(
        root,
        a,
        format: flac,
      );
      expect(verified!.path, endsWith('.flac'));
      expect(await verified.readAsBytes(), payload);
      expect(
        (await store.savedRecordings()).single.encoding(flac)!.bytes,
        payload.length,
      );
      expect(
        (await OfficialTransfer.editionSupplementReceipt(store.directory(pack)))
            .path,
        endsWith('ready-flac.json'),
      );
      const revision = '1234567890abcdef';
      expect(
        await store.isReady(pack, format: flac, smartRevision: revision),
        isFalse,
      );
      var smartDownloads = 0;
      await fetch(
        flac,
        supplement: OfflineEditionSupplement(
          revision: revision,
          bytes: 1,
          fetch: (_, _, progress) async {
            smartDownloads++;
            progress(1);
          },
          verify: (_) async {},
          cancel: () {},
        ),
      );
      expect(smartDownloads, 1);
      expect(transfer.seen, [
        a.assetId,
      ]); // Upgrading does not fetch the original again.
      expect(
        await store.isReady(pack, format: flac, legacySmartRevision: revision),
        isTrue,
      );
      await fetch(
        flac,
      ); // Originals-only repair does not remove the Smart receipt.
      expect(smartDownloads, 1);
      expect(
        await store.isReady(pack, format: flac, smartRevision: revision),
        isTrue,
      );
      await fetch(mp3);
      expect(await store.isReady(pack, format: mp3), isTrue);
      expect(
        await store.isReady(pack, format: flac, legacySmartRevision: revision),
        isTrue,
      );
      expect(await verified.readAsBytes(), payload);
    },
  );

  test('removing only one recognized edition leaves personal data and unrelated packs', () async {
    final root = await Directory.systemTemp.createTemp(
      'ocf-remove-one-edition-',
    );
    addTearDown(() => root.delete(recursive: true));
    final store = OfflineEditionStore(root);
    final old = OfficialTransfer.editionPath(root, 'audio-0.1.0');
    final current = OfficialTransfer.editionPath(root, 'audio-0.3.0');
    final unrecognized = Directory('${old.parent.path}/not-an-edition');
    for (final folder in [old, current, unrecognized]) {
      await folder.create(recursive: true);
    }
    final customPaths = [
      'session-timeline.json',
      'personal-accepted-takes.json',
      'templates/my-template.json',
      'media/my-voice.wav',
      'official-offline/keep-this-recording.flac',
    ];
    final kept = <File>[];
    for (final path in customPaths) {
      final file = File('${root.path}/$path');
      await file.parent.create(recursive: true);
      kept.add(await file.writeAsString(path));
    }
    await Link('${old.path}/link-to-voice-dir').create('${root.path}/media');
    await Link('${old.parent.path}/audio-0.2.0').create('${root.path}/media');
    expect(await store.downloadedTags(), ['audio-0.3.0', 'audio-0.1.0']);
    await store.removeDownload('audio-0.1.0');
    await store.removeDownload('audio-0.2.0');
    await expectLater(store.removeDownload('../media'), throwsFormatException);
    expect(await old.exists(), isFalse);
    expect(await current.exists(), isTrue);
    expect(await unrecognized.exists(), isTrue);
    for (final (index, file) in kept.indexed) {
      expect(await file.readAsString(), customPaths[index]);
    }
  });

  test('public edition manifests agree with every catalog MP3', () {
    final fixture = Platform.environment['OCF_EDITION_METADATA_PROOFS']!;
    final offers = OfficialAudio.browse(
      File('assets/catalog/catalog.json').readAsBytesSync(),
    );
    final packs = OfflineEdition.fromCatalog(offers);
    expect(packs.map((p) => p.recordings.length), [60, 59, 59]);
    for (final pack in packs) {
      final body = File('$fixture/${pack.tag}.json').readAsBytesSync();
      validateCompleteEditionManifest(pack.recordings, body);
      if (pack.supports(OfficialRecordingFormat.flac)) {
        for (final recording in pack.recordings) {
          recording.verifyManifest(body, format: OfficialRecordingFormat.flac);
        }
      }
      expect(
        () => validateCompleteEditionManifest(
          pack.recordings.skip(1).toList(),
          body,
        ),
        throwsFormatException,
      );
    }
  }, skip: Platform.environment['OCF_EDITION_METADATA_PROOFS'] == null);

  test(
    'groups exact catalog tags and keeps recording and edition identities',
    () {
      final latest = recording('1', firstBytes);
      final old = recording('2', secondBytes, version: '0.2.0');
      final groups = OfflineEdition.fromCatalog([latest, old]);
      expect(groups.map((p) => p.tag), [latest.tag, old.tag]);
      expect(() => OfflineEdition([latest, old]), throwsFormatException);
      expect(() => OfflineEdition([latest, latest]), throwsFormatException);
    },
  );

  test('partial pack never admits playback; resume keeps verified files and removal preserves pins', () async {
    final root = await Directory.systemTemp.createTemp('ocf-edition-test-');
    addTearDown(() => root.delete(recursive: true));
    final a = recording('1', firstBytes), b = recording('2', secondBytes);
    final pack = OfflineEdition([a, b]);
    final store = OfflineEditionStore(root);
    final transfer = _SyntheticTransfer()
      ..expected = [a.assetId, b.assetId]
      ..fail = b.assetId;
    final manual = OfficialTransfer.pinnedPath(root, a);
    await manual.parent.create(recursive: true);
    await manual.writeAsBytes(firstBytes);
    final older = OfflineEdition([
      recording('1', firstBytes, version: '0.2.0'),
    ]);
    final oldPath = store.directory(older);
    await oldPath.create(recursive: true);
    final oldMarker = await File('${oldPath.path}/old-test')
        .writeAsString('retain');
    var prepared = false, verified = false;
    final supplement = OfflineEditionSupplement(
      revision: '1234567890abcdef',
      bytes: 5,
      fetch: (root, before, progress) async {
        await before();
        prepared = true;
        progress(5);
      },
      verify: (root) async {
        expect(
          await store.isReady(pack, smartRevision: '1234567890abcdef'),
          isFalse,
        );
        verified = prepared;
      },
      cancel: () {},
    );
    final phases = <EditionStage>[];
    Future<void> download() => store.download(
      pack,
      originals: transfer,
      supplement: supplement,
      checkEnvironment: (_) async {},
      checkCancelled: () {},
      progress: (_, _, phase) => phases.add(phase),
    );
    await expectLater(download(), throwsA(isA<TransferCancelled>()));
    expect(
      await store.isReady(pack, smartRevision: supplement.revision),
      isFalse,
    );
    expect(await OfficialTransfer.availableOfflineFile(root, b), isNull);
    expect(await manual.readAsBytes(), firstBytes);
    expect(transfer.seen, [a.assetId, b.assetId]);
    transfer.fail = null;
    await download();
    expect(transfer.seen, [a.assetId, b.assetId, b.assetId]);
    expect(verified, isTrue);
    expect(phases.last, isA<EditionVerified>());
    expect(phases.whereType<EditionSmartPlay>(), isNotEmpty);
    final checks = phases.whereType<EditionCheckingRecordings>();
    expect(checks.map((phase) => (phase.current, phase.total)), [
      (1, 2),
      (2, 2),
      (1, 2),
      (2, 2),
    ]);
    expect(phases.indexOf(checks.last), lessThan(phases.length - 1));
    final stage = phases.whereType<EditionTrack>().first;
    expect((stage.current, stage.total, stage.title), (1, 2, a.title));
    expect(
      await store.isReady(pack, smartRevision: supplement.revision),
      isTrue,
    );
    expect(await store.isReady(pack), isFalse);
    expect(
      await store.isReady(pack, legacySmartRevision: supplement.revision),
      isTrue,
    );
    expect(
      await (await OfficialTransfer.availableOfflineFile(
        root,
        b,
      ))!.readAsBytes(),
      secondBytes,
    );
    expect(
      (await OfflineEditionStore(
        root,
      ).savedRecordings()).map((item) => item.assetId),
      [a.assetId, b.assetId],
    );
    await store.remove(pack);
    expect(await manual.readAsBytes(), firstBytes);
    expect(await oldMarker.readAsString(), 'retain');
    expect(await OfficialTransfer.availableOfflineFile(root, b), isNull);
  });

  for (final problem in [
    const HttpException('Smart index unavailable'),
    const TransferCancelled(),
    const FormatException('Smart clip did not verify'),
  ]) {
    test(
      'fresh FLAC remains offline-ready after ${problem.runtimeType}',
      () async {
        final root = await Directory.systemTemp.createTemp('ocf-smart-tail-');
        addTearDown(() => root.delete(recursive: true));
        const flac = OfficialRecordingFormat.flac;
        const revision = '1234567890abcdef';
        const payload = [102, 76, 97, 67, 1, 2, 3];
        final a = OfficialAudio.fromJson({
          ...recording('1', firstBytes).toJson(),
          'stableVoiceId': 'fixture-voice',
          'flacEncoding': {
            'assetId': 'asset-${'2' * 64}',
            'sha256': sha256.convert(payload).toString(),
            'bytes': payload.length,
            'filename': 'fixture.flac',
          },
        });
        final pack = OfflineEdition([a]);
        final store = OfflineEditionStore(root);
        final transfer = _SyntheticTransfer()
          ..expected = [a.assetId]
          ..flacBytes = payload;
        var rejectBase = true, rejectSmart = true, smartAttempts = 0;
        var corruptAfterAdmission = false;
        final supplement = OfflineEditionSupplement(
          revision: revision,
          bytes: 6,
          fetchBeforeSmart: (folder, before, progress) async {
            await before();
            if (rejectBase) throw const FormatException('Bad transcript');
            await File('${folder.path}/fixture-transcript')
                .writeAsString('text');
            progress(4);
          },
          fetch: (folder, before, progress) async {
            smartAttempts++;
            expect(await store.isReady(pack, format: flac), isTrue);
            expect(
              await store.isReady(pack, format: flac, smartRevision: revision),
              isFalse,
            );
            if (rejectSmart && problem is! FormatException) throw problem;
            progress(6);
          },
          verify: (folder) async {
            if (rejectSmart) throw problem;
            if (corruptAfterAdmission) {
              await OfficialTransfer.editionAudioPath(
                folder,
                a,
                format: flac,
              ).writeAsBytes(List.filled(payload.length, 0));
            }
          },
          cancel: () {},
        );
        Future<void> download() => store.download(
          pack,
          originals: transfer,
          format: flac,
          supplement: supplement,
          checkEnvironment: (_) async {},
          checkCancelled: () {},
          progress: (_, _, _) {},
        );
        await expectLater(download(), throwsFormatException);
        expect(smartAttempts, 0);
        expect(await store.isReady(pack, format: flac), isTrue);
        expect(
          await store.isReady(pack, format: flac, smartRevision: revision),
          isFalse,
        );
        await HttpOverrides.runZoned(() async {
          final reopened = OfflineEditionStore(root);
          final local = (await reopened.savedRecordings()).single;
          final file = await OfficialTransfer.resolveVerifiedOfflineFile(
            root,
            local,
            format: flac,
          );
          expect(await file!.readAsBytes(), payload);
        }, createHttpClient: (_) => throw StateError('Network denied'));
        rejectBase = false;
        await expectLater(download(), throwsA(same(problem)));
        await HttpOverrides.runZoned(() async {
          final reopened = OfflineEditionStore(root);
          final local = (await reopened.savedRecordings()).single;
          expect(await reopened.isReady(pack, format: flac), isTrue);
          expect(
            await reopened.isReady(pack, format: flac, smartRevision: revision),
            isFalse,
          );
          expect(
            await File('${reopened.directory(pack).path}/fixture-transcript')
                .readAsString(),
            'text',
          );
          final file = await OfficialTransfer.resolveVerifiedOfflineFile(
            root,
            local,
            format: flac,
          );
          expect(await file!.readAsBytes(), payload);
        }, createHttpClient: (_) => throw StateError('Network denied'));
        rejectSmart = false;
        await download();
        expect(
          await store.isReady(pack, format: flac, smartRevision: revision),
          isTrue,
        );
        expect(transfer.seen, [a.assetId]);

        await store.remove(pack);
        corruptAfterAdmission = true;
        await expectLater(download(), throwsFormatException);
        expect(
          await store.isReady(pack, format: flac, smartRevision: revision),
          isFalse,
        );
        expect(
          await OfficialTransfer.resolveVerifiedOfflineFile(
            root,
            a,
            format: flac,
          ),
          isNull,
        );
      },
    );
  }

  test(
    'a failed Smart Play verification cannot install a ready receipt',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-smart-receipt-');
      addTearDown(() => root.delete(recursive: true));
      final a = recording('1', firstBytes);
      final pack = OfflineEdition([a]);
      final transfer = _SyntheticTransfer()..expected = [a.assetId];
      final store = OfflineEditionStore(root);
      await expectLater(
        store.download(
          pack,
          originals: transfer,
          supplement: const _CorruptSupplement().value,
          checkEnvironment: (_) async {},
          checkCancelled: () {},
          progress: (_, _, _) {},
        ),
        throwsFormatException,
      );
      expect(
        await store.isReady(pack, smartRevision: '1234567890abcdef'),
        isFalse,
      );
      expect(await OfficialTransfer.availableOfflineFile(root, a), isNotNull);
    },
  );

  test(
    'a transcript-only failure preserves Original and retry skips audio',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-optional-transcript-',
      );
      addTearDown(() => root.delete(recursive: true));
      final a = recording('1', firstBytes);
      final pack = OfflineEdition([a]);
      final store = OfflineEditionStore(root);
      final transfer = _SyntheticTransfer()..expected = [a.assetId];
      var fail = true;
      var transcriptAttempts = 0;
      final transcript = OfflineEditionSupplement(
        revision: null,
        bytes: 4,
        fetch: (folder, before, progress) async {
          expect(await store.isReady(pack), isTrue);
          await before();
          transcriptAttempts++;
          if (fail) throw const HttpException('Transcript unavailable');
          await File('${folder.path}/fixture-transcript').writeAsString('text');
          progress(4);
        },
        verify: (folder) async {
          expect(
            await File('${folder.path}/fixture-transcript').readAsString(),
            'text',
          );
        },
        cancel: () {},
      );
      final phases = <EditionStage>[];
      Future<void> download() => store.download(
        pack,
        originals: transfer,
        supplement: transcript,
        checkEnvironment: (_) async {},
        checkCancelled: () {},
        progress: (_, _, stage) => phases.add(stage),
      );
      await expectLater(download(), throwsA(isA<HttpException>()));
      expect(phases.whereType<EditionVerified>(), isEmpty);
      await HttpOverrides.runZoned(() async {
        final reopened = OfflineEditionStore(root);
        final local = (await reopened.savedRecordings()).single;
        final file = await OfficialTransfer.resolveVerifiedOfflineFile(
          root,
          local,
        );
        expect(await file!.readAsBytes(), firstBytes);
      }, createHttpClient: (_) => throw StateError('Network denied'));
      fail = false;
      phases.clear();
      await download();
      expect(phases.last, isA<EditionVerified>());
      expect(transcriptAttempts, 2);
      expect(transfer.seen, [a.assetId]);
    },
  );
}

class _CorruptSupplement {
  const _CorruptSupplement();
  OfflineEditionSupplement get value => OfflineEditionSupplement(
    revision: '1234567890abcdef',
    bytes: 5,
    fetch: (root, before, progress) async {},
    verify: (root) async =>
        throw const FormatException('Corrupt Smart Play data'),
    cancel: () {},
  );
}
