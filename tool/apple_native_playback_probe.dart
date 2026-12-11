// Hosted Apple verification entrypoint only. Never distribute this app.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

import '../lib/engine.dart';
import '../lib/media.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox.shrink());
  Directory? fixture;
  NativeEngine? engine;
  try {
    final library = await ManagedLibrary.open();
    fixture = await library.root.createTemp('.ocf-hosted-flac-probe-');
    final audio = File('${fixture.path}/stereo.flac');
    await audio.writeAsBytes(
      base64Decode(const String.fromEnvironment('OCF_APPLE_PROBE_FLAC')),
      flush: true,
    );
    engine = NativeEngine()..setVolume(0.25);
    debugPrint('OCF_APPLE_FFI_LOAD_PASS');
    final length = NativeEngine.fileDuration(audio.path, inspect: true);
    if ((length - 2).abs() > 0.01) {
      throw StateError('The FLAC decoder returned the wrong duration: $length.');
    }
    debugPrint('OCF_APPLE_FLAC_DECODE_PASS');
    engine.playRecording(audio.path, false, 0, 0);
    final time = Stopwatch()..start();
    var sawClock = false;
    while (time.elapsed < const Duration(seconds: 12)) {
      if (engine.state == PlaybackState.failed) {
        throw StateError('The native audio device reported playback failure.');
      }
      if (engine.trackElapsed >= 0.2 && engine.trackElapsed <= 1.95) {
        sawClock = true;
      }
      if (engine.trackCompleted && engine.takeWholeTrackReceipt()) {
        if (!sawClock) {
          throw StateError('No advancing playback clock was observed.');
        }
        debugPrint('OCF_APPLE_FLAC_COREAUDIO_CLOCK_AND_EOF_PASS');
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 35));
    }
    throw StateError('No complete media receipt; observed advancing clock: $sawClock.');
  } catch (error) {
    debugPrint('OCF_APPLE_AUDIO_FAILED: $error');
  } finally {
    engine?.dispose();
    await fixture?.delete(recursive: true);
  }
}
