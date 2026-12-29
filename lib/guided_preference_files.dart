// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';

import 'apple_recipe_files.dart';
import 'desktop_file_selector.dart';
import 'export_location.dart';
import 'guided_preference_transfer.dart';
import 'media.dart';

abstract interface class GuidedPreferenceFiles {
  Future<GuidedPreferenceBundle?> pick(String fileType);
  Future<bool> export(GuidedPreferenceBundle bundle, String fileType);
}

class NativeGuidedPreferenceFiles implements GuidedPreferenceFiles {
  const NativeGuidedPreferenceFiles(this.library);
  final ManagedLibrary library;
  static const filename = 'OCF-guided-preferences.json';
  static bool get available =>
      Platform.isAndroid ||
      Platform.isLinux ||
      Platform.isWindows ||
      AppleRecipeFiles.available;

  Future<GuidedPreferenceBundle> _read(File file) async {
    // Bounded stream read; do not follow a second path after validating size.
    final bytes = <int>[];
    await for (final chunk in file.openRead(0, guidedPreferenceMaxBytes + 1)) {
      bytes.addAll(chunk);
      if (bytes.length > guidedPreferenceMaxBytes)
        throw const FormatException('Guided preference transfer bounds');
    }
    return GuidedPreferenceBundle.decode(utf8.decode(bytes));
  }

  @override
  Future<GuidedPreferenceBundle?> pick(String fileType) async {
    if (AppleRecipeFiles.available) {
      final raw = await const AppleRecipeFiles().pick(
        limit: guidedPreferenceMaxBytes,
      );
      return raw == null ? null : GuidedPreferenceBundle.decode(raw);
    }
    if (Platform.isAndroid) {
      final selected = await ManagedLibrary.channel
          .invokeMapMethod<String, String>('pickSession');
      if (selected == null) return null;
      final file = await library.androidIntakeDocument(
        selected,
        artwork: false,
      );
      try {
        if (!(selected['name'] ?? '').toLowerCase().endsWith('.json'))
          throw const FormatException('Choose guided preference JSON');
        return await _read(file);
      } finally {
        await file.delete();
      }
    }
    final selected = await desktopFileSelector().openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: fileType, extensions: ['json']),
      ],
    );
    if (selected == null) return null;
    if (!selected.name.toLowerCase().endsWith('.json'))
      throw const FormatException('Choose guided preference JSON');
    return _read(File(selected.path));
  }

  @override
  Future<bool> export(GuidedPreferenceBundle bundle, String fileType) async {
    final raw = GuidedPreferenceBundle.decode(bundle.encode()).encode();
    if (AppleRecipeFiles.available)
      return const AppleRecipeFiles().export(
        filename,
        raw,
        limit: guidedPreferenceMaxBytes,
      );
    if (Platform.isAndroid) {
      final parent = await Directory('${library.root.path}/pack-exports')
          .create(recursive: true);
      if (await FileSystemEntity.type(parent.path, followLinks: false) !=
          FileSystemEntityType.directory)
        throw const FormatException('Invalid guide export folder');
      final stage = await parent.createTemp('guided-preferences-');
      try {
        final output = await File('${stage.path}/$filename')
            .writeAsString(raw, flush: true);
        return await ManagedLibrary.channel.invokeMethod<bool>('saveSession', {
              'path': output.path,
            }) ==
            true;
      } finally {
        await stage.delete(recursive: true);
      }
    }
    final initial = await ExportLocation(library.root)
        .desktopInitial(createDefault: true);
    final chosen = await desktopFileSelector().getSaveLocation(
      acceptedTypeGroups: [
        XTypeGroup(label: fileType, extensions: ['json']),
      ],
      options: SaveDialogOptions(
        suggestedName: filename,
        initialDirectory: initial,
      ),
    );
    if (chosen == null) return false;
    await File(chosen.path).writeAsString(raw, flush: true);
    return true;
  }
}
