// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'media.dart';
import 'portable_store_access.dart';

enum DirectUpdatePreference { automaticallyCheck, showNotifications }

typedef DirectUpdatePreferences = ({
  bool automaticallyCheck,
  bool showNotifications,
});

abstract interface class DirectUpdatePreferenceStore {
  Future<DirectUpdatePreferences> load();
  Future<void> set(DirectUpdatePreference preference, bool enabled);
}

typedef DirectUpdateHistory = ({DateTime? attemptedAt, int seenBuild});

abstract interface class DirectUpdateHistoryStore {
  Future<DirectUpdateHistory> loadHistory();
  Future<void> recordAttempt(DateTime value);
  Future<void> recordSeenBuild(int build);
}

/// Separate app-local flags. Neither flag is imported from an update receipt.
final class LocalDirectUpdatePreferenceStore
    implements DirectUpdatePreferenceStore, DirectUpdateHistoryStore {
  const LocalDirectUpdatePreferenceStore({this.root});

  final Directory? root;

  Future<Directory> _root() async => root ?? (await ManagedLibrary.open()).root;

  File _file(Directory root, DirectUpdatePreference preference) =>
      File('${root.path}/direct-updates-${preference.name}-v1.txt');

  @override
  Future<DirectUpdatePreferences> load() async {
    final root = await _root();
    return PortableStoreAccess.read(root, () async {
      Future<bool> read(DirectUpdatePreference preference) async {
        final file = _file(root, preference);
        if (await FileSystemEntity.type(file.path, followLinks: false) !=
                FileSystemEntityType.file ||
            await file.length() != 2) {
          return false;
        }
        final bytes = await file.readAsBytes();
        return bytes.length == 2 && bytes[0] == 49 && bytes[1] == 10;
      }

      return (
        automaticallyCheck: await read(
          DirectUpdatePreference.automaticallyCheck,
        ),
        showNotifications: await read(DirectUpdatePreference.showNotifications),
      );
    });
  }

  @override
  Future<void> set(DirectUpdatePreference preference, bool enabled) async {
    final root = await _root();
    await _write(root, _file(root, preference), enabled ? '1\n' : '0\n');
  }

  Future<void> _write(Directory root, File target, String text) async {
    await PortableStoreAccess.write(root, () async {
      await root.create(recursive: true);
      final staging = await root.createTemp('.direct-updates-');
      try {
        final value = await File('${staging.path}/value')
            .writeAsString(text, flush: true);
        await value.rename(target.path);
      } finally {
        await staging.delete(recursive: true);
      }
    });
  }

  File _historyFile(Directory root, String key) =>
      File('${root.path}/direct-updates-$key-v1.txt');

  Future<int?> _readInt(File file) async {
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await file.length() > 18)
      return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty ||
        bytes.length > 18 ||
        bytes.any((value) => value < 48 || value > 57))
      return null;
    return int.tryParse(String.fromCharCodes(bytes));
  }

  @override
  Future<DirectUpdateHistory> loadHistory() async {
    final root = await _root();
    return PortableStoreAccess.read(root, () async {
      final stamp = await _readInt(_historyFile(root, 'last-attempt'));
      final seen = await _readInt(_historyFile(root, 'seen-build')) ?? 0;
      return (
        attemptedAt: stamp == null || stamp > 8640000000000000
            ? null
            : DateTime.fromMillisecondsSinceEpoch(stamp, isUtc: true),
        seenBuild: seen > 2100000000 ? 0 : seen,
      );
    });
  }

  @override
  Future<void> recordAttempt(DateTime value) async {
    final root = await _root();
    await _write(
      root,
      _historyFile(root, 'last-attempt'),
      value.millisecondsSinceEpoch.toString(),
    );
  }

  @override
  Future<void> recordSeenBuild(int build) async {
    if (build <= 0 || build > 2100000000) return;
    final root = await _root();
    await _write(root, _historyFile(root, 'seen-build'), build.toString());
  }
}
