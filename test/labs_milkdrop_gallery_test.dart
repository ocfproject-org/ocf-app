// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/labs_milkdrop_gallery.dart';

const bridge = MethodChannel('org.ocfproject.ocf.labs/milkdrop');

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;

  Future<void> launch(
    WidgetTester tester,
    ValueNotifier<String?> selection,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () async =>
                  selection.value = await showLabsMilkDropGallery(context),
              child: const Text('Gallery'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Gallery'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  tearDown(() => messenger.setMockMethodCallHandler(bridge, null));

  testWidgets('the full 552-name catalog is lazy and searches exact names', (
    tester,
  ) async {
    final names = List.generate(551, (index) => 'Preset ${index + 1}')
      ..add('Æther - Original.milk');
    final selection = ValueNotifier<String?>(null);
    addTearDown(selection.dispose);
    messenger.setMockMethodCallHandler(
      bridge,
      (call) async => <String, Object>{'state': 'ready', 'names': names},
    );
    await launch(tester, selection);
    expect(find.text('Preset 1'), findsOneWidget);
    expect(find.text('Remove downloaded pack'), findsNothing);
    expect(find.text('Æther - Original.milk'), findsNothing);
    expect(find.byType(ListTile).evaluate().length, lessThan(30));
    await tester.enterText(find.byType(TextField), 'no result expected');
    await tester.pump();
    expect(find.text('No matching presets'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '   ÆTHER ');
    await tester.pump();
    await tester.tap(find.text('Æther - Original.milk'));
    await tester.pumpAndSettle();
    expect(selection.value, 'Æther - Original.milk');
  });

  testWidgets('download requires confirmation and polls verified progress', (
    tester,
  ) async {
    final calls = <String>[];
    var phase = 'missing';
    final selection = ValueNotifier<String?>(null);
    addTearDown(selection.dispose);
    messenger.setMockMethodCallHandler(bridge, (call) async {
      calls.add(call.method);
      if (call.method == 'downloadOriginal') {
        phase = 'working';
        return null;
      }
      return <String, Object>{
        'state': phase,
        'names': ['Verified original.milk'],
        'completedBytes': 45,
        'totalBytes': 100,
      };
    });
    await launch(tester, selection);
    expect(calls, ['status']);
    await tester.tap(find.text('Download original pack'));
    await tester.pumpAndSettle();
    expect(find.textContaining('GitHub'), findsOneWidget);
    expect(calls, ['status']);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, ['status']);
    await tester.tap(find.text('Download original pack'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Download original pack'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, ['status', 'downloadOriginal', 'status']);
    expect(
      tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value,
      .45,
    );
    expect(find.text('Verified original.milk'), findsNothing);
    phase = 'ready';
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    expect(find.text('Verified original.milk'), findsOneWidget);
  });

  for (final terminal in ['ready', 'error', 'malformed']) {
    testWidgets('dismissed gallery observes one accepted download: $terminal', (
      tester,
    ) async {
      var phase = 'missing';
      var requests = 0;
      final selection = ValueNotifier<String?>(null);
      addTearDown(selection.dispose);
      messenger.setMockMethodCallHandler(bridge, (call) async {
        if (call.method == 'downloadOriginal') {
          requests++;
          phase = 'working';
          return true;
        }
        return <String, Object>{
          'state': phase == 'malformed' ? 'ready' : phase,
          'names': phase == 'malformed' ? [] : ['Verified.milk'],
          'completedBytes': 5,
          'totalBytes': 10,
        };
      });
      await launch(tester, selection);
      await tester.tap(find.text('Download original pack'));
      await tester.pumpAndSettle();
      expect(requests, 0, reason: 'confirmation must not itself fetch yet');
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Download original pack'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(requests, 1);
      await tester.pageBack();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Gallery'), findsOneWidget);
      expect(selection.value, isNull);
      phase = terminal;
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 400));
      const notice = 'Original MilkDrop presets are ready to use offline.';
      expect(
        find.text(notice),
        terminal == 'ready' ? findsOneWidget : findsNothing,
      );
      expect(requests, 1, reason: 'detached observation never downloads');
      if (terminal == 'ready') {
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        expect(find.text(notice), findsNothing);
        await tester.tap(find.text('Gallery'));
        await tester.pumpAndSettle();
        expect(find.text('Verified.milk'), findsOneWidget);
        expect(
          find.text(notice),
          findsNothing,
          reason: 'cache reopening is silent',
        );
        expect(requests, 1);
      }
    });
  }

  testWidgets('remove is capability-gated and requires explicit consent', (
    tester,
  ) async {
    final calls = <String>[];
    final selection = ValueNotifier<String?>(null);
    addTearDown(selection.dispose);
    var installed = true;
    messenger.setMockMethodCallHandler(bridge, (call) async {
      calls.add(call.method);
      if (call.method == 'removeOriginal') {
        installed = false;
        return null;
      }
      return <String, Object>{
        'state': installed ? 'ready' : 'missing',
        'names': ['Verified original'],
        'canRemove': true,
      };
    });
    await launch(tester, selection);
    await tester.tap(find.text('Remove downloaded pack'));
    await tester.pumpAndSettle();
    expect(calls, ['status']);
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Remove downloaded pack'),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, ['status', 'removeOriginal', 'status']);
    expect(find.text('Verified original'), findsNothing);
    expect(find.text('Download original pack'), findsOneWidget);
  });

  testWidgets('unavailable backend does not offer a fake download', (
    tester,
  ) async {
    final selection = ValueNotifier<String?>(null);
    addTearDown(selection.dispose);
    messenger.setMockMethodCallHandler(bridge, (_) async => null);
    expect(await labsMilkDropGalleryAvailable(), isFalse);
    await launch(tester, selection);
    expect(
      find.text('Preset packs are not available in this build.'),
      findsOneWidget,
    );
    expect(find.text('Download original pack'), findsNothing);
  });

  testWidgets('malformed catalog never presents its entries for selection', (
    tester,
  ) async {
    final selection = ValueNotifier<String?>(null);
    addTearDown(selection.dispose);
    messenger.setMockMethodCallHandler(
      bridge,
      (call) async => <String, Object>{
        'state': 'ready',
        'names': ['Duplicated', 'Duplicated'],
      },
    );
    await launch(tester, selection);
    expect(
      find.text('Could not prepare the preset pack. Try again.'),
      findsOneWidget,
    );
    expect(find.text('Duplicated'), findsNothing);
  });
}
