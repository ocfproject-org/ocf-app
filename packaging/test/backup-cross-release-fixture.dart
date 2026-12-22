// SPDX-License-Identifier: Apache-2.0
// Hosted acceptance fixture. Copied into each exact checkout's test directory.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ocf_preview/affirmation_track.dart';
import 'package:ocf_preview/engine.dart';
import 'package:ocf_preview/media.dart';
import 'package:ocf_preview/morning_sessions.dart';
import 'package:ocf_preview/native_backup_export.dart';
import 'package:ocf_preview/native_backup_page.dart';
import 'package:ocf_preview/personal_takes.dart';
import 'package:ocf_preview/timeline.dart';
import 'package:ocf_preview/timeline_native_plan.dart';
import 'package:ocf_preview/web_backup.dart';
import 'package:ocf_preview/web_backup_store.dart';

Uint8List voiceBytes(int sample) {
  const size = 16000;
  final bytes = Uint8List(44 + size);
  final header = ByteData.sublistView(bytes);
  void four(int position, String name) =>
      bytes.setRange(position, position + 4, ascii.encode(name));
  void i32(int position, int number) =>
      header.setUint32(position, number, Endian.little);
  void i16(int position, int number) =>
      header.setUint16(position, number, Endian.little);
  four(0, 'RIFF');
  i32(4, 36 + size);
  four(8, 'WAVE');
  four(12, 'fmt ');
  i32(16, 16);
  i16(20, 1);
  i16(22, 1);
  i32(24, 8000);
  i32(28, 16000);
  i16(32, 2);
  i16(34, 16);
  four(36, 'data');
  i32(40, size);
  i16(44, sample);
  return bytes;
}

Future<LocalAudio> seedVoice(
  Directory root,
  int sample,
  MediaRole role,
) async {
  final bytes = voiceBytes(sample);
  final item = LocalAudio(
    sha256.convert(bytes).toString(),
    'wav',
    'Synthetic fixture only',
    role,
    1,
  );
  final folder = await Directory('${root.path}/media').create(recursive: true);
  final file = await File('${folder.path}/${item.key}').writeAsBytes(bytes);
  await File('${file.path}.json').writeAsString(jsonEncode(item.toJson()));
  return item;
}

Future<Map<String, String>> snapshot(Directory root) async {
  final result = <String, String>{};
  await for (final entry in root.list(recursive: true, followLinks: false)) {
    if (entry is! File) continue;
    final relative = entry.path.substring(root.path.length + 1);
    result[relative] = (await sha256.bind(entry.openRead()).first).toString();
  }
  return result;
}

