// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'bed_audition.dart';
import 'audio_source_roles.dart';
import 'audio_sources/personal_audio_details.dart';
import 'personal_takes.dart';
import 'portable_store_access.dart';
import 'l10n/app_localizations.dart';
import 'l10n/playback_copy.dart';
import 'l10n/strings.dart';
import 'local_storage.dart';
import 'media.dart';
import 'official.dart';
import 'official_farfield_presets.dart';
import 'tv_presentation.dart';

class OfficialFocusBed {
  const OfficialFocusBed._(
    this.level,
    this.tag,
    this.bytes,
    this.sha,
    this.seconds, [
    this.preset,
  ]);

  final int level, bytes, seconds;
  final OfficialFarfieldPreset? preset;
  final String tag, sha;
  String get key => '$sha.flac';
  String get title => preset == null
      ? 'Focus $level · Farfield'
      : '${preset!.title} · Farfield';
  String displayTitle(AppLocalizations copy) => preset == null
      ? title
      : '${PlaybackCopy(copy).focusPreset(preset!.id, preset!.title)} · Farfield';

  // A listener may rename a Library copy; never translate their own title.
  String displaySelectionTitle(AppLocalizations copy, String savedTitle) =>
      savedTitle == title ? displayTitle(copy) : savedTitle;

  Uri get url => Uri.https(
    'github.com',
    '/ocfproject-org/open-consciousness-functions-audio/releases/download/'
        '$tag/${preset?.asset ?? 'ocf-focus-$level-farfield.flac'}',
  );

  static List<OfficialFocusBed> decode(String raw) {
    if (raw.length > 65536)
      throw const FormatException('Focus bed catalog is too large.');
    final manifest = jsonDecode(raw);
    if (manifest is! Map ||
        manifest.length != 2 ||
        manifest['schema'] != 1 ||
        manifest['beds'] is! List) {
      throw const FormatException('Invalid Focus bed catalog.');
    }
    final levels = <int>{};
    final result = <OfficialFocusBed>[];
    for (final row in manifest['beds'] as List) {
      if (row is! Map || row.length != 5) {
        throw const FormatException('Invalid Focus bed entry.');
      }
      final level = row['level'],
          tag = row['tag'],
          bytes = row['bytes'],
          sha = row['sha256'],
          seconds = row['seconds'];
      if (level is! int ||
          level < 1 ||
          level > 99 ||
          !levels.add(level) ||
          tag is! String ||
          !RegExp(r'^focus-beds-[0-9]+\.[0-9]+\.[0-9]+$').hasMatch(tag) ||
          bytes is! int ||
          bytes < 1 ||
          bytes > 1073741824 ||
          sha is! String ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(sha) ||
          seconds is! int ||
          seconds < 1 ||
          seconds > 3600) {
        throw const FormatException('Invalid Focus bed entry.');
      }
      result.add(OfficialFocusBed._(level, tag, bytes, sha, seconds));
    }
    result.sort((a, b) => a.level.compareTo(b.level));
    return List.unmodifiable(result);
  }
}

Future<List<OfficialFocusBed>> loadOfficialFocusBeds() async =>
    OfficialFocusBed.decode(
      await rootBundle.loadString('assets/focus/official-beds.json'),
    );

/// Keep the original numbered catalog for offline editions and expose pinned
/// derivatives separately in surfaces that let listeners choose a bed.
Future<List<OfficialFocusBed>> loadQuickPlayFocusBeds() =>
    _loadFocusBedChoices(includeAllPresets: true);

/// Timelines can use derivatives of the existing numbered beds, but the
/// unrelated Quick Play presets remain in their own picker.
Future<List<OfficialFocusBed>> loadTimelineFocusBeds() =>
    _loadFocusBedChoices(includeAllPresets: false);

Future<List<OfficialFocusBed>> _loadFocusBedChoices({
  required bool includeAllPresets,
}) async {
  final focus = await loadOfficialFocusBeds();
  try {
    final raw = await rootBundle.loadString('assets/focus/farfield-presets.json');
    final presets = OfficialFarfieldPreset.decode(raw);
    final numbered = <int, List<OfficialFocusBed>>{
      for (final bed in focus) bed.level: [bed],
    };
    final named = <OfficialFocusBed>[];
    for (final preset in presets) {
      final level = preset.relatedFocusLevel;
      if (!includeAllPresets && !numbered.containsKey(level)) continue;
      // Keep the variant's own asset identity independently of its grouping.
      final bed = OfficialFocusBed._(
        0,
        officialPresetReleaseTag,
        preset.bytes,
        preset.sha,
        OfficialFarfieldPreset.seconds,
        preset,
      );
      if (level == null) {
        named.add(bed);
      } else {
        numbered.putIfAbsent(level, () => []).add(bed);
      }
    }
    final levels = numbered.keys.toList()..sort();
    return List.unmodifiable([
      for (final level in levels) ...numbered[level]!,
      ...named,
    ]);
  } on FormatException {
    return focus;
  } on FlutterError {
    return focus;
  }
}

class OfflineEditionFocusBeds {
  const OfflineEditionFocusBeds(this.library, this.beds);

  final ManagedLibrary library;
  final List<OfficialFocusBed> beds;

