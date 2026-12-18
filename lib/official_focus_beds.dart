// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'media.dart';
import 'official.dart';
import 'official_farfield_presets.dart';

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

/// Keep the original numbered Focus catalog and its offline-edition behavior
/// unchanged. Quick Play can additionally offer these pinned named presets.
Future<List<OfficialFocusBed>> loadQuickPlayFocusBeds() async {
  final focus = await loadOfficialFocusBeds();
  try {
    final raw = await rootBundle.loadString('assets/focus/farfield-presets.json');
    final presets = OfficialFarfieldPreset.decode(raw);
    return List.unmodifiable([
      ...focus,
      for (final preset in presets)
        OfficialFocusBed._(
          0, officialPresetReleaseTag, preset.bytes, preset.sha,
          OfficialFarfieldPreset.seconds, preset,
        ),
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
      '${bed.title}: ${_displayRoleConflict(copy, role)}';
}

Future<LocalAudio?> findInstalledOfficialFocusBed(
  ManagedLibrary library,
  OfficialFocusBed bed,
) async {
  final item = _findStandaloneBed(library, await library.list(), bed);
  if (item == null) return null;
  final file = File(library.pathOf(item));
  if (await file.length() != bed.bytes ||
      (await sha256.bind(file.openRead()).first).toString() != bed.sha) {
    throw const FormatException(
      'The Library copy changed. Remove it from Library before downloading again.',
    );
  }
  if (!_canUseAsFocusBed(item.role)) {
    throw OfficialFocusBedRoleConflict(bed, item.role);
  }
  return item;
}

Future<LocalAudio> installOfficialFocusBed(
  ManagedLibrary library,
  OfficialFocusBed bed,
  OfficialTransfer transfer,
  void Function(int, int) progress,
) async {
  final key = library.root.absolute.path + '/' + bed.key;
  if (!_activeFocusBedInstalls.add(key)) {
    throw const FileSystemException('This Focus bed is already being saved.');
  }
  try {
    return await _installOfficialFocusBed(library, bed, transfer, progress);
  } finally {
    _activeFocusBedInstalls.remove(key);
  }
}

final _activeFocusBedInstalls = <String>{};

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
      MediaRole.signalBed,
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
  });

  final ManagedLibrary library;
  final void Function(OfficialFocusBed, LocalAudio) onSelected;
  final int? level;
  final bool enabled;
  final Future<List<OfficialFocusBed>> Function() load;
  final SaveOfficialFocusBed? save;
  final String? pickerLabel;
  final bool searchable;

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
                final item = await Navigator.of(context)
                    .push<(OfficialFocusBed, LocalAudio)>(
                      MaterialPageRoute(
                        builder: (_) => _FocusBedPicker(
                          choices: choices,
                          searchable: widget.searchable,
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
  });
  final List<OfficialFocusBed> choices;
  final bool searchable;
  final ManagedLibrary library;
  final SaveOfficialFocusBed save;

  @override
  State<_FocusBedPicker> createState() => _FocusBedPickerState();
}

class _FocusBedPickerState extends State<_FocusBedPicker> {
  OfficialTransfer? _transfer;
  double? _progress;
  String Function(AppLocalizations)? _error;
  bool _checking = false;
  String _query = '';
  late final _libraryItems = widget.library.list();

  Future<void> _useSaved(OfficialFocusBed bed) async {
    if (_checking || _transfer != null) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final item = await findInstalledOfficialFocusBed(widget.library, bed);
      if (!mounted) return;
      if (item == null) {
        setState(() => _error = (copy) => copy.ofbedGone);
        return;
      }
      Navigator.of(context).pop((bed, item));
    } on FormatException catch (error) {
      if (mounted)
        setState(
          () =>
              _error = (copy) =>
                  _verifiedError(copy, error.message, copy.ofbedSavedRead),
        );
    } on FileSystemException {
      if (mounted) setState(() => _error = (copy) => copy.ofbedSavedRead);
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _get(OfficialFocusBed bed) async {
    if (_checking || _transfer != null) return;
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
        Navigator.of(context).pop((bed, item));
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
    _transfer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return PopScope(
      canPop: _transfer == null && !_checking,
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
                TextField(
                  enabled: !_checking && _transfer == null,
                  decoration: InputDecoration(labelText: copy.quickPresetSearch),
                  onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
                ),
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
                  return Column(
                    children: [
                      for (final bed in widget.choices)
                        if (_query.isEmpty || bed.title.toLowerCase().contains(_query))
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
    final enabled = !_checking && _transfer == null && !conflict;
    return ListTile(
      title: Text(bed.title),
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
      trailing: conflict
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
    );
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
