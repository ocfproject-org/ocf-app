// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'engine.dart';
import 'media.dart';
import 'mix.dart';
import 'native_backup_inventory.dart';
import 'native_backup_takes.dart';
import 'personal_takes.dart';
import 'quick_play_favorites.dart';
import 'reminder_backup_payload.dart';
import 'session_artwork.dart';
import 'session_pack.dart';
import 'session_zip.dart';
import 'timeline.dart';
import 'web_backup.dart';
import 'web_backup_store.dart';

typedef BackupAudioProbe = Future<double> Function(String path);

Future<double> probeBackupAudio(String path) =>
    Isolate.run(() => NativeEngine.fileDuration(path, inspect: true));

/// Review only. [stage] and [inventory] come from a successful archive read;
/// the caller retains exclusive ownership of the verified private stage.
/// Missing inputs to an intentionally reference-only recipe are reported, not
/// silently filled or treated as missing declared payloads.
Future<({TakeRestoreReview takes, Set<String> unresolvedMedia, int sessions})>
reviewNativeBackup({
  required Directory stage,
  required NativeBackupInventory inventory,
  required PersonalTakeIndex destinationTakes,
  BackupAudioProbe inspectAudio = probeBackupAudio,
  void Function(int completed, int total)? onAudioProgress,
}) async {
  final files = inventory.entries;
  File file(String path) => File('${stage.path}/$path');
  Never invalid(String part) => throw FormatException('Invalid backup $part.');
  Future<Map<String, Object?>> json(String path) async {
    final data = jsonDecode(await file(path).readAsString());
    if (data is! Map<String, Object?>) invalid('metadata');
    return data;
  }

  if (files.containsKey('appearance-v1.txt') &&
      !{
        'system',
        'light',
        'dark',
      }.contains((await file('appearance-v1.txt').readAsString()).trim()))
    invalid('appearance');

  if (files.containsKey('welcome-v1-dismissed') &&
      !{
        '',
        '1',
      }.contains((await file('welcome-v1-dismissed').readAsString()).trim()))
    invalid('welcome setting');

  if (files.containsKey(ReminderBackupPayload.archivePath)) {
    ReminderBackupPayload.decode(
      await file(ReminderBackupPayload.archivePath).readAsBytes(),
    );
  }

  // These readers use the same schema and limits as the running app.
  final mix = await MixDraft.load(stage);
  final timeline = await TimelineStore(stage).read();
  final websiteState = await WebBackupStore(stage).load();
  WebBackup.fromNativeLibrary(websiteState);

  final atom = RegExp(r'^[A-Za-z0-9_.:-]{1,128}$');
  for (final key in files.keys.where(
    (path) => path.startsWith('smart-play-settings/'),
  )) {
    final data = await json(key);
    if (data.length > 128 ||
        data.entries.any(
          (row) =>
              !atom.hasMatch(row.key) ||
              row.value is! String ||
              !atom.hasMatch(row.value as String),
        )) {
      invalid('Smart Play preferences');
    }
  }

  final audio = <String, LocalAudio>{};
  final byPath = <String, LocalAudio>{};
  final audioMetadata = files.keys
      .where((path) => path.contains('media/') && path.endsWith('.json'))
      .toList();
  var reviewedAudio = 0;
  onAudioProgress?.call(reviewedAudio, audioMetadata.length);
  for (final path in audioMetadata) {
    final item = LocalAudio.fromJson(await json(path));
    final media = path.substring(0, path.length - 5);
    if (media.split('/').last != item.key) invalid('recording identity');
    final duration = await inspectAudio(file(media).path);
    if (!duration.isFinite ||
        duration <= 0 ||
        (item.seconds - duration).abs() > .025) {
      invalid('recording duration');
    }
    final measured = LocalAudio(
      item.sha256,
      item.extension,
      item.title,
      item.role,
      duration,
      item.note,
      null,
      item.origin,
    );
    audio.putIfAbsent(item.key, () => measured);
    byPath[media] = measured;
    onAudioProgress?.call(++reviewedAudio, audioMetadata.length);
  }

  final references = <String>{
    ...?mix?.files.whereType<String>(),
    ...timeline.timeline.sources,
    for (final favorite in nativeQuickPlayFavorites(websiteState))
      ...favorite.mediaKeys,
    for (final block in timeline.presets) ...block.sources,
  };
  // A compiled plan is a reference. Backups never need a media entry for it.
  void includePlans(Iterable<String> keys) {
    for (final key in keys) {
      if (RealtimeFocusAudio.describe(key) case final plan?) audio[key] = plan;
    }
  }
  includePlans(references);
  if (audio.keys.toSet().containsAll(timeline.timeline.sources)) {
    timeline.timeline.resolveDurations(audio);
  }
  for (final block in timeline.presets) {
    if (audio.keys.toSet().containsAll(block.sources))
      block.resolveFrames(audio);
  }

  var sessions = 0;
  for (final path in files.keys.where(
    (path) =>
        path.startsWith('session-packs/') && path.endsWith('/session.json'),
  )) {
    sessions++;
    final prefix = path.substring(0, path.length - 'session.json'.length);
    final data = await json(path);
    final recipe = PackRecipe.decode(data);
    final expected = {for (final key in recipe.included) '${prefix}media/$key'};
    final actual = byPath.keys
        .where((key) => key.startsWith('${prefix}media/'))
        .toSet();
    if (actual.length != expected.length || !actual.containsAll(expected)) {
      invalid('session media');
    }
    final cover = files['$prefix${SessionZip.coverPath}'];
    final declared = data['artwork'];
    if (cover != null || data.containsKey('artwork')) {
      if (cover == null ||
          declared is! Map<String, Object?> ||
          declared['path'] != SessionZip.coverPath ||
          declared['sizeBytes'] != cover.size ||
          declared['sha256'] != cover.hash ||
          cover.size > maxPortableArtwork)
        invalid('session cover');
      await verifyPortableArtwork(
        await file('$prefix${SessionZip.coverPath}').readAsBytes(),
      );
    }
    for (final item in recipe.media) {
      references.add(item.key);
      if (byPath['${prefix}media/${item.key}'] case final measured?
          when (measured.seconds - item.seconds).abs() > .025) {
        invalid('session source duration');
      }
    }
    includePlans(recipe.liveSources);
    if (recipe.timeline case final plan?
        when audio.keys.toSet().containsAll(plan.sources)) {
      plan.resolveDurations(audio);
    }
  }

  final takes = await reviewBackupTakes(
    staged: stage,
    destination: destinationTakes,
  );
  return (
    takes: takes,
    unresolvedMedia: Set.unmodifiable(
      references.difference(audio.keys.toSet()),
    ),
    sessions: sessions,
  );
}