  Future<List<OfficialFocusBed>> missing() async {
    final items = await library.list();
    final missing = <OfficialFocusBed>[];
    for (final bed in beds) {
      final item = _findStandaloneBed(library, items, bed);
      if (item == null || !_canUseAsFocusBed(item.role)) {
        missing.add(bed);
        continue;
      }
      try {
        if (await File(library.pathOf(item)).length() != bed.bytes) {
          missing.add(bed);
        }
      } on FileSystemException {
        missing.add(bed);
      }
    }
    return missing;
  }

  Future<int> remainingBytes(Iterable<OfficialFocusBed> pending) async {
    var total = 0;
    for (final bed in pending) {
      total += await OfficialTransfer.pinnedFocusBedRemaining(
        library.root,
        bytes: bed.bytes,
        digest: bed.sha,
      );
    }
    return total;
  }

  Future<LocalAudio> install(
    OfficialFocusBed bed,
    OfficialTransfer transfer,
    void Function(int, int) progress,
  ) => installOfficialFocusBed(library, bed, transfer, progress);
}

typedef SaveOfficialFocusBed = Future<LocalAudio> Function(
  OfficialFocusBed bed,
  OfficialTransfer transfer,
  void Function(int, int) progress,
);

LocalAudio? _findStandaloneBed(
  ManagedLibrary library,
  Iterable<LocalAudio> items,
  OfficialFocusBed bed,
) {
  for (final item in items) {
    if (item.key == bed.key && library.isStandalone(item)) return item;
  }
  return null;
}

bool _canUseAsFocusBed(MediaRole role) =>
    role == MediaRole.signalBed || role == MediaRole.ambience;

String _focusBedRoleConflict(MediaRole role) => switch (role) {
  MediaRole.narration => 'This Library recording is marked Narration and can’t be used as a Focus bed.',
  MediaRole.affirmation => 'This Library recording is marked Affirmation and can’t be used as a Focus bed.',
  MediaRole.completeRecording => 'This Library recording is marked Complete recording and can’t be used as a Focus bed.',
  _ => 'This Library recording can’t be used as a Focus bed.',
};

class OfficialFocusBedRoleConflict extends FormatException {
  OfficialFocusBedRoleConflict(this.bed, this.role)
    : super(_focusBedRoleConflict(role));

  final OfficialFocusBed bed;
  final MediaRole role;

  String display(AppLocalizations copy) =>
      '${bed.displayTitle(copy)}: ${_displayRoleConflict(copy, role)}';
}

bool _sameFileStamp(FileStat a, FileStat b) =>
    a.type == FileSystemEntityType.file && b.type == a.type &&
    a.size == b.size && a.modified == b.modified && a.changed == b.changed;

Future<void> _verifyBedBytes(String path, String digest, {int? bytes}) async {
  final file = File(path);
  final before = await file.stat();
  if (await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.file ||
      before.size <= 0 || before.size > ManagedLibrary.maxBytes ||
      (bytes != null && bytes != before.size)) {
    throw const FormatException(
      'The Library copy changed. Remove it from Library before downloading again.',
    );
  }
  // Content-addressed cached audio may be very large: keep the full digest
  // check, but run the CPU work outside the UI isolate. Never trust only a
  // filename, modification timestamp or length across selection attempts.
  final hash = await Isolate.run(() async =>
      (await sha256.bind(File(path).openRead()).first).toString());
  if (hash != digest || !_sameFileStamp(before, await file.stat()) ||
      await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.file) {
    throw const FormatException(
      'The Library copy changed. Remove it from Library before downloading again.',
    );
  }
}

Future<LocalAudio?> findInstalledOfficialFocusBed(
  ManagedLibrary library,
  OfficialFocusBed bed,
) => PortableStoreAccess.read(library.root, () async {
  final item = await library.readStandaloneByKey(bed.key);
  if (item == null) return null;
  if (!_canUseAsFocusBed(item.role)) {
    throw OfficialFocusBedRoleConflict(bed, item.role);
  }
  await _verifyBedBytes(library.pathOf(item), bed.sha, bytes: bed.bytes);
  final current = await library.readStandaloneByKey(bed.key);
  if (current == null) return null;
  if (!_canUseAsFocusBed(current.role)) {
    throw OfficialFocusBedRoleConflict(bed, current.role);
  }
  return current;
});

/// For an explicit in-picker preview, revalidate actual local bytes and the
/// selected role. Missing catalog sources never trigger a download here.
Future<String> verifyStandaloneBedForAudition(
  ManagedLibrary library, String key, {OfficialFocusBed? pinned, bool signalOnly = false}
) => PortableStoreAccess.read(library.root, () async {
  if (pinned != null && pinned.key != key) {
    throw const FormatException('The installed bed does not match the official entry.');
  }
  final item = await library.readStandaloneByKey(key);
  final accepted = (await PersonalTakeIndex(library.root).entries())
      .values.map((take) => take.audio).toSet();
  bool eligible(LocalAudio audio) => signalOnly
      ? isSignalBed(audio, acceptedTakeKeys: accepted)
      : isGenericBed(audio, acceptedTakeKeys: accepted);
  if (item == null || !eligible(item) ||
      (pinned != null && (item.seconds - pinned.seconds).abs() > .005)) {
    throw const FormatException('This Library recording can’t be used as a Focus bed.');
  }
  final path = library.pathOf(item);
  await _verifyBedBytes(path, item.sha256, bytes: pinned?.bytes);
  final current = await library.readStandaloneByKey(key);
  if (current == null || !eligible(current)) {
    throw const FormatException('This Library recording can’t be used as a Focus bed.');
  }
  return path;
});

