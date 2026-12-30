// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/guided_tv_remote.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('org.ocfproject.ocf/guided-tv-remote/42');
  Widget route(
    GuidedTvRemoteController controller, {
    required bool tv,
    required bool ready,
    bool enabled = true,
  }) => Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        navigationMode: tv
            ? NavigationMode.directional
            : NavigationMode.traditional,
      ),
      child: Scaffold(
        body: Column(
          children: [
            TextButton(onPressed: () {}, child: const Text('Before viewer')),
            Expanded(
              child: GuidedTvRemoteSurface(
                controller: controller,
                ready: ready,
                enabled: enabled,
                child: TextButton(
                  onPressed: () {},
                  child: const Text('Native surface'),
                ),
              ),
            ),
            TextButton(onPressed: () {}, child: const Text('After viewer')),
          ],
        ),
      ),
    ),
  );
  testWidgets(
    'touch route unchanged and TV remote entry disabled until native ready',
    (tester) async {
      final c = GuidedTvRemoteController();
      addTearDown(c.dispose);
      await tester.pumpWidget(
        MaterialApp(home: route(c, tv: false, ready: true)),
      );
      expect(find.byKey(const Key('guided-tv-remote-entry')), findsNothing);
      expect(find.text('Native surface'), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(home: route(c, tv: true, ready: true, enabled: false)),
      );
      expect(find.byKey(const Key('guided-tv-remote-entry')), findsNothing);
      expect(find.text('Native surface'), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(home: route(c, tv: true, ready: false)),
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(const Key('guided-tv-remote-entry')),
            )
            .onPressed,
        isNull,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'D-pad enters real remote channel, arrows forwarded; native exit restores Flutter focus and surrounding controls remain reachable',
    (tester) async {
      final c = GuidedTvRemoteController();
      addTearDown(c.dispose);
      c.bind(42);
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        MaterialApp(home: route(c, tv: true, ready: true)),
      );
      c.focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(c.active, isTrue);
      expect(calls.first.method, 'enter');
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.select,
        LogicalKeyboardKey.escape,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }
      expect(
        calls
            .where((x) => x.method == 'key')
            .map((x) => (x.arguments as Map)['key']),
        ['down', 'right', 'up', 'left', 'select', 'back'],
      );
      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(const MethodCall('exit')),
        (_) {},
      );
      await tester.pump();
      await tester.pump();
      expect(c.active, isFalse);
      expect(c.focus.hasPrimaryFocus, isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(c.focus.hasPrimaryFocus, isFalse);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Back during native control exits only viewer; later route back remains possible',
    (tester) async {
      final c = GuidedTvRemoteController();
      addTearDown(c.dispose);
      c.bind(42);
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => route(c, tv: true, ready: true),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      c.focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(c.active, isTrue);
      // Native Android Back may reach Flutter PopScope instead of the WebView.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(c.active, isFalse);
      expect(calls, contains('leave'));
      expect(find.byKey(const Key('guided-tv-remote-entry')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Open'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
