// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'media.dart';
import 'official.dart';

class OfficialFocusBed {
  const OfficialFocusBed._(
    this.level,
    this.tag,
    this.bytes,
    this.sha,
    this.seconds,
  );

  final int level, bytes, seconds;
  final String tag, sha;
  String get key => '$sha.flac';
  String get title => 'Focus $level · Farfield';
  Uri get url => Uri.https(
    'github.com',
    '/ocfproject-org/open-consciousness-functions-audio/releases/download/'
        '$tag/ocf-focus-$level-farfield.flac',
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
    throw FormatException(_focusBedRoleConflict(item.role));
  }
  return item;
}

Future<LocalAudio> installOfficialFocusBed(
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
    final file = await transfer.downloadPinnedAsset(
      File('${temp.path}/bed.flac'),
      url: bed.url,
      bytes: bed.bytes,
      digest: bed.sha,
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
  });

  final ManagedLibrary library;
  final void Function(OfficialFocusBed, LocalAudio) onSelected;
  final int? level;
  final bool enabled;
  final Future<List<OfficialFocusBed>> Function() load;
  final SaveOfficialFocusBed? save;

  @override
  State<OfficialFocusBedButton> createState() => _OfficialFocusBedButtonState();
}

class _OfficialFocusBedButtonState extends State<OfficialFocusBedButton> {
  late final _available = widget.load();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _available,
    builder: (context, snapshot) {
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
          widget.level == null
              ? 'Choose an official Focus bed'
              : 'Choose the official Focus ${widget.level} bed',
        ),
        onPressed: !widget.enabled
            ? null
            : () async {
                final item = await Navigator.of(context)
                    .push<(OfficialFocusBed, LocalAudio)>(
                      MaterialPageRoute(
                        builder: (_) => _FocusBedPicker(
                          choices: choices,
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
    required this.library,
    required this.save,
  });
  final List<OfficialFocusBed> choices;
  final ManagedLibrary library;
  final SaveOfficialFocusBed save;

  @override
  State<_FocusBedPicker> createState() => _FocusBedPickerState();
}

class _FocusBedPickerState extends State<_FocusBedPicker> {
  OfficialTransfer? _transfer;
  double? _progress;
  String? _error;
  bool _checking = false;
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
        setState(
          () => _error = 'This bed is no longer in Library. Reopen the picker to download it again.',
        );
        return;
      }
      Navigator.of(context).pop((bed, item));
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FileSystemException {
      if (mounted)
        setState(
          () => _error = 'Could not read the saved Focus bed from Library.',
        );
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
      if (mounted) setState(() => _error = 'Download canceled. You can retry.');
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = transfer.cancelled
              ? 'Download canceled. You can retry.'
              : 'Could not download the Focus bed. Check your connection and free space, then retry.',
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
  Widget build(BuildContext context) => PopScope(
    canPop: _transfer == null && !_checking,
    child: Scaffold(
      appBar: AppBar(title: const Text('Official Focus beds')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Narration-free stereo backgrounds. A bed can loop for longer sessions. Your download is saved in Library and works offline. You can also import your own audio.',
            ),
            if (_error case final error?)
              Semantics(liveRegion: true, child: Text(error)),
            if (_transfer != null) ...[
              LinearProgressIndicator(
                value: _progress,
                semanticsLabel: 'Downloading Focus bed',
              ),
              TextButton(
                onPressed: _progress == 1 ? null : () => _transfer?.cancel(),
                child: Text(
                  _progress == 1 ? 'Verifying and saving…' : 'Cancel download',
                ),
              ),
            ],
            FutureBuilder(
              future: _libraryItems,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text(
                    'Could not check Library for downloaded Focus beds.',
                  );
                }
                final items = snapshot.data;
                if (items == null) {
                  return const LinearProgressIndicator(
                    semanticsLabel: 'Checking Library for saved Focus beds',
                  );
                }
                return Column(
                  children: [
                    for (final bed in widget.choices)
                      _bedTile(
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

  Widget _bedTile(OfficialFocusBed bed, {required LocalAudio? existing}) {
    final duration = bed.seconds ~/ 60;
    final saved = existing != null && _canUseAsFocusBed(existing.role);
    final conflict = existing != null && !saved;
    final enabled = !_checking && _transfer == null && !conflict;
    return ListTile(
      title: Text(bed.title),
      subtitle: Text(
        conflict
            ? _focusBedRoleConflict(existing.role)
            : saved
            ? '$duration min · Saved in Library · works offline'
            : '$duration min · ${(bed.bytes / 1000000).toStringAsFixed(1)} MB',
      ),
      trailing: conflict
          ? const Icon(
              Icons.info_outline,
              semanticLabel: 'Unavailable as a bed',
            )
          : saved
          ? const Icon(
              Icons.check_circle_outline,
              semanticLabel: 'Use saved bed',
            )
          : const Icon(Icons.download_outlined, semanticLabel: 'Download bed'),
      enabled: enabled,
      onTap: !enabled
          ? null
          : saved
          ? () => _useSaved(bed)
          : () => _get(bed),
    );
  }
}