Future<void> press(WidgetTester tester, String label) async {
  final finder = find.text(label);
  await tester.scrollUntilVisible(
    finder,
    120,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await tester.tap(finder);
  for (var i = 0; i < 600; i++) {
    await tester.pump(const Duration(milliseconds: 15));
    if (tester.widget<PopScope>(find.byType(PopScope).first).canPop) {
      await tester.pumpAndSettle();
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
  }
  fail('Backup operation did not finish');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final mode = Platform.environment['OCF_BACKUP_FIXTURE_MODE']!;
  final shared = Directory(Platform.environment['OCF_BACKUP_FIXTURE_ROOT']!);

  if (mode == 'old-produce' || mode == 'new-produce') {
    final variants = mode == 'old-produce'
        ? ['legacy']
        : ['nested', 'standalone'];
    for (final variant in variants) {
      test('produce a full backup from the exact checkout: $variant', () async {
        final scratch =
            await Directory.systemTemp.createTemp('ocf-backup-produce-');
        addTearDown(() => scratch.delete(recursive: true));
        final source = await Directory('${scratch.path}/source').create();
        final work = await Directory('${scratch.path}/work').create();
        final clip = await seedVoice(source, 701, MediaRole.affirmation);
        final shelf = MorningSessionStore(ManagedLibrary(source));
        final saved = await shelf.saveTimeline(
          buildAffirmationTrack(title: 'Morning voice', voice: clip),
        );
        await shelf.pin(saved.id);
        final web = WebBackupStore(source);
        final id = await web.saveCustomAffirmation(
          text: 'Synthetic affirmation script',
          category: 'letting-go',
        );
        await web.saveRoutine([], [], affirmationDraft: [id]);
        await File('${source.path}/appearance-v1.txt').writeAsString('light\n');

        final voice = SessionSegment(
          title: 'Voice',
          voices: [SegmentVoice(clip.key, 0, .85)],
          fixedFrames: 2 * timelineRate,
        );
        final blocks = [
          if (variant != 'legacy')
            SessionSegment(
              title: 'Timed quiet preparation',
              voices: [],
              fixedFrames: 2 * timelineRate,
            ),
          voice,
        ];
        final timeline = SessionTimeline(title: 'Restore proof', blocks: blocks);
        await TimelineStore(source).write(
          timeline,
          variant == 'standalone' ? [blocks.first] : [],
        );
        final raw = jsonDecode(
          await File('${source.path}/session-timeline.json').readAsString(),
        ) as Map;
        expect(raw['schemaVersion'], variant == 'standalone' ? 8 : 1);
        expect(
          (raw['timeline'] as Map)['schemaVersion'],
          variant == 'legacy' ? 1 : 9,
        );
        expect((raw['timeline'] as Map).containsKey('background'), isFalse);
        expect((raw['timeline'] as Map).containsKey('transitionCue'), isFalse);
        final backup = await prepareNativeBackup(source: source, workParent: work);
        try {
          final output = await backup.file.copy(
            '${shared.path}/$variant.ocfbackup',
          );
          final digest = (await sha256.bind(output.openRead()).first).toString();
          await File('${shared.path}/$variant.json').writeAsString(jsonEncode({
            'sha256': digest,
            'pin': saved.id,
            'voice': clip.key,
            'voiceSha': clip.sha256,
            'affirmation': id,
            'timeline': raw,
          }));
          print('Produced $variant: $digest (${await output.length()} B)');
        } finally {
          await backup.dispose();
        }
      });
    }
    return;
  }

  if (mode != 'old-read' && mode != 'new-read') {
    throw StateError('Unknown fixture mode $mode');
  }
  for (final variant in ['legacy', 'nested', 'standalone']) {
    final rejected = mode == 'old-read' && variant != 'legacy';
    testWidgets('$mode reviews exact full archive: $variant', (tester) async {
      final target = Directory.systemTemp.createTempSync('ocf-backup-receiver-');
      addTearDown(() => target.deleteSync(recursive: true));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(540, 850));
      final archive = File('${shared.path}/$variant.ocfbackup');
      final receipt = jsonDecode(
        File('${shared.path}/$variant.json').readAsStringSync(),
      ) as Map;
      final beforeArchive = sha256.convert(archive.readAsBytesSync()).toString();
      expect(beforeArchive, receipt['sha256']);

      await tester.runAsync(() async {
        await File('${target.path}/appearance-v1.txt').writeAsString('dark\n');
        final local = await seedVoice(target, 812, MediaRole.narration);
        await PersonalTakeIndex(target).accept(
          personalPrompt(
            resource: 'hplus.shared.synthetic-receiver-take',
            locale: 'en-US',
            sourceRevision: 'a' * 64,
            wording: 'Keep this local recording',
          ),
          local,
        );
      });
      final before = (await tester.runAsync(() => snapshot(target)))!;
      var applied = 0;
      await tester.pumpWidget(MaterialApp(
        home: NativeBackupPage(
          root: target,
          pick: () async => (
            file: archive,
            name: '$variant.ocfbackup',
            disposable: false,
          ),
          onRestored: () async { applied++; },
        ),
      ));
      await press(tester, 'Open an app backup');
      if (rejected) {
        final message = variant == 'standalone'
            ? 'The timeline library version is not supported.'
            : 'This timeline format is not supported.';
        final error = find.text(message);
        await tester.scrollUntilVisible(error, 100);
        expect(error, findsOneWidget);
        expect(find.text('Restore reviewed data'), findsNothing);
        expect(applied, 0);
        expect(await tester.runAsync(() => snapshot(target)), before);
        print('$mode refused $variant before Apply: $message');
      } else {
        expect(applied, 0);
        for (final row in before.entries) {
          final current = File('${target.path}/${row.key}');
          expect(sha256.convert(current.readAsBytesSync()).toString(), row.value);
        }
        expect(File('${target.path}/session-timeline.json').existsSync(), isFalse);
        expect(File('${target.path}/media/${receipt['voice']}').existsSync(), isFalse);
        await press(tester, 'Restore reviewed data');
        expect(applied, 1);
        expect(find.textContaining('Restore finished'), findsOneWidget);
        await tester.runAsync(() async {
          final library = ManagedLibrary(target);
          final shelf = MorningSessionStore(library);
          final pin = (await shelf.pinned()).single;
          expect(pin.id, receipt['pin']);
          expect(pin.playable, isTrue);
          expect(pin.recipe!.timeline!.sources, {receipt['voice']});
          final file = File('${target.path}/media/${receipt['voice']}');
          expect((await sha256.bind(file.openRead()).first).toString(), receipt['voiceSha']);
          expect(await file.readAsBytes(), voiceBytes(701));
          expect(
            nativeMorningAffirmations(await WebBackupStore(target).load()),
            [receipt['affirmation']],
          );
          final store = TimelineStore(target);
          final restored = await store.read();
          final original = receipt['timeline'] as Map;
          expect(restored.timeline.toJson(), original['timeline']);
          expect(restored.presets.map((b) => b.toJson()).toList(), original['presets']);
          final edit = SessionTimeline(
            title: 'Edited after restore',
            blocks: [
              restored.timeline.blocks.first.rename('Renamed after restore'),
              ...restored.timeline.blocks.skip(1),
            ],
          );
          await store.updateWorking(restored, (_) async => edit);
          final reopened = await store.read();
          expect(reopened.timeline.toJson(), edit.toJson());
          expect(reopened.presets.map((b) => b.toJson()).toList(), original['presets']);

          // Real exact-source FFI and paced synthetic device; no sound card
          // or physical listening is claimed. Both restored recipe paths use
          // the same native playback-plan builder as interactive playback.
          final engine = NativeEngine(independent: true);
          try {
            for (final timeline in [reopened.timeline, pin.recipe!.timeline!]) {
              final plan = await buildNativeTimelinePlan(
                timeline,
                library,
                await library.list(),
              );
              engine.playTimeline(plan.blocks, 0, 0);
              for (var i = 0; i < 100 && engine.timelineElapsed <= 0; i++) {
                await Future<void>.delayed(const Duration(milliseconds: 10));
              }
              expect(engine.state, PlaybackState.playing);
              expect(engine.timelineElapsed, greaterThan(0));
              engine.stop();
            }
          } finally {
            engine.dispose();
          }
        });
        for (final row in before.entries) {
          final current = File('${target.path}/${row.key}');
          expect(sha256.convert(current.readAsBytesSync()).toString(), row.value);
        }
        print('$mode restored $variant: pin, byte-identical WAV, edited timeline, playback');
      }
      expect(sha256.convert(archive.readAsBytesSync()).toString(), beforeArchive);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
}
