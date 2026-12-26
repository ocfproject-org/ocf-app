// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';

import 'desktop_file_selector.dart';
import 'apple_recipe_files.dart';
import 'export_filename.dart';
import 'export_location.dart';
import 'focus_journey.dart';
import 'focus_journey_store.dart';
import 'media.dart';

/// Existing system document picker contract. Import returns a draft to review
/// (not a stored or executed recipe); export uses a system Save dialog and
/// includes none of the chosen audio bytes or managed paths.
abstract interface class FocusJourneyFiles {
  Future<FocusJourneyDraft?> pick(String fileType);
  Future<bool> export(FocusJourneyDraft draft, String fileType);
}

class NativeFocusJourneyFiles implements FocusJourneyFiles {
  const NativeFocusJourneyFiles(this.library, {this.appleFiles});
  final AppleRecipeFiles? appleFiles;
  final ManagedLibrary library;

  @override
  Future<FocusJourneyDraft?> pick(String fileType) async {
    if (appleFiles != null || AppleRecipeFiles.available) {
      final raw = await (appleFiles ?? const AppleRecipeFiles()).pick(
        limit: focusJourneyMaxBytes,
      );
      return raw == null ? null : FocusJourneyDraft.decode(raw);
    }
    if (Platform.isAndroid) {
      final selected = await ManagedLibrary.channel
          .invokeMapMethod<String, String>('pickSession');
      if (selected == null) return null;
      final path = selected['path'] ?? '';
      final name = selected['name'] ?? '';
      final intake = Directory('${library.root.path}/intake');
      final file = File(path);
      if (!path.startsWith('${intake.path}/') ||
          await FileSystemEntity.type(intake.path, followLinks: false) !=
              FileSystemEntityType.directory ||
          !(await intake.resolveSymbolicLinks()).startsWith(
            '${await library.root.resolveSymbolicLinks()}/',
          ) ||
          await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          !(await file.resolveSymbolicLinks()).startsWith(
            '${await intake.resolveSymbolicLinks()}/',
          )) {
        throw const FormatException('Choose a Focus journey JSON recipe.');
      }
      try {
        if (!name.toLowerCase().endsWith('.json')) {
          throw const FormatException('Choose a Focus journey JSON recipe.');
        }
        return await readFocusJourneyRecipe(file);
      } finally {
        // Exact app-owned picker copy, never the selected document itself.
        await file.delete();
      }
    }
    final selected = await desktopFileSelector().openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: fileType, extensions: ['json']),
      ],
    );
    if (selected == null) return null;
    if (!selected.name.toLowerCase().endsWith('.json')) {
      throw const FormatException('Choose a Focus journey JSON recipe.');
    }
    return readFocusJourneyRecipe(File(selected.path));
  }

  @override
  Future<bool> export(FocusJourneyDraft draft, String fileType) async {
    final filename = sessionExportFilename(
      '${draft.title} - OCF journey',
      zip: false,
    );
    if (appleFiles != null || AppleRecipeFiles.available) {
      return (appleFiles ?? const AppleRecipeFiles()).export(
        filename,
        draft.encode(),
        limit: focusJourneyMaxBytes,
      );
    }
    if (Platform.isAndroid) {
      final parent = await Directory('${library.root.path}/pack-exports')
          .create(recursive: true);
      if (await FileSystemEntity.type(parent.path, followLinks: false) !=
          FileSystemEntityType.directory) {
        throw const FormatException('Invalid journey export folder.');
      }
      final stage = await parent.createTemp('focus-journey-');
      try {
        final output = File('${stage.path}/$filename');
        await writeFocusJourneyRecipe(output, draft);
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
    final selected = await desktopFileSelector().getSaveLocation(
      acceptedTypeGroups: [
        XTypeGroup(label: fileType, extensions: ['json']),
      ],
      options: SaveDialogOptions(
        suggestedName: filename,
        initialDirectory: initial,
      ),
    );
    if (selected == null) return false;
    await writeFocusJourneyRecipe(File(selected.path), draft);
    return true;
  }
}
