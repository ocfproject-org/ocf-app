// SPDX-License-Identifier: Apache-2.0
import 'dart:io';
import 'dart:convert';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';

import 'desktop_file_selector.dart';
import 'apple_recipe_files.dart';
import 'export_filename.dart';
import 'export_location.dart';

import 'custom_function_recipe.dart';
import 'media.dart';

/// Existing system document picker contract. Import returns a recipe to review
/// (not a stored or executed recipe); export uses a system Save dialog and
/// includes none of the chosen audio bytes or managed paths.
abstract interface class CustomFunctionFiles {
  Future<CustomFunctionRecipe?> pick(String fileType);
  Future<bool> export(CustomFunctionRecipe recipe, String fileType);
}

class NativeCustomFunctionFiles implements CustomFunctionFiles {
  const NativeCustomFunctionFiles(this.library, {this.appleFiles});
  final AppleRecipeFiles? appleFiles;
  final ManagedLibrary library;

  @override
  Future<CustomFunctionRecipe?> pick(String fileType) async {
    if (appleFiles != null || AppleRecipeFiles.available) {
      final raw = await (appleFiles ?? const AppleRecipeFiles()).pick(
        limit: customFunctionByteLimit,
      );
      return raw == null ? null : CustomFunctionRecipe.decode(raw);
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
        throw const FormatException('Choose a custom function JSON recipe.');
      }
      try {
        if (!name.toLowerCase().endsWith('.json')) {
          throw const FormatException('Choose a custom function JSON recipe.');
        }
        return await readCustomFunctionRecipe(file);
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
      throw const FormatException('Choose a custom function JSON recipe.');
    }
    return readCustomFunctionRecipe(File(selected.path));
  }

  @override
  Future<bool> export(CustomFunctionRecipe recipe, String fileType) async {
    final filename = sessionExportFilename(
      '${recipe.title} - OCF custom function',
      zip: false,
    );
    if (appleFiles != null || AppleRecipeFiles.available) {
      return (appleFiles ?? const AppleRecipeFiles()).export(
        filename,
        recipe.encode(),
        limit: customFunctionByteLimit,
      );
    }
    if (Platform.isAndroid) {
      final parent = await Directory('${library.root.path}/pack-exports')
          .create(recursive: true);
      if (await FileSystemEntity.type(parent.path, followLinks: false) !=
              FileSystemEntityType.directory ||
          !(await parent.resolveSymbolicLinks()).startsWith(
            '${await library.root.resolveSymbolicLinks()}/',
          )) {
        throw const FormatException('Invalid custom function export folder.');
      }
      final stage = await parent.createTemp('custom-function-');
      try {
        final output = File('${stage.path}/$filename');
        await writeCustomFunctionRecipe(output, recipe);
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
    await writeCustomFunctionRecipe(File(selected.path), recipe);
    return true;
  }
}

Future<CustomFunctionRecipe> readCustomFunctionRecipe(File input) async {
  if (await FileSystemEntity.type(input.path, followLinks: false) !=
          FileSystemEntityType.file ||
      await input.length() > customFunctionByteLimit) {
    throw const FormatException('Choose a valid custom function JSON recipe.');
  }
  final handle = await input.open();
  try {
    final bytes = await handle.read(customFunctionByteLimit + 1);
    if (bytes.length > customFunctionByteLimit) {
      throw const FormatException('The custom function recipe is too large.');
    }
    return CustomFunctionRecipe.decode(utf8.decode(bytes));
  } finally {
    await handle.close();
  }
}

Future<void> writeCustomFunctionRecipe(
  File target,
  CustomFunctionRecipe recipe,
) async {
  final bytes = utf8.encode(recipe.encode());
  if (bytes.length > customFunctionByteLimit) {
    throw const FormatException('The custom function recipe is too large.');
  }
  final kind = await FileSystemEntity.type(target.path, followLinks: false);
  if (kind != FileSystemEntityType.notFound &&
      kind != FileSystemEntityType.file) {
    throw const FormatException('The selected export location is unavailable.');
  }
  final stage = await target.parent.createTemp('.ocf-custom-export-');
  try {
    final file = await File('${stage.path}/recipe.json')
        .writeAsBytes(bytes, flush: true);
    await file.rename(target.path);
  } finally {
    await stage.delete(recursive: true);
  }
}
