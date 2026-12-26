// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/audio_import_operation.dart';
import 'package:ocf_preview/library_action_issue.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/native_backup_snapshot.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/session_zip.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

const rate = 48000;
const frames = 2 * rate;
int sample(int frame, int channel) => channel == 0
    ? (9000 * math.sin(2 * math.pi * 511 * frame / rate)).round()
    : (6000 * math.sin(2 * math.pi * 743 * frame / rate + .8)).round();

Uint8List fixture() {
  final wav = ByteData(44 + frames * 4);
  void label(int offset, String name) {
    for (final (i, byte) in ascii.encode(name).indexed) {
      wav.setUint8(offset + i, byte);
    }
  }

  label(0, 'RIFF');
  wav.setUint32(4, 36 + frames * 4, Endian.little);
  label(8, 'WAVE');
  label(12, 'fmt ');
  wav.setUint32(16, 16, Endian.little);
  wav.setUint16(20, 1, Endian.little);
  wav.setUint16(22, 2, Endian.little);
  wav.setUint32(24, rate, Endian.little);
  wav.setUint32(28, rate * 4, Endian.little);
  wav.setUint16(32, 4, Endian.little);
  wav.setUint16(34, 16, Endian.little);
  label(36, 'data');
  wav.setUint32(40, frames * 4, Endian.little);
  for (var i = 0; i < frames; i++) {
    wav.setInt16(44 + i * 4, sample(i, 0), Endian.little);
    wav.setInt16(46 + i * 4, sample(i, 1), Endian.little);
  }
  return wav.buffer.asUint8List();
}

