// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/saved_bed_replacement_page.dart';
import 'package:ocf_preview/timeline.dart';

void main() {
  testWidgets(
    'preview warns about remaining linked media and opens its exact block',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(340, 680));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final old = LocalAudio(
        'a' * 64,
        'wav',
        'An original bed',
        MediaRole.signalBed,
        25,
      );
      final excerpt = LocalAudio(
        'b' * 64,
        'wav',
        'Compact excerpt',
        MediaRole.signalBed,
        6,
      );
      final short = LocalAudio(
        'c' * 64,
        'wav',
        'Too short to fit',
        MediaRole.signalBed,
        2,
      );
      final timeline = SessionTimeline(
        title: 'Only this session',
        blocks: [
          SessionSegment(
            title: 'Direct bed',
            bedKey: old.key,
            bedOffsetFrames: 2 * timelineRate,
            voices: [],
            fixedFrames: 4 * timelineRate,
          ),
          SessionSegment(
            title: 'Read from excerpt',
            bedKey: excerpt.key,
            bedOriginalKey: old.key,
            bedOriginalFrames: 25 * timelineRate,
            bedWindowStart: 7 * timelineRate,
            voices: [],
            fixedFrames: 3 * timelineRate,
          ),
        ],
      );
      SavedBedSwapResult? result;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<SavedBedSwapResult>(
                    MaterialPageRoute(
                      builder: (_) => SavedBedReplacementPage(
                        library: ManagedLibrary(
                          Directory('/unused-by-this-test'),
                        ),
                        timeline: timeline,
                        oldBed: old,
                        media: [old, excerpt, short],
                        save: (_) async => fail('Nothing should be saved'),
                      ),
                    ),
                  );
                },
                child: const Text('Open review'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open review'));
      await tester.pumpAndSettle();
      Future<void> reveal(Finder target) async {
        await tester.scrollUntilVisible(
          target,
          180,
          scrollable: find.byType(Scrollable).first,
        );
        await Scrollable.ensureVisible(tester.element(target), alignment: .5);
        await tester.pumpAndSettle();
      }

      expect(find.text('1 block will change'), findsOneWidget);
      expect(
        find.textContaining('1 block uses a linked excerpt'),
        findsOneWidget,
      );
      final picker = find.widgetWithText(
        InputDecorator,
        'Choose a replacement bed from Library',
      );
      await reveal(picker);
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.tap(find.text(short.title).last);
      await tester.pumpAndSettle();
      final save = find.widgetWithText(FilledButton, 'Replace and save');
      await reveal(save);
      expect(tester.widget<FilledButton>(save).onPressed, isNull);
      final warning = find.textContaining('This replacement is too short');
      await reveal(warning);
      expect(warning, findsOneWidget);
      final edit = find.widgetWithText(
        TextButton,
        'Edit block 2: Read from excerpt',
      );
      await tester.scrollUntilVisible(
        edit,
        -180,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(tester.element(edit), alignment: .5);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(result, (applied: false, editIndex: 1));
      expect(tester.takeException(), isNull);
    },
  );
}
