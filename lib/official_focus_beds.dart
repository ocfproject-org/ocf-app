// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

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

Future<LocalAudio> installOfficialFocusBed(
  ManagedLibrary library,
  OfficialFocusBed bed,
  OfficialTransfer transfer,
  void Function(int, int) progress,
) async {
  for (final item in await library.list()) {
    if (item.key != bed.key || !library.isStandalone(item)) continue;
    if (item.role != MediaRole.signalBed) {
      throw const FormatException(
        'The same file already has a different role in Library.',
      );
    }
    final file = File(library.pathOf(item));
    if (await file.length() != bed.bytes ||
        (await sha256.bind(file.openRead()).first).toString() != bed.sha) {
      throw const FormatException(
        'The Library copy changed. Remove it from Library before downloading again.',
      );
    }
    if (transfer.cancelled) throw const TransferCancelled();
    return item;
  }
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
    if (item.role != MediaRole.signalBed || item.key != bed.key) {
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
      final strings = ocfStrings(context);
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
              ? strings.officialFocusBedChoose
              : strings.officialFocusBedChooseLevel(widget.level.toString()),
        ),
        onPressed: !widget.enabled
            ? null
            : () async {
                final item = await Navigator.of(context)
                    .push<(OfficialFocusBed, LocalAudio)>(
                      MaterialPageRoute(
                        builder: (_) => _FocusBedPicker(
                          choices: choices,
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
  const _FocusBedPicker({required this.choices, required this.save});
  final List<OfficialFocusBed> choices;
  final SaveOfficialFocusBed save;

  @override
  State<_FocusBedPicker> createState() => _FocusBedPickerState();
}

class _FocusBedPickerState extends State<_FocusBedPicker> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  OfficialTransfer? _transfer;
  double? _progress;
  String? _error;

  Future<void> _get(OfficialFocusBed bed) async {
    if (_transfer != null) return;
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
      if (mounted) setState(() => _error = _s.officialFocusBedCancelled);
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = _formatErrorCopy(e.message));
    } catch (_) {
      if (mounted)
        setState(
          () => _error = transfer.cancelled
              ? _s.officialFocusBedCancelled
              : _s.officialFocusBedDownloadFailed,
        );
    } finally {
      transfer.close();
      if (mounted && identical(transfer, _transfer))
        setState(() => _transfer = null);
    }
  }

  // Translate recognized first-party presentation only. Leave the
  // installer, caller-defined errors, and exception behavior unchanged.
  String _formatErrorCopy(String message) => switch (message) {
    'The same file already has a different role in Library.' =>
      _s.officialFocusBedRoleConflict,
    'The Library copy changed. Remove it from Library before downloading again.' =>
      _s.officialFocusBedCopyChanged,
    'This device could not verify the Focus bed duration.' =>
      _s.officialFocusBedDurationUnverified,
    'The installed bed does not match the official entry.' =>
      _s.officialFocusBedEntryMismatch,
    _ => message,
  };

  @override
  void dispose() {
    _transfer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _transfer == null,
    child: Scaffold(
      appBar: AppBar(title: Text(_s.officialFocusBedHeading)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(_s.officialFocusBedDescription),
            if (_error case final error?)
              Semantics(liveRegion: true, child: Text(error)),
            if (_transfer != null) ...[
              LinearProgressIndicator(
                value: _progress,
                semanticsLabel: _s.officialFocusBedDownloading,
              ),
              TextButton(
                onPressed: _progress == 1 ? null : () => _transfer?.cancel(),
                child: Text(
                  _progress == 1
                      ? _s.officialFocusBedVerifying
                      : _s.officialFocusBedCancelDownload,
                ),
              ),
            ],
            for (final bed in widget.choices)
              ListTile(
                title: Text(bed.title),
                subtitle: Text(
                  _s.officialFocusBedSizeAndDuration(
                    (bed.seconds ~/ 60).toString(),
                    (bed.bytes / 1000000).toStringAsFixed(1),
                  ),
                ),
                trailing: const Icon(Icons.download_outlined),
                enabled: _transfer == null,
                onTap: _transfer != null ? null : () => _get(bed),
              ),
          ],
        ),
      ),
    ),
  );
}
