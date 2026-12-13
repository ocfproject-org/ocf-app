// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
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

class _EmptyLibrary extends ManagedLibrary {
  _EmptyLibrary([this.items = const []]) : super(Directory.systemTemp);

  final List<LocalAudio> items;

  @override
  Future<List<LocalAudio>> list() async => items;
}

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

  test(
    'reuse verifies existing audio without downloading or copying it',
    () async {
      final root = await Directory.systemTemp.createTemp('ocf-focus-saved-');
      addTearDown(() => root.delete(recursive: true));
      final bytes = [0x66, 0x4c, 0x61, 0x43, 1, 2, 3];
      final bed = OfficialFocusBed.decode(
        _catalog([
          {
            ..._row(10),
            'sha256': sha256.convert(bytes).toString(),
            'bytes': bytes.length,
          },
        ]),
      ).single;
      final library = ManagedLibrary(root);
      final media = await Directory('${root.path}/media').create();
      final installed = LocalAudio(
        bed.sha,
        'flac',
        bed.title,
        MediaRole.signalBed,
        1200,
      );
      final audio = await File('${media.path}/${bed.key}').writeAsBytes(bytes);
      await File('${audio.path}.json')
          .writeAsString(jsonEncode(installed.toJson()));

      // Each new library instance represents a fresh app launch. No transfer
      // progress or staging must occur when the exact bytes are cached.
      final alreadySaved = await findInstalledOfficialFocusBed(library, bed);
      expect(alreadySaved?.key, bed.key);
      final restarted = ManagedLibrary(root);
      final transfer = OfficialTransfer();
      addTearDown(transfer.close);
      var progress = 0;
      final selected = await installOfficialFocusBed(
        restarted,
        bed,
        transfer,
        (_, _) => progress++,
      );
      expect(selected.key, bed.key);
      expect(restarted.pathOf(selected), audio.path);
      expect(progress, 0);
      expect(await Directory('${root.path}/intake').exists(), isFalse);

      await audio.writeAsBytes([...bytes.take(bytes.length - 1), 4]);
      await expectLater(
        findInstalledOfficialFocusBed(restarted, bed),
        throwsFormatException,
      );
      expect(await audio.readAsBytes(), [...bytes.take(bytes.length - 1), 4]);
    },
  );

  testWidgets(
    'reuse the same file after reopening the picker with no transfer',
    (tester) async {
      final root = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('ocf-focus-picker-offline-'),
      ))!;
      addTearDown(() => root.delete(recursive: true));
      final library = ManagedLibrary(root);
      final bytes = [102, 76, 97, 67, 1, 2, 3, 4];
      final hash = sha256.convert(bytes).toString();
      final bed = OfficialFocusBed.decode(
        _catalog([
          {..._row(10), 'bytes': bytes.length, 'sha256': hash},
        ]),
      ).single;
      final metadata = LocalAudio(
        hash,
        'flac',
        bed.title,
        MediaRole.signalBed,
        1200,
      );
      final file = File(library.pathOf(metadata));
      await tester.runAsync(() async {
        await file.parent.create();
        await file.writeAsBytes(bytes);
        await File('${file.path}.json')
            .writeAsString(jsonEncode(metadata.toJson()));
      });
      final selected = <String>[];
      var transfers = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OfficialFocusBedButton(
              library: library,
              load: () async => [bed],
              save: (_, _, _) async {
                transfers++;
                throw StateError('Transfer path called offline');
              },
              onSelected: (_, item) => selected.add(library.pathOf(item)),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // Advance real disk I/O separately from Flutter's fake test clock.
      Future<void> driveUntil(bool Function() ready) async {
        final watch = Stopwatch()..start();
        while (!ready() && watch.elapsed < const Duration(seconds: 5)) {
          await tester.pump(const Duration(milliseconds: 30));
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }

      final savedLabel = find.text('20 min · Saved in Library · works offline');
      for (var i = 0; i < 2; i++) {
        await tester.runAsync(() async {
          await tester.tap(find.text('Choose an official Focus bed'));
          await driveUntil(() => savedLabel.evaluate().isNotEmpty);
        });
        expect(savedLabel, findsOneWidget);
        await tester.pumpAndSettle();
        await tester.runAsync(() async {
          await tester.tap(find.text('Focus 10 · Farfield'));
          await driveUntil(() => selected.length > i);
        });
        await tester.pumpAndSettle();
        expect(selected, List.filled(i + 1, file.path));
      }
      expect(transfers, 0);
    },
  );

  testWidgets('picker distinguishes saved Focus beds from fresh downloads', (
    tester,
  ) async {
    final beds = OfficialFocusBed.decode(
      _catalog([
        _row(10),
        {..._row(21), 'sha256': 'b' * 64},
      ]),
    );
    final saved = LocalAudio(
      beds.first.sha,
      'flac',
      'Renamed locally',
      MediaRole.signalBed,
      1200,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OfficialFocusBedButton(
            library: _EmptyLibrary([saved]),
            load: () async => beds,
            onSelected: (_, _) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose an official Focus bed'));
    await tester.pumpAndSettle();
    expect(
      find.text('20 min · Saved in Library · works offline'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
    expect(find.text('20 min · 2.0 MB'), findsOneWidget);
  });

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
              library: _EmptyLibrary(),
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
              library: _EmptyLibrary(),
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
