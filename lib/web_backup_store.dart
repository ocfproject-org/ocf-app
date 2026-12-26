// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'native_backup_record_patch.dart';
import 'imported_learning.dart';
import 'official.dart';
import 'portable_store_access.dart';
import 'quick_play_favorites.dart';
import 'web_backup.dart';

typedef ImportCounts = ({int added, int duplicates, int conflicts});

class WebImportPreview {
  const WebImportPreview._(
    this._backupJson,
    this._baseline,
    this.scope,
    this.counts,
    this.sectionCounts,
  );
  final String _backupJson;
  WebBackup get backup => WebBackup.parse(_backupJson);
  final String _baseline;
  final WebBackupScope scope;
  final ImportCounts counts;
  final Map<WebBackupScope, ImportCounts> sectionCounts;
}

class NativeWebRestoreReview {
  const NativeWebRestoreReview._(this._incoming, this._baseline, this.counts);
  final String _incoming;
  final String _baseline;
  final ImportCounts counts;
}

/// Uncorrelated identifiers used only in local storage or an explicit export.
String newPracticeToken() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

class WebBackupStore {
  const WebBackupStore(this.root);
  final Directory root;
  static const _capacity = 4 * 1024 * 1024;
  static final _writes = <String, Future<void>>{};
  File get _file => File('${root.path}/website-library.json');

  Future<JsonObject> load() =>
      PortableStoreAccess.read(root, () async => (await _snapshot()).state);

  Future<({JsonObject state, List<int>? bytes})> _snapshot() async {
    final type = await FileSystemEntity.type(_file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      return (
        bytes: null,
        state: {
          'schema': 1,
          'records': <Object?>[],
          'flags': <Object?>[],
          'custom': <Object?>[],
          'favorites': <Object?>[],
          'routine': <Object?>[],
          'site': null,
          'smart': null,
        },
      );
    }
    if (type != FileSystemEntityType.file || await _file.length() > _capacity) {
      throw const FormatException(
        'Saved website data is unreadable; nothing changed.',
      );
    }
    final bytes = await _file.readAsBytes();
    final value = jsonDecode(utf8.decode(bytes));
    if (value is! JsonObject ||
        value['schema'] != 1 ||
        ![
          'records',
          'flags',
          'custom',
          'favorites',
          'routine',
        ].every((key) => value[key] is List) ||
        !['site', 'smart'].every(
          (key) =>
              value.containsKey(key) &&
              (value[key] is JsonObject || value[key] == null),
        )) {
      throw const FormatException(
        'Saved website data is unreadable; nothing changed.',
      );
    }
    nativeMorningAffirmations(value);
    nativeTimelineFavorites(value);
    nativeQuickPlayFavorites(value);
    nativePersonalLearnedIds(value);
    return (bytes: bytes, state: value);
  }

  Future<WebImportPreview> preview(WebBackup incoming) async {
    // Do not retain a mutable reference supplied from outside the service.
    final backup = WebBackup.parse(jsonEncode(incoming.payload));
    final current = await load();
    final result = _mergeImport(current, backup, replace: false);
    return WebImportPreview._(
      jsonEncode(backup.payload),
      backupDigest(current),
      backup.scope,
      result.counts,
      Map<WebBackupScope, ImportCounts>.unmodifiable(result.sections),
    );
  }

  Future<NativeWebRestoreReview> reviewNativeRestore(JsonObject state) async {
    final frozen = jsonEncode(state);
    final current = await load();
    final next = _mergeNative(current, jsonDecode(frozen) as JsonObject);
    return NativeWebRestoreReview._(frozen, backupDigest(current), next.counts);
  }

  ({JsonObject state, ImportCounts counts}) _nativeResult(
    NativeWebRestoreReview ticket,
    JsonObject current,
  ) => _mergeNative(current, jsonDecode(ticket._incoming) as JsonObject);

  /// Does not write to the installed library. The combined restore can use
  /// these same validated bytes in its journaled transaction.
  Future<NativeBackupRecordPatch?> prepareNativePatch(
    NativeWebRestoreReview ticket,
  ) async {
    final snapshot = await _snapshot();
    _requireReviewed(ticket._baseline, snapshot.state);
    final result = _nativeResult(ticket, snapshot.state);
    if (canonical(snapshot.state) == canonical(result.state)) return null;
    return NativeBackupRecordPatch(
      record: NativeBackupRecord.websiteLibrary,
      beforeBytes: snapshot.bytes,
      afterBytes: _serialize(result.state),
    );
  }

