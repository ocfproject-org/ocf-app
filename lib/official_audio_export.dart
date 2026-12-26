// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/services.dart';

import 'desktop_file_selector.dart';
import 'export_filename.dart';
import 'media.dart';
import 'official.dart';

class OfficialAudioExportResult {
  OfficialAudioExportResult({
    required this.destination,
    required Iterable<String> filenames,
    this.issue,
  }) : filenames = List.unmodifiable(filenames);

  final String destination;
  final List<String> filenames;
  final String? issue;
}

class OfficialAudioExportSourceException extends FormatException {
  const OfficialAudioExportSourceException(super.message);
}

typedef OfficialAudioExportResolver = Future<File?> Function(
  Directory root,
  OfficialAudio recording, {
  required OfficialRecordingFormat format,
});

typedef OfficialCopyProgress = void Function(int completed, int total);

final _assetId = RegExp(r'^asset-[a-f0-9]{64}$');
final _digest = RegExp(r'^[a-f0-9]{64}$');
final _editionTag = RegExp(r'^audio-[0-9]+\.[0-9]+\.[0-9]+$');

/// Copies only verified, local originals of the requested encoding. No network and no
/// saved destination: a person explicitly chooses the folder for each copy.
Future<OfficialAudioExportResult?> exportOfflineOfficialRecordings(
  Directory root,
  Iterable<OfficialAudio> recordings, {
  OfficialRecordingFormat format = OfficialRecordingFormat.mp3,
  OfficialCopyProgress? onProgress,
  Future<String?> Function()? chooseDesktopFolder,
  OfficialAudioExportResolver? resolveSource,
  MethodChannel? nativeExportChannel,
}) async {
  final items = recordings.toList(growable: false);
  if (items.isEmpty || items.length > 512) {
    throw const OfficialAudioExportSourceException(
      'Choose distinct offline official recordings.',
    );
  }
  final availableEncodings = items
      .map((item) => item.encoding(format))
      .toList();
  if (availableEncodings.any((encoding) => encoding == null)) {
    throw OfficialAudioExportSourceException(
      'A selected recording has no verified ${format.label} release file.',
    );
  }
  final encodings = availableEncodings.cast<OfficialRecordingAsset>();
  if (encodings.map((encoding) => encoding.assetId).toSet().length !=
      items.length) {
    throw const OfficialAudioExportSourceException(
      'Choose distinct offline official recordings.',
    );
  }
  final suffix = '.${format.extension}';
  final sources = <File>[];
  final relativePaths = <String>[];
  final rootPath = await root.resolveSymbolicLinks();
  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    final encoding = encodings[i];
    if (!_assetId.hasMatch(encoding.assetId) ||
        !_digest.hasMatch(encoding.sha) ||
        encoding.bytes <= 0 ||
        encoding.bytes > 1024 * 1024 * 1024 ||
        !encoding.filename.endsWith(suffix)) {
      throw const OfficialAudioExportSourceException(
        'An official recording could not be verified.',
      );
    }
    final approved = [
      'official-offline/${encoding.assetId}$suffix',
      if (_editionTag.hasMatch(item.tag) ||
          item.tag == 'audio-0.1.0-a6-20261111')
        'official-editions/${item.tag}/audio/${encoding.assetId}$suffix',
    ];
    try {
      final managed = Directory(rootPath);
      final file = resolveSource == null
          ? await OfficialTransfer.resolveVerifiedOfflineFile(
              managed,
              item,
              format: format,
            )
          : await resolveSource(managed, item, format: format);
      final relative = file == null
          ? null
          : approved
                .where(
                  (path) => _samePath(file.absolute.path, '$rootPath/$path'),
                )
                .firstOrNull;
      // The built-in resolver already verified the full file; an injected
      // resolver only selects a candidate and must still prove its contents.
      if (file == null ||
          relative == null ||
          await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          !_samePath(
            await file.resolveSymbolicLinks(),
            '$rootPath/$relative',
          ) ||
          (resolveSource == null
              ? await file.length() != encoding.bytes
              : !await _matches(file, encoding))) {
        throw OfficialAudioExportSourceException(
          'An offline ${format.label} recording is missing or did not pass verification.',
        );
      }
      sources.add(file);
      relativePaths.add(relative);
    } on FileSystemException {
      throw const OfficialAudioExportSourceException(
        'An offline recording is missing or could not be read.',
      );
    }
  }

  final names = items
      .map((item) {
        final title = officialRecordingExportStem(
          functionId: item.catalogFunctionId,
          title: item.title,
          locale: item.locale,
          voice: item.voice,
          edition: item.edition,
        );
        return switch (format) {
          OfficialRecordingFormat.mp3 => officialMp3ExportFilename(title),
          OfficialRecordingFormat.flac => officialFlacExportFilename(title),
        };
      })
      .toList(growable: false);

  if ((nativeExportChannel != null || Platform.isAndroid || Platform.isIOS || Platform.isMacOS) && chooseDesktopFolder == null) {
    final Map<String, Object?>? raw;
    try {
      raw = await (nativeExportChannel ?? ManagedLibrary.channel).invokeMapMethod<String, Object?>(
        'exportOfflineOfficialAudio',
        {
          'items': [
            for (var i = 0; i < items.length; i++)
              {
                'id': encodings[i].assetId,
                'bytes': encodings[i].bytes,
                'sha256': encodings[i].sha,
                'format': format.extension,
                'name': names[i],
                'relative': relativePaths[i],
              },
          ],
        },
      );
    } on PlatformException catch (error) {
      if (error.code == 'official_export_source') {
        throw const OfficialAudioExportSourceException(
          'An offline recording is missing or could not be verified.',
        );
      }
      rethrow;
    }
    if (raw == null) return null;
    final receipt = OfficialAudioExportResult(
      destination: raw['destination'] as String? ?? 'Selected folder',
      filenames: List<String>.from(raw['filenames'] as List? ?? const []),
      issue: raw['issue'] as String?,
    );
    if (nativeExportChannel != null || Platform.isIOS || Platform.isMacOS) {
      if (receipt.filenames.length > items.length ||
          receipt.filenames.map((name) => name.toLowerCase()).toSet().length != receipt.filenames.length ||
          receipt.filenames.any((name) => !name.endsWith(suffix) || name.contains(RegExp(r'[/\\\x00-\x1f\x7f]'))) ||
          (receipt.issue == null && receipt.filenames.length != items.length)) {
        throw const FormatException('The copied recordings could not be verified.');
      }
    }
    onProgress?.call(receipt.filenames.length, items.length);
    return receipt;
  }

  final chosen =
      await (chooseDesktopFolder?.call() ??
          desktopFileSelector().getDirectoryPathWithOptions(
            const FileDialogOptions(),
          ));
  if (chosen == null) return null;
  final folder = Directory(await Directory(chosen).resolveSymbolicLinks());
  if (_inside(folder.path, rootPath)) {
    throw const FormatException('Choose a folder outside the app library.');
  }
  onProgress?.call(0, items.length);
  final existing = <String>{};
  await for (final entity in folder.list(followLinks: false)) {
    existing.add(_basename(entity.path).toLowerCase());
  }
  final copied = <String>[];
  for (var i = 0; i < items.length; i++) {
    File? owned;
    try {
      for (var candidate = 1; candidate <= 10000; candidate++) {
        final name = candidate == 1
            ? names[i]
            : '${names[i].substring(0, names[i].length - suffix.length)} ($candidate)$suffix';
        if (!existing.add(name.toLowerCase())) continue;
        final target = File('${folder.path}/$name');
        try {
          await target.create(exclusive: true);
          owned = target;
          break;
        } on PathExistsException {
          continue;
        }
      }
      if (owned == null)
        throw const FileSystemException('No available export name.');
      final output = await owned.open(mode: FileMode.writeOnly);
      try {
        var copiedBytes = 0;
        await for (final chunk in sources[i].openRead()) {
          copiedBytes += chunk.length;
          if (copiedBytes > encodings[i].bytes) {
            throw const FormatException(
              'Offline source changed during export.',
            );
          }
          await output.writeFrom(chunk);
        }
        await output.flush();
      } finally {
        await output.close();
      }
      if (!await _matches(owned, encodings[i])) {
        throw const FormatException('Copied recording could not be verified.');
      }
      copied.add(_basename(owned.path));
    } catch (_) {
      try {
        await owned?.delete();
      } on FileSystemException {
        return OfficialAudioExportResult(
          destination: folder.path,
          filenames: copied,
          issue: 'The copy stopped. An incomplete recording may remain in the selected folder.',
        );
      }
      return OfficialAudioExportResult(
        destination: folder.path,
        filenames: copied,
        issue: 'The copy stopped. Check the offline recording, folder access, and available space.',
      );
    }
    onProgress?.call(copied.length, items.length);
  }
  return OfficialAudioExportResult(destination: folder.path, filenames: copied);
}

String _basename(String path) => path.split(Platform.pathSeparator).last;
String _pathKey(String path) =>
    Platform.isWindows ? path.replaceAll('/', '\\').toLowerCase() : path;
bool _samePath(String a, String b) => _pathKey(a) == _pathKey(b);
bool _inside(String candidate, String parent) {
  final directory = _pathKey(parent);
  return _samePath(candidate, parent) ||
      _pathKey(candidate).startsWith(
        directory.endsWith(Platform.pathSeparator)
            ? directory
            : '$directory${Platform.pathSeparator}',
      );
}

Future<bool> _matches(File file, OfficialRecordingAsset asset) async =>
    await file.length() == asset.bytes &&
    (await sha256.bind(file.openRead()).first).toString() == asset.sha;
