// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'media.dart';
import 'portable_store_access.dart';

/// A device appearance choice, not part of a portable session recipe.
abstract interface class AppearanceStore {
  Future<ThemeMode> load();
  Future<void> save(ThemeMode mode);
}

final class LocalAppearanceStore implements AppearanceStore {
  const LocalAppearanceStore({this.root});

  final Directory? root;

  Future<Directory> _root() async => root ?? (await ManagedLibrary.open()).root;

  @override
  Future<ThemeMode> load() async {
    final folder = await _root();
    return PortableStoreAccess.read(folder, () => _load(folder));
  }

  Future<ThemeMode> _load(Directory folder) async {
    final file = File('${folder.path}/appearance-v1.txt');
    if (!await file.exists() || await file.length() > 16) {
      return ThemeMode.system;
    }
    final value = (await file.readAsString()).trim();
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ThemeMode.system,
    );
  }

  @override
  Future<void> save(ThemeMode mode) async {
    final folder = await _root();
    await PortableStoreAccess.write(folder, () => _save(folder, mode));
  }

  Future<void> _save(Directory folder, ThemeMode mode) async {
    await folder.create(recursive: true);
    final temp = await folder.createTemp('.appearance-');
    try {
      final stage = File('${temp.path}/choice');
      await stage.writeAsString('${mode.name}\n', flush: true);
      await stage.rename('${folder.path}/appearance-v1.txt');
    } finally {
      await temp.delete(recursive: true);
    }
  }
}

ThemeData ocfTheme(Brightness brightness, {bool television = false}) {
  final dark = brightness == Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: dark ? const Color(0xff50d8ef) : const Color(0xff007b94),
        brightness: brightness,
      ).copyWith(
        surface: dark ? const Color(0xff050c21) : const Color(0xfff7f9ff),
        onSurface: dark ? const Color(0xfff4f7ff) : const Color(0xff152346),
      );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  if (!television) return base;
  // Make remote focus distinct from hover and selection at TV viewing distance.
  return base.copyWith(focusColor: scheme.primary.withAlpha(110));
}