  Future<ImportCounts> applyNativeRestore(NativeWebRestoreReview ticket) =>
      _apply(ticket._baseline, (current) => _nativeResult(ticket, current));

  static void _requireReviewed(String baseline, JsonObject current) {
    if (backupDigest(current) != baseline) {
      throw const FormatException(
        'Saved items changed. Open the preview again before importing.',
      );
    }
  }

  static List<int> _serialize(JsonObject state) {
    final bytes = utf8.encode(jsonEncode(state));
    if (bytes.length > _capacity) {
      throw const FormatException(
        'The saved website library has reached its size limit.',
      );
    }
    return bytes;
  }

  Future<ImportCounts> apply(WebImportPreview ticket, {bool replace = false}) =>
      _apply(ticket._baseline, (current) {
        final result = _mergeImport(current, ticket.backup, replace: replace);
        return (state: result.state, counts: result.counts);
      });

  /// Native browse flags share the existing offline website-library format
  /// and merge with previously imported data. No website writes are involved.
  Future<void> setBrowseFlag(String subject, String kind, bool enabled) async {
    final flag = <String, Object?>{'subject': subject, 'kind': kind};
    WebBackup.parse(
      jsonEncode({
        'schema': 2,
        'records': <Object?>[],
        'flags': [flag],
      }),
    );
    await PortableStoreAccess.write(
      root,
      () => _write(null, (current) {
        WebBackup.fromNativeLibrary(current);
        final flags = (current['flags'] as List<Object?>)
            .where((item) => canonical(item) != canonical(flag))
            .toList();
        if (enabled) flags.add(flag);
        final next = <String, Object?>{...current, 'flags': flags};
        WebBackup.fromNativeLibrary(next);
        return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
      }),
    );
  }

  /// Create a portable personal line, or update it without changing its ID.
  /// An edit to a missing ID never creates a new record.
  Future<String> saveCustomAffirmation({
    String? id,
    required String text,
    required String category,
  }) async {
    final cleanText = text.trim();
    final cleanCategory = category.trim();
    final provisional = id ?? _newCustomAffirmationId();
    try {
      WebBackup.parse(
        jsonEncode({
          'schema': 3,
          'records': <Object?>[],
          'flags': <Object?>[],
          'affirmations': {
            'custom': [
              {'id': provisional, 'text': cleanText, 'category': cleanCategory},
            ],
            'favorites': <Object?>[],
          },
        }),
      );
    } on FormatException {
      throw const FormatException(
        'Enter an affirmation from 1 to 500 characters and a valid category.',
      );
    }
    var savedId = provisional;
    await _apply(null, (current) {
      WebBackup.fromNativeLibrary(current);
      final rows = (current['custom'] as List).cast<JsonObject>().toList();
      if (id == null) {
        if (rows.length >= 1500) {
          throw const FormatException(
            'The personal affirmation library is full.',
          );
        }
        final ids = rows.map((row) => row['id']).toSet();
        while (ids.contains(savedId)) {
          savedId = _newCustomAffirmationId();
        }
      }
      final index = rows.indexWhere((row) => row['id'] == savedId);
      if (id != null && index < 0) {
        throw const FormatException('This affirmation no longer exists.');
      }
      final item = <String, Object?>{
        'id': savedId,
        'text': cleanText,
        'category': cleanCategory,
      };
      if (index == -1) {
        rows.add(item);
      } else {
        rows[index] = item;
      }
      final next = <String, Object?>{...current, 'custom': rows};
      WebBackup.fromNativeLibrary(next);
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    });
    return savedId;
  }

  /// The calling UI confirms deletion before using this API. Remove only
  /// this line and its own favorite reference in the same transaction.
  Future<void> removeCustomAffirmation(String id) async {
    await _apply(null, (current) {
      WebBackup.fromNativeLibrary(current);
      final custom = (current['custom'] as List).cast<JsonObject>();
      if (!custom.any((row) => row['id'] == id)) {
        throw const FormatException('This affirmation no longer exists.');
      }
      final next = <String, Object?>{
        ...current,
        'custom': custom.where((row) => row['id'] != id).toList(),
        'favorites': (current['favorites'] as List)
            .where((favorite) => favorite != id)
            .toList(),
      };
      if (nativeMorningAffirmations(current) case final morning?) {
        next['nativeMorningAffirmations'] = morning
            .where((selected) => selected != id)
            .toList();
      }
      WebBackup.fromNativeLibrary(next);
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    });
  }