Future<void> independentlyCheckStereo(
  File file,
  Directory root, {
  required bool lossless,
  File? renderedBaseline,
}) async {
  // Actual engine seeks and extracts the middle half-second into float WAV.
  final out = File('${root.path}/excerpt-${file.uri.pathSegments.last}.wav');
  await NativeEngine.extractClipInBackground(file.path, out.path, .5, 1);
  final bytes = await out.readAsBytes();
  final data = ByteData.sublistView(bytes);
  var offset = 12;
  var payload = -1;
  while (offset + 8 <= bytes.length) {
    final tag = ascii.decode(bytes.sublist(offset, offset + 4));
    final len = data.getUint32(offset + 4, Endian.little);
    if (tag == 'fmt ') {
      expect(data.getUint16(offset + 10, Endian.little), 2);
      expect(data.getUint32(offset + 12, Endian.little), rate);
      expect(data.getUint16(offset + 22, Endian.little), 32);
    }
    if (tag == 'data') {
      payload = offset + 8;
      expect(len, rate ~/ 2 * 8);
      break;
    }
    offset += 8 + len + (len % 2);
  }
  expect(payload, greaterThan(0));
  ByteData? referencePcm;
  if (renderedBaseline != null) {
    // Compare to the same existing renderer with the original uncompressed
    // source, including its common mixer latency and gain envelope.
    final reference = File('${root.path}/reference-excerpt.wav');
    await NativeEngine.extractClipInBackground(
      renderedBaseline.path,
      reference.path,
      .5,
      1,
    );
    final baseline = await reference.readAsBytes();
    expect(baseline.length, bytes.length);
    expect(baseline.take(payload), bytes.take(payload));
    referencePcm = ByteData.sublistView(baseline);
  }
  // Correlate each channel independently at the actual seek point. AAC /
  // Vorbis / Opus are lossy but must not swap, mix or invert stereo.
  for (var ch = 0; ch < 2; ch++) {
    var dot = 0.0, actual2 = 0.0, expected2 = 0.0, maxError = 0.0;
    for (var i = 0; i < rate ~/ 2; i++) {
      final expected =
          referencePcm?.getFloat32(payload + i * 8 + ch * 4, Endian.little) ??
          sample(rate ~/ 2 + i, ch) / 32768;
      final actual = data.getFloat32(payload + i * 8 + ch * 4, Endian.little);
      dot += actual * expected;
      actual2 += actual * actual;
      expected2 += expected * expected;
      maxError = math.max(maxError, (expected - actual).abs());
    }
    expect(
      dot / math.sqrt(actual2 * expected2),
      greaterThan(.96),
      reason: 'channel $ch',
    );
    if (lossless) expect(maxError, lessThan(1e-7));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final live =
      Platform.isLinux && Platform.environment['OCF_TEST_NATIVE_LAYOUT'] == '1';
  test('decoded capacity failure keeps prior bed; original identity survives restart and detects changed bytes', () async {
    final root=await Directory.systemTemp.createTemp('ocf-capacity-cache-');
    addTearDown(()=>root.delete(recursive:true));
    final libraryRoot=await Directory('${root.path}/library').create();
    final original=await File('${root.path}/previous.wav').writeAsBytes(fixture());
    final source=File('${root.path}/Selected same name.m4a');
    Future<void> encode(File from) async {
      final result=await Process.run('/usr/bin/ffmpeg',['-v','error','-y','-i',from.path,'-c:a','aac',source.path]);
      expect(result.exitCode,0);
    }
    await encode(original);
    final compressedLength=await source.length();
    final low=ManagedLibrary(libraryRoot,availableDecodedBytesForTest:compressedLength+1024);
    final prior=await low.importFile(original,'Previous.wav',MediaRole.signalBed);
    await expectLater(low.importFile(source,'Same name.m4a',MediaRole.signalBed),
      throwsA(isA<LibraryActionException>().having((e)=>e.issue,'issue',LibraryActionIssue.insufficientAudioStorage)));
    expect((await low.list()).map((e)=>e.key),[prior.key]);
    expect(await Directory('${libraryRoot.path}/quick-play-intake').list().length,0);
    expect(await Directory('${libraryRoot.path}/selected-audio-cache').exists(),isFalse);
    expect(await source.length(),compressedLength);
    final lib=ManagedLibrary(libraryRoot);
    final first=await lib.importFile(source,'Same name.m4a',MediaRole.signalBed);
    final repeat=await ManagedLibrary(libraryRoot).importFile(source,'Same name.m4a',MediaRole.signalBed);
    expect(repeat.key,first.key);
    expect(await lib.list(),hasLength(2));
    expect(await Directory('${libraryRoot.path}/quick-play-intake').list().length,0);
    // Stale cache record cannot bypass missing managed audio.
    await File(lib.pathOf(first)).delete();
    final repaired=await lib.importFile(source,'Same name.m4a',MediaRole.signalBed);
    expect(repaired.key,first.key);
    expect(await File(lib.pathOf(repaired)).exists(),isTrue);
    // Different bytes with the exact same title must decode a new copy.
    final next=fixture();final data=ByteData.sublistView(next);
    for(var i=44;i<next.length;i+=2)data.setInt16(i,data.getInt16(i,Endian.little)~/2,Endian.little);
    final changed=await File('${root.path}/changed.wav').writeAsBytes(next);
    await encode(changed);
    final second=await lib.importFile(source,'Same name.m4a',MediaRole.signalBed);
    expect(second.key,isNot(first.key));
    expect(await lib.list(),hasLength(3));
    expect(await Directory('${libraryRoot.path}/quick-play-intake').list().length,0);
  },skip:!live);
  for (final (codec, extension) in [
    ('aac', 'm4a'),
    ('alac', 'm4a'),
    ('libvorbis', 'ogg'),
    ('libopus', 'ogg'),
  ]) {
    test('real $codec selection, stereo seek, managed timeline and portable backup', () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-compressed-audio-',
      );
      addTearDown(() => root.delete(recursive: true));
      final libraryRoot = await Directory('${root.path}/library').create();
      final library = ManagedLibrary(libraryRoot);
      final wav = await File('${root.path}/source.wav').writeAsBytes(fixture());
      final input = File('${root.path}/Selected file.$extension');
      final encode = await Process.run('/usr/bin/ffmpeg', [
        '-v',
        'error',
        '-y',
        '-i',
        wav.path,
        '-c:a',
        codec,
        input.path,
      ]);
      expect(encode.exitCode, 0, reason: '${encode.stderr}');
      final originalHash = (await sha256.bind(input.openRead()).first)
          .toString();
      expect(ManagedLibrary.pickerFormats, contains(extension));
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const pickerChannel =
          'dev.flutter.pigeon.file_selector_linux.FileSelectorApi.showFileChooser';
      var cancelled = false;
      messenger.setMockMessageHandler(pickerChannel, (message) async {
        final filter = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
          allowMalformed: true,
        );
        for (final suffix in ['*.wav', '*.flac', '*.mp3', '*.m4a', '*.ogg']) {
          expect(filter, contains(suffix));
        }
        return const StandardMessageCodec().encodeMessage([
          cancelled ? <String>[] : [input.path],
        ]);
      });
      addTearDown(() => messenger.setMockMessageHandler(pickerChannel, null));
      // Both primary audio and independent background share this lease entry
      // point. The original stays untouched and no Library item is created.
      final direct = (await library.pickQuickPlayFile())!;
      expect(direct.path, isNot(input.path));
      expect(direct.audio.title, input.uri.pathSegments.last);
      expect(direct.audio.extension, 'wav');
      expect(direct.audio.seconds, closeTo(2, .05));
      expect(await library.list(), isEmpty);
      await independentlyCheckStereo(
        File(direct.path),
        root,
        lossless: codec == 'alac',
      );
      await direct.close();
      expect(await File(direct.path).exists(), isFalse);
      // Real native import used by Library, Focus journey, Personal/Custom and
      // shared role selectors. Original display name and role survive reload.
      final operation=AudioImportOperation(), unsendable=ReceivePort();
      operation.addListener(()=>unsendable.hashCode);
      final imported=(await operation.run(()=>library.pickAndImport(MediaRole.signalBed)))!;
      operation.dispose(); unsendable.close();
      // A fresh library instance simulates cold reopening. The source bytes
      // map to exactly one verified managed object, while mismatched roles
      // never masquerade as eligible copies.
      final reopened=ManagedLibrary(libraryRoot);
      final repeat=(await reopened.pickAndImport(MediaRole.signalBed))!;
      expect(repeat.key,imported.key);
      final cache=Directory('${libraryRoot.path}/selected-audio-cache');
      expect(await cache.list().where((x)=>x is File).length,1);
      expect(await reopened.list(),hasLength(1));
      await expectLater(reopened.pickAndImport(MediaRole.narration),throwsA(isA<LibraryActionException>()));

      // The "Open audio to trim" entry point sees decoded PCM during the
      // callback and disposes it after the excerpt work ends.
      late String excerptSource;
      await library.withPickedAudio<void>((file, title) async {
        excerptSource = file.path;
        expect(title, input.uri.pathSegments.last);
        await independentlyCheckStereo(file, root, lossless: codec == 'alac');
      });
      expect(await File(excerptSource).exists(), isFalse);
      cancelled = true;
      expect(await library.pickQuickPlayFile(), isNull);
      expect(await library.pickAndImport(MediaRole.narration), isNull);
      cancelled = false;
      final restored = (await library.list()).single;
      expect(restored.title, imported.title);
      expect(restored.role, MediaRole.signalBed);
      expect(restored.key, endsWith('.wav'));
      expect(restored.seconds, closeTo(2, .05));
      final managed = File(library.pathOf(restored));
      expect(
        await sha256.bind(managed.openRead()).first,
        sha256.convert(await managed.readAsBytes()),
      );
      expect(
        await sha256.bind(input.openRead()).first.then((e) => e.toString()),
        originalHash,
      );
      final block = SessionSegment(
        title: 'Selected audio',
        bedKey: restored.key,
        voices: [],
        fixedFrames: rate,
      );
      final timeline = SessionTimeline(
        title: 'Imported fixture',
        blocks: [block],
      );
      final store = TimelineStore(libraryRoot);
      await store.write(timeline, [block]);
      final plan = await buildNativeTimelinePlan(
        (await store.read()).timeline,
        library,
        [restored],
      );
      expect(plan.blocks.single.bed, managed.path);
      final output = File('${root.path}/render.flac');
      const cover =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=';
      expect(
        await NativeFlacExport().render(
          blocks: plan.blocks,
          sweeps: [],
          waking: null,
          stop: 0,
          fade: 0,
          path: output.path,
          title: 'Fixture',
          cover: base64Decode(cover),
          onProgress: (_, __) {},
        ),
        isTrue,
      );
      expect(
        NativeEngine.fileDuration(output.path, inspect: true),
        closeTo(1, .001),
      );
      final reference = File('${root.path}/reference.flac');
      final b = plan.blocks.single;
      expect(
        await NativeFlacExport().render(
          blocks: [
            (
              bed: wav.path,
              frames: b.frames,
              bedGain: b.bedGain,
              bedOffset: b.bedOffset,
              bedWindowStart: b.bedWindowStart,
              bedOriginalFrames: b.bedOriginalFrames,
              bedRepeat: b.bedRepeat,
              voices: b.voices,
            ),
          ],
          sweeps: [],
          waking: null,
          stop: 0,
          fade: 0,
          path: reference.path,
          title: 'Fixture',
          cover: base64Decode(cover),
          onProgress: (_, __) {},
        ),
        isTrue,
      );
      await independentlyCheckStereo(
        output,
        root,
        lossless: codec == 'alac',
        renderedBaseline: reference,
      );
      // ZIP content and full native backup use existing WAV identity. A
      // simultaneously active temporary lease does not enter the backup.
      final lease = await library.quickPlayDesktopFile(
        input,
        input.uri.pathSegments.last,
      );
      final meta = await File('${root.path}/session.json').writeAsString('{}');
      final archive = File('${root.path}/pack.zip');
      final relative = 'media/${restored.key}';
      SessionZip.write(archive, {
        'session.json': meta,
        relative: managed,
      }, verifyMediaHashes: true);
      final stage = await Directory('${root.path}/zip').create();
      expect(SessionZip.extract(archive, stage), contains(relative));
      expect(
        await File('${stage.path}/$relative').readAsBytes(),
        await managed.readAsBytes(),
      );
      final backup = await NativeBackupSnapshot.capture(
        source: libraryRoot,
        workParent: root,
      );
      expect(backup.inventory.entries.keys, contains(relative));
      expect(backup.inventory.entries.keys.where((e)=>e.startsWith('media/')&&e.endsWith('.wav')),[relative]);
      expect(backup.inventory.entries.keys.where((e)=>e.contains('selected-audio-cache')),isEmpty);
      expect(backup.inventory.entries.keys, contains('$relative.json'));
      expect(
        backup.inventory.entries.keys.where(
          (e) => e.contains('quick-play-intake'),
        ),
        isEmpty,
      );
      expect(
        await File('${backup.stage.path}/$relative').readAsBytes(),
        await managed.readAsBytes(),
      );
      if (codec == 'aac') {
        final work = await Directory('${root.path}/backup-work').create();
        final portable = await prepareNativeBackup(
          source: libraryRoot,
          workParent: work,
        );
        try {
          final opened = await NativeBackupArchive.read(
            archive: portable.file,
            workParent: root,
          );
          expect(
            await File('${opened.stage.path}/$relative').readAsBytes(),
            await managed.readAsBytes(),
          );
          expect(
            opened.inventory.entries.keys.where(
              (key) => key.contains('quick-play-intake'),
            ),
            isEmpty,
          );
        } finally {
          await portable.dispose();
        }
      }
      // Explicit favorite-style persistence of an already normalized lease
      // uses its WAV bytes, not the original display filename's extension.
      final otherRoot = await Directory('${root.path}/explicit-copy').create();
      final otherLibrary = ManagedLibrary(otherRoot);
      final explicit = await otherLibrary.importQuickPlayLease(
        lease,
        MediaRole.completeRecording,
      );
      expect(explicit.title, input.uri.pathSegments.last);
      expect(explicit.extension, 'wav');
      expect(explicit.role, MediaRole.completeRecording);
      expect(explicit.key, restored.key);
      expect(await File(lease.path).exists(), isTrue);
      await lease.close();
      expect(await File(lease.path).exists(), isFalse);
      await expectLater(
        Future.sync(
          () => otherLibrary.importQuickPlayLease(
            lease,
            MediaRole.completeRecording,
          ),
        ),
        throwsFormatException,
      );
      // Repeated import of identical audio must not create another managed copy.
      expect(
        (await library.importFile(
          input,
          input.uri.pathSegments.last,
          MediaRole.signalBed,
        )).key,
        restored.key,
      );
      expect(await library.list(), hasLength(1));
    }, skip: !live);
  }

  test('bad, truncated or multichannel source never commits or leaves private output', () async {
    final root = await Directory.systemTemp.createTemp(
      'ocf-invalid-compressed-',
    );
    addTearDown(() => root.delete(recursive: true));
    final library = ManagedLibrary(root);
    final input = await File('${root.path}/invalid.m4a')
        .writeAsBytes([1, 2, 3]);
    await expectLater(
      library.importFile(input, 'invalid.m4a', MediaRole.narration),
      throwsFormatException,
    );
    expect(await library.list(), isEmpty);
    expect(await input.readAsBytes(), [1, 2, 3]);
    final source = await File('${root.path}/source.wav')
        .writeAsBytes(fixture());
    final valid = File('${root.path}/valid.m4a');
    final encoded = await Process.run('/usr/bin/ffmpeg', [
      '-v',
      'error',
      '-y',
      '-i',
      source.path,
      '-c:a',
      'aac',
      '-movflags',
      'faststart',
      valid.path,
    ]);
    expect(encoded.exitCode, 0);
    final bytes = await valid.readAsBytes();
    final truncated = await File('${root.path}/truncated.m4a')
        .writeAsBytes(bytes.take(bytes.length ~/ 2).toList());
    await expectLater(
      library.quickPlayDesktopFile(truncated, 'truncated.m4a'),
      throwsFormatException,
    );
    final multi = File('${root.path}/surround.m4a');
    final multiEncoded = await Process.run('/usr/bin/ffmpeg', [
      '-v',
      'error',
      '-y',
      '-i',
      source.path,
      '-ac',
      '6',
      '-c:a',
      'aac',
      multi.path,
    ]);
    expect(multiEncoded.exitCode, 0);
    await expectLater(
      library.importFile(multi, 'surround.m4a', MediaRole.ambience),
      throwsFormatException,
    );
    final external = File('${root.path}/external-reference.m4a');
    final altered = await valid.readAsBytes();
    final marker = ascii.encode('url ');
    final entry = List.generate(
      altered.length - marker.length,
      (i) => i,
    ).firstWhere((i) => marker.indexed.every((p) => altered[i + p.$1] == p.$2));
    expect(altered[entry + 7], 1);
    altered[entry + 7] = 0; // Data reference is no longer self-contained.
    await external.writeAsBytes(altered);
    await expectLater(
      library.importFile(
        external,
        'external-reference.m4a',
        MediaRole.narration,
      ),
      throwsFormatException,
    );
    final multiple = File('${root.path}/multiple.m4a');
    final mixed = await Process.run('/usr/bin/ffmpeg', [
      '-v',
      'error',
      '-y',
      '-i',
      source.path,
      '-map',
      '0:a:0',
      '-map',
      '0:a:0',
      '-c:a',
      'aac',
      multiple.path,
    ]);
    expect(mixed.exitCode, 0);
    await expectLater(
      library.importFile(multiple, 'multiple.m4a', MediaRole.narration),
      throwsFormatException,
    );
    final ogg = File('${root.path}/valid.ogg');
    final oggResult = await Process.run('/usr/bin/ffmpeg', [
      '-v',
      'error',
      '-y',
      '-i',
      source.path,
      '-c:a',
      'libvorbis',
      ogg.path,
    ]);
    expect(oggResult.exitCode, 0);
    final oggBytes = await ogg.readAsBytes();
    final shortOgg = await File('${root.path}/truncated.ogg')
        .writeAsBytes(oggBytes.take(oggBytes.length - 100).toList());
    await expectLater(
      library.quickPlayDesktopFile(shortOgg, 'truncated.ogg'),
      throwsFormatException,
    );
    final corruptOgg = await File('${root.path}/corrupt.ogg')
        .writeAsBytes(oggBytes.toList()..[oggBytes.length - 80] ^= 1);
    await expectLater(
      library.quickPlayDesktopFile(corruptOgg, 'corrupt.ogg'),
      throwsFormatException,
    );
    expect(await library.list(), isEmpty);
    expect(
      await Directory('${root.path}/quick-play-intake').list().toList(),
      isEmpty,
    );
  }, skip: !live);
  test(
    'long compressed audio remains streamed, bounded and disposable',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-long-compressed-',
      );
      addTearDown(() => root.delete(recursive: true));
      final input = File('${root.path}/ten-minutes.m4a');
      final generated = await Process.run('/usr/bin/ffmpeg', [
        '-v',
        'error',
        '-y',
        '-f',
        'lavfi',
        '-i',
        'anullsrc=r=8000:cl=stereo',
        '-t',
        '600',
        '-c:a',
        'aac',
        input.path,
      ]);
      expect(generated.exitCode, 0);
      final library = ManagedLibrary(root);
      final audio = await library.quickPlayDesktopFile(
        input,
        'ten-minutes.m4a',
      );
      expect(audio.audio.seconds, closeTo(600, .1));
      expect(await File(audio.path).length(), greaterThan(35 * 1024 * 1024));
      expect(await library.list(), isEmpty);
      await audio.close();
      expect(await File(audio.path).exists(), isFalse);
      expect(await input.exists(), isTrue);
    },
    skip: !live,
  );
  test(
    '44.1 kHz mono keeps its source rate and real mono channel count',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'ocf-mono-compressed-',
      );
      addTearDown(() => root.delete(recursive: true));
      final source = await File('${root.path}/stereo.wav')
          .writeAsBytes(fixture());
      final mono = File('${root.path}/mono.m4a');
      final encoded = await Process.run('/usr/bin/ffmpeg', [
        '-v',
        'error',
        '-y',
        '-i',
        source.path,
        '-ar',
        '44100',
        '-ac',
        '1',
        '-c:a',
        'aac',
        mono.path,
      ]);
      expect(encoded.exitCode, 0);
      final library = ManagedLibrary(root);
      final lease = await library.quickPlayDesktopFile(mono, 'mono.m4a');
      expect(lease.audio.seconds, closeTo(2, .05));
      final file = await File(lease.path).open();
      try {
        final riff = await file.read(12);
        expect(ascii.decode(riff.take(4).toList()), 'RIFF');
        while (true) {
          final bytes = await file.read(8);
          expect(bytes.length, 8);
          final size = ByteData.sublistView(bytes).getUint32(4, Endian.little);
          if (ascii.decode(bytes.take(4).toList()) == 'fmt ') {
            expect(size, greaterThanOrEqualTo(16));
            final fmt = ByteData.sublistView(await file.read(16));
            expect(fmt.getUint16(2, Endian.little), 1);
            expect(fmt.getUint32(4, Endian.little), 44100);
            expect(fmt.getUint16(14, Endian.little), 32);
            break;
          }
          await file.setPosition(await file.position() + size + size % 2);
        }
      } finally {
        await file.close();
        await lease.close();
      }
      expect(await mono.exists(), isTrue);
    },
    skip: !live,
  );
}
