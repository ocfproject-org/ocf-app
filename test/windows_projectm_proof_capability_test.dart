// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/labs_projectm_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('org.ocfproject.ocf.labs/visualizer');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('unmarked Windows package never probes the candidate backend', () async {
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls++;
      return true;
    });
    expect(await detectWindowsProjectMProof(enabled: false), isFalse);
    expect(calls, 0);
    expect(canShowEyesOpen(isAndroid: false, hasAudioEngine: true,
        hasPlayback: true, enabled: false), isFalse);
  });

  test('candidate Windows requires native response and actual playback', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'available');
      return true;
    });
    expect(await detectWindowsProjectMProof(enabled: true), isTrue);
    for (final playing in [true, false]) {
      expect(canShowEyesOpen(isAndroid: false, hasAudioEngine: true,
          hasPlayback: playing, enabled: false, hasWindowsBackend: true), playing);
    }
    expect(canShowEyesOpen(isAndroid: false, hasAudioEngine: false,
        hasPlayback: true, enabled: false, hasWindowsBackend: true), isFalse);
    messenger.setMockMethodCallHandler(channel, (_) async => false);
    expect(await detectWindowsProjectMProof(enabled: true), isFalse);
    messenger.setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'unavailable');
    });
    expect(await detectWindowsProjectMProof(enabled: true), isFalse);
    messenger.setMockMethodCallHandler(channel, null);
    expect(await detectWindowsProjectMProof(enabled: true), isFalse);
  });
}