  /// Compare only the routine so an unrelated preference can change safely.
  Future<void> saveRoutine(
    List<JsonObject> baseline,
    List<JsonObject> draft, {
    List<String>? affirmationBaseline,
    List<String>? affirmationDraft,
  }) async {
    final reviewed = canonical(baseline);
    final frozen = jsonDecode(jsonEncode(draft)) as List;
    await _apply(null, (current) {
      if (canonical(current['routine']) != reviewed) {
        throw const FormatException(
          'Your routine changed elsewhere. Reopen the editor before saving.',
        );
      }
      final next = <String, Object?>{...current, 'routine': frozen};
      if (affirmationDraft != null) {
        if (canonical(nativeMorningAffirmations(current)) !=
            canonical(affirmationBaseline)) {
          throw const FormatException(
            'Your morning affirmations changed elsewhere. Reopen the editor before saving.',
          );
        }
        next['nativeMorningAffirmations'] = [...affirmationDraft];
      }
      WebBackup.fromNativeLibrary(next);
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    });
  }

  Future<void> setAffirmationFavorite(String id, bool enabled) async {
    await _apply(null, (current) {
      final favorites = (current['favorites'] as List).toSet();
      if (enabled) {
        favorites.add(id);
      } else {
        favorites.remove(id);
      }
      final next = <String, Object?>{
        ...current,
        'favorites': favorites.toList(),
      };
      WebBackup.fromNativeLibrary(next);
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    });
  }

  Future<void> completePersonalFunction(String id) async {
    nativePersonalLearnedIds({
      'nativePersonalLearned': [id],
    });
    await _apply(null, (current) {
      WebBackup.fromNativeLibrary(current);
      final learned = nativePersonalLearnedIds(current).toSet();
      if (learned.length < 500) learned.add(id);
      final next = {
        ...current,
        'nativePersonalLearned': learned.toList()..sort(),
      };
      WebBackup.fromNativeLibrary(next);
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    });
  }

  /// Clear one Personal Function credit, not recording-specific marks,
  /// imported learning history, optional practice counts, or session data.
  Future<void> clearPersonalFunctionLearned(String id) async {
    nativePersonalLearnedIds({
      'nativePersonalLearned': [id],
    });
    await _apply(null, (current) {
      WebBackup.fromNativeLibrary(current);
      final learned = nativePersonalLearnedIds(current).toSet();
      final next = <String, Object?>{...current};
      if (learned.remove(id)) {
        if (learned.isEmpty) {
          next.remove('nativePersonalLearned');
        } else {
          next['nativePersonalLearned'] = learned.toList()..sort();
        }
      }
      WebBackup.fromNativeLibrary(next);
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    });
  }

  Future<void> setRecordingLearned(OfficialAudio offer, bool enabled) async {
    final mark = nativeLearningMark(offer);
    nativeLearnedRows({
      'nativeLearned': [mark],
    });
    await PortableStoreAccess.write(
      root,
      () => _write(null, (current) {
        WebBackup.fromNativeLibrary(current);
        final key = canonical(mark);
        final rows = nativeLearnedRows(current)
            .where((item) => canonical(item) != key)
            .toList();
        if (enabled) rows.add(mark);
        final next = <String, Object?>{...current};
        if (rows.isEmpty) {
          next.remove('nativeLearned');
        } else {
          next['nativeLearned'] = rows;
        }
        WebBackup.fromNativeLibrary(next);
        return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
      }),
    );
  }

  /// Apply the shipped default only before this installation has a library.
  /// Older versions removed the token on opt-out and did not distinguish an
  /// explicit opt-out from their old default off in an existing library.
  Future<void> initializePracticeCountingDefault() async {
    if (await FileSystemEntity.type(_file.path, followLinks: false) !=
        FileSystemEntityType.notFound)
      return;
    await PortableStoreAccess.write(
      root,
      () => _write(
        null,
        (current) => (
          state: {...current, 'nativePracticeConsent': newPracticeToken()},
          counts: (added: 0, duplicates: 0, conflicts: 0),
        ),
        onlyIfNew: true,
      ),
    );
  }

