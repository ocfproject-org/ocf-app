// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'media.dart';
import 'native_backup_record_patch.dart';
import 'portable_store_access.dart';

final _resource = RegExp(r'^hplus\.[a-z0-9]+(?:[.-][a-z0-9]+)+$');
final _locale = RegExp(r'^[a-z]{2,3}(?:-[a-zA-Z0-9]{2,8}){0,3}$');
final _sha = RegExp(r'^[a-f0-9]{64}$');
final _audio = RegExp(r'^[a-f0-9]{64}\.(wav|flac|mp3)$');

/// Resolved narration identity, not a visible label, spoken cue, or slot name.
/// The resolved OCF fingerprint and the exact personal prompt both matter.
typedef TakePrompt = ({
  String resource,
  String locale,
  String sourceRevision,
  String wordingRevision,
});

TakePrompt personalPrompt({
  required String resource,
  required String locale,
  required String sourceRevision,
  required String wording,
}) => _prompt(
  resource,
  locale,
  sourceRevision,
  sha256.convert(utf8.encode(wording)).toString(),
);

TakePrompt _prompt(Object? key, Object? locale, Object? source, Object? words) {
  if (key is! String ||
      key.length > 160 ||
      !_resource.hasMatch(key) ||
      locale is! String ||
      !_locale.hasMatch(locale) ||
      source is! String ||
      !_sha.hasMatch(source) ||
      words is! String ||
      !_sha.hasMatch(words)) {
    throw const FormatException(
      'Invalid Personal Function narration identity.',
    );
  }
  return (
    resource: key,
    locale: locale,
    sourceRevision: source,
    wordingRevision: words,
  );
}

/// A local index of accepted takes. A composed timeline stores the audio key
/// itself, not an index pointer. Retaking can therefore never rewrite a saved
/// session. Identical file bytes can deduplicate without sharing prompt slots.
typedef AcceptedTake = ({String audio, String? wording});

class PersonalTakeIndex {
  PersonalTakeIndex(this.root);
  final Directory root;
  static const _rowLimit = 2048;
  static const _byteLimit = 1024 * 1024;
  static final _writes = <String, Future<void>>{};
  static bool _matchesWording(TakePrompt key, String wording) =>
      wording.trim().isNotEmpty &&
      wording.length <= 16000 &&
      sha256.convert(utf8.encode(wording)).toString() == key.wordingRevision;

  File get _file => File('${root.path}/personal-accepted-takes.json');

  Future<Map<TakePrompt, String>> read() async => {
    for (final e in (await entries()).entries) e.key: e.value.audio,
  };

  Future<Map<TakePrompt, AcceptedTake>> entries() =>
      PortableStoreAccess.read(root, () async => (await _snapshot()).rows);

