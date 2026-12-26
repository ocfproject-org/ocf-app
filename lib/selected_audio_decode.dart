// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'engine.dart';
import 'library_action_issue.dart';

/// Compressed container ingress only. The app's managed media format remains
/// WAV/FLAC/MP3. The source is not modified; the decoded WAV is app-owned and
/// can be larger than the original. No network or third-party service.
abstract final class SelectedAudioDecode {
  static final formats = <String>{
    'm4a',
    if (Platform.isAndroid || Platform.isLinux) 'ogg',
  };
  static const _maximumDecoded = 0xffffffff - 65536;
  static const _invalid = LibraryActionException(
    LibraryActionIssue.unsupportedEncoding,
    'This audio is corrupt or its codec is not supported on this device.',
  );

  static Future<void> toWav(
    File source,
    File destination,
    String extension, {
    required int maxInputBytes,
  }) async {
    final length = await source.length();
    if (!formats.contains(extension) || length <= 0 || length > maxInputBytes) {
      throw _invalid;
    }
    if (Platform.isLinux) {
      // Use the distro-provided executable, never a downloaded executable or
      // shell/PATH search. The .deb declares this system package dependency.
      await _linux(source, destination, extension);
    } else {
      final sourcePath = source.path;
      final outputPath = destination.path;
      final ogg = extension == 'ogg';
      final status = await Isolate.run(
        () =>
            NativeEngine.decodeSelectedAudio(sourcePath, outputPath, ogg: ogg),
      );
      if (status != 0) throw _invalid;
    }
    final bytes = await destination.length();
    if (bytes <= 44 || bytes >= _maximumDecoded) throw _invalid;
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
    try {
      final code = await process.exitCode.timeout(timeout);
      await Future.wait([drainOutput, drainErrors]);
      if (excess) throw _invalid;
      return (code: code, stdout: utf8.decode(output));
    } on Exception {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
      await Future.wait([drainOutput, drainErrors]);
      throw _invalid;
    }
  }

  static Future<void> _linux(
    File source,
    File destination,
    String extension,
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
    if (result.code != 0) throw _invalid;
    final bytes = await destination.length();
    if (bytes >= _maximumDecoded - 65536) throw _invalid;
    // AAC and Opus can include a codec frame of padding/priming. Reject a
    // significantly shortened decode (e.g. truncated file with intact header).
    if (duration != null && bytes < (duration * rate - 4096) * channels * 4)
      throw _invalid;
  }
}