  Future<void> setPracticeCounting(bool enabled) async {
    await PortableStoreAccess.write(
      root,
      () => _write(
        null,
        (current) {
          WebBackup.fromNativeLibrary(current);
          final next = <String, Object?>{...current};
          if (enabled) {
            next['nativePracticeConsent'] =
                nativePracticeConsent(current) ?? newPracticeToken();
          } else {
            next.remove('nativePracticeConsent');
          }
          return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
        },
        // An explicit Off choice on an otherwise pristine profile must still
        // create the empty library, so a later default can't turn it back on.
        persistMissing: !enabled,
      ),
    );
  }

  Future<void> clearPracticeCounts() async {
    await _apply(null, (current) {
      WebBackup.fromNativeLibrary(current);
      final next = <String, Object?>{...current}
        ..remove('nativePracticeEvents');
      // Do not repopulate history from an earlier in-flight recording.
      if (nativePracticeConsent(current) != null) {
        next['nativePracticeConsent'] = newPracticeToken();
      }
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    });
  }

  /// Save only after the native engine attests that this exact recording
  /// aired from beginning through natural EOF. Learned status is independent
  /// of the optional repeat-listen history; both updates commit together.
  Future<void> completeOfficialPlayback(
    OfficialAudio offer, {
    required String eventId,
    String? consent,
  }) => _saveCompletedPlayback(
    offer,
    eventId: eventId,
    consent: consent,
    markLearned: true,
  );

  /// Practice-count-only updates require the current local generation token.
  Future<void> recordPracticeCompletion(
    OfficialAudio offer, {
    required String eventId,
    required String consent,
  }) => _saveCompletedPlayback(
    offer,
    eventId: eventId,
    consent: consent,
    markLearned: false,
  );

  Future<void> _saveCompletedPlayback(
    OfficialAudio offer, {
    required String eventId,
    required String? consent,
    required bool markLearned,
  }) async {
    final mark = nativeLearningMark(offer);
    final event = <String, Object?>{'id': eventId, 'recording': mark};
    nativePracticeEvents({
      'nativePracticeEvents': [event],
    });
    await _apply(null, (current) {
      WebBackup.fromNativeLibrary(current);
      var next = current;
      if (markLearned) {
        final known = nativeLearnedRows(current).toList();
        if (!known.any((row) => canonical(row) == canonical(mark))) {
          next = {
            ...current,
            'nativeLearned': [...known, mark],
          };
        }
      }
      if (consent != null && nativePracticeConsent(current) == consent) {
        final result = _mergePracticeEvents(next, {
          'nativePracticeEvents': [event],
        });
        WebBackup.fromNativeLibrary(result.state);
        return result;
      }
      WebBackup.fromNativeLibrary(next);
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    });
  }

  Future<List<String>> morningPins() async => nativeMorningPins(await load());

  Future<List<String>> timelineFavorites() async =>
      nativeTimelineFavorites(await load());

  Future<void> setTimelineFavorite(String id, bool favorite) async {
    nativeTimelineFavorites({
      'nativeTimelineFavorites': [id],
    });
    await _apply(null, (current) {
      final ids = nativeTimelineFavorites(current).toSet();
      if (favorite) {
        ids.add(id);
      } else {
        ids.remove(id);
      }
      final next = {...current}..remove('nativeTimelineFavorites');
      if (ids.isNotEmpty) next['nativeTimelineFavorites'] = ids.toList();
      WebBackup.fromNativeLibrary(next);
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    });
  }

  Future<List<QuickPlayFavorite>> quickPlayFavorites() async =>
      nativeQuickPlayFavorites(await load());

  Future<void> saveQuickPlayFavorite(QuickPlayFavorite favorite) =>
      _apply(null, (current) {
        final favorites = {for (final item in nativeQuickPlayFavorites(current)) item.id: item};
        favorites[favorite.id] = favorite;
        final next = {...current, 'nativeQuickPlayFavorites': favorites.values.map((item) => item.toJson()).toList()};
        WebBackup.fromNativeLibrary(next);
        return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
      }).then((_) {});

