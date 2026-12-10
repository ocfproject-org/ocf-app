// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'media.dart';
import 'portable_store_access.dart';
import 'stereo_check.dart';

abstract interface class StereoPromptStore {
  Future<bool> isDismissed();
  Future<bool> recordPlayed(StereoChannel channel);
  Future<void> dismiss();
}

/// This preference belongs to the local listening setup. It has no timestamps
/// or recording metadata and is not included in portable backup exports.
final class LocalStereoPromptStore implements StereoPromptStore {
  const LocalStereoPromptStore({this.root});

  final Directory? root;
  Future<Directory> _root() async => root ?? (await ManagedLibrary.open()).root;

  static const _prefix = 'stereo-prompt-v1';

  File _marker(Directory root, String key) =>
      File('${root.path}/$_prefix-$key');

  Future<bool> _exists(File file) async =>
      await FileSystemEntity.type(file.path, followLinks: false) ==
      FileSystemEntityType.file;

  Future<bool> _isDismissed(Directory root) async =>
      await _exists(_marker(root, 'hidden')) ||
      await _exists(_marker(root, StereoChannel.left.name)) &&
          await _exists(_marker(root, StereoChannel.right.name));

  @override
  Future<bool> isDismissed() async {
    final folder = await _root();
    return PortableStoreAccess.read(folder, () => _isDismissed(folder));
  }

  @override
  Future<bool> recordPlayed(StereoChannel channel) async {
    final folder = await _root();
    return PortableStoreAccess.write(folder, () async {
      if (await _isDismissed(folder)) return true;
      await _remember(folder, channel.name);
      return _isDismissed(folder);
    });
  }

  @override
  Future<void> dismiss() async {
    final folder = await _root();
    await PortableStoreAccess.write(folder, () => _remember(folder, 'hidden'));
  }

  Future<void> _remember(Directory root, String key) async {
    final marker = _marker(root, key);
    if (await _exists(marker)) return;
    await root.create(recursive: true);
    final stage = await root.createTemp('.stereo-prompt-');
    try {
      final file = await File('${stage.path}/marker')
          .writeAsString('1\n', flush: true);
      await file.rename(marker.path);
    } finally {
      await stage.delete(recursive: true);
    }
  }
}
