// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:ocf_preview/export_filename.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_audio_export.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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
    String functionId = 'OCF-BOD-003',
  }) => OfficialAudio(
    assetId: 'asset-${idDigit * 64}',
    title: title,
    functionId: functionId,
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

  test('Apple native batch only receives exact approved offline entries and rejects an unverified receipt', () async {
    final first=asset('a',firstBytes);
    final second=asset('b',secondBytes);
    final pinned=await write(first,firstBytes);
    final managed=await write(second,secondBytes,edition:true);
    const bridge=MethodChannel('org.ocfproject.ocf.preview/files');
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var mode=0,calls=0;
    messenger.setMockMethodCallHandler(bridge,(call) async {
      calls++;
      expect(call.method,'exportOfflineOfficialAudio');
      final items=(call.arguments as Map)['items'] as List;
      expect(items.length,2);
      expect(items[0]['relative'],'official-offline/${first.assetId}.mp3');
      expect(items[1]['relative'],'official-editions/${second.tag}/audio/${second.assetId}.mp3');
      expect(items[0]['sha256'],first.sha);
      expect(items[1]['bytes'],second.bytes);
      if(mode==0)return null;
      if(mode==1)return {'filenames':['verified.mp3'],'issue':'Copy stopped'};
      if(mode==2)return {'filenames':['verified.mp3']}; // cannot mark partial as full
      if(mode==3)return {'filenames':['../escape.mp3','verified.mp3']};
      return {'filenames':['verified.mp3','verified (2).mp3']};
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(bridge,null));
    Future<OfficialAudioExportResult?> run()=>exportOfflineOfficialRecordings(root,[first,second],
      nativeExportChannel:bridge,
      resolveSource:(_,item,{required format}) async=>item==first?pinned:managed);
    expect(await run(),isNull);
    mode=1;expect((await run())!.filenames,['verified.mp3']);
    mode=2;await expectLater(run(),throwsFormatException);
    mode=3;await expectLater(run(),throwsFormatException);
    mode=4;expect((await run())!.filenames,['verified.mp3','verified (2).mp3']);
    expect(calls,5);
    await pinned.writeAsBytes(secondBytes);
    await expectLater(run(),throwsA(isA<OfficialAudioExportSourceException>()));
    expect(calls,5);
    expect(await managed.readAsBytes(),secondBytes);
  });

  test('writes original bytes with readable non-clobbering filenames for a mixed-source batch', () async {
    final first = asset('a', firstBytes);
    final second = asset('b', secondBytes);
    final pinned = await write(first, firstBytes);
    final managed = await write(second, secondBytes, edition: true);
    final existing = File(
      '${destination.path}/OCF-BOD-003 - Ease _ calm - en-US - Voice - 0.3.0.mp3',
    );
    await existing.writeAsString('existing');
    final legacy = File(
      '${destination.path}/Ease _ calm - 0.3.0 - en-US - Voice.mp3',
    );
    await legacy.writeAsString('old copy');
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
      'OCF-BOD-003 - Ease _ calm - en-US - Voice - 0.3.0 (2).mp3',
      'OCF-BOD-003 - Ease _ calm - en-US - Voice - 0.3.0 (3).mp3',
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
    expect(await legacy.readAsString(), 'old copy');
    expect(await pinned.readAsBytes(), firstBytes);
    expect(await managed.readAsBytes(), secondBytes);
    expect(progress, [(0, 2), (1, 2), (2, 2)]);
  });

  test(
    'same titles keep distinct canonical IDs and companions gain no fake ID',
    () async {
      final one = asset('a', firstBytes, title: 'ocf-bod-003: Easy');
      final two = asset(
        'b',
        secondBytes,
        title: 'Easy',
        functionId: 'OCF-FND-007',
      );
      final preparation = asset(
        'c',
        firstBytes,
        title: 'Preparation Learning',
        functionId: preparationLearningId,
      );
      final legacyWithoutId = asset(
        'd',
        secondBytes,
        title: 'Unknown catalog ID',
        functionId: 'asset-not-a-function',
      );
      for (final (item, bytes) in [
        (one, firstBytes),
        (two, secondBytes),
        (preparation, firstBytes),
        (legacyWithoutId, secondBytes),
      ]) {
        await write(item, bytes);
      }
      final receipt = (await exportOfflineOfficialRecordings(root, [
        one,
        two,
        preparation,
        legacyWithoutId,
      ], chooseDesktopFolder: () async => destination.path))!;
      expect(receipt.filenames, [
        'OCF-BOD-003 - Easy - en-US - Voice - 0.3.0.mp3',
        'OCF-FND-007 - Easy - en-US - Voice - 0.3.0.mp3',
        'Preparation Learning - en-US - Voice - 0.3.0.mp3',
        'Unknown catalog ID - en-US - Voice - 0.3.0.mp3',
      ]);
    },
  );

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
    'default resolver skips a corrupt pinned copy for the verified edition',
    () async {
      final first = asset('a', firstBytes);
      final pinned = await write(first, secondBytes);
      final packed = await write(first, firstBytes, edition: true);
      final edition = OfficialTransfer.editionPath(root, first.tag);
      await OfficialTransfer.editionReadyPath(
        edition,
        OfficialRecordingFormat.mp3,
      ).writeAsString('fixture ready');

      final receipt = (await exportOfflineOfficialRecordings(root, [
        first,
      ], chooseDesktopFolder: () async => destination.path))!;
      expect(receipt.issue, isNull);
      expect(
        await File('${destination.path}/${receipt.filenames.single}').readAsBytes(),
        firstBytes,
      );
      expect(await packed.readAsBytes(), firstBytes);
      expect(await pinned.readAsBytes(), secondBytes);

      await expectLater(
        exportOfflineOfficialRecordings(
          root,
          [first],
          chooseDesktopFolder: () async => fail('corrupt custom candidate'),
          resolveSource: (_, _, {required format}) async => pinned,
        ),
        throwsA(isA<OfficialAudioExportSourceException>()),
      );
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
      expect(
        flacReceipt.filenames.single,
        'OCF-BOD-003 - Ease _ calm - en-US - Voice - 0.3.0.flac',
      );
      expect(
        again.filenames.single,
        'OCF-BOD-003 - Ease _ calm - en-US - Voice - 0.3.0 (2).flac',
      );
      expect(
        mp3Receipt.filenames.single,
        'OCF-BOD-003 - Ease _ calm - en-US - Voice - 0.3.0.mp3',
      );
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
    final long = officialFlacExportFilename(
      officialRecordingExportStem(
        functionId: 'OCF-BOD-003',
        title: '🜄' * 600,
        locale: 'pt-BR',
        voice: 'Voz original',
        edition: '12.343.567',
      ),
    );
    expect(long, startsWith('OCF-BOD-003 - 🜄'));
    expect(long, endsWith(' - pt-BR - Voz original - 12.343.567.flac'));
  });
}