  Future<void> removeQuickPlayFavorite(String id) =>
      _apply(null, (current) {
        final favorites = nativeQuickPlayFavorites(current).where((item) => item.id != id).toList();
        final next = {...current}..remove('nativeQuickPlayFavorites');
        if (favorites.isNotEmpty) {
          next['nativeQuickPlayFavorites'] = favorites.map((item) => item.toJson()).toList();
        }
        WebBackup.fromNativeLibrary(next);
        return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
      }).then((_) {});

  /// Replacement first commits the new content-addressed recipe, then moves
  /// both kinds of shortcut in one serialized transaction before retiring old.
  Future<void> replaceSavedSessionReferences(String oldId, String newId) async {
    nativeMorningPins({
      'nativeMorningPins': [oldId, newId].toSet().toList(),
    });
    if (oldId == newId) return;
    await _apply(null, (current) {
      final next = {...current};
      for (final (key, original) in [
        ('nativeMorningPins', nativeMorningPins(current)),
        ('nativeTimelineFavorites', nativeTimelineFavorites(current)),
      ]) {
        if (!original.contains(oldId)) continue;
        final ids = {
          for (final id in original)
            if (id != newId) id == oldId ? newId : id,
        };
        next[key] = ids.toList();
      }
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    });
  }

  /// The same settings write removes both references when a saved recipe is
  /// deliberately deleted. Imported-copy journal recovery has an exclusive lease.
  Future<void> removeSavedSessionReferences(
    String id, {
    bool exclusive = false,
  }) async {
    nativeMorningPins({
      'nativeMorningPins': [id],
    });
    ({JsonObject state, ImportCounts counts}) update(JsonObject current) {
      final next = {...current};
      for (final (key, original) in [
        ('nativeMorningPins', nativeMorningPins(current)),
        ('nativeTimelineFavorites', nativeTimelineFavorites(current)),
      ]) {
        if (!original.contains(id)) continue;
        final ids = original.where((value) => value != id).toList();
        next.remove(key);
        if (ids.isNotEmpty) next[key] = ids;
      }
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    }

    if (exclusive) {
      await PortableStoreAccess.writeWithExclusiveLease(
        root,
        () => _write(null, update),
      );
    } else {
      await _apply(null, update);
    }
  }

  /// Only reorder the exact pin list that was shown to the user. Pinning,
  /// removal, and restore use the same serialized settings writer.
  Future<bool> moveMorningPin(
    List<String> displayed,
    String id, {
    required bool earlier,
  }) async {
    final expected = nativeMorningPins({'nativeMorningPins': displayed});
    final from = expected.indexOf(id);
    final to = from + (earlier ? -1 : 1);
    if (from < 0 || to < 0 || to >= expected.length) return false;
    var moved = false;
    await _apply(null, (current) {
      final ids = nativeMorningPins(current);
      final unchanged = (
        state: current,
        counts: (added: 0, duplicates: 0, conflicts: 0),
      );
      if (ids.length != expected.length) return unchanged;
      for (var i = 0; i < ids.length; i++) {
        if (ids[i] != expected[i]) return unchanged;
      }
      ids[from] = ids[to];
      ids[to] = id;
      moved = true;
      return (
        state: {...current, 'nativeMorningPins': ids},
        counts: unchanged.counts,
      );
    });
    return moved;
  }

  Future<void> setMorningPin(String id, bool pinned) =>
      _setMorningPin(id, pinned, exclusive: false);

  Future<void> _setMorningPin(
    String id,
    bool pinned, {
    required bool exclusive,
  }) async {
    nativeMorningPins({
      'nativeMorningPins': [id],
    });
    ({JsonObject state, ImportCounts counts}) update(JsonObject current) {
      final ids = nativeMorningPins(current).toSet();
      if (pinned) {
        ids.add(id);
      } else {
        ids.remove(id);
      }
      if (ids.length > maxNativeMorningPins) {
        throw const FormatException(
          'Remove a My Morning session before adding another.',
        );
      }
      final next = {...current}..remove('nativeMorningPins');
      if (ids.isNotEmpty) next['nativeMorningPins'] = ids.toList();
      return (state: next, counts: (added: 0, duplicates: 0, conflicts: 0));
    }

    if (exclusive) {
      await PortableStoreAccess.writeWithExclusiveLease(
        root,
        () => _write(null, update),
      );
    } else {
      await _apply(null, update);
    }
  }

