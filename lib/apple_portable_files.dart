// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:flutter/services.dart';

enum ApplePortableKind { session, artwork }

typedef ApplePortableSelection = ({File file, String name});

/// The Apple native picker returns only a bounded regular copy directly in
/// app-owned intake. Native export accepts only generated app-owned pack files.
class ApplePortableFiles {
  const ApplePortableFiles(this.root);
  final Directory root;
  static const channel = MethodChannel('org.ocfproject.ocf.preview/files');
  static bool get available => Platform.isIOS || Platform.isMacOS;
  static final _name = RegExp(
    r'^ocf-[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}\.(zip|json|png|jpg|jpeg)$',
  );
  Directory get _intake => Directory('${root.path}/apple-transfer-intake');

  Future<ApplePortableSelection?> pick(ApplePortableKind kind) async {
    final picked = await channel.invokeMapMethod<String, String>(
      kind == ApplePortableKind.session ? 'pickSession' : 'pickArtwork',
    );
    if (picked == null) return null;
    const invalid = FormatException(
      'The system picker returned an unexpected file.',
    );
    final path = picked['path'];
    final title = picked['name'];
    if (path == null ||
        !path.startsWith('/') ||
        title == null ||
        title.isEmpty ||
        path.split('/').any((part) => part == '.' || part == '..'))
      throw invalid;
    final file = File(path);
    final name = file.uri.pathSegments.last;
    final ext = name.split('.').last.toLowerCase();
    final expected = kind == ApplePortableKind.session
        ? const ['zip', 'json']
        : const ['png', 'jpg', 'jpeg'];
    if (!_name.hasMatch(name) ||
        !expected.contains(ext) ||
        title.split('.').last.toLowerCase() != ext ||
        await FileSystemEntity.type(_intake.path, followLinks: false) !=
            FileSystemEntityType.directory)
      throw invalid;
    final canonical = await _intake.resolveSymbolicLinks();
    if (await file.parent.resolveSymbolicLinks() != canonical) throw invalid;
    final stage = File('$canonical/$name');
    if (await FileSystemEntity.type(stage.path, followLinks: false) !=
        FileSystemEntityType.file)
      throw invalid;
    final max = kind == ApplePortableKind.artwork
        ? 8 * 1024 * 1024
        : ext == 'json'
        ? 131072
        : 2 * 1024 * 1024 * 1024;
    final bytes = await stage.length();
    if (bytes <= 0 || bytes > max) {
      await stage.delete();
      throw invalid;
    }
    return (file: stage, name: title);
  }

  Future<bool> save(File file) async {
    const invalid = FormatException('The selected export file is unavailable.');
    final parent = Directory('${root.path}/pack-exports');
    final stage = file.parent;
    final name = file.uri.pathSegments.last;
    final ext = name.split('.').last.toLowerCase();
    if (!['json', 'zip', 'flac', 'wav'].contains(ext) ||
        !['session-', 'audio-', 'excerpt-'].any(
          (prefix) => stage.uri.pathSegments
              .where((s) => s.isNotEmpty)
              .last
              .startsWith(prefix),
        ) ||
        await FileSystemEntity.type(parent.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        await FileSystemEntity.type(stage.path, followLinks: false) !=
            FileSystemEntityType.directory ||
        await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await stage.parent.resolveSymbolicLinks() !=
            await parent.resolveSymbolicLinks())
      throw invalid;
    final bytes = await file.length();
    if (bytes <= 0 || bytes > 32 * 1024 * 1024 * 1024) throw invalid;
    return await channel.invokeMethod<bool>('saveSession', {
          'path': file.path,
        }) ==
        true;
  }

  Future<void> recoverAbandoned() async {
    try {
      if (await FileSystemEntity.type(_intake.path, followLinks: false) ==
          FileSystemEntityType.directory) {
        await for (final entry in _intake.list(followLinks: false)) {
          if (entry is File && _name.hasMatch(entry.uri.pathSegments.last)) {
            try {
              await entry.delete();
            } on FileSystemException {
              /* Retry on next cold start. */
            }
          }
        }
      }
    } on FileSystemException {
      /* Normal library startup remains usable. */
    }
    // An interrupted session/clip render may also leave its private export
    // working directory. Never follow links or delete an unrelated entry.
    final exports = Directory('${root.path}/pack-exports');
    try {
      if (await FileSystemEntity.type(exports.path, followLinks: false) !=
          FileSystemEntityType.directory)
        return;
      final owned = RegExp(r'^(session|audio|excerpt)-[a-zA-Z0-9]+$');
      await for (final entry in exports.list(followLinks: false)) {
        if (entry is Directory &&
            owned.hasMatch(
              entry.uri.pathSegments.where((s) => s.isNotEmpty).last,
            )) {
          try {
            await entry.delete(recursive: true);
          } on FileSystemException {
            /* Retry on next launch. */
          }
        }
      }
    } on FileSystemException {
      /* Normal library startup remains usable. */
    }
  }
}
