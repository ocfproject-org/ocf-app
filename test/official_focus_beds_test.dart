// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_focus_beds.dart';

Map<String, Object> _row(int level) => {
  'level': level,
  'tag': 'focus-beds-0.3.0',
  'bytes': 2000000,
  'sha256': 'a' * 64,
  'seconds': 1200,
};
String _catalog(List<Map<String, Object>> beds) =>
    jsonEncode({'schema': 1, 'beds': beds});

void main() {
  test(
    'catalog sorts unique levels, deriving immutable first-party URLs only',
    () {
      final beds = OfficialFocusBed.decode(_catalog([_row(21), _row(10)]));
      expect(beds.map((bed) => bed.level), [10, 21]);
      expect(
        beds.first.url.toString(),
        'https://github.com/ocfproject-org/open-consciousness-functions-audio/releases/download/focus-beds-0.3.0/ocf-focus-10-farfield.flac',
      );
      for (final unsafe in [
        [_row(10), _row(10)],
        [
          {..._row(10), 'tag': '../latest'},
        ],
        [
          {..._row(10), 'sha256': '0'},
        ],
        [
          {..._row(10), 'bytes': -1},
        ],
        [
          {..._row(10), 'url': 'https://invalid.example/file.flac'},
        ],
      ]) {
        expect(
          () => OfficialFocusBed.decode(_catalog(unsafe)),
          throwsFormatException,
        );
      }
    },
  );

  testWidgets(
    'template choice filters by level; download is explicit and selects saved audio',
    (tester) async {
      final beds = OfficialFocusBed.decode(_catalog([_row(10), _row(11)]));
      var requests = 0;
      LocalAudio? selection;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OfficialFocusBedButton(
              library: ManagedLibrary(Directory.systemTemp),
              level: 11,
              load: () async => beds,
              onSelected: (bed, item) {
                expect(bed.level, 11);
                selection = item;
              },
              save: (bed, transfer, progress) async {
                requests++;
                expect(bed.level, 11);
                return LocalAudio(
                  bed.sha,
                  'flac',
                  bed.title,
                  MediaRole.signalBed,
                  1200,
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(requests, 0);
      await tester.tap(find.text('Choose the official Focus 11 bed'));
      await tester.pumpAndSettle();
      expect(requests, 0);
      expect(find.text('Focus 10 · Farfield'), findsNothing);
      expect(find.text('20 min · 2.0 MB'), findsOneWidget);
      await tester.tap(find.text('Focus 11 · Farfield'));
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(selection?.key, beds.last.key);
      expect(selection?.role, MediaRole.signalBed);
    },
  );

  testWidgets(
    'timeline picker lists all offered levels, cancel leaves selection alone',
    (tester) async {
      final beds = OfficialFocusBed.decode(_catalog([_row(10), _row(21)]));
      final pending = Completer<LocalAudio>();
      OfficialTransfer? transfer;
      var selections = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OfficialFocusBedButton(
              library: ManagedLibrary(Directory.systemTemp),
              load: () async => beds,
              onSelected: (_, _) => selections++,
              save: (bed, active, progress) {
                transfer = active;
                return pending.future;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose an official Focus bed'));
      await tester.pumpAndSettle();
      expect(find.text('Focus 10 · Farfield'), findsOneWidget);
      await tester.tap(find.text('Focus 21 · Farfield'));
      await tester.pump();
      await tester.tap(find.text('Cancel download'));
      expect(transfer?.cancelled, true);
      pending.completeError(const TransferCancelled());
      await tester.pumpAndSettle();
      expect(find.text('Download canceled. You can retry.'), findsOneWidget);
      expect(selections, 0);
    },
  );
}