  Future<ImportCounts> _apply(
    String? baseline,
    ({JsonObject state, ImportCounts counts}) Function(JsonObject) merge,
  ) => PortableStoreAccess.write(root, () => _write(baseline, merge));

  Future<ImportCounts> _write(
    String? baseline,
    ({JsonObject state, ImportCounts counts}) Function(JsonObject) merge, {
    bool onlyIfNew = false,
    bool persistMissing = false,
  }) async {
    final key = await root.resolveSymbolicLinks();
    final previous = _writes[key];
    final done = Completer<void>();
    _writes[key] = done.future;
    try {
      if (previous != null) await previous;
      final snapshot = onlyIfNew || persistMissing ? await _snapshot() : null;
      if (onlyIfNew && snapshot?.bytes != null) {
        return (added: 0, duplicates: 0, conflicts: 0);
      }
      final current = snapshot?.state ?? await load();
      if (baseline != null) _requireReviewed(baseline, current);
      final result = merge(current);
      if ((!persistMissing || snapshot?.bytes != null) &&
          canonical(current) == canonical(result.state)) {
        return result.counts;
      }
      final bytes = _serialize(result.state);
      final stage = await root.createTemp('.website-import-');
      try {
        final file = await File('${stage.path}/library.json')
            .writeAsBytes(bytes, flush: true);
        await file.rename(_file.path);
      } finally {
        try {
          await stage.delete(recursive: true);
        } on FileSystemException {
          // An abandoned staging directory is never used as a library.
        }
      }
      return result.counts;
    } finally {
      if (identical(_writes[key], done.future)) _writes.remove(key);
      done.complete();
    }
  }
}

({
  JsonObject state,
  ImportCounts counts,
  Map<WebBackupScope, ImportCounts> sections,
})
_mergeImport(JsonObject current, WebBackup backup, {required bool replace}) {
  final unified = backup.scope == WebBackupScope.unified;
  if (unified) WebBackup.fromNativeLibrary(current);
  var added = 0, duplicates = 0, conflicts = 0;
  final sections = <WebBackupScope, ImportCounts>{};
  for (final part in backup.sections) {
    final result = _merge(current, part, replace: replace);
    current = result.state;
    final counts = result.counts;
    sections[part.scope] = counts;
    added += counts.added;
    duplicates += counts.duplicates;
    conflicts += counts.conflicts;
  }
  // Stage every scope in memory. A malformed or over-capacity result
  // must never allow another section from the same file to be saved.
  if (unified) WebBackup.fromNativeLibrary(current);
  return (
    state: current,
    counts: (added: added, duplicates: duplicates, conflicts: conflicts),
    sections: sections,
  );
}