Future<LocalAudio> installOfficialFocusBed(
  ManagedLibrary library,
  OfficialFocusBed bed,
  OfficialTransfer transfer,
  void Function(int, int) progress,
) async {
  final key = library.root.absolute.path + '/' + bed.key;
  while (true) {
    final current = _activeFocusBedInstalls[key];
    if (current == null) break;
    if (transfer.cancelled) throw const TransferCancelled();
    // A second screen may need the same file. Its cancellation never stops
    // the first writer, and no second writer touches the partial checkpoint.
    final cancelled = Completer<void>();
    final monitor = Timer.periodic(const Duration(milliseconds: 100), (timer) {
      if (transfer.cancelled) {
        timer.cancel();
        cancelled.complete();
      }
    });
    try {
      await Future.any<void>([current.future, cancelled.future]);
    } finally {
      monitor.cancel();
    }
  }
  if (transfer.cancelled) throw const TransferCancelled();
  final active = Completer<void>();
  _activeFocusBedInstalls[key] = active;
  try {
    // The normal verification reuses the completed file or the checkpoint.
    return await _installOfficialFocusBed(library, bed, transfer, progress);
  } finally {
    _activeFocusBedInstalls.remove(key);
    active.complete();
  }
}

final _activeFocusBedInstalls = <String, Completer<void>>{};

Future<LocalAudio> _installOfficialFocusBed(
  ManagedLibrary library,
  OfficialFocusBed bed,
  OfficialTransfer transfer,
  void Function(int, int) progress,
) async {
  final installed = await findInstalledOfficialFocusBed(library, bed);
  if (transfer.cancelled) throw const TransferCancelled();
  if (installed != null) return installed;
  final intake = await Directory('${library.root.path}/intake')
      .create(recursive: true);
  final temp = await intake.createTemp('focus-bed-');
  try {
    final file = await transfer.resumePinnedFocusBed(
      library.root,
      File('${temp.path}/bed.flac'),
      url: bed.url,
      bytes: bed.bytes,
      digest: bed.sha,
      preset: bed.preset,
      progress: progress,
    );
    final path = file.path;
    final duration = await Isolate.run(() => NativeEngine.fileDuration(path));
    if (!duration.isFinite || (duration - bed.seconds).abs() > .005) {
      throw const FormatException(
        'This device could not verify the Focus bed duration.',
      );
    }
    if (transfer.cancelled) throw const TransferCancelled();
    final item = await library.importFile(
      file,
      '${bed.title}.flac',
      MediaRole.signalBed,preserveTitle:true,
    );
    if (!_canUseAsFocusBed(item.role) || item.key != bed.key) {
      throw const FormatException(
        'The installed bed does not match the official entry.',
      );
    }
    return item;
  } finally {
    await temp.delete(recursive: true);
  }
}

/// App-owned transfer state: leaving a route never owns or cancels the job.
class QuickPresetDownloads extends ChangeNotifier {
  QuickPresetDownloads({bool? android, this.onCompleted, this.bedAudition})
    : _android = android ?? Platform.isAndroid;

  final void Function(String Function(AppLocalizations))? onCompleted;
  final BedAuditionSettings? bedAudition;

  final bool _android;
  OfficialTransfer? _transfer;
  bool _disposed = false;
  AppLocalizations? _notificationCopy;
  VoidCallback? _refreshAndroidCopy;

  void updateNotificationCopy(AppLocalizations copy) {
    if (_disposed || _notificationCopy?.localeName == copy.localeName) return;
    _notificationCopy = copy;
    _refreshAndroidCopy?.call();
  }

  bool get busy => _activeKeys.isNotEmpty;
  final _activeKeys = <String>{};
  final _pending = <({OfficialFocusBed bed, SaveOfficialFocusBed save, AppLocalizations copy})>[];

  List<OfficialFocusBed> get pendingBeds =>
      List.unmodifiable(_pending.map((request) => request.bed));

  bool contains(OfficialFocusBed bed) =>
      _activeKeys.contains(bed.key) ||
      _pending.any((request) => request.bed.key == bed.key);

  void enqueue(OfficialFocusBed bed, SaveOfficialFocusBed save, AppLocalizations copy) {
    if (_disposed || contains(bed)) return;
    if (busy) {
      _pending.add((bed: bed, save: save, copy: copy));
      _changed();
      return;
    }
    unawaited(download([bed], save, copy, batch: false));
  }
  bool backgroundUnavailable = false;
  OfficialFocusBed? current;
  double? progress;
  int position = 0, count = 0;
  int _savedRevision = 0;
  String Function(AppLocalizations)? result;

