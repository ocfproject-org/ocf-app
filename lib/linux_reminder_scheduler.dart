// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

/// Installed Linux packages may opt in to user-scoped calendar units. Nothing
/// here runs a privileged manager, enables lingering, or emits notifications
/// during a status probe.
typedef LinuxReminderCommand = Future<ProcessResult> Function(
  String executable,
  List<String> args,
);

const linuxReminderHelper = '/usr/lib/ocf-preview/ocf_reminder_helper';
const _timerPrefix = 'ocf-preview-practice-v1-';
const _owned = '# OCF practice reminder v1 (app-owned)';
const _systemctl = '/usr/bin/systemctl';
const _idCommand = '/usr/bin/id';
// Fixed per-unit environment only. %t resolves to the user's runtime
// directory in the user manager; no user-controlled value is interpolated.
const _ownedBusEnvironment =
    'Environment=XDG_RUNTIME_DIR=%t\n'
    'Environment=DBUS_SESSION_BUS_ADDRESS=unix:path=%t/bus\n';

/// Only the conventional, same-account systemd session bus is eligible for
/// delivery. No abstract/network/multi-address D-Bus or arbitrary runtime
/// directory is accepted. An absent explicit address uses the standard local
/// runtime bus, not an autolaunched desktop or network connection.
final class LinuxReminderSessionBus {
  const LinuxReminderSessionBus({
    required this.runtimeDir,
    required this.address,
  });
  final String? runtimeDir;
  final String? address;

  static String? runtimeForUid(String uid) =>
      RegExp(r'^[1-9][0-9]{0,9}$').hasMatch(uid) ? '/run/user/$uid' : null;

  bool matchesUid(String uid) {
    final runtime = runtimeForUid(uid);
    if (runtime == null || runtimeDir != runtime) return false;
    final expected = 'unix:path=$runtime/bus';
    final value = address;
    return value == null ||
        value == expected ||
        (value.startsWith('$expected,guid=') &&
            RegExp(r'^[a-fA-F0-9]{32}$')
                .hasMatch(value.substring(expected.length + 6)));
  }
}

final _unitName = RegExp(
  r'^ocf-preview-practice-v1-(wall|once)-(affirmations|morning|reality|dream|bedtime)-([0-9]{1,14})$',
);

String _two(int value) => value.toString().padLeft(2, '0');

/// Convert the bounded public-only native calendar plan to actual systemd
/// unit content. Fixed mode/tone/locale/action IDs only: never interpolate
/// user strings, shell commands, filenames, or notification body content.
Map<String, String> linuxReminderUnits(
  List<Map<String, Object?>> requests,
  String locale,
  DateTime now,
) {
  if (requests.length > 60) throw const FormatException('Too many reminders.');
  final lang = const {'en', 'es', 'pt-BR', 'fr', 'zh-Hans'}.contains(locale)
      ? locale
      : 'en';
  final files = <String, String>{};
  for (final row in requests) {
    final action = row['action'];
    final tone = row['tone'];
    if (row.length != 4 ||
        !const {
          'affirmations',
          'morning',
          'reality',
          'dream',
          'bedtime',
        }.contains(action) ||
        !const {'device', 'soft-chime', 'soft-bell'}.contains(tone)) {
      throw const FormatException('Invalid reminder.');
    }
    final String id;
    final String calendar;
    if (row['minute'] case final int minute) {
      if (minute < 0 ||
          minute >= 1440 ||
          action == 'dream' ||
          row['id'] != 'ocf.practice.wall.$action.$minute') {
        throw const FormatException('Invalid recurring reminder.');
      }
      id = '${_timerPrefix}wall-$action-$minute';
      calendar = '*-*-* ${_two(minute ~/ 60)}:${_two(minute % 60)}:00';
    } else if (row['epochMs'] case final int epoch) {
      if (epoch <= now.millisecondsSinceEpoch ||
          epoch > now.add(const Duration(days: 31)).millisecondsSinceEpoch ||
          !const {'dream', 'reality'}.contains(action) ||
          row['id'] != 'ocf.practice.once.$action.$epoch') {
        throw const FormatException('Invalid dated reminder.');
      }
      id = '${_timerPrefix}once-$action-$epoch';
      final utc = DateTime.fromMillisecondsSinceEpoch(epoch, isUtc: true);
      calendar =
          '${utc.year}-${_two(utc.month)}-${_two(utc.day)} '
          '${_two(utc.hour)}:${_two(utc.minute)}:${_two(utc.second)} UTC';
    } else {
      throw const FormatException('Invalid reminder time.');
    }
    if (!_unitName.hasMatch(id) || files.containsKey('$id.timer')) {
      throw const FormatException('Duplicate reminder.');
    }
    // Persistent=false intentionally avoids a catch-up burst after login;
    // WakeSystem=false and no privileged/background capability. Condition
    // makes an orphaned user timer inert if the package is removed.
    files['$id.timer'] =
        '$_owned\n[Unit]\n'
        'Description=OCF practice reminder\n'
        'ConditionFileIsExecutable=$linuxReminderHelper\n'
        '[Timer]\nOnCalendar=$calendar\nAccuracySec=1s\n'
        'Persistent=false\nWakeSystem=false\nUnit=$id.service\n'
        '[Install]\nWantedBy=timers.target\n';
    files['$id.service'] =
        '$_owned\n[Unit]\n'
        'Description=OCF practice notification\n'
        'ConditionFileIsExecutable=$linuxReminderHelper\n'
        '[Service]\nType=oneshot\n'
        '$_ownedBusEnvironment'
        'ExecStart=$linuxReminderHelper $action $tone $lang ${id.contains('-wall-') ? 'wall' : 'once'} ${id.split('-').last}\n'
        'TimeoutStartSec=110s\nNoNewPrivileges=true\n';
  }
  return files;
}

