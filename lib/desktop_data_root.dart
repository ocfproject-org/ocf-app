// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'app_shell_issue.dart';
import 'native_backup_files.dart';
import 'storage_action_issue.dart';

typedef HoldRoot = Future<void> Function(Directory root);

class DesktopDataRoot {
  DesktopDataRoot(this.standard, this.control, this.hold);
  final Directory standard;
  final Directory control;
  final HoldRoot hold;

  static const _marker = '.ocf-data-root';
  static const _lock = '.ocf-app-in-use';
  static final _token = RegExp(r'^[a-f0-9]{32}$');
  File get _state => File('${control.path}/location.json');

  static DesktopDataRoot? linux(HoldRoot hold) {
    if (!Platform.isLinux) return null;
    final env = Platform.environment;
    final home = env['HOME'];
    String? absolute(String? v) => v != null && v.startsWith('/') ? v : null;
    final data =
        absolute(env['XDG_DATA_HOME']) ??
        (absolute(home) == null ? null : '$home/.local/share');
    final config =
        absolute(env['XDG_CONFIG_HOME']) ??
        (absolute(home) == null ? null : '$home/.config');
    if (data == null || config == null) return null;
    return DesktopDataRoot(
      Directory('$data/ocf-preview'),
      Directory('$config/ocf-preview-bootstrap'),
      hold,
    );
  }

