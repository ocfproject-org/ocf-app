// SPDX-License-Identifier: Apache-2.0
// Run ONLY in a disposable hosted standard-user systemd session. This uses
// actual systemctl and the byte-verified installed notification helper. The
// notification service on this account is a synthetic local D-Bus witness.
import 'dart:io';

import '../../lib/linux_reminder_scheduler.dart';

void require(bool value, String detail) {
  if (!value) throw StateError(detail);
}

Future<void> main(List<String> args) async {
  require(args.length == 2, 'probe arguments');
  final home = Directory(args[0]);
  final mode = args[1];
  require(Platform.environment['HOME'] == home.path, 'synthetic home');
  require(
    home.path.contains('ocf-linux-reminder-user.') &&
        Platform.environment['OCF_SYNTHETIC_REMINDER_USER'] == '1',
    'host guard',
  );
  final root = Directory('${home.path}/appdata')..createSync();
  final units = Directory('${home.path}/.config/systemd/user')
    ..createSync(recursive: true);
  final foreign = File('${units.path}/unrelated-user-fixture.timer');
  final scheduler = LinuxReminderScheduler.forSession(
    root,
    // This is a probe process, not the Flutter executable. The outer hosted
    // gate verifies the DEB identity and exact installed application/helper.
    installed:
        File(linuxReminderHelper).existsSync() &&
        File('/usr/lib/ocf-preview/ocf_preview').existsSync(),
  );
  final receipt = File('${root.path}/linux-reminder-timers-v1.json');
  if (mode == 'reject-session') {
    require(!receipt.existsSync(), 'no initial ownership receipt');
    final status = await scheduler.status();
    require(
      status.supported && !status.enabled && status.scheduled == 0,
      'real manager reachable but nonstandard session unavailable',
    );
    require(!await scheduler.requestNotifications(), 'no false readiness');
    final now = DateTime.now();
    final later = (now.hour * 60 + now.minute + 120) % 1440;
    var rejected = false;
    try {
      await scheduler.replace(
        [
          {
            'id': 'ocf.practice.wall.morning.$later',
            'action': 'morning',
            'minute': later,
            'tone': 'device',
          },
        ],
        'fr',
        now,
      );
    } on FormatException {
      rejected = true;
    }
    require(
      rejected && !receipt.existsSync() && units.listSync().isEmpty,
      'nonstandard or missing session must not enroll any timer',
    );
    print('OCF_LINUX_REAL_USER_SESSION_REJECT_PASS');
  } else if (mode == 'schedule') {
    require(!receipt.existsSync(), 'no initial ownership receipt');
    require((await scheduler.status()).supported, 'real user manager status');
    require(
      await scheduler.requestNotifications(),
      'synthetic daemon availability',
    );
    require(
      !receipt.existsSync() && units.listSync().isEmpty,
      'opening status/consent does not enroll timers',
    );
    foreign.writeAsStringSync('# unrelated synthetic fixture\n');
    final now = DateTime.now();
    final morning = (now.hour * 60 + now.minute + 120) % 1440;
    final bedtime = (morning + 60) % 1440;
    final epoch = (now.millisecondsSinceEpoch ~/ 1000 + 30) * 1000;
    final rows = <Map<String, Object?>>[
      {
        'id': 'ocf.practice.wall.morning.$morning',
        'action': 'morning',
        'minute': morning,
        'tone': 'device',
      },
      {
        'id': 'ocf.practice.wall.bedtime.$bedtime',
        'action': 'bedtime',
        'minute': bedtime,
        'tone': 'soft-chime',
      },
      {
        'id': 'ocf.practice.once.reality.$epoch',
        'action': 'reality',
        'epochMs': epoch,
        'tone': 'soft-bell',
      },
    ];
    // Actual prior exact owned format from earlier drafts. Explicit Save
    // must recognize and migrate it; arbitrary edited units are forbidden.
    require(
      await scheduler.replace([rows.first], 'fr', now) == 1,
      'legacy fixture schedule',
    );
    final service = File(
      '${units.path}/ocf-preview-practice-v1-wall-morning-$morning.service',
    );
    const bound =
        'Environment=XDG_RUNTIME_DIR=%t\nEnvironment=DBUS_SESSION_BUS_ADDRESS=unix:path=%t/bus\n';
    final modern = service.readAsStringSync();
    require(
      modern.contains(bound),
      'new service binds only owned per-user bus',
    );
    service.writeAsStringSync(modern.replaceFirst(bound, ''));
    final reload = await Process.run('/usr/bin/systemctl', [
      '--user',
      'daemon-reload',
    ]);
    require(
      reload.exitCode == 0,
      'legacy exact file loaded in actual synthetic manager',
    );
    require(
      await scheduler.replace(rows, 'fr', now) == 3,
      'real native schedule readback',
    );
    final status = await scheduler.status();
    require(status.enabled && status.scheduled == 3, 'real active timer count');
    require(
      service.readAsStringSync() == modern,
      'explicit migration restored exact owned bound unit',
    );
    final environment = await Process.run('/usr/bin/systemctl', [
      '--user',
      'show',
      '--property=Environment',
      '--value',
      'ocf-preview-practice-v1-wall-morning-$morning.service',
    ]);
    final runtime = Platform.environment['XDG_RUNTIME_DIR'];
    require(
      environment.exitCode == 0 &&
          environment.stdout.toString().contains('XDG_RUNTIME_DIR=$runtime') &&
          environment.stdout.toString().contains(
            'DBUS_SESSION_BUS_ADDRESS=unix:path=$runtime/bus',
          ),
      'actual manager expands per-user runtime binding',
    );
    print('OCF_LINUX_REAL_USER_LEGACY_MIGRATION_AND_BOUND_BUS_PASS');

    require(
      foreign.readAsStringSync() == '# unrelated synthetic fixture\n',
      'unrelated file unchanged',
    );
    print('OCF_LINUX_REAL_USER_SCHEDULE_PASS');
  } else if (mode == 'after-delivery') {
    final status = await scheduler.status();
    require(
      status.supported && !status.enabled && status.scheduled == 2,
      'only two future wall timers after dated delivery, nonstandard bus does not block cancellation',
    );
    require(
      !await scheduler.requestNotifications(),
      'foreign session unavailable before cancellation',
    );
    await scheduler.cancel(bedtimeOnly: true);
    require(
      (await scheduler.status()).scheduled == 1,
      'selective bedtime cancellation',
    );
    print('OCF_LINUX_REAL_USER_SELECTIVE_CANCEL_PASS');
  } else if (mode == 'verify-restart') {
    final status = await scheduler.status();
    require(
      status.enabled && status.scheduled == 1,
      'actual enabled timer restored after synthetic user manager restart',
    );
    print('OCF_LINUX_REAL_USER_RESTART_RETAINED_PASS');
  } else if (mode == 'after-manager-restart') {
    final status = await scheduler.status();
    require(
      status.supported && !status.enabled && status.scheduled == 1,
      'manager still reachable with missing/nonstandard notification session',
    );
    await scheduler.cancel();
    require(
      (await scheduler.status()).scheduled == 0,
      'all owned timers cancelled',
    );
    require(
      foreign.readAsStringSync() == '# unrelated synthetic fixture\n',
      'unrelated user file left untouched',
    );
    require(
      !units.listSync().any(
        (e) => e.path.split('/').last.startsWith('ocf-preview-practice-v1-'),
      ),
      'no owned unit files remain',
    );
    print('OCF_LINUX_REAL_USER_RESTART_CANCEL_PASS');
  } else {
    throw StateError('unknown mode');
  }
}
