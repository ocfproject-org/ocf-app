// SPDX-License-Identifier: Apache-2.0
// Linux-only process-interruption check. Run: dart run tool/check_backup_restart.dart
import 'dart:io';

import 'package:ocf_preview/desktop_data_root.dart';
import 'package:ocf_preview/native_backup_files.dart';
import 'package:ocf_preview/native_backup_plan.dart';
import 'package:ocf_preview/native_backup_record_patch.dart';
import 'package:ocf_preview/native_backup_snapshot.dart';

File file(Directory root, String name) => File('${root.path}/$name');

void check(bool value, String message) {
  if (!value) throw StateError(message);
}

Never interrupt() {
  check(Process.killPid(pid, ProcessSignal.sigkill), 'Could not signal child');
  // Nothing may execute past this boundary.
  sleep(const Duration(seconds: 1));
  throw StateError('Child was not killed');
}

const _takes = NativeBackupRecord.acceptedTakes;
const _web = NativeBackupRecord.websiteLibrary;
const _before = 'original takes';
const _after = 'merged takes';
const _library = 'restored library';

Future<void> child(Directory root, bool beforeCommit, bool mixed) async {
  final from = Directory('${root.path}/source');
  final target = Directory('${root.path}/target');
  final stages = Directory('${root.path}/stages');
  final snapshot = await NativeBackupSnapshot.capture(
    source: from,
    workParent: stages,
  );
  final plan = await NativeBackupPlan.prepare(
    inventory: snapshot.inventory,
    target: target,
  );
  final published = [
    'appearance-v1.txt',
    'saved-mix.json',
  ].map((name) => file(target, name)).toList();
  final count = await NativeBackupFiles.installReviewed(
    stage: snapshot.stage,
    target: target,
    plan: plan,
    recordPatches: mixed
        ? [
            NativeBackupRecordPatch(
              record: _takes,
              beforeBytes: _before.codeUnits,
              afterBytes: _after.codeUnits,
            ),
            NativeBackupRecordPatch(
              record: _web,
              beforeBytes: null,
              afterBytes: _library.codeUnits,
            ),
          ]
        : [],
    verifyInstalledRecords: mixed
        ? (dir) async {
            check(
              published.every((file) => file.existsSync()),
              'Additions not installed before record verification',
            );
          }
        : null,
    cancelled: () {
      if (beforeCommit) {
        if (mixed) {
          if (file(target, _takes.fileName).readAsStringSync() == _after &&
              !file(target, _web.fileName).existsSync())
            interrupt();
        } else if (published.where((entry) => entry.existsSync()).length == 1) {
          interrupt();
        }
      }
      return false;
    },
  );
  check(!beforeCommit && count == 2, 'Missed interrupted-publish boundary');
  interrupt();
}

Future<void> scenario(bool beforeCommit, {bool mixed = false}) async {
  final root = await Directory.systemTemp.createTemp('ocf-backup-kill-');
  try {
    final source = await Directory('${root.path}/source').create();
    final target = await Directory('${root.path}/target').create();
    await Directory('${root.path}/stages').create();
    final writes = {'appearance-v1.txt': 'dark\n', 'saved-mix.json': 'mix'};
    for (final entry in writes.entries) {
      await file(source, entry.key).writeAsString(entry.value);
    }
    final local = await file(target, 'unrelated').writeAsString('keep');
    if (mixed) {
      await file(source, _takes.fileName).writeAsString(_after);
      await file(source, _web.fileName).writeAsString(_library);
      await file(target, _takes.fileName).writeAsString(_before);
    }
    final process = await Process.run(Platform.resolvedExecutable, [
      '--packages=.dart_tool/package_config.json',
      Platform.script.toFilePath(),
      root.path,
      beforeCommit ? 'before' : 'after',
      mixed ? 'mixed' : 'additive',
    ]);
    check(
      process.exitCode == -9,
      'Child exit ${process.exitCode}: ${process.stderr}',
    );
    final arrived = writes.keys.where(
      (name) => file(target, name).existsSync(),
    );
    check(
      arrived.length == (beforeCommit && !mixed ? 1 : 2),
      'Incorrect interruption boundary',
    );
    if (mixed) {
      check(
        await file(target, _takes.fileName).readAsString() == _after,
        'First record did not publish',
      );
      check(
        await file(target, _web.fileName).exists() != beforeCommit,
        'Wrong second record boundary',
      );
    }
    final control = Directory('${root.path}/control');
    for (var launch = 1; launch <= 2; launch++) {
      final startup = DesktopDataRoot(target, control, (path) async {
        await path.create(recursive: true);
      });
      final opened = await startup.open();
      for (final entry in writes.entries) {
        final asset = file(opened, entry.key);
        if (beforeCommit) {
          check(
            !await asset.exists(),
            'Uncommitted addition survived launch $launch',
          );
        } else {
          check(
            await asset.readAsString() == entry.value,
            'Committed data lost on launch $launch',
          );
        }
      }
      check(await local.readAsString() == 'keep', 'Existing data changed');
      if (mixed) {
        check(
          await file(opened, _takes.fileName).readAsString() ==
              (beforeCommit ? _before : _after),
          'Existing take index differs after launch $launch',
        );
        final web = file(opened, _web.fileName);
        check(
          beforeCommit
              ? !await web.exists()
              : await web.readAsString() == _library,
          'Website library differs after launch $launch',
        );
      }
      check(
        !await opened.list().any((e) => e.path.contains('.ocf-backup-apply-')),
        'Active journal remained after launch $launch',
      );
    }
  } finally {
    await root.delete(recursive: true);
  }
}

Future<void> main(List<String> args) async {
  check(Platform.isLinux, 'Run this interruption check on Linux');
  if (args.isNotEmpty) {
    final prefix =
        '${Directory.systemTemp.resolveSymbolicLinksSync()}/ocf-backup-kill-';
    check(
      args.length == 3 &&
          {'mixed', 'additive'}.contains(args[2]) &&
          {'before', 'after'}.contains(args[1]) &&
          args[0].startsWith(prefix) &&
          !args[0].substring(prefix.length).contains('/'),
      'Worker requires a disposable fixture folder',
    );
    await child(Directory(args[0]), args[1] == 'before', args[2] == 'mixed');
    return;
  }
  await scenario(true);
  await scenario(false);
  await scenario(true, mixed: true);
  await scenario(false, mixed: true);
  stdout.writeln(
    'SIGKILL before and after commit: additive and mixed startup checks passed twice.',
  );
}
