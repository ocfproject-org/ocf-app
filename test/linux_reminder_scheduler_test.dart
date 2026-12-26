// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocf_preview/linux_reminder_scheduler.dart';

const wall = {
  'id': 'ocf.practice.wall.morning.450',
  'action': 'morning',
  'minute': 450,
  'tone': 'device',
};
const bedtime = {
  'id': 'ocf.practice.wall.bedtime.0',
  'action': 'bedtime',
  'minute': 0,
  'tone': 'soft-bell',
};

class FakeManager {
  final calls = <List<String>>[];
  final active = <String>{};
  bool daemon = true;
  String uid = '1000';
  bool failNextEnable = false;
  Future<ProcessResult> run(String executable, List<String> args) async {
    calls.add([executable, ...args]);
    if (executable == '/usr/bin/id') {
      expect(args, ['-u']);
      return ProcessResult(1, 0, '$uid\n', '');
    }
    if (executable == linuxReminderHelper) {
      expect(args, ['--check']);
      return ProcessResult(1, daemon ? 0 : 1, '', '');
    }
    expect(executable, '/usr/bin/systemctl');
    expect(args.first, '--user');
    final op = args[1];
    final names = args.skip(2).where((x) => x.endsWith('.timer'));
    if (op == 'disable') active.removeAll(names);
    if (op == 'enable') {
      if (failNextEnable) {
        failNextEnable = false;
        return ProcessResult(1, 1, '', 'test failure');
      }
      active.addAll(names);
    }
    if (op == 'is-enabled' || op == 'is-active') {
      final values = names.map(
        (name) => active.contains(name)
            ? (op == 'is-active' ? 'active' : 'enabled')
            : 'inactive',
      );
      return ProcessResult(1, 0, values.join('\n'), '');
    }
    return ProcessResult(1, 0, '', '');
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 26, 4);
  test('strict native calendar units: local repeat and UTC one shot', () {
    final epoch = DateTime.utc(2026, 12, 27, 4, 30).millisecondsSinceEpoch;
    final once = {
      'id': 'ocf.practice.once.dream.$epoch',
      'action': 'dream',
      'epochMs': epoch,
      'tone': 'soft-chime',
    };
    final result = linuxReminderUnits([wall, once, bedtime], 'fr', now);
    expect(result.length, 6);
    expect(result.values.join('\n'), contains('OnCalendar=*-*-* 07:30:00'));
    expect(
      result.values.join('\n'),
      contains('OnCalendar=2026-12-27 04:30:00 UTC'),
    );
    expect(result.values.join('\n'), contains('OnCalendar=*-*-* 00:00:00'));
    expect(result.values.join('\n'), contains('Persistent=false'));
    expect(result.values.join('\n'), contains('WakeSystem=false'));
    expect(
      result.values.join('\n'),
      contains('Environment=XDG_RUNTIME_DIR=%t'),
    );
    expect(
      result.values.join('\n'),
      contains('Environment=DBUS_SESSION_BUS_ADDRESS=unix:path=%t/bus'),
    );

    expect(
      result.values.join('\n'),
      contains('ExecStart=$linuxReminderHelper bedtime soft-bell fr'),
    );
    expect(
      () => linuxReminderUnits([wall, wall], 'fr', now),
      throwsFormatException,
    );
    expect(
      () => linuxReminderUnits(
        [
          {...wall, 'private': 'no'},
        ],
        'fr',
        now,
      ),
      throwsFormatException,
    );
    expect(
      () => linuxReminderUnits(
        [
          {...wall, 'tone': '/etc/passwd'},
        ],
        'fr',
        now,
      ),
      throwsFormatException,
    );
  });

