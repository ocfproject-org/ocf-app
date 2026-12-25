// SPDX-License-Identifier: Apache-2.0
import 'dart:io';

import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:material_ui/material_ui.dart';

import 'desktop_file_selector.dart';
import 'export_location.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'local_storage.dart';
import 'media.dart';
import 'storage_action_issue.dart';

class StoragePage extends StatefulWidget {
  const StoragePage({
    super.key,
    required this.root,
    required this.playbackBusy,
    this.exportLocation,
  });
  final Directory root;
  final bool Function() playbackBusy;
  final ExportLocation? exportLocation;

  @override
  State<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends State<StoragePage> {
  late final _storage = LocalAudioStorage(widget.root);
  late final _location = widget.exportLocation ?? ExportLocation(widget.root);
  StorageUsage? _usage;
  ExportFolder? _folder;
  bool _busy = false;
  String Function(AppLocalizations)? _status;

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
    } on StorageActionException catch (e) {
      if (mounted) {
        setState(
          () => _status = (copy) => switch (e.issue) {
            StorageActionIssue.stopPlaybackTransfer =>
              copy.storageStopPlaybackTransfer,
            StorageActionIssue.stopPlaybackBeforeClear =>
              copy.storageStopPlaybackBeforeClear,
            StorageActionIssue.playbackStarted => copy.storagePlaybackStarted,
            StorageActionIssue.targetUnavailable =>
              copy.storageTargetUnavailable,
            StorageActionIssue.chooseOutsideCurrent =>
              copy.storageChooseOutsideCurrent,
            StorageActionIssue.cancelPendingTarget =>
              copy.storageCancelPendingTarget,
          },
        );
      }
    } on FormatException catch (e) {
      if (mounted)
        setState(
          () => _status = (copy) =>
              copy.localeName == 'en' ? e.message : copy.storageActionFailed,
        );
    } catch (_) {
      if (mounted) setState(() => _status = (copy) => copy.storageActionFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _size(AppLocalizations copy, int? bytes) {
    if (bytes == null) return copy.storageChecking;
    if (bytes < 1024) return copy.storageBytes('$bytes');
    if (bytes < 1024 * 1024)
      return copy.storageKib((bytes / 1024).toStringAsFixed(1));
    return copy.storageMib((bytes / (1024 * 1024)).toStringAsFixed(1));
  }

  void _clear({required bool offline, bool pausedFocus = false}) => _run(() async {
    if (offline || pausedFocus) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: Text(pausedFocus
              ? ocfStrings(context).storageDiscardPausedFocus
              : ocfStrings(context).storageRemoveOfflineConfirm),
          content: Text(pausedFocus
              ? ocfStrings(context).storageDiscardPausedFocusHelp
              : ocfStrings(context).storageRemoveOfflineHelp),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(ocfStrings(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(pausedFocus
                  ? ocfStrings(context).storageDiscardPausedFocus
                  : ocfStrings(context).storageRemoveDownloads),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    final result = pausedFocus
        ? await _storage.discardPausedFocus(playbackBusy: widget.playbackBusy)
        : await _storage.clear(offline: offline, playbackBusy: widget.playbackBusy);
    await _refresh();
    if (mounted)
      setState(() {
        _status = (copy) => result.skipped == 0
            ? copy.storageFreed(_size(copy, result.bytes))
            : copy.storageFreedWithSkipped(
                _size(copy, result.bytes),
                result.skipped,
              );
      });
  });

  void _chooseDataFolder() => _run(() async {
    final location = ManagedLibrary.desktopDataRoot!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(ocfStrings(context).storageCopyDataConfirm),
        content: Text(ocfStrings(context).storageCopyDataHelp),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(ocfStrings(context).cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(ocfStrings(context).storageChooseParent),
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
  Widget build(BuildContext context) => _build(context, ocfStrings(context));

  Widget _build(BuildContext context, AppLocalizations copy) => Scaffold(
    bottomNavigationBar: _status == null
        ? null
        : SafeArea(
            top: false,
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_status?.call(copy) case final status?)
                      Semantics(liveRegion: true, child: Text(status)),
                  ],
                ),
              ),
            ),
          ),
    appBar: AppBar(
      title: Text(copy.storageTitle),
      leading: Navigator.canPop(context)
          ? IconButton(
              onPressed: () => Navigator.maybePop(context),
              tooltip: copy.helpBackSettings,
              icon: Icon(
                Icons.adaptive.arrow_back,
                semanticLabel: copy.helpBackSettings,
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
            copy.storageTemporaryOfficial,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(_size(copy, _usage?.temporary)),
          Text(copy.storageTemporaryHelp),
          OutlinedButton(
            onPressed: _busy || (_usage?.temporary ?? 0) == 0
                ? null
                : () => _clear(offline: false),
            child: Text(copy.storageClearTemporary),
          ),
          const SizedBox(height: 16),
          if ((_usage?.pausedFocus ?? 0) > 0) ...[
            Text(
              copy.storagePausedFocus,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(_size(copy, _usage?.pausedFocus)),
            OutlinedButton(
              onPressed: _busy ? null : () => _clear(offline: false, pausedFocus: true),
              child: Text(copy.storageDiscardPausedFocus),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            copy.storageIndividuallyOffline,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(_size(copy, _usage?.offline)),
          Text(
            copy.storageEditionHelp(
              copy.tabPlay,
              copy.browseOfficial,
              copy.browseEditionDownload,
            ),
          ),

          Text(copy.storageOfflineHelp),
          OutlinedButton(
            onPressed: _busy || (_usage?.offline ?? 0) == 0
                ? null
                : () => _clear(offline: true),
            child: Text(copy.storageRemoveOffline),
          ),
          TextButton(
            onPressed: _busy ? null : () => _run(_refresh),
            child: Text(copy.storageRefreshSizes),
          ),
          const SizedBox(height: 16),
          Text(
            copy.storageExportFolder,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          if (_folder case final folder?) ...[
            Text(
              folder.label ??
                  switch (folder.picker) {
                    ExportPicker.android => copy.storageAndroidPicker,
                    ExportPicker.system || null => copy.storageSystemPicker,
                  },
            ),
            if (folder.unavailable) Text(copy.storageExportUnavailable),
          ],
          Text(_location.supportsPersistentFolder ? copy.storageExportHelp : copy.storageAppleExportHelp),
          if (_location.supportsPersistentFolder) OutlinedButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    if (await _location.choose()) await _refresh();
                  }),
            child: Text(copy.storageChooseExport),
          ),
          if (_location.supportsPersistentFolder && _folder?.custom == true)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      await _location.reset();
                      await _refresh();
                    }),
              child: Text(copy.storageResetExport),
            ),
          const SizedBox(height: 16),
          if (!Platform.isAndroid) ...[
            Text(
              copy.storageDataFolder,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            SelectableText(widget.root.path),
            if (ManagedLibrary.desktopDataRoot case final location?) ...[
              if (location.previousPath case final previous?) ...[
                Text(copy.storagePreviousFolder),
                SelectableText(previous),
              ],
              if (location.pendingPath case final next?) ...[
                Text(copy.storagePendingFolder),
                SelectableText(next),
                TextButton(
                  onPressed: _busy ? null : () => _run(location.cancel),
                  child: Text(copy.storageCancelFolderChange),
                ),
              ] else
                OutlinedButton(
                  onPressed: _busy ? null : _chooseDataFolder,
                  child: Text(copy.storageChooseDataFolder),
                ),
            ],
          ] else
            Text(copy.storageAndroidPrivateHelp),
          if (_busy)
            LinearProgressIndicator(
              semanticsLabel: copy.storageCheckingSemantics,
            ),
        ],
      ),
    ),
  );
}
