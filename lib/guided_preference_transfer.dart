// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'energy_bar_audio.dart';
import 'media.dart';
import 'official_focus_beds.dart';
import 'personal_takes.dart';
import 'paths_model.dart';
import 'portable_store_access.dart';
import 'stillwater_labs.dart';
import 'visual_guided_pacing.dart';
import 'visual_practice_centers.dart';
import 'visual_practice_labs.dart';
import 'visual_practice_modules.dart';

const guidedPreferenceMaxBytes = 128 * 1024;
const _format = 'ocf-guided-preferences';

/// Fixed logical IDs, not user-controlled file paths. The first file is the
/// current format; a legacy file counts as occupied and is never overwritten.
final class _Slot {
  const _Slot(this.files, this.limit, this.normalize);
  final List<String> files;
  final int limit;
  final Map<String, Object?> Function(Map<String, Object?>) normalize;
}

Map<String, Object?> _strictCanonical(
  Map<String, Object?> input,
  Map<String, Object?> canonical, {
  int? legacy,
}) {
  final expected = Map<String, Object?>.of(canonical);
  if (legacy != null && input['schema'] == legacy) {
    expected['schema'] = legacy;
    expected.remove('scene');
  }
  // Existing readers deliberately return defaults for malformed state. Do not
  // accidentally accept that fallback as a valid imported personalized state.
  if (jsonEncode(input) != jsonEncode(expected)) {
    throw const FormatException('Invalid guided preference record');
  }
  return canonical;
}

Map<String, Object?> _motion(Map<String, Object?> input) {
  if (input.length != 2 || input['schema'] != 1 || input['reduce'] is! bool) {
    throw const FormatException('Invalid visual motion preference');
  }
  return {'schema': 1, 'reduce': input['reduce']};
}

String _audioFile(VisualAudioScene scene) => switch (scene) {
  VisualAudioScene.energyBar => 'energy-bar',
  VisualAudioScene.stillwater => 'stillwater',
  VisualAudioScene.focusFlight => 'focus-flight',
  VisualAudioScene.conversionBox3D => 'conversion-box-3d',
  VisualAudioScene.paths => 'paths',
};

final _slots = <String, _Slot>{
  'energyBall': _Slot(
    ['visual-practice-labs-v1.json'],
    4096,
    (x) => _strictCanonical(
      x,
      VisualPracticePreferences.decode(jsonEncode(x)).toJson(),
    ),
  ),
  'conversionBox': _Slot(
    ['visual-box-labs-v1.json'],
    4096,
    (x) => _strictCanonical(x, BoxChoices.decode(jsonEncode(x)).toJson()),
  ),
  'rebal': _Slot(
    ['visual-rebal-labs-v2.json', 'visual-rebal-labs-v1.json'],
    4096,
    (x) => _strictCanonical(
      x,
      RebalChoices.decode(jsonEncode(x)).toJson(),
      legacy: 1,
    ),
  ),
  'centers': _Slot(
    ['visual-centers-labs-v2.json', 'visual-centers-labs-v1.json'],
    8192,
    (x) => _strictCanonical(
      x,
      CenterPreferences.decode(jsonEncode(x)).toJson(),
      legacy: 1,
    ),
  ),
  'stillwater': _Slot(
    ['stillwater-appearance-v1.json'],
    4096,
    (x) => StillwaterAppearance.decode(jsonEncode(x)).toJson(),
  ),
  'paths': _Slot(
    ['labs-paths-v1.json'],
    pathsMaxBytes,
    (x) => PathsMap.decode(jsonEncode(x)).toJson(),
  ),
  for (final scene in const ['box', 'trip'])
    'motion.$scene': _Slot(
      ['labs-light-box-$scene-motion-v1.json'],
      256,
      _motion,
    ),
  for (final scene in GuidedPracticeScene.values)
    'pacing.${scene.name}': _Slot(
      ['labs-paced-${scene.name}-v1.json'],
      256,
      (x) => _strictCanonical(
        x,
        jsonDecode(GuidedPracticePacing.decode(jsonEncode(x)).encode())
            as Map<String, Object?>,
      ),
    ),
  for (final scene in VisualAudioScene.values)
    'audio.${scene.name}': _Slot(
      [
        '${_audioFile(scene)}-audio-v2.json',
        '${_audioFile(scene)}-audio-v1.json',
      ],
      1024,
      (x) => EnergyBarAudioPreferences.decode(jsonEncode(x)).toJson(),
    ),
};

/// A bounded export of preference objects only. No raw designs, pictures,
/// recorded content, paths, library titles, user identifiers, or playback phase.
/// The existing dedicated Box design export remains the explicit picture path.
final class GuidedPreferenceBundle {
  GuidedPreferenceBundle._(this._encoded);
  final Map<String, String> _encoded;
  Set<String> get ids => Set.unmodifiable(_encoded.keys);