  late Directory work, root, units;
  late FakeManager manager;
  late LinuxReminderScheduler scheduler;
  setUp(() async {
    work = await Directory.systemTemp.createTemp('ocf-linux-reminder-test-');
    root = await Directory('${work.path}/app').create();
    units = Directory('${work.path}/units');
    manager = FakeManager();
    scheduler = LinuxReminderScheduler(
      root: root,
      units: units,
      run: manager.run,
      installed: true,
      sessionBus: const LinuxReminderSessionBus(
        runtimeDir: '/run/user/1000',
        address: 'unix:path=/run/user/1000/bus',
      ),
    );
  });
  tearDown(() async {
    await work.delete(recursive: true);
  });

  test('status/consent do not create timers; replace verifies actual native receipt', () async {
    expect(await scheduler.status(), (
      supported: true,
      enabled: false,
      scheduled: 0,
    ));
    expect(await scheduler.requestNotifications(), isTrue);
    expect(await units.exists(), isFalse);
    expect(await scheduler.replace([wall, bedtime], 'fr', now), 2);
    expect(await scheduler.status(), (
      supported: true,
      enabled: true,
      scheduled: 2,
    ));
    expect(await units.list().length, 4);
    // No real systemd invocation; all operations are owned user unit names.
    expect(
      manager.calls.where((c) => c.contains('enable')).single,
      contains('ocf-preview-practice-v1-wall-bedtime-0.timer'),
    );
    await scheduler.cancel(bedtimeOnly: true);
    expect(await scheduler.status(), (
      supported: true,
      enabled: true,
      scheduled: 1,
    ));
    expect(await units.list().length, 2);
    await scheduler.cancel();
    expect(await units.list().length, 0);
  });

  test(
    'rollback restores exact prior native schedule on enable failure',
    () async {
      await scheduler.replace([wall], 'en', now);
      final old = await File(
        '${units.path}/ocf-preview-practice-v1-wall-morning-450.service',
      ).readAsString();
      manager.failNextEnable = true;
      await expectLater(
        scheduler.replace([wall, bedtime], 'fr', now),
        throwsFormatException,
      );
      expect(
        await File(
          '${units.path}/ocf-preview-practice-v1-wall-morning-450.service',
        ).readAsString(),
        old,
      );
      expect(await units.list().length, 2);
      expect(await scheduler.status(), (
        supported: true,
        enabled: true,
        scheduled: 1,
      ));
    },
  );

  test(
    'rejects arbitrary edited service and collision before native changes',
    () async {
      await scheduler.replace([wall], 'en', now);
      final file = File(
        '${units.path}/ocf-preview-practice-v1-wall-morning-450.service',
      );
      final original = await file.readAsString();
      await file.writeAsString(
        original.replaceFirst(linuxReminderHelper, '/bin/sh'),
      );
      final before = manager.calls.length;
      await expectLater(
        scheduler.replace([bedtime], 'fr', now),
        throwsFormatException,
      );
      expect(
        manager.calls.skip(before).any((c) => c.contains('disable')),
        isFalse,
      );
      await file.writeAsString(original);
      final collision = File(
        '${units.path}/ocf-preview-practice-v1-wall-bedtime-0.timer',
      );
      await collision.writeAsString('foreign content');
      await expectLater(
        scheduler.replace([bedtime], 'fr', now),
        throwsFormatException,
      );
      expect(await collision.readAsString(), 'foreign content');
    },
  );

