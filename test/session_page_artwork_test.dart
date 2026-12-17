// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/mix.dart';
import 'package:ocf_preview/session_page.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  testWidgets(
    'applying a named session keeps its cover; generated can replace it',
    (tester) async {
      final img = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
      );
      final mix = MixDraft();
      SessionSelection? chosen;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  chosen = await Navigator.of(context).push<SessionSelection>(
                    MaterialPageRoute(
                      builder: (_) => SessionPage(
                        library: ManagedLibrary(Directory.systemTemp),
                        media: const [],
                        mix: mix,
                        initialTitle: 'Focus practice',
                        timeline: SessionTimeline(
                          title: 'Focus practice',
                          blocks: [],
                          personalFunctionId: 'OCF-EMG-002',
                        ),
                        initialArtwork: img,
                        extensions: const {},
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.text('Choose cover image'), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
      }

      Future<void> apply() async {
        final button = find.text('Apply to current session');
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      await open();
      await apply();
      expect(chosen!.artwork, img);
      expect(chosen!.recipe.title, 'Focus practice');
      expect(chosen!.recipe.timeline!.personalFunctionId, 'OCF-EMG-002');
      expect(chosen!.recipe.timeline!.templateOrigin, isNull);
      await open();
      await tester.tap(find.text('Use generated cover'));
      await tester.pumpAndSettle();
      expect(find.text('Cover: generated from this session'), findsOneWidget);
      await apply();
      expect(chosen!.artwork, isNull);
    },
  );
}
