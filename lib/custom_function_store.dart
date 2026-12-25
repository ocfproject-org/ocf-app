// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'custom_function_recipe.dart';
import 'portable_store_access.dart';

enum CustomFunctionImportStatus { newIdentity, identical, anotherRevision }

class CustomFunctionImportReview {
  const CustomFunctionImportReview(
    this.recipe,
    this.status,
    this.templateAvailable,
  );
  final CustomFunctionRecipe recipe;
  final CustomFunctionImportStatus status;
  final bool templateAvailable;
}

/// Immutable content-addressed recipes under the caller's managed root.
/// Import review is read-only. Explicit save is separate, and an alternative
/// revision is never made current automatically. Nothing touches official data.
class CustomFunctionRecipeStore {
  CustomFunctionRecipeStore(this.root);
  final Directory root;
  static final _writes = <String, Future<void>>{};
  static const _revisionLimit = 256;

  Directory get _library => Directory('${root.path}/custom-functions');

  Never _invalid() => throw const FormatException(
    'Invalid local custom function recipe store.',
  );

  Future<bool> _directory(Directory directory, {required bool create}) async {
    final type = await FileSystemEntity.type(
      directory.path,
      followLinks: false,
    );
    if (type == FileSystemEntityType.directory) return true;
    if (type != FileSystemEntityType.notFound) _invalid();
    if (!create) return false;
    await directory.create();
    if (await FileSystemEntity.type(directory.path, followLinks: false) !=
        FileSystemEntityType.directory) {
      _invalid();
    }
    return true;
  }

  Directory _function(String id) {
    if (!isCustomFunctionIdentity(id)) _invalid();
    return Directory('${_library.path}/$id');
  }

  File _file(Directory directory, String revision) {
    if (!isCustomFunctionRevision(revision)) _invalid();
    return File('${directory.path}/$revision.json');
  }

