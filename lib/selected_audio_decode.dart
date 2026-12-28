// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'engine.dart';
import 'audio_import_operation.dart';
import 'normalized_audio_receipt.dart';
import 'library_action_issue.dart';

/// Compressed container ingress only. The app's managed media format remains
/// WAV/FLAC/MP3. The source is not modified; the decoded WAV is app-owned and
/// can be larger than the original. No network or third-party service.
abstract final class SelectedAudioDecode {
  static final formats = <String>{
    'm4a',
    if (Platform.isAndroid || Platform.isLinux ||
        ((Platform.isIOS || Platform.isMacOS || Platform.isWindows) &&
            NativeEngine.hasPortableOggDecoder())) 'ogg',
  };
  static const _storage=LibraryActionException(LibraryActionIssue.insufficientAudioStorage,
    'Not enough storage for the decoded audio. Free space and try again.');
  static const _maximumDecoded = 0xffffffff - 65536;
  static const _invalid = LibraryActionException(
    LibraryActionIssue.unsupportedEncoding,
    'This audio is corrupt or its codec is not supported on this device.',
  );

  static Future<NormalizedAudioReceipt> toWav(
    File source,
    File destination,
    String extension, {
    required int maxInputBytes,
    bool hashOutput = false,
    int? availableBytesOverride,
  }) async {
    final operation=AudioImportOperation.current;
    operation?.check();
    operation?.update(AudioImportStage.validating);
    final length = await source.length();
    if (!formats.contains(extension) || length <= 0 || length > maxInputBytes) {
      throw _invalid;
    }
    // Validate container structure before any platform parser sees it.
    // No external MP4 data references and no guessing among audio tracks.
    final input = await source.open();
    try {
      if (extension == 'm4a') {
        await _validateM4a(input, length);
      } else {
        await _validateOgg(input, length);
      }
    } finally {
      await input.close();
    }
    operation?.check();
    final marker=File('${destination.path}.cancel');
    operation?.setCancelMarker(marker);
    operation?.update(AudioImportStage.decoding);
    final timer=operation==null?null:Timer.periodic(const Duration(milliseconds:500),(_)async{
      try {if(await destination.exists()){final bytes=await destination.length();if(operation.stage==AudioImportStage.decoding)operation.update(AudioImportStage.decoding,bytes);}}
      on FileSystemException {/* Output may not exist yet or may have been cancelled. */}
    });
    try {
    if (Platform.isLinux) {
      // Use the distro-provided executable, never a downloaded executable or
      // shell/PATH search. The .deb declares this system package dependency.
      await _linux(source, destination, extension, availableBytesOverride);
    } else {
      final sourcePath = source.path;
      final outputPath = destination.path;
      final ogg = extension == 'ogg';
      final cancelPath=marker.path;
      final status=await _decodeInBackground(sourcePath,outputPath,ogg,cancelPath);
      operation?.check();
      if(status==-18)throw _storage;
      if (status != 0) throw _invalid;
    }
    timer?.cancel();
    operation?.check();
    operation?.update(AudioImportStage.verifying);
    final outputPath=destination.path, cancelPath=marker.path;
    final receipt=await NormalizedAudioReceipt.readInBackground(outputPath,hash:hashOutput,cancelPath:cancelPath);
    operation?.check();
    await receipt.verify(destination);
    return receipt;
    } finally {
      timer?.cancel(); operation?.setCancelMarker(null);
      if(await marker.exists()) await marker.delete();
    }
  }

  static Future<Uint8List> _readAt(
    RandomAccessFile input,
    int offset,
    int size,
  ) async {
    await input.setPosition(offset);
    final bytes = await input.read(size);
    if (bytes.length != size) throw _invalid;
    return bytes;
  }

  static String _type(Uint8List bytes, int offset) =>
      String.fromCharCodes(bytes, offset, offset + 4);

  // ISO base media boxes: only bounded headers are read; large mdat payloads
  // are skipped. Limit the number of headers independently of byte size.
  static Future<List<({String type, int body, int end})>> _boxes(
    RandomAccessFile input,
    int start,
    int end,
  ) async {
    final out = <({String type, int body, int end})>[];
    while (start < end) {
      AudioImportOperation.current?.check();
      if (end - start < 8 || out.length >= 100000) throw _invalid;
      final header = await _readAt(input, start, 8);
      final type = _type(header, 4);
      var size = ByteData.sublistView(header).getUint32(0, Endian.big);
      var headerBytes = 8;
      if (size == 1) {
        if (end - start < 16) throw _invalid;
        size = ByteData.sublistView(await _readAt(input, start + 8, 8))
            .getUint64(0, Endian.big);
        headerBytes = 16;
      } else if (size == 0) {
        size = end - start;
      }
      if (size < headerBytes || size > end - start) throw _invalid;
      out.add((type: type, body: start + headerBytes, end: start + size));
      start += size;
    }
    return out;
  }

