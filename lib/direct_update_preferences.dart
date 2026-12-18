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

/// Separate app-local flags. Neither flag is imported from an update receipt.
final class LocalDirectUpdatePreferenceStore
    implements DirectUpdatePreferenceStore {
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
    await PortableStoreAccess.write(root, () async {
      await root.create(recursive: true);
      final staging = await root.createTemp('.direct-updates-');
      try {
        final value = await File('${staging.path}/value')
            .writeAsString(enabled ? '1\n' : '0\n', flush: true);
        await value.rename(_file(root, preference).path);
      } finally {
        await staging.delete(recursive: true);
      }
    });
  }
}
