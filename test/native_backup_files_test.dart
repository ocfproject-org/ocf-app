// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/native_backup_archive.dart';
import 'package:ocf_preview/native_backup_files.dart';
import 'package:ocf_preview/native_backup_plan.dart';
import 'package:ocf_preview/native_backup_record_patch.dart';
import 'package:ocf_preview/native_backup_snapshot.dart';

void main() {
  late Directory scratch, source, target, work;
  setUp(() async {
    scratch = await Directory.systemTemp.createTemp('ocf-backup-files-');
    source = await Directory('${scratch.path}/from').create();
    target = await Directory('${scratch.path}/to').create();
    work = await Directory('${scratch.path}/stages').create();
  });
  tearDown(() => scratch.delete(recursive: true));

  Future<File> put(Directory root, String path, String data) async {
    final file = File('${root.path}/$path');
    await file.parent.create(recursive: true);
    return file.writeAsString(data);
  }

  test('adds absent groups, preserves existing files, and repeats without duplication', () async {
    final pack = 'session-packs/${'a' * 64}/session.json';
    await put(source, pack, 'synthetic pack');
    await put(source, 'appearance-v1.txt', 'light\n');
    await put(source, 'saved-mix.json', 'synthetic mix');
    final local = await put(target, 'appearance-v1.txt', 'dark\n');
    final snapshot = await NativeBackupSnapshot.capture(
      source: source,
      workParent: work,
    );
    Future<int> apply() async => NativeBackupFiles.installReviewed(
      stage: snapshot.stage,
      target: target,
      plan: await NativeBackupPlan.prepare(
        inventory: snapshot.inventory,
        target: target,
      ),
    );
    expect(await apply(), 2);
    expect(await File('${target.path}/$pack').readAsString(), 'synthetic pack');
    expect(
      await File('${target.path}/saved-mix.json').readAsString(),
      'synthetic mix',
    );
    expect(await local.readAsString(), 'dark\n');
    expect(await apply(), 0);
    expect(await target.list().length, 3);
  });

  test(
    'cancel after a file is published removes only this operation additions',
    () async {
      await put(source, 'appearance-v1.txt', 'light\n');
      await put(source, 'saved-mix.json', 'new');
      final original = await put(target, 'other', 'keep');
      final snapshot = await NativeBackupSnapshot.capture(
        source: source,
        workParent: work,
      );
      final plan = await NativeBackupPlan.prepare(
        inventory: snapshot.inventory,
        target: target,
      );
      await expectLater(
        NativeBackupFiles.installReviewed(
          stage: snapshot.stage,
          target: target,
          plan: plan,
          cancelled: () =>
              File('${target.path}/appearance-v1.txt').existsSync(),
        ),
        throwsA(isA<NativeBackupCancelled>()),
      );
      expect(await original.readAsString(), 'keep');
      expect(await target.list().length, 1);
      expect(
        await File('${source.path}/appearance-v1.txt').readAsString(),
        'light\n',
      );
    },
  );

  test(
    'rolls back the complete imported pack after a later cancellation',
    () async {
      final folder = 'session-packs/${'a' * 64}';
      final recipe = '$folder/session.json';
      await put(source, recipe, 'synthetic pack');
      await put(source, '$folder/artwork/cover.png', 'synthetic cover');
      await put(source, 'smart-play-settings/asset-${'b' * 64}.json', '{}');
      final snapshot = await NativeBackupSnapshot.capture(
        source: source,
        workParent: work,
      );
      final plan = await NativeBackupPlan.prepare(
        inventory: snapshot.inventory,
        target: target,
      );
      await expectLater(
        NativeBackupFiles.installReviewed(
          stage: snapshot.stage,
          target: target,
          plan: plan,
          cancelled: () => File('${target.path}/$recipe').existsSync(),
        ),
        throwsA(isA<NativeBackupCancelled>()),
      );
      expect(await target.list().length, 0);
    },
  );

  test(
    'stale target or same-size changed source does not publish any addition',
    () async {
      await put(source, 'appearance-v1.txt', 'dark\n');
      final snapshot = await NativeBackupSnapshot.capture(
        source: source,
        workParent: work,
      );
      final plan = await NativeBackupPlan.prepare(
        inventory: snapshot.inventory,
        target: target,
      );
      await put(snapshot.stage, 'appearance-v1.txt', 'none\n');
      Future<int> install() => NativeBackupFiles.installReviewed(
        stage: snapshot.stage,
        target: target,
        plan: plan,
      );
      await expectLater(install(), throwsFormatException);
      expect(await target.list().length, 0);
      await put(snapshot.stage, 'appearance-v1.txt', 'dark\n');
      final local = await put(target, 'appearance-v1.txt', 'light\n');
      await expectLater(install(), throwsFormatException);
      expect(await local.readAsString(), 'light\n');
      expect(await target.list().length, 1);
    },
  );
  test('checks installed dependencies before publishing records', () async {
    const rec = NativeBackupRecord.acceptedTakes;
    await put(source, rec.fileName, 'proposed');
    await put(source, 'saved-mix.json', 'new mix');
    final local = await put(target, rec.fileName, 'original');
    final snapshot = await NativeBackupSnapshot.capture(
      source: source,
      workParent: work,
    );
    final plan = await NativeBackupPlan.prepare(
      inventory: snapshot.inventory,
      target: target,
    );
    Future<int> apply(Future<void> Function(Directory)? verify) =>
        NativeBackupFiles.installReviewed(
          stage: snapshot.stage,
          target: target,
          plan: plan,
          recordPatches: [
            NativeBackupRecordPatch(
              record: rec,
              beforeBytes: 'original'.codeUnits,
              afterBytes: 'merged'.codeUnits,
            ),
          ],
          verifyInstalledRecords: verify,
        );
    await expectLater(apply(null), throwsFormatException);
    await expectLater(
      apply((dir) async {
        expect(
          await File('${dir.path}/saved-mix.json').readAsString(),
          'new mix',
        );
        expect(await local.readAsString(), 'original');
        throw const FormatException('Installed dependency is missing.');
      }),
      throwsFormatException,
    );
    expect(await local.readAsString(), 'original');
    expect(await target.list().length, 1);
    expect(await apply((_) async {}), 1);
    expect(await local.readAsString(), 'merged');
  });

  test(
    'record-only restore can update a reviewed store without file additions',
    () async {
      const rec = NativeBackupRecord.websiteLibrary;
      await put(source, rec.fileName, 'proposed');
      final snapshot = await NativeBackupSnapshot.capture(
        source: source,
        workParent: work,
      );
      final plan = await NativeBackupPlan.prepare(
        inventory: snapshot.inventory,
        target: target,
      );
      final result = await NativeBackupFiles.installReviewed(
        stage: snapshot.stage,
        target: target,
        plan: plan,
        recordPatches: [
          NativeBackupRecordPatch(
            record: rec,
            beforeBytes: null,
            afterBytes: 'merged'.codeUnits,
          ),
        ],
        verifyInstalledRecords: (_) async {},
      );
      expect(result, 0);
      expect(
        await File('${target.path}/${rec.fileName}').readAsString(),
        'merged',
      );
      expect(await target.list().length, 1);
    },
  );
}