  String label(AppLocalizations copy) {
    final bed = current;
    if (bed == null) return result?.call(copy) ?? '';
    return progress == 1
        ? copy.quickPresetVerifying(bed.displayTitle(copy), position, count)
        : copy.quickPresetDownloading(bed.displayTitle(copy), position, count);
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void cancel() => _transfer?.cancel();

  void dismissResult() {
    result = null;
    _changed();
  }

  Future<LocalAudio?> download(
    List<OfficialFocusBed> beds,
    SaveOfficialFocusBed save,
    AppLocalizations copy, {
    required bool batch,
  }) async {
    if (_disposed || busy || beds.isEmpty) return null;
    _activeKeys.addAll(beds.map((bed) => bed.key));
    try {
      return await officialCacheAccess.use(
        () => _run(beds, save, copy, batch: batch),
      );
    } on FormatException {
      result = (copy) => copy.quickPresetStorageBusy;
      _changed();
      return null;
    } finally {
      _activeKeys.clear();
      if (!_disposed && _pending.isNotEmpty) {
        final request = _pending.removeAt(0);
        unawaited(download([request.bed], request.save, request.copy, batch: false));
      }
      _changed();
    }
  }

  Future<LocalAudio?> _run(
    List<OfficialFocusBed> beds,
    SaveOfficialFocusBed save,
    AppLocalizations copy, {
    required bool batch,
  }) async {
    if (_disposed || _transfer != null || beds.isEmpty) return null;
    final transfer = OfficialTransfer();
    _transfer = transfer;
    current = beds.first;
    progress = null;
    position = 1;
    count = beds.length;
    result = null;
    backgroundUnavailable = false;
    _changed();
    String? token;
    Timer? monitor;
    var checking = false, interrupted = false;
    Future<bool> running(String value) async =>
        await ManagedLibrary.channel.invokeMethod<bool>(
          'officialPackDownloadServiceRunning', {'token': value},
        ) ?? false;
    Future<void> notifyAndroid() async {
      final value = token;
      if (value == null || transfer.cancelled || _disposed ||
          !identical(_transfer, transfer)) return;
      final notificationCopy = _notificationCopy ?? copy;
      try {
        await ManagedLibrary.channel.invokeMethod<void>(
          'progressOfficialPackDownloadService',
          {
            'token': value,
            'title': notificationCopy.quickPlay,
            'status': label(notificationCopy),
            'percent': progress == null || progress == 1
                ? null : (progress! * 100).floor(),
          },
        );
      } catch (_) {
        // The service monitor handles a stopped transfer.
      }
    }

    _refreshAndroidCopy = () => unawaited(notifyAndroid());
    LocalAudio? last;
    var saved = 0;
    var transferred = 0;
    String Function(AppLocalizations)? completion;
    try {
      if (_android) {
        try {
          final startingCopy = _notificationCopy ?? copy;
          token = await ManagedLibrary.channel.invokeMethod<String>(
            'startOfficialPackDownloadService',
            {'title': startingCopy.quickPlay, 'status': label(startingCopy)},
          );
          if ((_notificationCopy ?? copy).localeName != startingCopy.localeName) {
            unawaited(notifyAndroid());
          }
          var ready = false;
          final value = token;
          if (value != null) {
            for (var i = 0; i < 30 && !transfer.cancelled; i++) {
              if (await running(value)) {
                ready = true;
                break;
              }
              await Future<void>.delayed(const Duration(milliseconds: 100));
            }
            if (ready) {
              monitor = Timer.periodic(const Duration(seconds: 4), (_) async {
                if (checking || !identical(_transfer, transfer) ||
                    transfer.cancelled) return;
                checking = true;
                try {
                  if (await running(value)) return;
                } catch (_) {
                  // Treat a lost Android service as an interruption.
                } finally {
                  checking = false;
                }
                if (identical(_transfer, transfer)) {
                  interrupted = true;
                  transfer.cancel();
                }
              });
            }
          }
          if (!ready) {
            backgroundUnavailable = true;
            _changed();
          }
        } catch (_) {
          backgroundUnavailable = true;
          _changed();
        }
      }
      for (final bed in beds) {
        if (transfer.cancelled) throw const TransferCancelled();
        current = bed;
        position = saved + 1;
        progress = null;
        _changed();
        unawaited(notifyAndroid());
        var hadTransfer = false;
        last = await save(bed, transfer, (received, total) {
          if (total <= 0 || !identical(current, bed)) return;
          if (received > 0) hadTransfer = true;
          final value = (received / total).clamp(0.0, 1.0);
          if (progress == null || value == 1 || (value - progress!) >= .01) {
            progress = value;
            _changed();
            unawaited(notifyAndroid());
          }
        });
        saved++;
        if (hadTransfer) {
          transferred++;
          _savedRevision++;
          _changed();
        }
      }
      if (transferred > 0) {
        final bed = beds.last;
        completion = batch
            ? (copy) => copy.quickPresetBatchSaved(transferred)
            : (copy) => copy.quickPresetSaved(bed.displayTitle(copy));
        if (onCompleted == null) result = completion;
      }
      return last;
    } on TransferCancelled {
      result = interrupted
          ? (copy) => copy.quickPresetPaused
          : (copy) => copy.ofbedCanceled;
      return null;
    } on FormatException catch (e) {
      final bed = current ?? beds.first;
      result = (copy) => '${bed.displayTitle(copy)}: ${_verifiedError(copy, e.message, copy.ofbedDownloadFailed)}';
      return null;
    } catch (_) {
      final bed = current ?? beds.first;
      result = (copy) => interrupted
          ? copy.quickPresetPaused
          : transfer.cancelled
              ? copy.ofbedCanceled
              : '${bed.displayTitle(copy)}: ${copy.ofbedDownloadFailed}';
      return null;
    } finally {
      _refreshAndroidCopy = null;
      monitor?.cancel();
      final value = token;
      if (value != null) {
        try {
          await ManagedLibrary.channel.invokeMethod<void>(
            'stopOfficialPackDownloadService', {'token': value},
          );
        } catch (_) {
          // The service may already be gone.
        }
      }
      transfer.close();
      _transfer = null;
      current = null;
      progress = null;
      backgroundUnavailable = false;
      _changed();
      if (!_disposed && completion != null) onCompleted?.call(completion);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _pending.clear();
    cancel();
    super.dispose();
  }
}

class QuickPresetDownloadStatus extends StatelessWidget {
  const QuickPresetDownloadStatus({
    super.key,
    required this.downloads,
    this.showResult = false,
  });
  final QuickPresetDownloads downloads;
  final bool showResult;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: downloads,
    builder: (context, _) {
      final copy = ocfStrings(context);
      if (!downloads.busy && (!showResult || downloads.result == null)) {
        return const SizedBox.shrink();
      }
      final label = downloads.label(copy);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Semantics(liveRegion: true, child: Text(label))),
              if (!downloads.busy)
                IconButton(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  icon: const Icon(Icons.close),
                  onPressed: downloads.dismissResult,
                ),
            ],
          ),
          if (downloads.busy) ...[
            LinearProgressIndicator(
              value: downloads.progress,
              semanticsLabel: label,
            ),
            for (final bed in downloads.pendingBeds)
              Text(copy.quickPresetQueued(bed.displayTitle(copy))),
            if (downloads.backgroundUnavailable)
              Text(copy.quickPresetForegroundOnly),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: downloads.progress == 1 ? null : downloads.cancel,
                child: Text(copy.ofbedCancel),
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// Open the same verified catalog route directly when it is the only preset
/// destination. Loading and failure stay on that route; Back cancels without
/// selecting, and the existing download/audition ownership is unchanged.
Future<(OfficialFocusBed, LocalAudio)?> pickOfficialFocusBed(
  BuildContext context, {
  required ManagedLibrary library,
  int? level,
  Future<List<OfficialFocusBed>> Function() load = loadOfficialFocusBeds,
  SaveOfficialFocusBed? save,
  bool searchable = false,
  QuickPresetDownloads? quickDownloads,
}) {
  quickDownloads?.bedAudition?.stopCurrent();
  final available = load();
  return Navigator.of(context).push<(OfficialFocusBed, LocalAudio)>(
    MaterialPageRoute(builder: (context) => FutureBuilder(
      future: available,
      builder: (context, snapshot) {
        final choices = snapshot.data?.where(
          (bed) => level == null || bed.level == level,
        ).toList();
        if (choices != null && choices.isNotEmpty) {
          return _FocusBedPicker(
            choices: choices, searchable: searchable,
            quickDownloads: quickDownloads, library: library,
            save: save ?? (bed, transfer, progress) =>
                installOfficialFocusBed(library, bed, transfer, progress),
          );
        }
        final copy = ocfStrings(context);
        return Scaffold(
          appBar: AppBar(title: Text(searchable ? copy.quickPresetPicker : copy.ofbedTitle)),
          body: SafeArea(child: Padding(
            padding: const EdgeInsets.all(16),
            child: snapshot.connectionState == ConnectionState.done
                ? Text(copy.ofbedListError)
                : LinearProgressIndicator(semanticsLabel: copy.ofbedChecking),
          )),
        );
      },
    )),
  );
}

/// Same Presets screen with a personal local section. The nullable official
/// catalog identity stays null for every user-labelled bed; never manufacture
/// a catalog entry, download pin or official Focus status from a filename.
Future<({LocalAudio audio,OfficialFocusBed? bed})?> pickQuickPlayFocusBed(
  BuildContext context,{required ManagedLibrary library,
  Future<List<OfficialFocusBed>> Function() load=loadOfficialFocusBeds,
  QuickPresetDownloads? quickDownloads}) {
  quickDownloads?.bedAudition?.stopCurrent();
  final available=load();
  return Navigator.of(context).push<({LocalAudio audio,OfficialFocusBed? bed})>(MaterialPageRoute(builder:(context)=>FutureBuilder(
    future:available,builder:(context,snapshot){
      final copy=ocfStrings(context);
      if(snapshot.connectionState!=ConnectionState.done)return Scaffold(appBar:AppBar(title:Text(copy.quickPresetPicker)),body:LinearProgressIndicator(semanticsLabel:copy.ofbedChecking));
      return _FocusBedPicker(choices:snapshot.data??const [],searchable:true,quickDownloads:quickDownloads,library:library,
        save:(bed,transfer,progress)=>installOfficialFocusBed(library,bed,transfer,progress),personalSelection:true);
    })));
}

class OfficialFocusBedButton extends StatefulWidget {
  const OfficialFocusBedButton({
    super.key,
    required this.library,
    required this.onSelected,
    this.level,
    this.enabled = true,
    this.load = loadOfficialFocusBeds,
    this.save,
    this.pickerLabel,
    this.searchable = false,
    this.quickDownloads,
  });

  final ManagedLibrary library;
  final void Function(OfficialFocusBed, LocalAudio) onSelected;
  final int? level;
  final bool enabled;
  final Future<List<OfficialFocusBed>> Function() load;
  final SaveOfficialFocusBed? save;
  final String? pickerLabel;
  final bool searchable;
  final QuickPresetDownloads? quickDownloads;

  @override
  State<OfficialFocusBedButton> createState() => _OfficialFocusBedButtonState();
}

class _OfficialFocusBedButtonState extends State<OfficialFocusBedButton> {
  late final _available = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _available,
    builder: (context, snapshot) {
      final copy = ocfStrings(context);
      final choices =
          snapshot.data
              ?.where(
                (bed) => widget.level == null || bed.level == widget.level,
              )
              .toList() ??
          [];
      if (choices.isEmpty) return const SizedBox.shrink();
      return OutlinedButton.icon(
        icon: const Icon(Icons.download_outlined),
        label: Text(
          widget.pickerLabel ??
              (widget.level == null
                  ? copy.ofbedChoose
                  : copy.ofbedChooseLevel(widget.level!)),
        ),
        onPressed: !widget.enabled
            ? null
            : () async {
                widget.quickDownloads?.bedAudition?.stopCurrent();
                final item = await Navigator.of(context)
                    .push<(OfficialFocusBed, LocalAudio)>(
                      MaterialPageRoute(
                        builder: (_) => _FocusBedPicker(
                          choices: choices,
                          searchable: widget.searchable,
                          quickDownloads: widget.quickDownloads,
                          library: widget.library,
                          save:
                              widget.save ??
                              (bed, transfer, progress) =>
                                  installOfficialFocusBed(
                                    widget.library,
                                    bed,
                                    transfer,
                                    progress,
                                  ),
                        ),
                      ),
                    );
                if (mounted && item != null)
                  widget.onSelected(item.$1, item.$2);
              },
      );
    },
  );
}

class _FocusBedPicker extends StatefulWidget {
  const _FocusBedPicker({
    required this.choices,
    required this.searchable,
    required this.library,
    required this.save,
    this.quickDownloads,
    this.personalSelection=false,
  });
  final bool personalSelection;
  final List<OfficialFocusBed> choices;
  final bool searchable;
  final ManagedLibrary library;
  final SaveOfficialFocusBed save;
  final QuickPresetDownloads? quickDownloads;

