// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import 'desktop_file_selector.dart';
import 'export_location.dart';
import 'local_storage.dart';
import 'media.dart';

class StoragePage extends StatefulWidget {
  const StoragePage({
    super.key,
    required this.root,
    required this.playbackBusy,
  });
  final Directory root;
  final bool Function() playbackBusy;

  @override
  State<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<StoragePage> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  late final _storage = LocalAudioStorage(widget.root);
  late final _location = ExportLocation(widget.root);
  StorageUsage? _usage;
  ExportFolder? _folder;
  bool _busy = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _run(_refresh);
  }

  Future<void> _refresh() async {
    final usage = await _storage.usage();
    final folder = await _location.describe();
    if (mounted)
      setState(() {
        _usage = usage;
        _folder = folder;
      });
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await work();
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } catch (_) {
      if (mounted) setState(() => _status = _s.storageActionFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _size(int? bytes) {
    if (bytes == null) return _s.storageChecking;
    if (bytes == 0) return '0 B';
    if (bytes < 1024) return _s.storageSizeBytes((bytes).toString());
    if (bytes < 1024 * 1024)
      return _s.storageSizeKiB((bytes / 1024).toStringAsFixed(1));
    return _s.storageSizeMiB((bytes / (1024 * 1024)).toStringAsFixed(1));
  }

  void _clear({required bool offline}) => _run(() async {
    if (offline) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_s.storageRemoveTitle),
          content: Text(_s.storageRemoveExplanation),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_s.storageRemoveDownloads),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    final result = await _storage.clear(
      offline: offline,
      playbackBusy: widget.playbackBusy,
    );
    await _refresh();
    if (mounted)
      setState(() {
        _status = result.skipped == 0
            ? _s.storageFreed((_size(result.bytes)).toString())
            : _s.storageFreedPartial(
                (_size(result.bytes)).toString(),
                (result.skipped).toString(),
              );
      });
  });

  void _chooseDataFolder() => _run(() async {
    final location = ManagedLibrary.desktopDataRoot!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_s.storageCopyTitle),
        content: Text(_s.storageCopyExplanation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_s.storageChooseParent),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final folder = await desktopFileSelector().getDirectoryPathWithOptions(
      FileDialogOptions(initialDirectory: widget.root.parent.path),
    );
    if (folder == null || !mounted) return;
    await location.schedule(widget.root, folder);
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_s.storageHeading),
      leading: Navigator.canPop(context)
          ? IconButton(
              onPressed: () => Navigator.maybePop(context),
              tooltip: _s.storageBack,
              icon: Icon(
                Icons.adaptive.arrow_back,
                semanticLabel: _s.storageBack,
              ),
            )
          : null,
    ),
    body: SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            _s.storageTemporaryHeading,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(_size(_usage?.temporary)),
          Text(_s.storageTemporaryExplanation),
          OutlinedButton(
            onPressed: _busy || (_usage?.temporary ?? 0) == 0
                ? null
                : () => _clear(offline: false),
            child: Text(_s.storageClearTemporary),
          ),
          const SizedBox(height: 16),
          Text(
            _s.storageIndividualHeading,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(_size(_usage?.offline)),
          Text(_s.storageWholePath),

          Text(_s.storageIndividualExplanation),
          OutlinedButton(
            onPressed: _busy || (_usage?.offline ?? 0) == 0
                ? null
                : () => _clear(offline: true),
            child: Text(_s.storageRemoveOffline),
          ),
          TextButton(
            onPressed: _busy ? null : () => _run(_refresh),
            child: Text(_s.storageRefresh),
          ),
          const SizedBox(height: 16),
          Text(
            _s.storageExportHeading,
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          if (_folder case final folder?) ...[
            Text(folder.label),
            if (folder.unavailable) Text(_s.storageExportUnavailable),
          ],
          Text(_s.storageExportExplanation),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    if (await _location.choose()) await _refresh();
                  }),
            child: Text(_s.storageChooseExport),
          ),
          if (_folder?.custom == true)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      await _location.reset();
                      await _refresh();
                    }),
              child: Text(_s.storageResetExport),
            ),
          const SizedBox(height: 16),
          if (!Platform.isAndroid) ...[
            Text(
              _s.storageDataHeading,
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SelectableText(widget.root.path),
            if (ManagedLibrary.desktopDataRoot case final location?) ...[
              if (location.previousPath case final previous?) ...[
                Text(_s.storagePreviousFolder),
                SelectableText(previous),
              ],
              if (location.pendingPath case final next?) ...[
                Text(_s.storagePendingFolder),
                SelectableText(next),
                TextButton(
                  onPressed: _busy ? null : () => _run(location.cancel),
                  child: Text(_s.storageCancelFolder),
                ),
              ] else
                OutlinedButton(
                  onPressed: _busy ? null : _chooseDataFolder,
                  child: Text(_s.storageChooseData),
                ),
            ],
          ] else
            Text(_s.storageAndroidStorage),
          if (_busy)
            LinearProgressIndicator(
              semanticsLabel: _s.storageCheckingSemantics,
            ),
          if (_status case final status?)
            Semantics(liveRegion: true, child: Text(status)),
        ],
      ),
    ),
  );
}