  static GuidedPreferenceBundle decode(String raw) {
    if (raw.isEmpty || utf8.encode(raw).length > guidedPreferenceMaxBytes) {
      throw const FormatException('Guided preference transfer bounds');
    }
    final x = jsonDecode(raw);
    if (x is! Map<String, Object?> ||
        x.length != 3 ||
        x['format'] != _format ||
        x['version'] is! int ||
        x['version'] != 1 ||
        x['preferences'] is! Map<String, Object?>) {
      throw const FormatException('Unsupported guided preference transfer');
    }
    final rows = x['preferences'] as Map<String, Object?>;
    if (rows.length > _slots.length)
      throw const FormatException('Too many guided preferences');
    final result = <String, String>{};
    for (final e in rows.entries) {
      final slot = _slots[e.key];
      final value = e.value;
      if (slot == null ||
          value is! Map<String, Object?> ||
          utf8.encode(jsonEncode(value)).length > slot.limit) {
        throw const FormatException('Unknown guided preference record');
      }
      result[e.key] = jsonEncode(slot.normalize(value));
    }
    return GuidedPreferenceBundle._(Map.unmodifiable(result));
  }

  String encode() => jsonEncode({
    'format': _format,
    'version': 1,
    'preferences': {
      for (final e in _encoded.entries) e.key: jsonDecode(e.value),
    },
  });
}

enum GuidedTransferStatus {
  newPreference,
  unchanged,
  existingPreference,
  missingAudio,
}

/// A reviewed item does not carry paths or titles. Revalidate all selected
/// items under the exclusive app-owned root lease immediately before import.
final class GuidedTransferReview {
  const GuidedTransferReview(
    this.id,
    this.status, [
    this.missingRoles = const {},
  ]);
  final String id;
  final GuidedTransferStatus status;
  final Set<MediaRole> missingRoles;
}

final class GuidedPreferenceTransfer {
  const GuidedPreferenceTransfer(
    this.library, {
    required this.acceptedTakeKeys,
  });
  final ManagedLibrary library;
  final Set<String> acceptedTakeKeys;
  Directory get _root => library.root;

  Future<File?> _existing(_Slot slot) async {
    for (final name in slot.files) {
      final file = File('${_root.path}/$name');
      final type = await FileSystemEntity.type(file.path, followLinks: false);
      if (type == FileSystemEntityType.notFound) continue;
      if (type != FileSystemEntityType.file ||
          await file.length() > slot.limit) {
        throw const FormatException('Existing guided preference unavailable');
      }
      return file;
    }
    return null;
  }

  Future<String?> _read(_Slot slot) async {
    final file = await _existing(slot);
    if (file == null) return null;
    final value = jsonDecode(await file.readAsString());
    if (value is! Map<String, Object?>)
      throw const FormatException('Invalid existing guide preference');
    return jsonEncode(slot.normalize(value));
  }

  /// Explicit user's export action only; no cross-package discovery or access.
  Future<GuidedPreferenceBundle> snapshot() =>
      PortableStoreAccess.exclusive(_root, () async {
        final rows = <String, Object?>{};
        for (final e in _slots.entries) {
          final value = await _read(e.value);
          if (value != null) rows[e.key] = jsonDecode(value);
        }
        return GuidedPreferenceBundle.decode(
          jsonEncode({'format': _format, 'version': 1, 'preferences': rows}),
        );
      });

  Future<Set<MediaRole>> _missing(
    String raw,
    List<LocalAudio> media,
    List<OfficialFocusBed> official,
    Set<String> takeKeys,
    Map<String, bool> verified,
  ) async {
    final prefs = EnergyBarAudioPreferences.decode(raw);
    final missing = <MediaRole>{};
    final officialKeys = official.map((b) => b.key).toSet();
    for (final pair in [
      (MediaRole.signalBed, prefs.bedKey),
      (MediaRole.narration, prefs.narrationKey),
      (MediaRole.ambience, prefs.ambienceKey),
    ]) {
      final (role, key) = pair;
      if (key == null) continue;
      if (role != MediaRole.narration && RealtimeFocusAudio.available.containsKey(key)) continue;
      final item = media.where((x) => x.key == key).firstOrNull;
      if (item == null ||
          !isVisualAudioChoice(item, role, takeKeys, officialKeys) ||
          (role == MediaRole.ambience && !library.isStandalone(item)) ||
          !item.seconds.isFinite ||
          item.seconds <= 0) {
        missing.add(role);
        continue;
      }
      final file = File(library.pathOf(item));
      final pinned = official.where((b) => b.key == key).firstOrNull;
      // Validate actual managed bytes and reject redirected parents; never
      // fetch external sources or silently substitute a matching title.
      if (!(verified[key] ??= await _verifyManaged(file, item))) {
        missing.add(role);
        continue;
      }
      if (role == MediaRole.signalBed &&
          pinned != null &&
          (await file.length() != pinned.bytes ||
              (item.seconds - pinned.seconds).abs() > .005 ||
              (item.role == MediaRole.ambience && !library.isStandalone(item))))
        missing.add(role);
    }
    return Set.unmodifiable(missing);
  }