  @override
  State<_FocusBedPicker> createState() => _FocusBedPickerState();
}

class _FocusBedPickerState extends State<_FocusBedPicker> {
  OfficialTransfer? _transfer;
  double? _progress;
  String Function(AppLocalizations)? _error;
  String? _checkingKey;
  bool get _checking => _checkingKey != null;
  BedAuditionController? _audition;
  String _query = '';
  late Future<List<LocalAudio>> _libraryItems = widget.library.list();
  bool get _busy => _transfer != null || (widget.quickDownloads?.busy ?? false);
  bool get _canUseCached => !_checking && _transfer == null && !_bulkPlanning;
  bool _bulkPlanning = false;
  bool _observedBusy = false;
  int _observedSavedRevision = 0;
  int _observedPending = 0;

  @override
  void initState() {
    super.initState();
    _observedBusy = widget.quickDownloads?.busy ?? false;
    _observedSavedRevision = widget.quickDownloads?._savedRevision ?? 0;
    widget.quickDownloads?.addListener(_queueChanged);
    final settings = widget.quickDownloads?.bedAudition;
    if (settings != null) {
      _audition = BedAuditionController(settings,
          isCurrent: () => mounted && ModalRoute.of(context)?.isCurrent == true);
    }
  }

  void _queueChanged() {
    final queue = widget.quickDownloads;
    final active = queue?.busy ?? false;
    final revision = queue?._savedRevision ?? 0;
    final inQueue = queue?.pendingBeds.length ?? 0;
    if (active == _observedBusy && revision == _observedSavedRevision &&
        inQueue == _observedPending) return;
    setState(() {
      if (!active || revision != _observedSavedRevision) {
        _libraryItems = widget.library.list();
      }
      _observedBusy = active;
      _observedSavedRevision = revision;
      _observedPending = inQueue;
    });
  }