  static Future<void> _validateM4a(RandomAccessFile input, int length) async {
    final top = await _boxes(input, 0, length);
    final movies = top.where((box) => box.type == 'moov').toList();
    if (movies.length != 1 ||
        !top.any((box) => box.type == 'ftyp') ||
        !top.any((box) => box.type == 'mdat' && box.end > box.body))
      throw _invalid;
    final tracks = (await _boxes(
      input,
      movies.single.body,
      movies.single.end,
    )).where((box) => box.type == 'trak').toList();
    if (tracks.isEmpty || tracks.length > 64) throw _invalid;
    var audioTracks = 0;
    for (final track in tracks) {
      final media = (await _boxes(
        input,
        track.body,
        track.end,
      )).where((box) => box.type == 'mdia').toList();
      if (media.length != 1) throw _invalid;
      final children = await _boxes(input, media.single.body, media.single.end);
      final handlers = children.where((box) => box.type == 'hdlr').toList();
      if (handlers.length != 1 ||
          handlers.single.end - handlers.single.body < 12)
        throw _invalid;
      final handler = await _readAt(input, handlers.single.body + 8, 4);
      if (_type(handler, 0) == 'soun') audioTracks++;
      final info = children.where((box) => box.type == 'minf').toList();
      if (info.length != 1) throw _invalid;
      final dataInfo = (await _boxes(
        input,
        info.single.body,
        info.single.end,
      )).where((box) => box.type == 'dinf').toList();
      if (dataInfo.length != 1) throw _invalid;
      final references = (await _boxes(
        input,
        dataInfo.single.body,
        dataInfo.single.end,
      )).where((box) => box.type == 'dref').toList();
      if (references.length != 1 ||
          references.single.end - references.single.body < 8)
        throw _invalid;
      final ref = references.single;
      final count = ByteData.sublistView(await _readAt(input, ref.body + 4, 4))
          .getUint32(0, Endian.big);
      if (count < 1 || count > 64) throw _invalid;
      final entries = await _boxes(input, ref.body + 8, ref.end);
      if (entries.length != count) throw _invalid;
      for (final entry in entries) {
        // The URL data entry with self-contained flag is exactly a FullBox
        // header. Reject URLs, aliases and any external data references.
        if (entry.type != 'url ' || entry.end - entry.body != 4) throw _invalid;
        final flags = ByteData.sublistView(await _readAt(input, entry.body, 4))
            .getUint32(0, Endian.big);
        if (flags != 1) throw _invalid;
      }
    }
    if (audioTracks != 1) throw _invalid;
  }

  static final _oggCrcTable = List<int>.generate(256, (index) {
    var crc = index << 24;
    for (var bit = 0; bit < 8; bit++) {
      crc =
          ((crc << 1) ^ ((crc & 0x80000000) != 0 ? 0x04c11db7 : 0)) &
          0xffffffff;
    }
    return crc;
  });
  static int _oggCrc(Iterable<Uint8List> chunks) {
    var crc = 0;
    for (final bytes in chunks) {
      for (final byte in bytes) {
        crc =
            ((crc << 8) ^ _oggCrcTable[((crc >> 24) & 255) ^ byte]) &
            0xffffffff;
      }
    }
    return crc;
  }

  static Future<void> _validateOgg(RandomAccessFile input, int length) async {
    var offset = 0;
    int? serial;
    var next = 0;
    var ended = false;
    while (offset < length) {
      AudioImportOperation.current?.check();
      if (ended || length - offset < 27 || next >= 1000000) throw _invalid;
      final head = await _readAt(input, offset, 27);
      if (_type(head, 0) != 'OggS' || head[4] != 0) throw _invalid;
      final flags = head[5];
      final data = ByteData.sublistView(head);
      final id = data.getUint32(14, Endian.little);
      final sequence = data.getUint32(18, Endian.little);
      if (serial == null) {
        if ((flags & 2) == 0 || (flags & 1) != 0 || sequence != 0)
          throw _invalid;
        serial = id;
      } else if ((flags & 2) != 0 || id != serial || sequence != next) {
        throw _invalid;
      }
      if ((flags & ~7) != 0) throw _invalid;
      final segments = head[26];
      if (length - offset - 27 < segments) throw _invalid;
      final table = await _readAt(input, offset + 27, segments);
      final payload = table.fold<int>(0, (sum, size) => sum + size);
      if (payload > length - offset - 27 - segments) throw _invalid;
      final checksum = data.getUint32(22, Endian.little);
      head.fillRange(22, 26, 0);
      final body = await _readAt(input, offset + 27 + segments, payload);
      if (_oggCrc([head, table, body]) != checksum) throw _invalid;
      offset += 27 + segments + payload;
      next++;
      ended = (flags & 4) != 0;
    }
    if (!ended || next < 2) throw _invalid;
  }