  Future<({Map<TakePrompt, AcceptedTake> rows, List<int>? bytes})>
  _snapshot() async {
    final kind = await FileSystemEntity.type(_file.path, followLinks: false);
    if (kind == FileSystemEntityType.notFound)
      return (rows: <TakePrompt, AcceptedTake>{}, bytes: null);
    if (kind != FileSystemEntityType.file ||
        await _file.length() > _byteLimit) {
      throw const FormatException(
        'The local accepted-take index is not valid.',
      );
    }
    final bytes = await _file.readAsBytes();
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map<String, Object?> || data['schemaVersion'] != 1) {
      throw const FormatException(
        'The accepted-take index version is not supported.',
      );
    }
    final rows = data['takes'];
    if (rows is! List<Object?> || rows.length > _rowLimit) {
      throw const FormatException(
        'The local accepted-take index is not valid.',
      );
    }
    final accepted = <TakePrompt, AcceptedTake>{};
    for (final row in rows) {
      if (row is! Map<String, Object?>) {
        throw const FormatException('Invalid accepted voice take.');
      }
      final prompt = _prompt(
        row['resource'],
        row['locale'],
        row['sourceRevision'],
        row['wordingRevision'],
      );
      final file = row['audio'];
      if (file is! String ||
          !_audio.hasMatch(file) ||
          accepted.containsKey(prompt)) {
        throw const FormatException('Invalid or repeated accepted voice take.');
      }
      final wording = row['wording'];
      if (wording != null &&
          (wording is! String || !_matchesWording(prompt, wording))) {
        throw const FormatException(
          'Saved wording does not match its recording.',
        );
      }
      accepted[prompt] = (audio: file, wording: wording as String?);
    }
    return (rows: accepted, bytes: bytes);
  }

  /// Called only after the listener explicitly accepts a verified, saved take.
  /// Unaccepted drafts and rejected saves never write this index.
  Future<void> accept(
    TakePrompt prompt,
    LocalAudio audio, {
    String? wording,
  }) async {
    if (wording != null && !_matchesWording(prompt, wording)) {
      throw const FormatException('The wording does not match this recording.');
    }
    _prompt(
      prompt.resource,
      prompt.locale,
      prompt.sourceRevision,
      prompt.wordingRevision,
    );
    if (audio.role != MediaRole.narration ||
        !_audio.hasMatch(audio.key) ||
        !audio.seconds.isFinite ||
        audio.seconds <= 0) {
      throw const FormatException('Choose a saved narration take.');
    }
    await _edit((rows) async {
      final previousWording = rows[prompt]?.wording;
      rows[prompt] = (audio: audio.key, wording: wording ?? previousWording);
      return true;
    });
  }

  /// Unassign exactly the recording shown for this prompt. A saved timeline
  /// already stores an audio key, so this changes neither it nor its media.
  Future<void> unassign(TakePrompt prompt, {required String expectedAudio}) {
    _prompt(
      prompt.resource,
      prompt.locale,
      prompt.sourceRevision,
      prompt.wordingRevision,
    );
    if (!_audio.hasMatch(expectedAudio)) {
      throw const FormatException('Invalid reusable voice recording identity.');
    }
    return _edit((rows) async {
      if (rows[prompt]?.audio != expectedAudio) {
        throw const FormatException('The accepted recording changed.');
      }
      rows.remove(prompt);
      return true;
    });
  }

  /// Add reviewed missing prompt slots under the same writer as the recorder.
  /// No restore path may overwrite a locally accepted take. Installed payloads
  /// must pass verification before changing even one index entry.
  Future<void> restoreMissing({
    required Map<TakePrompt, AcceptedTake> additions,
    required Map<TakePrompt, AcceptedTake?> expected,
  }) async {
    final incoming = Map<TakePrompt, AcceptedTake>.of(additions);
    final reviewed = Map<TakePrompt, AcceptedTake?>.of(expected);
    if (reviewed.isEmpty && incoming.isEmpty) return;
    await _edit((rows) => _mergeReviewed(rows, incoming, reviewed, root));
  }

  /// Stage index bytes without modifying app data. The media source here is
  /// the verified private backup stage; the combined transaction must still
  /// confirm the merged index's referenced media at the installed destination.
  Future<NativeBackupRecordPatch?> prepareNativePatch({
    required Map<TakePrompt, AcceptedTake> additions,
    required Map<TakePrompt, AcceptedTake?> expected,
    required Directory stagedMedia,
  }) async {
    final incoming = Map<TakePrompt, AcceptedTake>.of(additions);
    final reviewed = Map<TakePrompt, AcceptedTake?>.of(expected);
    final snapshot = await _snapshot();
    if (!await _mergeReviewed(snapshot.rows, incoming, reviewed, stagedMedia))
      return null;
    return NativeBackupRecordPatch(
      record: NativeBackupRecord.acceptedTakes,
      beforeBytes: snapshot.bytes,
      afterBytes: _serialize(snapshot.rows),
    );
  }

  static Future<bool> _mergeReviewed(
    Map<TakePrompt, AcceptedTake> rows,
    Map<TakePrompt, AcceptedTake> incoming,
    Map<TakePrompt, AcceptedTake?> reviewed,
    Directory media,
  ) async {
    if (incoming.keys.any(
      (key) => !reviewed.containsKey(key) || reviewed[key] != null,
    )) {
      throw const FormatException(
        'Only missing reviewed takes can be restored.',
      );
    }
    for (final entry in reviewed.entries) {
      if (rows[entry.key] != entry.value) {
        throw const FormatException(
          'Accepted recordings changed. Review the backup again.',
        );
      }
    }
    final verified = <String>{};
    for (final MapEntry(key: key, value: take) in incoming.entries) {
      _prompt(
        key.resource,
        key.locale,
        key.sourceRevision,
        key.wordingRevision,
      );
      if (take.wording case final words? when !_matchesWording(key, words)) {
        throw const FormatException(
          'Saved wording does not match its recording.',
        );
      }
      if (verified.add(take.audio)) await verifyTakeMedia(media, take.audio);
    }
    rows.addAll(incoming);
    return incoming.isNotEmpty;
  }

  static List<int> _serialize(Map<TakePrompt, AcceptedTake> rows) {
    if (rows.length > _rowLimit) {
      throw const FormatException('The accepted-take index is full.');
    }
    final body = utf8.encode(
      jsonEncode({
        'schemaVersion': 1,
        'takes': [
          for (final MapEntry(key: key, value: item) in rows.entries)
            {
              'resource': key.resource,
              'locale': key.locale,
              'sourceRevision': key.sourceRevision,
              'wordingRevision': key.wordingRevision,
              'audio': item.audio,
              if (item.wording != null) 'wording': item.wording,
            },
        ],
      }),
    );
    if (body.length > _byteLimit) {
      throw const FormatException('The accepted-take index is full.');
    }
    return body;
  }

  Future<void> _edit(
    Future<bool> Function(Map<TakePrompt, AcceptedTake>) change,
  ) => PortableStoreAccess.write(root, () => _write(change));

  Future<void> _write(
    Future<bool> Function(Map<TakePrompt, AcceptedTake>) change,
  ) async {
    await root.create(recursive: true);
    final canonical = await root.resolveSymbolicLinks();
    final previous = _writes[canonical];
    final next = (previous?.onError<Object>((_, _) {}) ?? Future<void>.value())
        .then((_) async {
          final rows = await entries();
          if (!await change(rows)) return;
          final body = _serialize(rows);
          final stage = await root.createTemp('.personal-take-index-');
          try {
            final staged = File('${stage.path}/accepted.json');
            await staged.writeAsBytes(body, flush: true);
            await staged.rename(_file.path);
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
  }
}

// Used both on a private archive stage and immediately before restoring the
// index against installed media. Does not mutate bytes or trust a local path
// taken from the archive.
Future<LocalAudio> verifyTakeMedia(Directory root, String key) async {
  if (!_audio.hasMatch(key)) {
    throw const FormatException('Invalid reusable voice recording identity.');
  }
  final media = Directory('${root.path}/media');
  final audio = File('${media.path}/$key');
  final sidecar = File('${audio.path}.json');
  if (await FileSystemEntity.type(media.path, followLinks: false) !=
          FileSystemEntityType.directory ||
      await FileSystemEntity.type(audio.path, followLinks: false) !=
          FileSystemEntityType.file ||
      await FileSystemEntity.type(sidecar.path, followLinks: false) !=
          FileSystemEntityType.file ||
      await sidecar.length() > 16384) {
    throw const FormatException('A reusable voice recording is missing.');
  }
  final data = jsonDecode(await sidecar.readAsString());
  if (data is! Map<String, Object?>) {
    throw const FormatException('Invalid reusable voice metadata.');
  }
  final record = LocalAudio.fromJson(data);
  final bytes = await audio.length();
  if (record.key != key ||
      record.role != MediaRole.narration ||
      bytes <= 0 ||
      bytes > ManagedLibrary.maxBytes ||
      (await sha256.bind(audio.openRead()).first).toString() != record.sha256) {
    throw const FormatException('A reusable voice recording did not verify.');
  }
  return record;
}