  Future<Map<String, Object?>> _read() async {
    final type = await FileSystemEntity.type(_state.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return {'schema': 1};
    if (type != FileSystemEntityType.file || await _state.length() > 16384) {
      throw AppShellFormatException(
        const AppShellIssue(AppShellIssueKind.dataLocationUnreadable),
      );
    }
    final payload = jsonDecode(await _state.readAsString());
    if (payload is! Map<String, Object?> || payload['schema'] != 1) {
      throw AppShellFormatException(
        const AppShellIssue(AppShellIssueKind.dataLocationUnreadable),
      );
    }
    return payload;
  }

  Future<void> _write(Map<String, Object?> data) async {
    final temp = await control.createTemp('.location-');
    try {
      final file = await File('${temp.path}/location.json')
          .writeAsString(jsonEncode(data), flush: true);
      await file.rename(_state.path);
    } finally {
      // Failure to remove an empty spool must not hide a successful commit.
      try {
        await temp.delete(recursive: true);
      } on FileSystemException {
        // A leftover spool is not a location record.
      }
    }
  }

  static bool _within(String path, String parent) =>
      path == parent || path.startsWith(parent == '/' ? '/' : '$parent/');

  static String _makeToken() {
    final rng = Random.secure();
    return List.generate(
      16,
      (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  ({String path, String token}) _entry(Object? value) {
    if (value is! Map ||
        value['path'] is! String ||
        value['token'] is! String) {
      throw AppShellFormatException(
        const AppShellIssue(AppShellIssueKind.dataLocationUnreadable),
      );
    }
    final path = value['path'] as String;
    final token = value['token'] as String;
    if (!path.startsWith('/') ||
        path.length > 4096 ||
        !_token.hasMatch(token)) {
      throw AppShellFormatException(
        const AppShellIssue(AppShellIssueKind.dataLocationUnreadable),
      );
    }
    return (path: path, token: token);
  }

  Future<bool> _matches(Directory dir, String token) async {
    final marker = File('${dir.path}/$_marker');
    if (await FileSystemEntity.type(dir.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        await dir.resolveSymbolicLinks() != dir.path ||
        await FileSystemEntity.type(marker.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await marker.length() != token.length)
      return false;
    return await marker.readAsString() == token;
  }

  AppShellIssue? startupFeedback;
  String? get startupNotice => startupFeedback?.english;
  String? pendingPath;
  String? previousPath;

  /// Called once per process before preferences, playback or imports start.
  /// A move is a verified copy; neither a successful nor failed move deletes
  /// the previous library. The location record is the sole activation point.
  Future<Directory> open() async {
    await hold(control);
    final state = await _read();
    final active = state['active'];
    final previous = state['previous'];
    if (previous is String && previous.startsWith('/')) previousPath = previous;
    Directory source;
    if (active == null) {
      await hold(standard);
      source = Directory(await standard.resolveSymbolicLinks());
    } else {
      final entry = _entry(active);
      source = Directory(entry.path);
      if (!await _matches(source, entry.token)) {
        throw AppShellFormatException(
          AppShellIssue(
            AppShellIssueKind.dataFolderUnavailable,
            path: entry.path,
          ),
        );
      }
      await hold(source);
    }
    // Recover under the source lease before exposing any data or copying it.
    // An ambiguous recovery must not activate a second copy of the library.
    await NativeBackupFiles.recoverInterrupted(source);
    final pending = state['pending'];
    if (pending == null) return source;
    final target = _entry(pending);
    pendingPath = target.path;
    try {
      await _install(source, target.path, target.token);
      final destination = Directory(target.path);
      await hold(destination);
      await _write({'schema': 1, 'active': pending, 'previous': source.path});
      previousPath = source.path;
      pendingPath = null;
      startupFeedback = AppShellIssue(
        AppShellIssueKind.dataFolderCopied,
        path: source.path,
      );
      return destination;
    } on Exception {
      startupFeedback = AppShellIssue(
        AppShellIssueKind.dataFolderSwitchFailed,
        path: source.path,
      );
      return source;
    }
  }

  Future<String> schedule(Directory source, String parentPath) async {
    final parent = Directory(parentPath);
    final selected = await parent.resolveSymbolicLinks();
    final current = await source.resolveSymbolicLinks();
    final bootstrap = await control.resolveSymbolicLinks();
    if (_within(selected, current) || _within(selected, bootstrap)) {
      throw const StorageActionException(
        StorageActionIssue.chooseOutsideCurrent,
        'Choose a folder outside the current app data folder.',
      );
    }
    if (pendingPath != null) {
      throw const StorageActionException(
        StorageActionIssue.cancelPendingTarget,
        'Cancel the pending change before choosing another folder.',
      );
    }
    final token = _makeToken();
    final reservation = await parent.createTemp('OCF Data-');
    final base = Directory(await reservation.resolveSymbolicLinks());
    await File('${base.path}/.ocf-reservation')
        .writeAsString(token, flush: true);
    final path = '${base.path}/library';
    final before = await _read();
    await _write({
      ...before,
      'pending': {'path': path, 'token': token},
    });
    pendingPath = path;
    startupFeedback = null;
    return path;
  }

  Future<void> cancel() async {
    final before = await _read();
    await _write({...before}..remove('pending'));
    pendingPath = null;
    startupFeedback = null;
  }

  Future<void> _install(Directory source, String path, String token) async {
    final target = Directory(path);
    final parent = target.parent;
    final ticket = File('${parent.path}/.ocf-reservation');
    if (await parent.resolveSymbolicLinks() != parent.path ||
        await FileSystemEntity.type(ticket.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await ticket.length() != token.length ||
        await ticket.readAsString() != token ||
        _within(path, source.path)) {
      throw const FormatException('The selected folder has changed.');
    }
    final expected = await _manifest(source);
    final kind = await FileSystemEntity.type(path, followLinks: false);
    if (kind != FileSystemEntityType.notFound) {
      // A crash after the directory rename but before activation can leave a
      // finished copy. Resume only if its identity and entire inventory match.
      if (kind != FileSystemEntityType.directory ||
          !await _matches(target, token) ||
          !_equal(expected, await _manifest(target))) {
        throw const FormatException(
          'The destination is not an untouched OCF copy.',
        );
      }
      return;
    }
    final stage = await parent.createTemp('.ocf-copy-');
    try {
      for (final entry in expected.entries) {
        if (entry.value == null) {
          await Directory('${stage.path}/${entry.key}').create(recursive: true);
        } else {
          final name = entry.key;
          final input = File('${source.path}/$name');
          if (await FileSystemEntity.type(input.path, followLinks: false) !=
              FileSystemEntityType.file) {
            throw const FormatException('A source file changed while copying.');
          }
          final output = File('${stage.path}/$name');
          await output.parent.create(recursive: true);
          final writer = await output.open(mode: FileMode.writeOnly);
          try {
            await for (final bytes in input.openRead()) {
              await writer.writeFrom(bytes);
            }
            await writer.flush();
          } finally {
            await writer.close();
          }
        }
      }
      if (!_equal(expected, await _manifest(stage))) {
        throw const FormatException(
          'The copy did not match the original data.',
        );
      }
      await File('${stage.path}/$_marker').writeAsString(token, flush: true);
      if (await FileSystemEntity.type(path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw const FormatException('The destination is already in use.');
      }
      await stage.rename(path);
    } finally {
      try {
        if (await stage.exists()) await stage.delete(recursive: true);
      } on FileSystemException {
        // Never touch the source or a selected directory during cleanup.
      }
    }
  }

  static bool _equal(Map<String, String?> a, Map<String, String?> b) =>
      a.length == b.length &&
      a.entries.every(
        (entry) => b.containsKey(entry.key) && b[entry.key] == entry.value,
      );

  Future<Map<String, String?>> _manifest(Directory dir) async {
    final out = <String, String?>{};
    await for (final item in dir.list(recursive: true, followLinks: false)) {
      final relative = item.path.substring(dir.path.length + 1);
      if (relative == _lock || relative == _marker) continue;
      final type = await FileSystemEntity.type(item.path, followLinks: false);
      if (type == FileSystemEntityType.directory) {
        out[relative] = null;
      } else if (type == FileSystemEntityType.file) {
        out[relative] = (await sha256.bind(File(item.path).openRead()).first)
            .toString();
      } else {
        throw const FormatException(
          'App data contains a link or unsupported file. Nothing was moved.',
        );
      }
    }
    return out;
  }
}