  static Future<({int code, String stdout})> _run(
    String program,
    List<String> args,
    Duration timeout,
  ) async {
    if (!await File(program).exists()) throw _invalid;
    final Process process;
    try {
      process = await Process.start(program, args, runInShell: false);
    } on ProcessException {
      throw _invalid;
    }
    final output = <int>[];
    var excess = false;
    final drainOutput = process.stdout.forEach((part) {
      if (output.length + part.length > 64 * 1024) {
        excess = true;
        process.kill(ProcessSignal.sigkill);
      } else {
        output.addAll(part);
      }
    });
    final drainErrors = process.stderr.drain<void>();
    final operation=AudioImportOperation.current;
    final cancellation=operation==null?null:Timer.periodic(const Duration(milliseconds:150),(_) {
      if(operation.cancelled)process.kill(ProcessSignal.sigkill);
    });
    try {
      final code = await process.exitCode.timeout(timeout);
      await Future.wait([drainOutput, drainErrors]);
      operation?.check();
      if (excess) throw _invalid;
      return (code: code, stdout: utf8.decode(output));
    } on Exception {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
      await Future.wait([drainOutput, drainErrors]);
      operation?.check();
      throw _invalid;
    } finally {cancellation?.cancel();}
  }

  static Future<void> _linux(
    File source,
    File destination,
    String extension, int? availableBytesOverride,
  ) async {
    final input = [
      '-protocol_whitelist',
      'file,pipe',
      '-f',
      extension == 'm4a' ? 'mov' : 'ogg',
      if (extension == 'm4a') ...[
        '-enable_drefs',
        '0',
        '-use_absolute_path',
        '0',
      ],
    ];
    final probe = await _run('/usr/bin/ffprobe', [
      '-v',
      'error',
      ...input,
      '-show_entries',
      'stream=codec_name,channels,sample_rate,codec_type,duration',
      '-of',
      'json',
      source.absolute.path,
    ], const Duration(minutes: 5));
    if (probe.code != 0) throw _invalid;
    final json = jsonDecode(probe.stdout);
    if (json is! Map<String, dynamic> || json['streams'] is! List)
      throw _invalid;
    final audio = (json['streams'] as List)
        .whereType<Map<String, dynamic>>()
        .where((stream) => stream['codec_type'] == 'audio')
        .toList();
    if (audio.length != 1) throw _invalid;
    final codec = audio.single['codec_name'];
    final channels = audio.single['channels'];
    final rate = int.tryParse('${audio.single['sample_rate']}');
    final duration = double.tryParse('${audio.single['duration']}');
    if (!(extension == 'm4a' ? {'aac', 'alac'} : {'vorbis', 'opus'}).contains(
          codec,
        ) ||
        channels is! int ||
        channels < 1 ||
        channels > 2 ||
        rate == null ||
        rate < 8000 ||
        rate > 384000)
      throw _invalid;
    if (duration != null &&
        (!duration.isFinite ||
            duration <= 0 ||
            duration * rate * channels * 4 >= _maximumDecoded))
      throw _invalid;
    final available=availableBytesOverride??await _availableInBackground(destination.path);
    if(duration!=null&&available>=0&&available<(duration*rate*channels*4).ceil()+65536)throw _storage;
    final result = await _run('/usr/bin/ffmpeg', [
      '-nostdin',
      '-loglevel',
      'error',
      '-xerror',
      '-err_detect',
      'explode',
      ...input,
      '-i',
      source.absolute.path,
      '-map',
      '0:a:0',
      '-vn',
      '-sn',
      '-dn',
      '-map_metadata',
      '-1',
      if (codec == 'aac' && duration != null) ...[
        '-af',
        'atrim=end_sample=${(duration * rate).round()}',
      ],
      '-c:a',
      'pcm_f32le',
      '-f',
      'wav',
      '-fs',
      '$_maximumDecoded',
      '-y',
      destination.absolute.path,
    ], const Duration(hours: 2));
    if (result.code != 0) {
      final left=await _availableInBackground(destination.path);
      if(left>=0&&left<65536)throw _storage;
      throw _invalid;
    }
    final bytes = await destination.length();
    if (bytes >= _maximumDecoded - 65536) throw _invalid;
    // AAC and Opus can include a codec frame of padding/priming. Reject a
    // significantly shortened decode (e.g. truncated file with intact header).
    if (duration != null && bytes < (duration * rate - 4096) * channels * 4)
      throw _invalid;
  }
}

Future<int> _decodeInBackground(String source,String output,bool ogg,String cancelPath) =>
    Isolate.run<int>(()=>NativeEngine.decodeSelectedAudio(source,output,ogg:ogg,cancelPath:cancelPath));

Future<int> _availableInBackground(String path)=>Isolate.run<int>(()=>NativeEngine.audioStorageAvailable(path));