/// Ownership boundary: only files named in our private manifest, carrying
/// our exact marker, may be altered. Refuse colliding/symlink/foreign files.
/// The caller must explicitly opt in through Save before replace().
final class LinuxReminderScheduler {
  LinuxReminderScheduler({
    required this.root,
    required this.units,
    required this.run,
    required this.installed,
    required this.sessionBus,
  });

  final Directory root;
  final Directory units;
  final LinuxReminderCommand run;
  final bool installed;
  final LinuxReminderSessionBus sessionBus;
  static Future<void> _tail = Future.value();

  static bool get isInstalled =>
      Platform.isLinux &&
      Platform.resolvedExecutable == '/usr/lib/ocf-preview/ocf_preview' &&
      File(linuxReminderHelper).existsSync();

  factory LinuxReminderScheduler.forApp(Directory root) =>
      LinuxReminderScheduler.forSession(root, installed: isInstalled);

  /// The installed package gate is evaluated by forApp. The separate
  /// hosted executable probe uses the same production session/command
  /// boundary after independently verifying exact installed DEB files.
  factory LinuxReminderScheduler.forSession(
    Directory root, {
    required bool installed,
  }) {
    final env = Platform.environment;
    final config = env['XDG_CONFIG_HOME'] ?? '${env['HOME'] ?? ''}/.config';
    // Never create paths from relative or multiline environment values.
    final valid =
        config.startsWith('/') &&
        !config.contains('\n') &&
        !config.contains('\r') &&
        config != '/' &&
        config != '/.config';
    Future<ProcessResult>? identity;
    Future<ProcessResult> localIdentity() => identity ??= Process.run(
      _idCommand,
      ['-u'],
    ).timeout(const Duration(seconds: 30));
    Future<ProcessResult> localCommand(String exe, List<String> args) async {
      if (exe == _idCommand) {
        if (args.length != 1 || args.single != '-u') {
          return ProcessResult(0, 1, '', '');
        }
        return localIdentity();
      }
      if (exe == _systemctl || exe == linuxReminderHelper) {
        final result = await localIdentity();
        final runtime = result.exitCode == 0
            ? LinuxReminderSessionBus.runtimeForUid(
                result.stdout.toString().trim(),
              )
            : null;
        if (runtime == null) return ProcessResult(0, 1, '', '');
        // Only the subprocess environment is overridden. This lets an
        // owner cancel existing timers even from a nonstandard session;
        // the manager itself and its global environment are never changed.
        return Process.run(
          exe,
          args,
          environment: {
            'XDG_RUNTIME_DIR': runtime,
            'DBUS_SESSION_BUS_ADDRESS': 'unix:path=$runtime/bus',
          },
        ).timeout(const Duration(seconds: 30));
      }
      return Process.run(exe, args).timeout(const Duration(seconds: 30));
    }

    return LinuxReminderScheduler(
      root: root,
      units: Directory('$config/systemd/user'),
      run: localCommand,
      installed: installed && valid,
      sessionBus: LinuxReminderSessionBus(
        runtimeDir: env['XDG_RUNTIME_DIR'],
        address: env['DBUS_SESSION_BUS_ADDRESS'],
      ),
    );
  }

