// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official_farfield_presets.dart';
import 'package:ocf_preview/official_focus_beds.dart';

class _EmptyLibrary extends ManagedLibrary {
  _EmptyLibrary() : super(Directory.systemTemp);

  @override
  Future<List<LocalAudio>> list() async => [];
}

String _identity(OfficialFocusBed bed) =>
    bed.preset?.id ?? 'standard-${bed.level}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'numbered Focus families group variants without changing assets',
    () async {
      final regular = await loadOfficialFocusBeds();
      final quick = await loadQuickPlayFocusBeds();
      expect(regular.map((bed) => bed.level), [10, 11, 12, 15, 21]);
      expect(quick.map(_identity), [
        'focus-3',
        'standard-10',
        'focus-10-mss',
        'standard-11',
        'focus-11-gamma-pink',
        'focus-11-older-flac',
        'standard-12',
        'focus-12-mss',
        'standard-15',
        'focus-15-mss',
        'standard-21',
        'focus-21-mss',
        'alert',
        'attention',
        'concentration',
        'relaxation',
        'wake-beta',
      ]);

      final original = OfficialFarfieldPreset.decode(
        await rootBundle.loadString('assets/focus/farfield-presets.json'),
      );
      final byId = {for (final preset in original) preset.id: preset};
      for (final bed in quick) {
        final preset = bed.preset;
        if (preset == null) {
          expect(bed.sha, regular.singleWhere((b) => b.level == bed.level).sha);
        } else {
          expect(bed.sha, byId[preset.id]!.sha);
          expect(bed.url.pathSegments.last, byId[preset.id]!.asset);
        }
      }
    },
  );

  testWidgets(
    'search keeps the matching MSS variant immediately below its bed',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 740));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final queue = QuickPresetDownloads(android: false);
      addTearDown(queue.dispose);
      final catalog = await tester.runAsync(loadQuickPlayFocusBeds);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OfficialFocusBedButton(
              library: _EmptyLibrary(),
              load: () async => catalog!,
              quickDownloads: queue,
              searchable: true,
              onSelected: (_, _) => fail('Search should not start playback'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose an official Focus bed'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Focus 10');
      await tester.pumpAndSettle();
      final bed = find.text('Focus 10 · Farfield');
      final mss = find.text('Focus 10 · MSS variant · Farfield');
      expect(bed, findsOneWidget);
      expect(mss, findsOneWidget);
      expect(tester.getTopLeft(bed).dy, lessThan(tester.getTopLeft(mss).dy));
      expect(find.text('Focus 12 · Farfield'), findsNothing);
    },
  );
}
