// SPDX-License-Identifier: Apache-2.0
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/apple_system_transport.dart';
import 'package:ocf_preview/engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('fixture/apple-transport');
  const codec = StandardMethodCodec();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late AppleSystemTransport bridge;
  late List<MethodCall> outbound;
  late List<(AppleTransportAction, double?)> handled;

  setUp(() {
    outbound = [];
    handled = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      outbound.add(call);
      return null;
    });
    bridge = AppleSystemTransport(channel: channel, enabled: true);
    bridge.attach((action, position) {
      handled.add((action, position));
      return true;
    });
  });
  tearDown(() {
    bridge.dispose();
    messenger.setMockMethodCallHandler(channel, null);
  });

  Future<void> publish(
    PlaybackState state, {
    bool busy = false,
    bool seeking = false,
    double duration = 10,
    double position = 2,
  }) async {
    bridge.publish(
      state: state,
      busy: busy,
      safeTitle: 'Local audio',
      position: position,
      duration: duration,
      seeking: seeking,
    );
    await Future<void>.delayed(Duration.zero);
  }

  Future<bool> command(
    String action,
    Map<Object?, Object?> snapshot, {
    Object? position,
  }) async {
    final result = Completer<ByteData?>();
    await messenger.handlePlatformMessage(
      channel.name,
      codec.encodeMethodCall(
        MethodCall('command', {
          'session': snapshot['session'],
          'revision': snapshot['revision'],
          'action': action,
          if (position != null) 'position': position,
        }),
      ),
      result.complete,
    );
    final data = await result.future;
    return data != null && codec.decodeEnvelope(data) == true;
  }

  test('ordinary builds do not admit Apple system presentation by default', () {
    if (!appleSystemTransportProof) {
      expect(AppleSystemTransport().enabled, isFalse);
    }
  });

  test('main playback clock, remote pause/play/seek/stop, stale and invalid events', () async {
    await publish(PlaybackState.stopped);
    expect(outbound, isEmpty);
    bridge.newSession();
    await publish(PlaybackState.playing);
    final playing = outbound.last.arguments as Map<Object?, Object?>;
    expect(playing, containsPair('title', 'Local audio'));
    expect(playing, containsPair('playing', true));
    expect(playing, containsPair('duration', 10.0));
    expect(playing, containsPair('position', 2.0));
    expect(
      playing.keys,
      unorderedEquals([
        'session',
        'revision',
        'title',
        'playing',
        'busy',
        'seekable',
        'position',
        'duration',
      ]),
    );
    // Artwork is fixed native-bundle branding, never Dart-supplied cover bytes
    // or a local filename/path. The presentation channel has no such keys.
    expect(playing, isNot(contains('artwork')));
    expect(playing, isNot(contains('cover')));
    expect(playing, isNot(contains('filename')));

    expect(await command('play', playing), isFalse);
    expect(await command('pause', playing), isTrue);
    expect(await command('seek', playing, position: 6.25), isTrue);
    expect(await command('seek', playing, position: -1), isFalse);
    expect(await command('seek', playing, position: double.nan), isFalse);
    expect(await command('seek', playing, position: 10.1), isFalse);
    expect(await command('skip', playing), isFalse);
    expect(await command('toggle', playing, position: 2), isFalse);
    await publish(PlaybackState.paused);
    final paused = outbound.last.arguments as Map<Object?, Object?>;
    expect(paused['session'], playing['session']);
    expect(paused['revision'], isNot(playing['revision']));
    expect(await command('pause', playing), isFalse);
    expect(await command('play', paused), isTrue);
    expect(await command('stop', paused), isTrue);
    await publish(PlaybackState.stopped);
    expect(outbound.last.method, 'clear');
    expect(await command('play', paused), isFalse);
    expect(await command('toggle', paused), isFalse);
    expect(handled.map((command) => command.$1), [
      AppleTransportAction.pause,
      AppleTransportAction.seek,
      AppleTransportAction.play,
      AppleTransportAction.stop,
    ]);
  });

  test(
    'new same-title session, busy, seeking and indefinite state guards',
    () async {
      await publish(PlaybackState.playing);
      final old = outbound.last.arguments as Map<Object?, Object?>;
      bridge.newSession();
      await publish(PlaybackState.playing);
      final now = outbound.last.arguments as Map<Object?, Object?>;
      expect(now['session'], isNot(old['session']));
      expect(await command('stop', old), isFalse);
      await publish(PlaybackState.playing, busy: true);
      final busy = outbound.last.arguments as Map<Object?, Object?>;
      expect(await command('stop', busy), isFalse);
      expect(await command('pause', busy), isFalse);
      await publish(PlaybackState.playing, seeking: true);
      final seeking = outbound.last.arguments as Map<Object?, Object?>;
      expect(await command('seek', seeking, position: 1), isFalse);
      await publish(PlaybackState.playing, duration: -1, position: -1);
      final indefinite = outbound.last.arguments as Map<Object?, Object?>;
      expect(indefinite, isNot(contains('duration')));
      expect(indefinite, isNot(contains('position')));
      expect(await command('seek', indefinite, position: 1), isFalse);
      expect(await command('stop', indefinite), isTrue);
      await publish(PlaybackState.expired);
      expect(outbound.last.method, 'clear');
      expect(await command('play', indefinite), isFalse);
    },
  );
}