({JsonObject state, ImportCounts counts}) _mergeNative(
  JsonObject state,
  JsonObject incoming,
) {
  // A malformed existing store is not a license to overwrite it.
  WebBackup.fromNativeLibrary(state);
  var added = 0, duplicates = 0, conflicts = 0;
  final remap = <Object?, Object?>{};
  final localMorning = nativeMorningAffirmations(state);
  final incomingMorning = nativeMorningAffirmations(incoming);
  final legacyLocalFavorites = (state['favorites'] as List).cast<String>();
  for (final backup in WebBackup.fromNativeLibrary(incoming)) {
    final updated = _merge(
      state,
      backup,
      replace: false,
      affirmationRemap: remap,
    );
    state = updated.state;
    added += updated.counts.added;
    duplicates += updated.counts.duplicates;
    conflicts += updated.counts.conflicts;
  }
  if (incomingMorning != null) {
    final selected = <String>{...?localMorning};
    for (final id in incomingMorning) {
      final mapped = (remap[id] ?? id) as String;
      if (selected.contains(mapped)) {
        duplicates++;
      } else if (selected.length >= 3500) {
        conflicts++;
      } else {
        selected.add(mapped);
        added++;
      }
    }
    if (localMorning == null) {
      for (final id in legacyLocalFavorites) {
        if (selected.length >= 3500) break;
        selected.add(id);
      }
    }
    state = {...state, 'nativeMorningAffirmations': selected.toList()};
  }
  final localMarks = nativeLearnedRows(state).toList();
  final seen = localMarks.map(canonical).toSet();
  for (final item in nativeLearnedRows(incoming)) {
    if (seen.add(canonical(item))) {
      localMarks.add(item);
      added++;
    } else {
      duplicates++;
    }
  }
  if (localMarks.isNotEmpty) state = {...state, 'nativeLearned': localMarks};
  final personal = nativePersonalLearnedIds(state).toSet();
  for (final id in nativePersonalLearnedIds(incoming)) {
    if (personal.contains(id)) {
      duplicates++;
    } else if (personal.length == 500) {
      conflicts++;
    } else {
      personal.add(id);
      added++;
    }
  }
  if (personal.isNotEmpty) {
    state = {...state, 'nativePersonalLearned': personal.toList()..sort()};
  }
  final pins = nativeMorningPins(state).toSet();
  for (final id in nativeMorningPins(incoming)) {
    if (pins.contains(id)) {
      duplicates++;
    } else if (pins.length >= maxNativeMorningPins) {
      conflicts++;
    } else {
      pins.add(id);
      added++;
    }
  }
  if (pins.isNotEmpty) state = {...state, 'nativeMorningPins': pins.toList()};
  final timelineFavorites = nativeTimelineFavorites(state).toSet();
  for (final id in nativeTimelineFavorites(incoming)) {
    if (timelineFavorites.contains(id)) {
      duplicates++;
    } else if (timelineFavorites.length >= maxNativeTimelineFavorites) {
      conflicts++;
    } else {
      timelineFavorites.add(id);
      added++;
    }
  }
  if (timelineFavorites.isNotEmpty) {
    state = {...state, 'nativeTimelineFavorites': timelineFavorites.toList()};
  }

  final quickFavorites = {for (final item in nativeQuickPlayFavorites(state)) item.id: item};
  for (final item in nativeQuickPlayFavorites(incoming)) {
    if (quickFavorites.containsKey(item.id)) {
      duplicates++;
    } else if (quickFavorites.length >= maxQuickPlayFavorites) {
      conflicts++;
    } else {
      quickFavorites[item.id] = item;
      added++;
    }
  }
  if (quickFavorites.isNotEmpty) {
    state = {...state, 'nativeQuickPlayFavorites': quickFavorites.values.map((item) => item.toJson()).toList()};
  }

  final practices = _mergePracticeEvents(state, incoming);
  state = practices.state;
  added += practices.counts.added;
  duplicates += practices.counts.duplicates;
  WebBackup.fromNativeLibrary(state);
  return (
    state: state,
    counts: (added: added, duplicates: duplicates, conflicts: conflicts),
  );
}

({JsonObject state, ImportCounts counts}) _mergePracticeEvents(
  JsonObject state,
  JsonObject incoming,
) {
  var added = 0, duplicates = 0;
  final existing = {
    for (final row in nativePracticeEvents(state)) row['id']: row,
  };
  for (final row in nativePracticeEvents(incoming)) {
    final id = row['id'];
    final prior = existing[id];
    if (prior == null) {
      existing[id] = row;
      added++;
    } else {
      if (canonical(prior) != canonical(row)) _collision();
      duplicates++;
    }
  }
  return (
    state: added == 0
        ? state
        : {...state, 'nativePracticeEvents': existing.values.toList()},
    counts: (added: added, duplicates: duplicates, conflicts: 0),
  );
}

String newPracticeUuid() {
  final digits = newPracticeToken();
  final variant = (8 | (int.parse(digits[16], radix: 16) & 3)).toRadixString(
    16,
  );
  final versioned =
      '${digits.substring(0, 12)}4${digits.substring(13, 16)}$variant${digits.substring(17)}';
  return _uuidFrom(versioned);
}

String _newCustomAffirmationId() => 'custom:${newPracticeUuid()}';

String _uuidFrom(String digest) => [
  digest.substring(0, 8),
  digest.substring(8, 12),
  digest.substring(12, 16),
  digest.substring(16, 20),
  digest.substring(20, 32),
].join('-');