  Future<void> _bulk(List<LocalAudio> items) async {
    final queue = widget.quickDownloads;
    if (queue == null || _busy || _checking || _bulkPlanning) return;
    final copy = ocfStrings(context);
    final beds = <OfficialFocusBed>[];
    final seen = <String>{};
    for (final bed in widget.choices) {
      if (seen.add(bed.key) &&
          _findStandaloneBed(widget.library, items, bed) == null) {
        beds.add(bed);
      }
    }
    if (beds.isEmpty) return;
    setState(() { _bulkPlanning = true; _error = null; });
    try {
      final bytes = await OfflineEditionFocusBeds(widget.library, beds)
          .remainingBytes(beds);
      if (!mounted) return;
      final inGigabytes = bytes >= 1000000000;
      final unit = inGigabytes ? 'GB' : 'MB';
      final number = NumberFormat.decimalPatternDigits(
        locale: copy.localeName,
        decimalDigits: inGigabytes ? 2 : 1,
      ).format(bytes / (inGigabytes ? 1000000000 : 1000000));
      final size = '$number $unit';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(copy.quickPresetDownloadMissing),
          content: Text(copy.quickPresetBatchConfirm(beds.length, size)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(copy.quickPresetDownloadMissing),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      unawaited(queue.download(beds, widget.save, copy, batch: true));
    } catch (_) {
      if (mounted) setState(() => _error = (copy) => copy.ofbedDownloadFailed);
    } finally {
      if (mounted) setState(() => _bulkPlanning = false);
    }
  }


  Future<void> _useSaved(OfficialFocusBed bed) async {
    if (!_canUseCached) return;
    _audition?.stop();
    setState(() {
      _checkingKey = bed.key;
      _error = null;
    });
    try {
      final item = await findInstalledOfficialFocusBed(widget.library, bed);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (item == null) {
        setState(() => _error = (copy) => copy.ofbedGone);
        return;
      }
      _finishSelection(bed,item);
    } on FormatException catch (error) {
      if (mounted)
        setState(
          () =>
              _error = (copy) =>
                  _verifiedError(copy, error.message, copy.ofbedSavedRead),
        );
    } catch (_) {
      if (mounted) setState(() => _error = (copy) => copy.ofbedSavedRead);
    } finally {
      if (mounted) setState(() => _checkingKey = null);
    }
  }

  void _finishSelection(OfficialFocusBed bed,LocalAudio item){
    if(widget.personalSelection)Navigator.of(context).pop((audio:item,bed:bed as OfficialFocusBed?));
    else Navigator.of(context).pop((bed,item));
  }
  Future<void> _usePersonal(LocalAudio item)async{
    if(!_canUseCached)return;_audition?.stop();setState((){_checkingKey=item.key;_error=null;});
    try{
      await verifyStandaloneBedForAudition(widget.library,item.key,signalOnly:true);
      final current=await widget.library.readStandaloneByKey(item.key);
      if(!mounted||ModalRoute.of(context)?.isCurrent!=true)return;
      if(current==null||!isSignalBed(current)||current.personalFocusLevel==null){setState(()=>_error=(copy)=>copy.ofbedGone);return;}
      Navigator.of(context).pop((audio:current,bed:null as OfficialFocusBed?));
    }catch(_){if(mounted)setState(()=>_error=(copy)=>copy.ofbedSavedRead);}
    finally{if(mounted)setState(()=>_checkingKey=null);}
  }
  Widget _personalTile(LocalAudio item){
    final audition=_audition;
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      ListTile(title:Text(item.title),subtitle:Text(personalFocusLabel(context,item.personalFocusLevel!)),enabled:_canUseCached,onTap:()=>_usePersonal(item),trailing:const Icon(Icons.check_circle_outline)),
      if(audition!=null)Padding(padding:const EdgeInsetsDirectional.only(start:12),child:BedAuditionControl(controller:audition,identity:item.key,enabled:_canUseCached,verify:()=>verifyStandaloneBedForAudition(widget.library,item.key,signalOnly:true))),
    ]);
  }
  bool _canDownload(OfficialFocusBed bed) {
    if (_checking || _bulkPlanning) return false;
    final queue = widget.quickDownloads;
    return widget.searchable && queue != null
        ? !queue.contains(bed)
        : !_busy;
  }

