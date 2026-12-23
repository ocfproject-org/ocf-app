// SPDX-License-Identifier: Apache-2.0
//
// Unwired data-only generation storage. No source manifest, UI or network.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'official_locale_pack.dart';
import 'portable_store_access.dart';

typedef VerifiedGenerationAudio = bool Function(
  String audioRevision,
  String functionId,
  LocalePackAudio ref,
);

final class LocaleSnapshotInput {
  LocaleSnapshotInput({
    required this.sequence,
    required this.coreRevision,
    required this.audioRevision,
    required Map<String, ({String sha256, Uint8List bytes})> packs,
  }) : packs = Map.unmodifiable({
         for (final entry in packs.entries)
           entry.key: (
             sha256: entry.value.sha256,
             bytes: Uint8List.fromList(entry.value.bytes).asUnmodifiableView(),
           ),
       });

  final int sequence;
  final String coreRevision;
  final String audioRevision;
  final Map<String, ({String sha256, Uint8List bytes})> packs;
}

/// Capture once per screen/request. Search, details, cue presentation and the
/// text reader can then never observe different revisions mid-refresh.
final class OfficialLocaleSnapshot {
  OfficialLocaleSnapshot._(LocaleSnapshotInput input, this._packs)
    : sequence = input.sequence,
      coreRevision = input.coreRevision,
      audioRevision = input.audioRevision;

  final int sequence;
  final String coreRevision;
  final String audioRevision;
  final Map<String, OfficialLocalePack> _packs;

  OfficialLocalePack forLocale(String tag) =>
      _packs[tag] ?? (throw ArgumentError.value(tag, 'locale'));

  Iterable<LocalePackFunction> search(String tag, String query) {
    final needle = query.toLowerCase();
    return forLocale(tag).functions.values.where(
      (function) =>
          function.title.toLowerCase().contains(needle) ||
          function.commands.any(
            (command) => command.cue.toLowerCase().contains(needle),
          ),
    );
  }

  ({String title, LocalePackCommand command})? cue(
    String tag,
    String functionId,
    String commandId,
  ) {
    final function = forLocale(tag).functions[functionId];
    if (function == null) return null;
    for (final command in function.commands) {
      if (command.id == commandId)
        return (title: function.title, command: command);
    }
    return null;
  }
}

/// The caller supplies trusted bundled and verified downloaded input metadata
/// and audio snapshot resolution. Only app-private data is read or written.
/// Production publisher authentication and transport are deliberately absent.
final class OfficialLocaleSnapshotStore {
  OfficialLocaleSnapshotStore({
    required this.root,
    required this.bundled,
    required this.supportedReader,
    required this.verifiedAudio,
  });

  final Directory root;
  final LocaleSnapshotInput bundled;
  final int supportedReader;
  final VerifiedGenerationAudio verifiedAudio;
  static const _locales = ['en-US', 'es', 'pt-BR'];
  static const _maxEnvelopeBytes = 34 * 1024 * 1024;
  static const _maxSequence = 9999999999;
  static final _generation = RegExp(r'^generation-([0-9]{10})\.json$');
  Directory get _folder =>
      Directory('${root.path}/official-locale-snapshots-v1');

  /// Never calls a network API. A truncated/bad cached generation falls back
  /// to an earlier valid generation or the original app bundle.
  Future<OfficialLocaleSnapshot> read() =>
      PortableStoreAccess.read(root, _read);

  /// Write one validated generation to an unused name. A final same-filesystem
  /// rename is the commit point: readers never open temporary entries.
  ///
  /// This assumes the app's existing cross-process managed-library lease. The
  /// portable lease coordinates same-process refresh/backup/read operations.
  Future<OfficialLocaleSnapshot> admit(
    LocaleSnapshotInput input,
  ) => PortableStoreAccess.exclusive(root, () async {
    final current = await _read();
    final next = _validate(input, previous: current);
    final folder = await _checkedFolder(create: true);
    final path = _generationPath(folder, next.sequence);
    if (await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw const FormatException('Locale snapshot generation already exists.');
    }
    final envelope = _encode(input);
    if (envelope.length > _maxEnvelopeBytes) {
      throw const FormatException(
        'Locale snapshot exceeded its storage limit.',
      );
    }
    final stage = await folder.createTemp('.incoming-');
    try {
      final file = await File('${stage.path}/snapshot')
          .writeAsBytes(envelope, flush: true);
      // Verify the same durable bytes before the commit point.
      _validate(_decode(await file.readAsBytes()), previous: current);
      await file.rename(path);
    } finally {
      try {
        await stage.delete(recursive: true);
      } on FileSystemException {
        // Incoming paths are never visible to snapshot readers.
      }
    }
    // Keep the previous known-good generation as a separate file. Only
    // retire older valid or corrupt envelope files in our own namespace.
    try {
      await for (final file in folder.list(followLinks: false)) {
        final sequence = _parseSequence(file);
        if (file is File && sequence != null && sequence < current.sequence) {
          await file.delete();
        }
      }
    } on FileSystemException {
      // A cleanup error must not undo an already committed update.
    }
    return next;
  });

  Future<Directory> _checkedFolder({required bool create}) async {
    final folder = _folder;
    final kind = await FileSystemEntity.type(folder.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound && create) {
      await folder.create();
    } else if (kind != FileSystemEntityType.directory &&
        !(kind == FileSystemEntityType.notFound && !create)) {
      throw const FileSystemException(
        'Unsafe official locale cache directory.',
      );
    }
    return folder;
  }