({JsonObject state, ImportCounts counts}) _merge(
  JsonObject old,
  WebBackup backup, {
  required bool replace,
  Map<Object?, Object?>? affirmationRemap,
}) {
  final incoming = backup.payload;
  final next = <String, Object?>{...old};
  var added = 0;
  var duplicate = 0;
  var conflict = 0;
  final key = switch (backup.scope) {
    WebBackupScope.siteSettings => 'site',
    WebBackupScope.smartPlay => 'smart',
    WebBackupScope.privateLibrary => null,
    WebBackupScope.unified => throw StateError(
      'Merge unified sections separately.',
    ),
  };
  if (key != null) {
    if (old[key] == null) {
      next[key] = incoming;
      added++;
    } else if (canonical(old[key]) == canonical(incoming)) {
      duplicate++;
    } else {
      conflict++;
      if (replace) next[key] = incoming;
    }
    return (
      state: next,
      counts: (added: added, duplicates: duplicate, conflicts: conflict),
    );
  }

  List<JsonObject> rows(Object? value) =>
      (value as List<Object?>? ?? []).cast<JsonObject>().toList();
  bool sameIgnoringId(JsonObject a, JsonObject b) =>
      canonical({...a}..remove('id')) == canonical({...b}..remove('id'));

  final learned = rows(old['records']);
  final identities = learned.map(recordIdentity).toSet();
  final recordIds = learned.map((r) => r['id']).toSet();
  for (final r in rows(incoming['records'])) {
    final identity = recordIdentity(r);
    if (!identities.add(identity)) {
      duplicate++;
      continue;
    }
    var id = r['id'];
    if (recordIds.contains(id)) {
      conflict++;
      id = _uuidFrom(backupDigest([id, identity]));
      if (recordIds.contains(id)) _collision();
    } else {
      added++;
    }
    recordIds.add(id);
    learned.add({...r, 'id': id});
  }
  next['records'] = learned;

  final flags = rows(old['flags']);
  final flagKeys = flags.map(canonical).toSet();
  for (final flag in rows(incoming['flags'])) {
    if (flagKeys.add(canonical(flag))) {
      flags.add(flag);
      added++;
    } else {
      duplicate++;
    }
  }
  next['flags'] = flags;

  final custom = {for (final r in rows(old['custom'])) r['id']: r};
  final favorites = (old['favorites'] as List).toSet();
  final affirmations = incoming['affirmations'] as JsonObject?;
  final remap = affirmationRemap ?? <Object?, Object?>{};
  for (final r in rows(affirmations?['custom'])) {
    final original = r['id'];
    var id = original;
    final previous = custom[id];
    final differs = previous != null && !sameIgnoringId(previous, r);
    if (differs) {
      id =
          'custom:${_uuidFrom(backupDigest([original, r['text'], r['category']]))}';
    }
    final target = custom[id];
    if (target != null) {
      if (!sameIgnoringId(target, r)) _collision();
      duplicate++;
    } else {
      custom[id] = {...r, 'id': id};
      if (differs) {
        conflict++;
      } else {
        added++;
      }
    }
    remap[original] = id;
  }
  for (final id in affirmations?['favorites'] as List? ?? []) {
    if (favorites.add(remap[id] ?? id)) {
      added++;
    } else {
      duplicate++;
    }
  }
  next['custom'] = custom.values.toList();
  next['favorites'] = favorites.toList();

  final routine = {for (final r in rows(old['routine'])) r['id']: r};
  for (final r in rows(incoming['routine'])) {
    var id = r['id'];
    final previous = routine[id];
    final differs = previous != null && !sameIgnoringId(previous, r);
    if (differs) id = _uuidFrom(backupDigest(r));
    final target = routine[id];
    if (target != null) {
      if (!sameIgnoringId(target, r)) _collision();
      duplicate++;
    } else {
      routine[id] = {...r, 'id': id};
      if (differs) {
        conflict++;
      } else {
        added++;
      }
    }
  }
  next['routine'] = routine.values.toList();

  if (learned.length > 500 ||
      flags.length > 120 ||
      custom.length > 1500 ||
      favorites.length > 3500 ||
      routine.length > 50) {
    throw const FormatException(
      'This import would exceed the local capacity. Nothing changed.',
    );
  }
  return (
    state: next,
    counts: (added: added, duplicates: duplicate, conflicts: conflict),
  );
}

Never _collision() => throw const FormatException(
  'Two stored items could not be merged safely. Nothing changed.',
);