  Future<bool> _verifyManaged(File file, LocalAudio item) async {
    try {
      String normalized(String p) =>
          Platform.isWindows ? p.replaceAll('\\', '/').toLowerCase() : p;
      final before = await file.stat();
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
              FileSystemEntityType.file ||
          before.type != FileSystemEntityType.file ||
          before.size <= 0 ||
          before.size > ManagedLibrary.maxBytes ||
          normalized(await file.resolveSymbolicLinks()) !=
              normalized(file.absolute.path))
        return false;
      final digest = await sha256.bind(file.openRead()).first;
      final after = await file.stat();
      return digest.toString() == item.sha256 &&
          after.type == before.type &&
          after.size == before.size &&
          after.modified == before.modified &&
          after.changed == before.changed;
    } on FileSystemException {
      return false;
    }
  }

  Future<List<GuidedTransferReview>> review(GuidedPreferenceBundle bundle) =>
      PortableStoreAccess.exclusive(_root, () => _review(bundle));

  Future<List<GuidedTransferReview>> _review(
    GuidedPreferenceBundle bundle,
  ) async {
    final result = <GuidedTransferReview>[];
    final media = bundle.ids.any((id) => id.startsWith('audio.'))
        ? await library.inspect()
        : <LocalAudio>[];
    final hasAudio = bundle.ids.any((id) => id.startsWith('audio.'));
    final official = hasAudio
        ? await visualOfficialBeds()
        : <OfficialFocusBed>[];
    final takeKeys = <String>{
      ...acceptedTakeKeys,
      if (hasAudio) ...(await PersonalTakeIndex(_root).read()).values,
    };
    final verified = <String, bool>{};
    for (final e in bundle._encoded.entries) {
      final slot = _slots[e.key]!;
      String? existing;
      try {
        existing = await _read(slot);
      } catch (_) {
        result.add(
          GuidedTransferReview(e.key, GuidedTransferStatus.existingPreference),
        );
        continue;
      }
      if (existing != null) {
        result.add(
          GuidedTransferReview(
            e.key,
            existing == e.value
                ? GuidedTransferStatus.unchanged
                : GuidedTransferStatus.existingPreference,
          ),
        );
        continue;
      }
      final missing = e.key.startsWith('audio.')
          ? await _missing(e.value, media, official, takeKeys, verified)
          : <MediaRole>{};
      result.add(
        GuidedTransferReview(
          e.key,
          missing.isEmpty
              ? GuidedTransferStatus.newPreference
              : GuidedTransferStatus.missingAudio,
          missing,
        ),
      );
    }
    return List.unmodifiable(result);
  }

  /// Only selected new items; conflicting/legacy/missing references are never
  /// replaced, dropped, remapped, or silently imported as defaults. The user
  /// may add the eligible Library audio independently and review again.
  Future<int> merge(
    GuidedPreferenceBundle bundle,
    Set<String> selected,
  ) => PortableStoreAccess.exclusive(_root, () async {
    if (!bundle.ids.containsAll(selected))
      throw const FormatException('Unknown guided preference selection');
    final available = (await _review(bundle))
        .where((r) => r.status == GuidedTransferStatus.newPreference)
        .map((r) => r.id)
        .toSet();
    if (!available.containsAll(selected))
      throw const FormatException(
        'Guided preference review changed; review again',
      );
    if (selected.isEmpty) return 0;
    final stage = await _root.createTemp('.guided-preference-import-');
    final created = <File>[];
    try {
      for (final id in selected) {
        final slot = _slots[id]!;
        final target = File('${_root.path}/${slot.files.first}');
        if (await _existing(slot) != null)
          throw const FormatException('Guided preference now exists');
        final staged = await File('${stage.path}/${slot.files.first}')
            .writeAsString(bundle._encoded[id]!, flush: true);
        // Exclusive creation prevents even an unexpected concurrent writer
        // from overwriting an ordinary app preference. Cleanup only files
        // constructed here. The existing root lease excludes app operations.
        await target.create(exclusive: true);
        created.add(target);
        await staged.rename(target.path);
      }
      return created.length;
    } catch (_) {
      for (final target in created.reversed) {
        if (await FileSystemEntity.type(target.path, followLinks: false) ==
            FileSystemEntityType.file)
          await target.delete();
      }
      rethrow;
    } finally {
      await stage.delete(recursive: true);
    }
  });
}
