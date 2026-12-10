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
  String? fail;
  List<String>? expected;
  @override
  Future<void> verifyEditionManifest(List<OfficialAudio> offers) async {
    expect(offers.map((item) => item.assetId).toList(), expected);
  }

  @override
  Future<File> downloadVerifiedEditionRecording(
    Directory root,
    Directory edition,
    OfficialAudio asset, {
    void Function(int, int)? progress,
  }) async {
    seen.add(asset.assetId);
    if (asset.assetId == fail) throw const TransferCancelled();
    final f = OfficialTransfer.editionAudioPath(edition, asset);
    await f.parent.create(recursive: true);
    return f.writeAsBytes(
      asset.assetId.endsWith('1') ? firstBytes : secondBytes,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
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
    final stage = phases.whereType<EditionTrack>().first;
    expect((stage.current, stage.total, stage.title), (1, 2, a.title));
    expect(
      await store.isReady(pack, smartRevision: supplement.revision),
      isTrue,
    );
    expect(await store.isReady(pack), isFalse);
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
      expect(await OfficialTransfer.availableOfflineFile(root, a), isNull);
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
