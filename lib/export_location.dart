// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';

import 'desktop_file_selector.dart';
import 'media.dart';
import 'storage_action_issue.dart';

enum ExportPicker { android, system }

typedef ExportFolder = ({
  String? label,
  ExportPicker? picker,
  bool custom,
  bool unavailable,
});

class ExportLocation {
  const ExportLocation(this.root, {this.systemPickerOnly = false});
  final bool systemPickerOnly;
  final Directory root;
  bool get supportsPersistentFolder => !systemPickerOnly && !Platform.isIOS && !Platform.isMacOS;
  File get _config => File('${root.path}/export-location.json');

  Directory? get defaultDesktop {
    if (!supportsPersistentFolder) return null;
    final home =
        Platform.environment[Platform.isWindows ? 'USERPROFILE' : 'HOME'];
    if (home == null || home.isEmpty) return null;
    return Directory('$home/Documents/OCF');
  }

  Future<String?> _customDesktop() async {
    if (!await _config.exists()) return null;
    if (await _config.length() > 8192) return null;
    final json = jsonDecode(await _config.readAsString());
    if (json is! Map || json['schemaVersion'] != 1) return null;
    final path = json['folder'];
    if (path is! String || path.length > 4096) return null;
    final absolute = Platform.isWindows
        ? RegExp(r'^(?:[A-Za-z]:[/\\]|\\\\)').hasMatch(path)
        : path.startsWith('/');
    return absolute ? path : null;
  }

  Future<ExportFolder> describe() async {
    if (!supportsPersistentFolder) {
      return (label:null, picker:ExportPicker.system, custom:false, unavailable:false);
    }
    if (Platform.isAndroid) {
      final data = await ManagedLibrary.channel
          .invokeMapMethod<String, Object?>('getExportFolder');
      final label = data?['label'] as String?;
      return (
        label: label,
        picker: label == null ? ExportPicker.android : null,
        custom: label != null,
        unavailable: data?['unavailable'] == true,
      );
    }
    final path = await _customDesktop();
    final label = path ?? defaultDesktop?.path;
    return (
      label: label,
      picker: label == null ? ExportPicker.system : null,
      custom: path != null,
      unavailable: path != null && !await Directory(path).exists(),
    );
  }

  /// Returns whether a folder was selected. Existing folders are not moved.
  Future<bool> choose() async {
    if (!supportsPersistentFolder) return false;
    if (Platform.isAndroid) {
      return await ManagedLibrary.channel.invokeMethod<bool>(
            'chooseExportFolder',
          ) ==
          true;
    }
    final folder = await desktopFileSelector().getDirectoryPathWithOptions(
      FileDialogOptions(initialDirectory: await desktopInitial()),
    );
    if (folder == null) return false;
    await setDesktop(folder);
    return true;
  }

  Future<void> setDesktop(String folder) async {
    if (!supportsPersistentFolder) {
      throw UnsupportedError('Apple exports use a system-selected destination for each operation.');
    }
    if (!await Directory(folder).exists() || folder.length > 4096) {
      throw const StorageActionException(
        StorageActionIssue.targetUnavailable,
        'The selected folder is unavailable.',
      );
    }
    await root.create(recursive: true);
    final stage = await root.createTemp('.export-location-');
    try {
      final file = await File('${stage.path}/new.json').writeAsString(
        jsonEncode({
          'schemaVersion': 1,
          'folder': Directory(folder).absolute.path,
        }),
        flush: true,
      );
      await file.rename(_config.path);
    } finally {
      await stage.delete(recursive: true);
    }
  }

  Future<void> reset() async {
    if (Platform.isAndroid) {
      await ManagedLibrary.channel.invokeMethod<void>('resetExportFolder');
    } else if (await _config.exists()) {
      await _config.delete();
    }
  }

  Future<String?> desktopInitial({bool createDefault = false}) async {
    if (!supportsPersistentFolder) return null;
    try {
      final saved = await _customDesktop();
      if (saved != null && await Directory(saved).exists()) return saved;
      final fallback = defaultDesktop;
      if (fallback != null) {
        if (createDefault) await fallback.create(recursive: true);
        if (await fallback.exists()) return fallback.path;
      }
    } catch (_) {
      // A moved or inaccessible folder must not prevent Save As.
    }
    return null;
  }
}