  Future<CustomFunctionRecipe> _readFile(
    File file,
    String id,
    String revision,
  ) async {
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await file.length() > customFunctionByteLimit) {
      _invalid();
    }
    final handle = await file.open();
    try {
      final data = await handle.read(customFunctionByteLimit + 1);
      if (data.length > customFunctionByteLimit) _invalid();
      final recipe = CustomFunctionRecipe.decode(utf8.decode(data));
      if (recipe.id != id || recipe.revision != revision) _invalid();
      return recipe;
    } finally {
      await handle.close();
    }
  }

  Future<bool> _exists(Directory directory, String revision) async {
    final type = await FileSystemEntity.type(
      _file(directory, revision).path,
      followLinks: false,
    );
    if (type == FileSystemEntityType.file) return true;
    if (type != FileSystemEntityType.notFound) _invalid();
    return false;
  }

  Future<int> _revisionCount(Directory directory) async {
    var count = 0;
    await for (final entry in directory.list(followLinks: false)) {
      final name = entry.uri.pathSegments.lastWhere((part) => part.isNotEmpty);
      if (!name.endsWith('.json') ||
          !isCustomFunctionRevision(name.substring(0, name.length - 5)) ||
          entry is! File ||
          ++count > _revisionLimit) {
        _invalid();
      }
    }
    return count;
  }

  Future<CustomFunctionImportStatus> _status(
    CustomFunctionRecipe recipe,
  ) async {
    final function = _function(recipe.id);
    if (!await _directory(root, create: false) ||
        !await _directory(_library, create: false) ||
        !await _directory(function, create: false)) {
      return CustomFunctionImportStatus.newIdentity;
    }
    if (await _exists(function, recipe.revision)) {
      final saved = await _readFile(
        _file(function, recipe.revision),
        recipe.id,
        recipe.revision,
      );
      if (saved.encode() != recipe.encode()) _invalid();
      return CustomFunctionImportStatus.identical;
    }
    return (await _revisionCount(function)) == 0
        ? CustomFunctionImportStatus.newIdentity
        : CustomFunctionImportStatus.anotherRevision;
  }

  Future<CustomFunctionImportReview> review(
    String source, {
    CustomFunctionTemplateRef? localTemplate,
  }) => PortableStoreAccess.read(root, () async {
    final recipe = CustomFunctionRecipe.decode(source);
    return CustomFunctionImportReview(
      recipe,
      await _status(recipe),
      localTemplate != null && localTemplate.matches(recipe.template),
    );
  });

  Future<CustomFunctionRecipe> reopen(String id, String revision) =>
      PortableStoreAccess.read(root, () async {
        final function = _function(id);
        final file = _file(function, revision);
        if (!await _directory(root, create: false) ||
            !await _directory(_library, create: false) ||
            !await _directory(function, create: false)) {
          _invalid();
        }
        return _readFile(file, id, revision);
      });

  /// List every immutable saved revision instead of silently selecting one.
  /// Incomplete staging folders from an interrupted save are not recipes.
  Future<List<CustomFunctionRecipe>> list() =>
      PortableStoreAccess.read(root, () async {
        if (!await _directory(root, create: false) ||
            !await _directory(_library, create: false)) {
          return const [];
        }
        final result = <CustomFunctionRecipe>[];
        var identities = 0;
        await for (final entry in _library.list(followLinks: false)) {
          final name = entry.uri.pathSegments.lastWhere(
            (part) => part.isNotEmpty,
          );
          if (name.startsWith('.recipe-stage-') && entry is Directory) continue;
          if (!isCustomFunctionIdentity(name) ||
              entry is! Directory ||
              ++identities > 256) {
            _invalid();
          }
          var count = 0;
          await for (final file in entry.list(followLinks: false)) {
            final filename = file.uri.pathSegments.lastWhere(
              (part) => part.isNotEmpty,
            );
            if (file is! File ||
                !filename.endsWith('.json') ||
                ++count > _revisionLimit ||
                result.length >= 4096) {
              _invalid();
            }
            final revision = filename.substring(0, filename.length - 5);
            if (!isCustomFunctionRevision(revision)) _invalid();
            result.add(await _readFile(file, name, revision));
          }
        }
        result.sort((a, b) {
          final title = a.title.toLowerCase().compareTo(b.title.toLowerCase());
          if (title != 0) return title;
          final id = a.id.compareTo(b.id);
          return id != 0 ? id : a.revision.compareTo(b.revision);
        });
        return List.unmodifiable(result);
      });

  /// Saving another revision requires explicit permission after review.
  /// Identical import is a no-op and cannot erase existing revisions.
  Future<void> save(
    CustomFunctionRecipe recipe, {
    bool allowAnotherRevision = false,
  }) => PortableStoreAccess.write(root, () async {
    if (!await _directory(root, create: false)) _invalid();
    final canonical = await root.resolveSymbolicLinks();
    final previous = _writes[canonical];
    final next = (previous?.onError<Object>((_, _) {}) ?? Future<void>.value())
        .then((_) async {
          final status = await _status(recipe);
          if (status == CustomFunctionImportStatus.identical) return;
          if (status == CustomFunctionImportStatus.anotherRevision &&
              !allowAnotherRevision) {
            throw const FormatException(
              'Review the other revision before saving.',
            );
          }
          final inventory = await list();
          if (inventory.length >= 4096 ||
              (status == CustomFunctionImportStatus.newIdentity &&
                  inventory.map((r) => r.id).toSet().length >= 256 &&
                  !inventory.any((r) => r.id == recipe.id))) {
            _invalid();
          }
          await _directory(_library, create: true);
          final function = _function(recipe.id);
          await _directory(function, create: true);
          if (await _revisionCount(function) >= _revisionLimit) _invalid();
          final destination = _file(function, recipe.revision);
          // A random sibling stage is outside the immutable revision directory.
          final stage = await _library.createTemp('.recipe-stage-');
          try {
            final staged = File('${stage.path}/recipe.json');
            await staged.writeAsString(recipe.encode(), flush: true);
            if (await _exists(function, recipe.revision)) {
              final saved = await _readFile(
                destination,
                recipe.id,
                recipe.revision,
              );
              if (saved.encode() != recipe.encode()) _invalid();
              return;
            }
            await staged.rename(destination.path);
          } finally {
            await stage.delete(recursive: true);
          }
        });
    _writes[canonical] = next;
    try {
      await next;
    } finally {
      if (identical(_writes[canonical], next)) _writes.remove(canonical);
    }
  });
}