  Future<void> _get(OfficialFocusBed bed) async {
    if (!_canDownload(bed)) return;
    _audition?.stop();
    final queue = widget.quickDownloads;
    if (queue != null) {
      setState(() => _error = null);
      // Downloading is not selection: leave the picker and its current
      // choice alone, even if this finishes while the route is visible.
      if (widget.searchable) {
        queue.enqueue(bed, widget.save, ocfStrings(context));
        return;
      }
      final item = await queue.download(
        [bed], widget.save, ocfStrings(context), batch: false,
      );
      if (mounted && item != null && ModalRoute.of(context)?.isCurrent == true)
        _finishSelection(bed,item);
      return;
    }
    final transfer = OfficialTransfer();
    setState(() {
      _transfer = transfer;
      _error = null;
      _progress = null;
    });
    try {
      final item = await widget.save(bed, transfer, (current, total) {
        final next = current / total;
        if (mounted &&
            (_progress == null || next == 1 || (next - _progress!) >= .01)) {
          setState(() => _progress = next);
        }
      });
      if (mounted) {
        setState(() => _transfer = null);
        _finishSelection(bed,item);
      }
    } on TransferCancelled {
      if (mounted) setState(() => _error = (copy) => copy.ofbedCanceled);
    } on FormatException catch (e) {
      if (mounted)
        setState(
          () =>
              _error = (copy) =>
                  _verifiedError(copy, e.message, copy.ofbedDownloadFailed),
        );
    } catch (_) {
      if (mounted)
        setState(
          () => _error = (copy) => transfer.cancelled
              ? copy.ofbedCanceled
              : copy.ofbedDownloadFailed,
        );
    } finally {
      transfer.close();
      if (mounted && identical(transfer, _transfer))
        setState(() => _transfer = null);
    }
  }

