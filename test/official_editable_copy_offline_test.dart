// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/official.dart';
import 'package:ocf_preview/official_focus_beds.dart';
import 'package:ocf_preview/official_page.dart';
import 'package:ocf_preview/official_template_index.dart';
import 'package:ocf_preview/personal_function_page.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';

class _RealHttp extends HttpOverrides {}

Future<void> _until(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 200 && finder.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 25));
    }
  });
  expect(finder, findsOneWidget);
}

// A short non-speech fixture. No recorded user or official narrator audio.
Uint8List _testWav() {
  const frames = 22050;
  final b = ByteData(44 + frames * 2);
  void ascii(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      b.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  void u16(int at, int v) => b.setUint16(at, v, Endian.little);
  void u32(int at, int v) => b.setUint32(at, v, Endian.little);
  ascii(0, 'RIFF');
  u32(4, b.lengthInBytes - 8);
  ascii(8, 'WAVEfmt ');
  u32(16, 16);
  u16(20, 1);
  u16(22, 1);
  u32(24, 44100);
  u32(28, 88200);
  u16(32, 2);
  u16(34, 16);
  ascii(36, 'data');
  u32(40, frames * 2);
  for (var i = 0; i < frames; i++) {
    b.setInt16(44 + i * 2, (sin(i * 0.05) * 500).round(), Endian.little);
  }
  return b.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final enabled = Platform.environment['OCF_TEST_LIVE_EDITABLE_COPY'] == '1';
  testWidgets(
    'official Access to Energy builds an editable copy from saved beds offline',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(700, 1000);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final root = Directory.systemTemp.createTempSync('ocf-edit-copy-proof-');
      addTearDown(() => root.deleteSync(recursive: true));
      final library = ManagedLibrary(root);
      late OfficialAudio recording;
      late OfficialTemplateSelection exact;
      late File source;
      late List<OfficialFocusBed> beds;
      await tester.runAsync(() async {
        recording =
            OfficialAudio.browse(
              await File('assets/catalog/catalog.json').readAsBytes(),
            ).singleWhere(
              (a) =>
                  a.functionId == 'OCF-FND-001' &&
                  a.edition == '0.3.0' &&
                  a.locale == 'en-US',
            );
        exact = OfficialTemplateIndex.decode(
          await File('assets/personal/official-0.3.0.json').readAsString(),
        ).select(recording);
        beds = OfficialFocusBed.decode(
          await File('assets/focus/official-beds.json').readAsString(),
        ).where((bed) => bed.level == 10 || bed.level == 11).toList();
        await HttpOverrides.runWithHttpOverrides(() async {
          final transfer = OfficialTransfer();
          try {
            const format = OfficialRecordingFormat.flac;
            source = await transfer.pin(root, recording, format: format);
            final group = OfflineEditionFocusBeds(library, beds);
            for (final bed in await group.missing()) {
              await group.install(bed, transfer, (_, _) {});
            }
            expect(await group.missing(), isEmpty);
          } finally {
            transfer.close();
          }
        }, _RealHttp());
        final fixture = await File('${root.path}/synthetic.wav')
            .writeAsBytes(_testWav());
        final narrator = await library.importFile(
          fixture,
          'Synthetic accepted take.wav',
          MediaRole.narration,
        );
        final index = PersonalTakeIndex(root);
        final plan = exact.catalog.functions.singleWhere(
          (plan) => plan.id == recording.functionId,
        );
        for (final key in plan.promptKeys) {
          await index.accept(exact.catalog.prompts[key]!.identity(), narrator);
        }
      });

      final reopened = ManagedLibrary(root);
      final engine = NativeEngine();
      addTearDown(engine.dispose);
      final nav = GlobalKey<NavigatorState>();
      var copies = 0;
      SessionTimeline? editable;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          home: OfficialPage(
            library: reopened,
            engine: engine,
            onStarted: (_, _, {temporary, metadataToken}) {},
            createTransfer: () =>
                fail('The editable workflow must not transfer audio.'),
            onCustomize: (selected) async {
              expect(selected.origin.functionId, exact.origin.functionId);
              expect(selected.origin.assetId, exact.origin.assetId);
              copies++;
              editable = await nav.currentState!.push<SessionTimeline>(
                MaterialPageRoute(
                  builder: (_) => PersonalFunctionPage(
                    library: reopened,
                    engine: engine,
                    template: selected,
                  ),
                ),
              );
            },
          ),
        ),
      );
      final searches = find.byType(TextFormField);
      await tester.runAsync(() async {
        for (var i = 0; i < 200 && searches.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 25));
        }
      });
      expect(searches, findsWidgets);
      final search = searches.first;
      await tester.enterText(search, 'OCF-FND-001');
      FocusManager.instance.primaryFocus?.unfocus();
      final row = find.widgetWithText(ListTile, 'Access to Energy');
      await _until(tester, row);
      await tester.ensureVisible(row);
      await tester.tap(row);
      final start = find.text('Build an editable copy');
      await _until(tester, start);
      await tester.ensureVisible(start);
      await tester.tap(start);
      for (final bed in beds) {
        final choose = find.text('Choose the official Focus ${bed.level} bed');
        await _until(tester, choose);
        await tester.ensureVisible(choose);
        await tester.pumpAndSettle();
        await tester.tap(choose);
        final saved = find.widgetWithText(ListTile, bed.title);
        final savedNotice = find.text(
          '20 min · Saved in Library · works offline',
        );
        await _until(tester, saved);
        expect(savedNotice, findsOneWidget);
        expect(find.bySemanticsLabel('Download bed'), findsNothing);
        await tester.runAsync(() async {
          await tester.tap(saved);
          for (var i = 0; i < 1200 && saved.evaluate().isNotEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await tester.pump(const Duration(milliseconds: 25));
          }
        });
        expect(saved, findsNothing);
      }
      final review = find.widgetWithText(FilledButton, 'Review in timeline');
      await _until(tester, review);
      expect(tester.widget<FilledButton>(review).onPressed, isNotNull);
      await tester.ensureVisible(review);
      await tester.tap(review);
      await tester.pumpAndSettle();
      expect(copies, 1);
      expect(editable?.title, 'My Access to Energy');
      expect(editable?.sources, containsAll(beds.map((bed) => bed.key)));

      await tester.runAsync(() async {
        final timeline = editable!;
        final whole = await buildNativeTimelinePlan(
          timeline,
          reopened,
          await reopened.list(),
        );
        expect(whole.blocks, isNotEmpty);
        final output = File('${root.path}/rendered.flac');
        final rendered = await NativeFlacExport().render(
          blocks: whole.blocks.take(1).toList(),
          sweeps: const [],
          waking: null,
          wakingWindows: const [],
          stop: 0,
          fade: 0,
          path: output.path,
          title: timeline.title,
          cover: base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jQ1sAAAAASUVORK5CYII=',
          ),
          onProgress: (_, _) {},
        );
        expect(rendered, isTrue);
        expect(
          NativeEngine.fileDuration(output.path, inspect: true),
          greaterThan(0),
        );
        expect(
          await OfficialTransfer.verifyEditionFile(
            source,
            recording,
            format: OfficialRecordingFormat.flac,
          ),
          isTrue,
        );
      });
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(minutes: 8)),
    skip: !enabled,
  );
}
