// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/labs_projectm_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('org.ocfproject.ocf.labs/visualizer');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('iOS candidate never probes or exposes an unmarked package', () async {
    var calls = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls++;
      return true;
    });
    expect(await detectIOSProjectMProof(enabled: false), isFalse);
    expect(calls, 0);
    expect(canShowEyesOpen(isAndroid: false, hasAudioEngine: true,
        hasPlayback: true, enabled: false), isFalse);
  });

  test('iOS candidate requires native response and the real playback route', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'available');
      return true;
    });
    expect(await detectIOSProjectMProof(enabled: true), isTrue);
    for (final playing in [true, false]) {
      expect(canShowEyesOpen(isAndroid: false, hasAudioEngine: true,
          hasPlayback: playing, enabled: false, hasIOSBackend: true), playing);
    }
    expect(canShowEyesOpen(isAndroid: false, hasAudioEngine: false,
        hasPlayback: true, enabled: false, hasIOSBackend: true), isFalse);
    messenger.setMockMethodCallHandler(channel, (_) async => false);
    expect(await detectIOSProjectMProof(enabled: true), isFalse);
    messenger.setMockMethodCallHandler(channel, (_) async {
      throw PlatformException(code: 'unavailable');
    });
    expect(await detectIOSProjectMProof(enabled: true), isFalse);
    messenger.setMockMethodCallHandler(channel, null);
    expect(await detectIOSProjectMProof(enabled: true), isFalse);
  });
}
