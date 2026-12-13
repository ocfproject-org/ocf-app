// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/export_filename.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_audio_export.dart';

void main() {
  late Directory sandbox;
  late Directory root;
  late Directory destination;
  final firstBytes = [0x49, 0x44, 0x33, 4, 0, 0, 1, 2, 3];
  final secondBytes = [0x49, 0x44, 0x33, 4, 0, 0, 3, 2, 1];

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('ocf-export-test-');
    root = await Directory('${sandbox.path}/private').create();
    destination = await Directory('${sandbox.path}/selected').create();
  });
  tearDown(() => sandbox.delete(recursive: true));

  OfficialAudio asset(
    String idDigit,
    List<int> bytes, {
    String title = 'Ease / calm',
  }) => OfficialAudio(
    assetId: 'asset-${idDigit * 64}',
    title: title,
    functionId: 'OCF-BOD-003',
    tag: 'audio-0.3.0',
    edition: '0.3.0',
    locale: 'en-US',
    voice: 'Voice',
    sha: sha256.convert(bytes).toString(),
    bytes: bytes.length,
    filename: 'fixture.mp3',
    sourceCommit: 'a' * 40,
    manifestSha: 'b' * 64,
  );

  Future<File> write(
    OfficialAudio item,
    List<int> bytes, {
    bool edition = false,
  }) async {
    final path = edition
        ? '${root.path}/official-editions/${item.tag}/audio/${item.assetId}.mp3'
        : OfficialTransfer.pinnedPath(root, item).path;
    final file = File(path);
    await file.parent.create(recursive: true);
    return file.writeAsBytes(bytes);
  }

  test('writes original bytes with readable non-clobbering filenames for a mixed-source batch', () async {
    final first = asset('a', firstBytes);
    final second = asset('b', secondBytes);
    final pinned = await write(first, firstBytes);
    final managed = await write(second, secondBytes, edition: true);
    final existing = File(
      '${destination.path}/Ease _ calm - 0.3.0 - en-US - Voice.mp3',
    );
    await existing.writeAsString('existing');
    final progress = <(int, int)>[];
    final receipt = (await exportOfflineOfficialRecordings(
      root,
      [first, second],
      chooseDesktopFolder: () async => destination.path,
      resolveSource: (_, item, {required format}) async =>
          item == first ? pinned : managed,
      onProgress: (completed, total) => progress.add((completed, total)),
    ))!;
    expect(receipt.issue, isNull);
    expect(receipt.filenames, [
      'Ease _ calm - 0.3.0 - en-US - Voice (2).mp3',
      'Ease _ calm - 0.3.0 - en-US - Voice (3).mp3',
    ]);
    expect(
      await File('${destination.path}/${receipt.filenames[0]}').readAsBytes(),
      firstBytes,
    );
    expect(
      await File('${destination.path}/${receipt.filenames[1]}').readAsBytes(),
      secondBytes,
    );
    expect(await existing.readAsString(), 'existing');
    expect(await pinned.readAsBytes(), firstBytes);
    expect(await managed.readAsBytes(), secondBytes);
    expect(progress, [(1, 2), (2, 2)]);
  });

  test(
    'cancellation, corrupt same-length files and unmanaged files do not write',
    () async {
      final first = asset('a', firstBytes);
      final pinned = await write(first, firstBytes);
      var opened = 0;
      Future<String?> choose() async {
        opened++;
        return null;
      }

      expect(
        await exportOfflineOfficialRecordings(root, [
          first,
        ], chooseDesktopFolder: choose),
        isNull,
      );
      expect(opened, 1);
      await pinned.writeAsBytes(secondBytes);
      await expectLater(
        exportOfflineOfficialRecordings(root, [
          first,
        ], chooseDesktopFolder: choose),
        throwsFormatException,
      );
      final unmanaged = await File('${sandbox.path}/outside.mp3')
          .writeAsBytes(firstBytes);
      await expectLater(
        exportOfflineOfficialRecordings(
          root,
          [first],
          chooseDesktopFolder: choose,
          resolveSource: (_, _, {required format}) async => unmanaged,
        ),
        throwsFormatException,
      );
      expect(opened, 1);
      expect(await destination.list().toList(), isEmpty);
    },
  );

  test(
    'does not export into app-private storage or report a corrupt partial copy',
    () async {
      final first = asset('a', firstBytes);
      final second = asset('b', secondBytes);
      final pinned = await write(first, firstBytes);
      final later = await write(second, secondBytes);
      await expectLater(
        exportOfflineOfficialRecordings(root, [
          first,
        ], chooseDesktopFolder: () async => pinned.parent.path),
        throwsFormatException,
      );
      final receipt = (await exportOfflineOfficialRecordings(
        root,
        [first, second],
        chooseDesktopFolder: () async {
          await later.writeAsBytes(firstBytes);
          return destination.path;
        },
      ))!;
      expect(receipt.issue, isNotNull);
      expect(receipt.filenames, hasLength(1));
      expect(await destination.list().toList(), hasLength(1));
      expect(await later.readAsBytes(), firstBytes);
    },
  );

  test(
    'explicit export keeps FLAC and MP3 separate and preserves original bytes',
    () async {
      final mp3 = asset('a', firstBytes);
      final flacBytes = [0x66, 0x4c, 0x61, 0x43, 11, 12, 13, 14, 15];
      final withFlac = OfficialAudio.fromJson({
        ...mp3.toJson(),
        'stableVoiceId': 'fixture-voice',
        'flacEncoding': {
          'assetId': 'asset-${'f' * 64}',
          'sha256': sha256.convert(flacBytes).toString(),
          'bytes': flacBytes.length,
          'filename': 'fixture.flac',
        },
      });
      final mp3File = await write(mp3, firstBytes);
      final flacFile = OfficialTransfer.pinnedPath(
        root,
        withFlac,
        format: OfficialRecordingFormat.flac,
      );
      expect(flacFile.path, endsWith('/asset-${'f' * 64}.flac'));
      await flacFile.writeAsBytes(flacBytes);
      Future<String?> choose() async => destination.path;
      final flacReceipt = (await exportOfflineOfficialRecordings(
        root,
        [withFlac],
        format: OfficialRecordingFormat.flac,
        chooseDesktopFolder: choose,
      ))!;
      final mp3Receipt = (await exportOfflineOfficialRecordings(
        root,
        [withFlac],
        format: OfficialRecordingFormat.mp3,
        chooseDesktopFolder: choose,
      ))!;
      final again = (await exportOfflineOfficialRecordings(
        root,
        [withFlac],
        format: OfficialRecordingFormat.flac,
        chooseDesktopFolder: choose,
      ))!;
      expect(flacReceipt.filenames.single, endsWith('Voice.flac'));
      expect(again.filenames.single, endsWith('Voice (2).flac'));
      expect(mp3Receipt.filenames.single, endsWith('Voice.mp3'));
      expect(flacReceipt.issue, isNull);
      expect(mp3Receipt.issue, isNull);
      expect(
        await File('${destination.path}/${flacReceipt.filenames.single}')
            .readAsBytes(),
        flacBytes,
      );
      expect(
        await File('${destination.path}/${mp3Receipt.filenames.single}')
            .readAsBytes(),
        firstBytes,
      );
      expect(await flacFile.readAsBytes(), flacBytes);
      expect(await mp3File.readAsBytes(), firstBytes);
    },
  );

  test('requested FLAC never falls back to MP3 with absent, missing or changed FLAC', () async {
    final mp3 = asset('a', firstBytes);
    final flacBytes = [0x66, 0x4c, 0x61, 0x43, 11, 12, 13, 14, 15];
    final withFlac = OfficialAudio.fromJson({
      ...mp3.toJson(),
      'stableVoiceId': 'fixture-voice',
      'flacEncoding': {
        'assetId': 'asset-${'f' * 64}',
        'sha256': sha256.convert(flacBytes).toString(),
        'bytes': flacBytes.length,
        'filename': 'fixture.flac',
      },
    });
    final mp3File = await write(mp3, firstBytes);
    var requests = 0;
    Future<String?> choose() async {
      requests++;
      return destination.path;
    }

    Future<OfficialAudioExportResult?> flacExport(
      OfficialAudio source, {
      File? forced,
    }) => exportOfflineOfficialRecordings(
      root,
      [source],
      format: OfficialRecordingFormat.flac,
      chooseDesktopFolder: choose,
      resolveSource: forced == null
          ? null
          : (_, _, {required format}) async => forced,
    );
    await expectLater(flacExport(mp3), throwsFormatException);
    await expectLater(flacExport(withFlac), throwsFormatException);
    await expectLater(
      flacExport(withFlac, forced: mp3File),
      throwsFormatException,
    );
    final wrongBytes = OfficialTransfer.pinnedPath(
      root,
      withFlac,
      format: OfficialRecordingFormat.flac,
    );
    await wrongBytes.writeAsBytes(firstBytes);
    await expectLater(flacExport(withFlac), throwsFormatException);
    expect(requests, 0);
    expect(await destination.list().toList(), isEmpty);
  });

  test('safely bounds unicode and system-reserved destination names', () {
    expect(officialMp3ExportFilename('CON'), 'OCF CON.mp3');
    expect(officialMp3ExportFilename('a/b\\c?<'), 'a_b_c__.mp3');
    expect(officialMp3ExportFilename('🜄' * 600).runes.length, lessThan(55));
  });
}