  Future<OfficialLocaleSnapshot> _read() async {
    final original = _validate(bundled);
    try {
      final folder = await _checkedFolder(create: false);
      if (!await folder.exists()) return original;
      final candidates = <(int, File)>[];
      await for (final file in folder.list(followLinks: false)) {
        final sequence = _parseSequence(file);
        if (file is File && sequence != null && sequence > original.sequence) {
          candidates.add((sequence, file));
          if (candidates.length > 32) return original;
        }
      }
      candidates.sort((a, b) => b.$1.compareTo(a.$1));
      for (final (sequence, file) in candidates) {
        try {
          final size = await file.length();
          if (size < 1 || size > _maxEnvelopeBytes) continue;
          final cached = _decode(await file.readAsBytes());
          if (cached.sequence != sequence) continue;
          return _validate(cached, previous: original);
        } on FormatException {
          continue;
        } on FileSystemException {
          continue;
        }
      }
    } on FileSystemException {
      // The optional cache cannot hide or replace the bundled fallback.
    }
    return original;
  }

  OfficialLocaleSnapshot _validate(
    LocaleSnapshotInput input, {
    OfficialLocaleSnapshot? previous,
  }) {
    if (input.sequence < 1 ||
        input.sequence > _maxSequence ||
        input.packs.length != _locales.length ||
        !_locales.every(input.packs.containsKey)) {
      throw const FormatException('Incomplete locale snapshot generation.');
    }
    final packs = <String, OfficialLocalePack>{};
    for (final tag in _locales) {
      final reference = input.packs[tag]!;
      packs[tag] = OfficialLocalePack.read(
        reference.bytes,
        expectedLocale: tag,
        expectedSequence: input.sequence,
        expectedSha256: reference.sha256,
        expectedCoreRevision: input.coreRevision,
        expectedAudioRevision: input.audioRevision,
        supportedReader: supportedReader,
        resolveOfficialAudio: (id, ref) =>
            verifiedAudio(input.audioRevision, id, ref),
        previous: previous?.forLocale(tag),
      );
    }
    String structure(OfficialLocalePack pack) => jsonEncode([
      for (final function in pack.functions.values)
        [
          function.id,
          [for (final command in function.commands) command.id],
          [
            for (final row in function.transcript)
              [row.commandId, row.sharedBlock],
          ],
        ],
    ]);
    // This data-only lane adds English content for new IDs but does not
    // revise existing English text or timing. Recording availability is
    // independently verified and is not part of this copy comparison.
    String copy(LocalePackFunction function) => jsonEncode([
      function.title,
      [
        for (final command in function.commands)
          [command.id, command.cue, command.spokenCue],
      ],
      [
        for (final row in function.transcript)
          [row.text, row.commandId, row.sharedBlock],
      ],
    ]);
    if (previous != null) {
      final english = packs['en-US']!.functions;
      for (final old in previous.forLocale('en-US').functions.values) {
        if (copy(english[old.id]!) != copy(old)) {
          throw const FormatException(
            'Existing English locale content would change.',
          );
        }
      }
    }
    final canonical = structure(packs['en-US']!);
    if (packs.values.any((pack) => structure(pack) != canonical)) {
      throw const FormatException(
        'Mixed or incomplete locale snapshot structure.',
      );
    }
    return OfficialLocaleSnapshot._(input, Map.unmodifiable(packs));
  }

  static int? _parseSequence(FileSystemEntity entry) => int.tryParse(
    _generation.firstMatch(entry.uri.pathSegments.last)?.group(1) ?? '',
  );

  static String _generationPath(Directory folder, int sequence) =>
      '${folder.path}/generation-${sequence.toString().padLeft(10, '0')}.json';

  static Uint8List _encode(LocaleSnapshotInput input) => Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'sequence': input.sequence,
        'coreRevision': input.coreRevision,
        'audioRevision': input.audioRevision,
        'packs': {
          for (final pack in input.packs.entries)
            pack.key: [pack.value.sha256, base64Encode(pack.value.bytes)],
        },
      }),
    ),
  );

  static LocaleSnapshotInput _decode(Uint8List bytes) {
    const invalid = FormatException(
      'Invalid locale snapshot storage envelope.',
    );
    if (bytes.length > _maxEnvelopeBytes) throw invalid;
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map<String, dynamic> ||
        data.length != 4 ||
        data['sequence'] is! int ||
        data['coreRevision'] is! String ||
        data['audioRevision'] is! String ||
        data['packs'] is! Map<String, dynamic>) {
      throw invalid;
    }
    final raw = data['packs'] as Map<String, dynamic>;
    if (raw.length != _locales.length || !_locales.every(raw.containsKey)) {
      throw invalid;
    }
    final packs = <String, ({String sha256, Uint8List bytes})>{};
    for (final entry in raw.entries) {
      final row = entry.value;
      if (row is! List ||
          row.length != 2 ||
          row[0] is! String ||
          row[1] is! String ||
          (row[1] as String).length >
              4 * ((OfficialLocalePack.maxBytes + 2) ~/ 3)) {
        throw invalid;
      }
      packs[entry.key] = (
        sha256: row[0] as String,
        bytes: base64Decode(row[1] as String),
      );
    }
    return LocaleSnapshotInput(
      sequence: data['sequence'] as int,
      coreRevision: data['coreRevision'] as String,
      audioRevision: data['audioRevision'] as String,
      packs: packs,
    );
  }
}