  File get _manifest => File('${root.path}/linux-reminder-timers-v1.json');
  File get _lockFile => File('${root.path}/.linux-reminder-timers-v1.lock');
  bool _validBase(Object? value) =>
      value is String && _unitName.hasMatch(value);

  Future<Set<String>> _manifestIds() async {
    final kind = await FileSystemEntity.type(
      _manifest.path,
      followLinks: false,
    );
    if (kind == FileSystemEntityType.notFound) return {};
    if (kind != FileSystemEntityType.file || await _manifest.length() > 16384) {
      throw const FormatException('Invalid reminder ownership receipt.');
    }
    final value = jsonDecode(await _manifest.readAsString());
    if (value is! Map<String, dynamic> ||
        value.length != 2 ||
        value['schema'] != 1 ||
        value['units'] is! List) {
      throw const FormatException('Invalid reminder ownership receipt.');
    }
    final ids = value['units'] as List;
    if (ids.length > 60 ||
        !ids.every(_validBase) ||
        ids.toSet().length != ids.length) {
      throw const FormatException('Invalid reminder ownership receipt.');
    }
    return ids.cast<String>().toSet();
  }

  Future<bool> _hasManager() async {
    if (!installed) return false;
    try {
      final manager = await run(_systemctl, [
        '--user',
        'show',
        '--property=Version',
        '--value',
      ]);
      return manager.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<bool> supported() async {
    if (!await _hasManager()) return false;
    try {
      final identity = await run(_idCommand, ['-u']);
      if (identity.exitCode != 0 ||
          !sessionBus.matchesUid(identity.stdout.toString().trim()))
        return false;
      return (await run(linuxReminderHelper, ['--check'])).exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<({bool supported, bool enabled, int scheduled})> status() async {
    if (!await _hasManager())
      return (supported: false, enabled: false, scheduled: 0);
    final daemon = await supported();
    final ids = await _manifestIds();
    if (ids.isEmpty) {
      return (
        supported: true,
        enabled: daemon && await _manifest.exists(),
        scheduled: 0,
      );
    }
    // Expired one-shot units can remain loaded but do not count as future
    // reminders. Keep their ownership receipt for later removal.
    final clock = DateTime.now().millisecondsSinceEpoch;
    final futureIds = ids.where(
      (id) => !id.contains('-once-') || int.parse(id.split('-').last) > clock,
    );
    if (futureIds.isEmpty)
      return (supported: true, enabled: daemon, scheduled: 0);
    final active = await run(_systemctl, [
      '--user',
      'is-active',
      ...futureIds.map((id) => '$id.timer'),
    ]);
    final count = active.stdout
        .toString()
        .split('\n')
        .where((line) => line.trim() == 'active')
        .length;
    // Keep the controls available for opt-out if the user manager still runs
    // but the notification daemon has gone away.
    return (supported: true, enabled: daemon, scheduled: count);
  }

  /// Device notification services do not offer an Android-style permission
  /// prompt. The app's explicit Save and platform notice are the opt-in.
  Future<bool> requestNotifications() => supported();

  Future<int> replace(
    List<Map<String, Object?>> requests,
    String locale,
    DateTime now,
  ) async {
    final next = linuxReminderUnits(requests, locale, now);
    if (!await supported())
      throw const FormatException('Linux notifications unavailable.');
    return _exclusive(() async {
      final old = await _manifestIds();
      await _ensureUnitDirectory();
      final oldFiles = await _readOwned(old);
      final nextIds = next.keys
          .where((name) => name.endsWith('.timer'))
          .map((name) => name.substring(0, name.length - 6))
          .toSet();
      // Check collisions before touching any active timers.
      for (final name in next.keys) {
        if (!oldFiles.containsKey(name) &&
            await FileSystemEntity.type(
                  '${units.path}/$name',
                  followLinks: false,
                ) !=
                FileSystemEntityType.notFound) {
          throw const FormatException(
            'An unrelated timer file already exists.',
          );
        }
      }
      var attemptedEnable = false;
      try {
        await _disable(old);
        await _remove(oldFiles);
        await _writeUnits(next);
        await _command(['daemon-reload']);
        attemptedEnable = true;
        await _enable(nextIds);
        await _verifyActive(nextIds);
        await _saveManifest(nextIds);
        return nextIds.length;
      } catch (_) {
        // Roll back only the exact owned names; no clobber or global reload of
        // schedules beyond the user manager's ordinary daemon-reload.
        try {
          if (attemptedEnable) await _disable(nextIds);
          final currentNew = <String, String>{};
          for (final entry in next.entries) {
            final file = File('${units.path}/${entry.key}');
            final kind = await FileSystemEntity.type(
              file.path,
              followLinks: false,
            );
            if (kind == FileSystemEntityType.notFound) continue;
            if (kind != FileSystemEntityType.file ||
                await file.length() > 4096) {
              throw const FormatException('Timer changed outside OCF.');
            }
            final text = await file.readAsString();
            if (text == entry.value) {
              currentNew[entry.key] = entry.value;
            } else if (text != oldFiles[entry.key]) {
              throw const FormatException('Timer changed outside OCF.');
            }
          }
          await _remove(currentNew, missingOk: true);
          await _writeUnits(oldFiles);
          await _command(['daemon-reload']);
          await _enable(old);
          await _verifyActive(old);
        } catch (_) {
          throw const FormatException(
            'Previous reminder schedule could not be verified.',
          );
        }
        rethrow;
      }
    });
  }

  Future<void> cancel({bool bedtimeOnly = false}) async {
    if (!installed)
      throw const FormatException('Linux notifications unavailable.');
    await _exclusive(() async {
      final old = await _manifestIds();
      final selected = old
          .where((id) => !bedtimeOnly || id.contains('-bedtime-'))
          .toSet();
      if (selected.isEmpty) return;
      await _ensureUnitDirectory();
      final files = await _readOwned(selected);
      try {
        await _disable(selected);
        await _remove(files);
        await _command(['daemon-reload']);
        await _saveManifest(old.difference(selected));
      } catch (_) {
        try {
          await _writeUnits(files);
          await _command(['daemon-reload']);
          await _enable(selected);
          await _verifyActive(selected);
        } catch (_) {
          throw const FormatException(
            'Previous reminder schedule could not be verified.',
          );
        }
        rethrow;
      }
    });
  }

  Future<T> _exclusive<T>(Future<T> Function() action) {
    final previous = _tail;
    final operation = previous.then((_) async {
      final lockKind = await FileSystemEntity.type(
        _lockFile.path,
        followLinks: false,
      );
      if (lockKind != FileSystemEntityType.file &&
          lockKind != FileSystemEntityType.notFound) {
        throw const FormatException('Invalid reminder lock.');
      }
      final handle = await _lockFile.open(mode: FileMode.append);
      try {
        await handle.lock(FileLock.exclusive);
        return await action();
      } finally {
        await handle.close();
      }
    });
    _tail = operation.then<void>((_) {}, onError: (Object _) {});
    return operation;
  }

  Future<void> _ensureUnitDirectory() async {
    final kind = await FileSystemEntity.type(units.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound)
      await units.create(recursive: true);
    if (await FileSystemEntity.type(units.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      throw const FormatException('Invalid user timer directory.');
    }
  }

  Future<Map<String, String>> _readOwned(Set<String> ids) async {
    final files = <String, String>{};
    for (final id in ids) {
      for (final name in ['$id.timer', '$id.service']) {
        final file = File('${units.path}/$name');
        if (await FileSystemEntity.type(file.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await file.length() > 4096) {
          throw const FormatException('Missing or invalid owned timer.');
        }
        final text = await file.readAsString();
        if (!text.startsWith('$_owned\n'))
          throw const FormatException('Unowned timer.');
        files[name] = text;
      }
      final idParts = _unitName.firstMatch(id)!;
      final mode = idParts.group(1)!;
      final action = idParts.group(2)!;
      final value = int.parse(idParts.group(3)!);
      final service = files['$id.service']!;
      final command = service
          .split('\n')
          .where((line) => line.startsWith('ExecStart='))
          .singleOrNull;
      final args = command?.split(' ') ?? [];
      if (args.length != 6 ||
          args[0] != 'ExecStart=$linuxReminderHelper' ||
          args[1] != action ||
          args[4] != mode ||
          args[5] != value.toString()) {
        throw const FormatException('Invalid owned timer command.');
      }
      final expected = linuxReminderUnits(
        [
          {
            'id': 'ocf.practice.$mode.$action.$value',
            'action': action,
            if (mode == 'wall') 'minute': value else 'epochMs': value,
            'tone': args[2],
          },
        ],
        args[3],
        mode == 'once'
            ? DateTime.fromMillisecondsSinceEpoch(value - 60000)
            : DateTime.now(),
      );
      // Pre-bus-binding drafts use exactly the old canonical service, with
      // no arbitrary environment or command changes. Accept it for removal,
      // rollback and explicit schedule replacement; never create it anew.
      final serviceExpected = expected['$id.service']!;
      final legacyService = serviceExpected.replaceFirst(
        _ownedBusEnvironment,
        '',
      );
      if (expected['$id.timer'] != files['$id.timer'] ||
          (serviceExpected != service && legacyService != service)) {
        throw const FormatException('Owned timer has unexpected content.');
      }
    }
    return files;
  }

  Future<void> _remove(
    Map<String, String> files, {
    bool missingOk = false,
  }) async {
    for (final entry in files.entries) {
      final file = File('${units.path}/${entry.key}');
      final kind = await FileSystemEntity.type(file.path, followLinks: false);
      if (kind == FileSystemEntityType.notFound && missingOk) continue;
      if (kind != FileSystemEntityType.file ||
          await file.length() > 4096 ||
          await file.readAsString() != entry.value) {
        throw const FormatException('Timer changed outside OCF.');
      }
      await file.delete();
    }
  }

  Future<void> _writeUnits(Map<String, String> files) async {
    final staging = await units.createTemp('.ocf-practice-stage-');
    try {
      for (final entry in files.entries) {
        final dest = File('${units.path}/${entry.key}');
        final kind = await FileSystemEntity.type(dest.path, followLinks: false);
        if (kind == FileSystemEntityType.file &&
            await dest.length() <= 4096 &&
            await dest.readAsString() == entry.value)
          continue;
        if (kind != FileSystemEntityType.notFound) {
          throw const FormatException('Timer collision.');
        }
        final temp = File('${staging.path}/${entry.key}');
        await temp.writeAsString(entry.value, flush: true);
        await temp.rename(dest.path);
      }
    } finally {
      await staging.delete(recursive: true);
    }
  }

  Future<void> _saveManifest(Set<String> ids) async {
    // Only replace the verified private manifest file, never a symlink.
    await _manifestIds();
    final staging = await root.createTemp('.linux-reminder-receipt-');
    try {
      final file = File('${staging.path}/receipt.json');
      await file.writeAsString(
        jsonEncode({'schema': 1, 'units': ids.toList()..sort()}),
        flush: true,
      );
      await file.rename(_manifest.path);
    } finally {
      await staging.delete(recursive: true);
    }
  }

  Future<void> _command(List<String> args) async {
    final result = await run(_systemctl, ['--user', ...args]);
    if (result.exitCode != 0)
      throw const FormatException('User timer operation failed.');
  }

  Future<void> _disable(Set<String> ids) async {
    if (ids.isEmpty) return;
    await _command(['disable', '--now', ...ids.map((id) => '$id.timer')]);
    // A helper waiting on a previously displayed notification is owned too.
    await _command(['stop', ...ids.map((id) => '$id.service')]);
  }

  Future<void> _enable(Set<String> ids) async {
    if (ids.isEmpty) return;
    await _command(['enable', '--now', ...ids.map((id) => '$id.timer')]);
  }

  Future<void> _verifyActive(Set<String> ids) async {
    if (ids.isEmpty) return;
    final names = ids.map((id) => '$id.timer').toList();
    for (final (op, expected) in [
      ('is-enabled', 'enabled'),
      ('is-active', 'active'),
    ]) {
      final result = await run(_systemctl, ['--user', op, ...names]);
      final states = result.stdout
          .toString()
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .map((line) => line.trim())
          .toList();
      if (result.exitCode != 0 ||
          states.length != names.length ||
          states.any((value) => value != expected)) {
        throw const FormatException('Native timer receipt did not match.');
      }
    }
  }

  Future<bool> previewTone(String tone) async {
    if (!installed || !const {'soft-chime', 'soft-bell'}.contains(tone))
      return false;
    final name = tone == 'soft-bell' ? 'ocf_soft_bell' : 'ocf_soft_chime';
    final file = '/usr/lib/ocf-preview/ocf-reminder-tones/$name.wav';
    if (!File('/usr/bin/paplay').existsSync() || !File(file).existsSync())
      return false;
    return (await run('/usr/bin/paplay', [file])).exitCode == 0;
  }
}
