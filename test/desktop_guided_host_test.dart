// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/desktop_guided_documents.dart';
import 'package:ocf_preview/desktop_guided_viewport.dart';

Map<String, Object> design(int version) => {
  'version': version,
  'paint': {
    'shell': '#112233',
    'metal': '#445566',
    'inside': '#778899',
    'grain': 'wood',
    'title': 'Local box',
  },
  'catalog': [
    for (final id in [
      'thought',
      'concern',
      'distraction',
      'pain',
      'physical',
      'money',
      'work',
      'stress',
      'fear',
      'time',
      'relationship',
      'memory',
      if (version == 2) 'expectations',
    ])
      {'id': id, 'label': id},
    {
      'id': 'personal',
      'label': 'Private example',
      'glyph': '☆',
      if (version == 2) ...{'shape': 'heart', 'inscription': '💙'},
    },
  ],
  'chosen': [0, version == 2 ? 12 : 11],
};

void main() {
  testWidgets(
    'desktop design format preserves v1/v2 and rejects arbitrary paths, malformed symbols and oversized selection',
    (tester) async {
      for (final version in [1, 2]) {
        final raw = design(version);
        expect(await validateDesktopBoxDesign(jsonEncode(raw)), isTrue);
        final paint = raw['paint'] as Map;
        paint['image'] = 'file:///unapproved';
        expect(await validateDesktopBoxDesign(jsonEncode(raw)), isFalse);
        paint.remove('image');
        raw['chosen'] = [1, 1];
        expect(await validateDesktopBoxDesign(jsonEncode(raw)), isFalse);
        raw['chosen'] = [0];
        final catalog = raw['catalog'] as List;
        (catalog.first as Map)['id'] = 'other';
        expect(await validateDesktopBoxDesign(jsonEncode(raw)), isFalse);
      }
    },
  );

  testWidgets(
    'desktop texture host uses exact owned id, bounded resize/input and cleanup',
    (tester) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(desktopGuidedHostChannel, (c) async {
        calls.add(c);
        if (c.method == 'create') return {'id': 3, 'textureId': 77};
        return null;
      });
      addTearDown(
        () =>
            messenger.setMockMethodCallHandler(desktopGuidedHostChannel, null),
      );
      int? created;
      var failures = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                height: 180,
                child: DesktopGuidedViewport(
                  viewType: 'org.ocfproject.ocf.labs/stillwater',
                  creationParams: const {'locale': 'en'},
                  onCreated: (id) => created = id,
                  onUnavailable: () => failures++,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(created, 3);
      expect(tester.widget<Texture>(find.byType(Texture)).textureId, 77);
      final semantics = tester.ensureSemantics();
      try {
        await tester.pump();
        final surface = find.bySemanticsLabel(
          'Detailed view. Escape returns to app controls.',
        );
        expect(surface, findsOneWidget);
        final node = tester.getSemantics(surface);
        expect(node.getSemanticsData().flagsCollection.isImage, isTrue);
        expect(node.rect.size, const Size(240, 180));
      } finally {
        semantics.dispose();
      }
      final create =
          calls.singleWhere((c) => c.method == 'create').arguments as Map;
      expect(create['viewType'], 'org.ocfproject.ocf.labs/stillwater');
      expect((create['width'] as int), lessThanOrEqualTo(1920));
      expect((create['height'] as int), lessThanOrEqualTo(1080));
      await tester.tap(find.byType(Texture));
      await tester.pump();
      final input = calls
          .where((c) => c.method == 'input')
          .map((c) => c.arguments as Map)
          .toList();
      expect(input.any((e) => e['kind'] == 'down' && e['id'] == 3), isTrue);
      expect(
        input.every((e) => (e['x'] as num) >= 0 && (e['x'] as num) <= 1),
        isTrue,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(
        calls.any((c) => c.method == 'dispose' && c.arguments == 3),
        isTrue,
      );
      expect(failures, 0);
    },
  );

  testWidgets('desktop rejected create is visible and not a fake loaded id', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(desktopGuidedHostChannel, (c) async {
      throw PlatformException(code: 'not-available');
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(desktopGuidedHostChannel, null),
    );
    var failure = 0, creation = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DesktopGuidedViewport(
            viewType: 'org.ocfproject.ocf.labs/stillwater',
            creationParams: const {'locale': 'en'},
            onCreated: (_) => creation++,
            onUnavailable: () => failure++,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(failure, 1);
    expect(creation, 0);
    expect(find.byType(Texture), findsNothing);
    expect(find.text('Detailed view unavailable'), findsOneWidget);
  });
}
