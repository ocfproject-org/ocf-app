// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/apple_system_transport.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/main.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/stereo_prompt.dart';
import 'package:ocf_preview/welcome.dart';

class _DenyHttp extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      throw const SocketException('Synthetic transport proof is offline');
}

Future<File> _fixture(Directory root) async {
  const frames = 48000 * 20;
  final b = ByteData(44 + frames * 4);
  void text(int at, String value) {
    for (final (i, v) in value.codeUnits.indexed) {
      b.setUint8(at + i, v);
    }
  }

  text(0, 'RIFF');
  b.setUint32(4, b.lengthInBytes - 8, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  b.setUint32(16, 16, Endian.little);
  b.setUint16(20, 1, Endian.little);
  b.setUint16(22, 2, Endian.little);
  b.setUint32(24, 48000, Endian.little);
  b.setUint32(28, 192000, Endian.little);
  b.setUint16(32, 4, Endian.little);
  b.setUint16(34, 16, Endian.little);
  text(36, 'data');
  b.setUint32(40, frames * 4, Endian.little);
  return File('${root.path}/fixture.wav').writeAsBytes(b.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'host actual native primary library playback with mocked Apple transport channel',
    (t) async {
      final old = HttpOverrides.current;
      HttpOverrides.global = _DenyHttp();
      final root = Directory(
        Platform.environment['OCF_APPLE_TRANSPORT_NATIVE_FIXTURE']!,
      )..createSync(recursive: true);
      final library = ManagedLibrary(root);
      final welcome = LocalWelcomeStore(root: root);
      final stereo = LocalStereoPromptStore(root: root);
      late NativeEngine engine;
      var engines = 0;
      const channel = MethodChannel('fixture/apple-native-controller');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const codec = StandardMethodCodec();
      Map<Object?, Object?>? state;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'publish')
          state = call.arguments as Map<Object?, Object?>;
        if (call.method == 'clear') state = null;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final transport = AppleSystemTransport(channel: channel, enabled: true);
      Future<Map<Object?, Object?>> inspect() async {
        final row = state;
        if (row == null) return {'active': false};
        return {
          ...row,
          'active': true,
          'rate': row['playing'] == true ? 1 : 0,
          'play': row['playing'] == false && row['busy'] == false,
          'pause': row['playing'] == true && row['busy'] == false,
        };
      }

      Future<bool> remote(String action, [double? position]) async {
        final row = state;
        if (row == null) return false;
        final result = Completer<ByteData?>();
        await messenger.handlePlatformMessage(
          channel.name,
          codec.encodeMethodCall(
            MethodCall('command', {
              'session': row['session'],
              'revision': row['revision'],
              'action': action,
              if (position != null) 'position': position,
            }),
          ),
          result.complete,
        );
        final data = await result.future;
        return data != null && codec.decodeEnvelope(data) == true;
      }

      Future<void> until(Future<bool> Function() ready, String step) async {
        for (var i = 0; i < 120; i++) {
          if (await ready()) return;
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await t.pump(const Duration(milliseconds: 50));
        }
        fail('Timed out: $step');
      }

      Future<void> tap(Finder finder) async {
        if (finder.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            finder,
            180,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await t.ensureVisible(finder);
        await t.pump();
        await t.tap(finder.hitTestable());
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
      }

      t.view.physicalSize = const Size(480, 960);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      try {
        await t.runAsync(() async {
          await welcome.dismiss();
          await library.importFile(
            await _fixture(root),
            'Private label must not appear.wav',
            MediaRole.signalBed,
          );
          await t.pumpWidget(
            MaterialApp(
              home: ListeningPage(
                createEngine: () {
                  engines++;
                  return engine = NativeEngine(independent: true);
                },
                openLibrary: () async => library,
                appleSystemTransport: transport,
                themeMode: ThemeMode.system,
                onThemeChanged: null,
                welcome: welcome,
                stereoPrompt: stereo,
              ),
            ),
          );
        });
        final quick = find.widgetWithText(OutlinedButton, 'Quick Play');
        await until(
          () async =>
              quick.evaluate().length == 1 &&
              t.widget<OutlinedButton>(quick).onPressed != null,
          'Root playback ready',
        );
        expect((await inspect())['active'], false);
        // A normal single-file library recording is natively seekable.
        // Unlimited Quick Play mixes may not have a seekable timeline.
        await tap(find.text('Library').last);
        await until(
          () async => find
              .text('Private label must not appear.wav')
              .evaluate()
              .isNotEmpty,
          'synthetic source ready',
        );
        await tap(find.text('Private label must not appear.wav').last);
        await tap(find.widgetWithText(FilledButton, 'Play'));
        await until(
          () async =>
              engine.state == PlaybackState.playing &&
              (await inspect())['pause'] == true,
          'real primary playback with MediaPlayer state',
        );
        var metadata = await inspect();
        expect(metadata['title'], 'Local playback');
        expect(metadata['title'], isNot(contains('Private label')));
        expect(metadata['rate'], 1);
        expect(metadata['duration'], greaterThan(0));
        expect(await remote('pause'), true);
        await until(
          () async =>
              engine.state == PlaybackState.paused &&
              (await inspect())['play'] == true,
          'native callback paused real engine',
        );
        expect((await inspect())['rate'], 0);
        expect(await remote('seek', 5), true);
        await until(
          () async =>
              engine.seekStatus != 1 &&
              (engine.trackElapsed - 5).abs() < 0.3 &&
              (((await inspect())['position'] as num?)?.toDouble() ?? -1) >
                  4.65 &&
              (((await inspect())['position'] as num?)?.toDouble() ?? -1) <
                  5.35,
          'real paused seek',
        );
        metadata = await inspect();
        expect((metadata['position'] as num).toDouble(), closeTo(5, .35));
        expect(await remote('play'), true);
        await until(
          () async =>
              engine.state == PlaybackState.playing &&
              (await inspect())['pause'] == true,
          'real resume',
        );
        await until(
          () async => engine.trackElapsed > 5.2,
          'actual engine clock advances',
        );
        expect(await remote('stop'), true);
        await until(
          () async =>
              engine.state == PlaybackState.stopped &&
              (await inspect())['active'] == false,
          'real stop and system presentation cleared',
        );
        expect(await remote('play'), false);
        expect(await remote('toggle'), false);
        expect(engine.state, PlaybackState.stopped);
        expect(engines, 1);
      } finally {
        await t.pumpWidget(const SizedBox());
        await t.pump();
        HttpOverrides.global = old;
        // Fixture root is unique disposable scratch owned by the caller.
      }
    },
    skip: !(Platform.environment['OCF_APPLE_TRANSPORT_NATIVE_FIXTURE'] ?? '')
        .startsWith('/tmp/ocf-apple-system-transport.'),
  );
}