  test(
    'cancel stays available after desktop notification daemon disappears',
    () async {
      await scheduler.replace([wall, bedtime], 'en', now);
      manager.daemon = false;
      expect(await scheduler.status(), (
        supported: true,
        enabled: false,
        scheduled: 2,
      ));
      await scheduler.cancel(bedtimeOnly: true);
      expect(await scheduler.status(), (
        supported: true,
        enabled: false,
        scheduled: 1,
      ));
    },
  );
  test('only matching conventional same-UID local user bus or verified default is eligible', () {
    const runtime = '/run/user/1000';
    expect(
      const LinuxReminderSessionBus(
        runtimeDir: runtime,
        address: null,
      ).matchesUid('1000'),
      true,
    );
    expect(
      const LinuxReminderSessionBus(
        runtimeDir: runtime,
        address: 'unix:path=$runtime/bus',
      ).matchesUid('1000'),
      true,
    );
    expect(
      LinuxReminderSessionBus(
        runtimeDir: runtime,
        address: 'unix:path=$runtime/bus,guid=${'a' * 32}',
      ).matchesUid('1000'),
      true,
    );
    for (final address in [
      '',
      'unix:path=/tmp/foreign',
      'unix:abstract=foo',
      'tcp:host=localhost,port=1',
      'unix:path=$runtime/bus;tcp:host=localhost',
      'unix:path=$runtime/bus,guid=wrong',
    ]) {
      expect(
        LinuxReminderSessionBus(
          runtimeDir: runtime,
          address: address,
        ).matchesUid('1000'),
        false,
      );
    }
    for (final uid in ['0', '1001', '../1000', '-2']) {
      expect(
        const LinuxReminderSessionBus(
          runtimeDir: runtime,
          address: null,
        ).matchesUid(uid),
        false,
      );
    }
    expect(
      const LinuxReminderSessionBus(
        runtimeDir: null,
        address: 'unix:path=$runtime/bus',
      ).matchesUid('1000'),
      false,
    );
    expect(
      const LinuxReminderSessionBus(
        runtimeDir: '/tmp/user/1000',
        address: null,
      ).matchesUid('1000'),
      false,
    );
  });

  test('nonstandard session never enrolls or probes foreign notification service, but can cancel prior owned units', () async {
    await scheduler.replace([wall, bedtime], 'en', now);
    final mismatched = LinuxReminderScheduler(
      root: root,
      units: units,
      run: manager.run,
      installed: true,
      sessionBus: const LinuxReminderSessionBus(
        runtimeDir: '/run/user/1000',
        address: 'unix:path=/tmp/nonstandard',
      ),
    );
    final before = manager.calls.length;
    expect(await mismatched.status(), (
      supported: true,
      enabled: false,
      scheduled: 2,
    ));
    expect(await mismatched.requestNotifications(), false);
    await expectLater(
      mismatched.replace([wall], 'en', now),
      throwsFormatException,
    );
    expect(
      manager.calls
          .skip(before)
          .any(
            (c) =>
                c.first == linuxReminderHelper ||
                c.contains('enable') ||
                c.contains('disable'),
          ),
      false,
    );
    await mismatched.cancel();
    expect(await units.list().length, 0);
    expect(await mismatched.status(), (
      supported: true,
      enabled: false,
      scheduled: 0,
    ));
  });

  test('exact legacy owned service is accepted for explicit migration and rollback, not arbitrary env', () async {
    await scheduler.replace([wall], 'en', now);
    final service = File(
      '${units.path}/ocf-preview-practice-v1-wall-morning-450.service',
    );
    final modern = await service.readAsString();
    final legacy = modern.replaceFirst(
      'Environment=XDG_RUNTIME_DIR=%t\nEnvironment=DBUS_SESSION_BUS_ADDRESS=unix:path=%t/bus\n',
      '',
    );
    expect(legacy, isNot(modern));
    await service.writeAsString(legacy);
    manager.failNextEnable = true;
    await expectLater(
      scheduler.replace([wall, bedtime], 'en', now),
      throwsFormatException,
    );
    expect(await service.readAsString(), legacy);
    expect(await scheduler.replace([wall], 'en', now), 1);
    expect(await service.readAsString(), modern);
    await service.writeAsString(
      modern.replaceFirst('unix:path=%t/bus', 'unix:path=/tmp/foreign'),
    );
    await expectLater(scheduler.cancel(), throwsFormatException);
    expect(await service.readAsString(), contains('/tmp/foreign'));
    await service.writeAsString(legacy);
    await scheduler.cancel();
    expect(await units.list().length, 0);
  });
}