  @override
  void dispose() {
    widget.quickDownloads?.removeListener(_queueChanged);
    _audition?.dispose();
    _transfer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return PopScope(
      // Cached verification is read-only; Back may leave immediately. The
      // generation/current-route checks never select a late result.
      canPop: _transfer == null,
      onPopInvokedWithResult: (didPop, _) { if (didPop) _audition?.stop(); },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.searchable ? copy.quickPresetPicker : copy.ofbedTitle),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(copy.ofbedHelp),
              if (widget.searchable)
                TelevisionSearchField(
                  enabled: !_checking && _transfer == null,
                  decoration: InputDecoration(labelText: copy.quickPresetSearch),
                  onChanged: (value) => setState(() => _query = _focusSearchKey(value, copy)),
                ),
              if (widget.quickDownloads case final downloads?)
                QuickPresetDownloadStatus(downloads: downloads, showResult: true),
              if (_error case final error?)
                Semantics(liveRegion: true, child: Text(error(copy))),
              if (_transfer != null) ...[
                LinearProgressIndicator(
                  value: _progress,
                  semanticsLabel: copy.ofbedDownloading,
                ),
                TextButton(
                  onPressed: _progress == 1 ? null : () => _transfer?.cancel(),
                  child: Text(
                    _progress == 1 ? copy.ofbedVerifying : copy.ofbedCancel,
                  ),
                ),
              ],
              FutureBuilder(
                future: _libraryItems,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text(copy.ofbedListError);
                  }
                  final items = snapshot.data;
                  if (items == null) {
                    return LinearProgressIndicator(
                      semanticsLabel: copy.ofbedChecking,
                    );
                  }
                  final missing = widget.choices.any(
                    (bed) => _findStandaloneBed(widget.library, items, bed) == null,
                  );
                  final personal=widget.personalSelection?items.where((item)=>item.personalFocusLevel!=null&&isSignalBed(item)&&widget.library.isStandalone(item)&&(_query.isEmpty||_focusSearchKey(item.title,copy).contains(_query)||_focusSearchKey(item.personalFocusLabel,copy).contains(_query))).toList():<LocalAudio>[];
                  return Column(
                    children: [
                      if(personal.isNotEmpty)...[Align(alignment:Alignment.centerLeft,child:Text(personalBedsLabel(context),style:Theme.of(context).textTheme.titleMedium)),for(final item in personal)_personalTile(item),const Divider()],
                      if (widget.searchable && widget.quickDownloads != null && missing)
                        OutlinedButton.icon(
                          icon: const Icon(Icons.download_outlined),
                          onPressed: _busy || _checking || _bulkPlanning
                              ? null : () => _bulk(items),
                          label: Text(copy.quickPresetDownloadMissing),
                        ),
                      for (final bed in widget.choices)
                        if (_query.isEmpty ||
                            _focusSearchKey(bed.displayTitle(copy), copy).contains(_query) ||
                            _focusSearchKey(bed.title, copy).contains(_query))
                        _bedTile(
                          copy,
                          bed,
                          existing: _findStandaloneBed(
                            widget.library,
                            items,
                            bed,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bedTile(
    AppLocalizations copy,
    OfficialFocusBed bed, {
    required LocalAudio? existing,
  }) {
    final duration = bed.seconds ~/ 60;
    final saved = existing != null && _canUseAsFocusBed(existing.role);
    final conflict = existing != null && !saved;
    final enabled = !conflict &&
        (saved ? _canUseCached : _canDownload(bed));
    final verifying = _checkingKey == bed.key;
    final audition = _audition;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListTile(
      title: Text(bed.displayTitle(copy)),
      subtitle: Text(
        conflict
            ? _displayRoleConflict(copy, existing.role)
            : saved
            ? copy.ofbedSaved(duration)
            : copy.ofbedSize(
                duration,
                (bed.bytes / 1000000).toStringAsFixed(1),
              ),
      ),
      trailing: verifying
          ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
          : conflict
          ? Icon(Icons.info_outline, semanticLabel: copy.ofbedUnavailable)
          : saved
          ? Icon(Icons.check_circle_outline, semanticLabel: copy.ofbedUseSaved)
          : Icon(Icons.download_outlined, semanticLabel: copy.ofbedDownload),
      enabled: enabled,
      onTap: !enabled
          ? null
          : saved
          ? () => _useSaved(bed)
          : () => _get(bed),
      ),
      if (verifying)
        Semantics(liveRegion: true, child: Text(BedAuditionCopy(copy).selecting)),
      if (saved && audition != null)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 12),
          child: BedAuditionControl(
            controller: audition,
            identity: bed.key,
            enabled: _canUseCached,
            verify: () => verifyStandaloneBedForAudition(widget.library, bed.key, pinned: bed),
          ),
        ),
    ]);
  }
}

// Translate the bounded verifier outcomes at the UI boundary, leaving the
// transfer and library error contract (including unknown English errors) intact.
String _verifiedError(AppLocalizations copy, String message, String fallback) =>
    copy.localeName == 'en'
    ? message
    : switch (message) {
        'This Library recording is marked Narration and can’t be used as a Focus bed.' =>
          copy.ofbedConflictNarration,
        'This Library recording is marked Affirmation and can’t be used as a Focus bed.' =>
          copy.ofbedConflictAffirmation,
        'This Library recording is marked Complete recording and can’t be used as a Focus bed.' =>
          copy.ofbedConflictComplete,
        'This Library recording can’t be used as a Focus bed.' =>
          copy.ofbedConflictOther,
        'The Library copy changed. Remove it from Library before downloading again.' =>
          copy.ofbedChanged,
        'This device could not verify the Focus bed duration.' =>
          copy.ofbedBadDuration,
        'The installed bed does not match the official entry.' =>
          copy.ofbedWrongInstall,
        'Invalid pinned OCF asset.' => copy.ofbedBadPin,
        'The audio size did not match the release.' => copy.ofbedBadSize,
        'The audio exceeded the release size.' => copy.ofbedExceededSize,
        'The download checksum did not match. Nothing was installed.' =>
          copy.ofbedBadDigest,
        _ => fallback,
      };

String _displayRoleConflict(AppLocalizations copy, MediaRole role) =>
    switch (role) {
      MediaRole.narration => copy.ofbedConflictNarration,
      MediaRole.affirmation => copy.ofbedConflictAffirmation,
      MediaRole.completeRecording => copy.ofbedConflictComplete,
      _ => copy.ofbedConflictOther,
    };


String _focusSearchKey(String value, AppLocalizations copy) {
  final key = value.trim().toLowerCase();
  if (copy.localeName == 'en') return key;
  return key.replaceAll(RegExp('[áàâãä]'), 'a')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[íìîï]'), 'i')
      .replaceAll(RegExp('[óòôõö]'), 'o')
      .replaceAll(RegExp('[úùûü]'), 'u')
      .replaceAll('ç', 'c');
}
