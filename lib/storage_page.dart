// SPDX-License-Identifier: Apache-2.0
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
      if (mounted)
        setState(() => _status = 'Could not finish the storage action.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _size(int? bytes) {
    if (bytes == null) return 'Checking…';
    if (bytes == 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KiB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';
  }

  void _clear({required bool offline}) => _run(() async {
    if (offline) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Remove offline recordings?'),
          content: const Text(
            'Individually pinned recordings will be removed. Whole editions, exported copies, your own audio, sessions and settings will stay.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remove downloads'),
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
            ? 'Freed ${_size(result.bytes)}.'
            : 'Freed ${_size(result.bytes)}. ${result.skipped} files could not be removed.';
      });
  });

  void _chooseDataFolder() => _run(() async {
    final location = ManagedLibrary.desktopDataRoot!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Copy app data to another folder?'),
        content: const Text(
          'OCF will use the new folder after you quit and reopen the app. '
          'Your existing data stays where it is as a backup. The copy '
          'needs room for all your app data, including offline recordings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Choose parent folder'),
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
      title: const Text('Local storage'),
      leading: Navigator.canPop(context)
          ? IconButton(
              onPressed: () => Navigator.maybePop(context),
              tooltip: 'Back to Settings',
              icon: Icon(
                Icons.adaptive.arrow_back,
                semanticLabel: 'Back to Settings',
              ),
            )
          : null,
    ),
    body: SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Temporary official audio',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(_size(_usage?.temporary)),
          const Text(
            'Clears temporary plays and reusable Smart Play audio. Keeps the catalog list, offline downloads, your recordings, sessions and settings.',
          ),
          OutlinedButton(
            onPressed: _busy || (_usage?.temporary ?? 0) == 0
                ? null
                : () => _clear(offline: false),
            child: const Text('Clear temporary audio'),
          ),
          const SizedBox(height: 16),
          const Text(
            'Individually kept offline',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(_size(_usage?.offline)),
          const Text(
            'To remove or copy a whole edition, go to Play → Browse official recordings → Download a whole edition.',
          ),

          const Text('Official recordings you explicitly kept on this device.'),
          OutlinedButton(
            onPressed: _busy || (_usage?.offline ?? 0) == 0
                ? null
                : () => _clear(offline: true),
            child: const Text('Remove offline downloads'),
          ),
          TextButton(
            onPressed: _busy ? null : () => _run(_refresh),
            child: const Text('Refresh storage sizes'),
          ),
          const SizedBox(height: 16),
          const Text(
            'Session export folder',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          if (_folder case final folder?) ...[
            Text(folder.label),
            if (folder.unavailable)
              const Text(
                'This folder is unavailable. Save As will use another location.',
              ),
          ],
          const Text(
            'The suggested folder for session ZIP and JSON exports. You can still choose a different folder when saving. Existing files and app data do not move.',
          ),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () => _run(() async {
                    if (await _location.choose()) await _refresh();
                  }),
            child: const Text('Choose export folder'),
          ),
          if (_folder?.custom == true)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(() async {
                      await _location.reset();
                      await _refresh();
                    }),
              child: const Text('Reset export folder'),
            ),
          const SizedBox(height: 16),
          if (!Platform.isAndroid) ...[
            const Text(
              'App data folder',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SelectableText(widget.root.path),
            if (ManagedLibrary.desktopDataRoot case final location?) ...[
              if (location.previousPath case final previous?) ...[
                const Text('Previous folder, kept as a backup:'),
                SelectableText(previous),
              ],
              if (location.pendingPath case final next?) ...[
                const Text(
                  'Quit and reopen OCF to copy app data and switch to:',
                ),
                SelectableText(next),
                TextButton(
                  onPressed: _busy ? null : () => _run(location.cancel),
                  child: const Text('Cancel folder change'),
                ),
              ] else
                OutlinedButton(
                  onPressed: _busy ? null : _chooseDataFolder,
                  child: const Text('Choose app data folder'),
                ),
            ],
          ] else
            const Text(
              'Android keeps the app’s recordings, settings and sessions in its private app storage. Export sessions you want to move elsewhere.',
            ),
          if (_busy)
            const LinearProgressIndicator(
              semanticsLabel: 'Checking local storage',
            ),
          if (_status case final status?)
            Semantics(liveRegion: true, child: Text(status)),
        ],
      ),
    ),
  );
}
