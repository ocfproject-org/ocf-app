// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

final class PortableStoreBusy implements Exception {
  const PortableStoreBusy();

  @override
  String toString() =>
      'Saved data is in use. Try again when the current operation finishes.';
}

/// A process-local lease per managed root. Ordinary accesses can overlap;
/// an exclusive backup operation refuses to start while any are in flight.
/// The desktop process lease and Android app sandbox are separate boundaries.
final class PortableStoreAccess {
  static final _roots = <String, _RootLease>{};
  static final _owner = Object();

  static String _key(Directory root) {
    String path;
    try {
      path = root.resolveSymbolicLinksSync();
    } on FileSystemException {
      path = root.absolute.uri.normalizePath().toFilePath();
    }
    if (Platform.isWindows) path = path.replaceAll('\\', '/').toLowerCase();
    return path.replaceFirst(RegExp(r'/+$'), '');
  }

  static Future<T> read<T>(Directory root, Future<T> Function() action) =>
      _ordinary(root, action, read: true);

  static Future<T> write<T>(Directory root, Future<T> Function() action) =>
      _ordinary(root, action, read: false);

  static Future<T> _ordinary<T>(
    Directory root,
    Future<T> Function() action, {
    required bool read,
  }) async {
    final key = _key(root);
    final state = _roots.putIfAbsent(key, _RootLease.new);
    final exclusive = state.exclusive;
    if (exclusive != null) {
      if (read && identical(Zone.current[_owner], exclusive)) return action();
      throw const PortableStoreBusy();
    }
    state.ordinary++;
    try {
      return await action();
    } finally {
      state.ordinary--;
      if (state.ordinary == 0) _roots.remove(key);
    }
  }

  /// Run an explicitly coordinated write inside this root's exclusive lease.
  /// Ordinary writes remain forbidden during every exclusive operation.
  static Future<T> writeWithExclusiveLease<T>(
    Directory root,
    Future<T> Function() action,
  ) async {
    final owner = _roots[_key(root)]?.exclusive;
    if (owner == null || !identical(Zone.current[_owner], owner)) {
      throw const PortableStoreBusy();
    }
    return action();
  }

  static Future<T> exclusive<T>(
    Directory root,
    Future<T> Function() action,
  ) async {
    final key = _key(root);
    final state = _roots.putIfAbsent(key, _RootLease.new);
    if (state.ordinary != 0 || state.exclusive != null) {
      throw const PortableStoreBusy();
    }
    final owner = Object();
    state.exclusive = owner;
    try {
      return await runZoned(action, zoneValues: {_owner: owner});
    } finally {
      _roots.remove(key);
    }
  }
}

final class _RootLease {
  int ordinary = 0;
  Object? exclusive;
}
