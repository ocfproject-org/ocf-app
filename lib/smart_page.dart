// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'official.dart';
import 'navigation_path.dart';
import 'smart.dart';
import 'imported_smart.dart';
import 'web_backup.dart';
import 'web_backup_store.dart';
import 'local_storage.dart';
import 'transport_platform.dart';
import 'portable_store_access.dart';
import 'smart_choice_store.dart';
import 'listening_help.dart';

class SmartPage extends StatefulWidget {
  const SmartPage({
    super.key,
    required this.root,
    required this.offer,
    required this.engine,
    required this.onStarted,
    this.transportFooter,
    this.playbackActive,
    this.playVerifiedSmart,
  });

  final Directory root;
  final OfficialAudio offer;
  final NativeEngine engine;
  final OfficialPlaybackStarted onStarted;
  final Widget? transportFooter;
  final ValueListenable<bool>? playbackActive;
  final void Function(OfficialAudio offer, String path)? playVerifiedSmart;

  @override
  State<SmartPage> createState() => _SmartPageState();
}

class _SmartPageState extends State<SmartPage> {
  SmartTransfer? _transfer;
  SmartCatalog? _catalog;
  bool _loadedOffline = false;
  ImportedSmartChoice? _imported;
  int _formRevision = 0;
  final Map<String, String> _choices = {};
  String _status = '';
  bool _save = true;

  SmartChoiceStore get _preferences =>
      SmartChoiceStore(widget.root, widget.offer.assetId);
  List<SmartControl> get _controls =>
      _catalog?.controls(widget.offer.functionId) ?? [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_transfer != null) return;
    final transfer = SmartTransfer();
    setState(() {
      _transfer = transfer;
      _status = 'Loading available Smart Play options…';
    });
    try {
      final (catalog, offline) = await officialCacheAccess.use(() async {
        final resolver = await SmartOfflineResolver.forOffer(
          widget.root,
          widget.offer,
        );
        return (await transfer.catalog(offline: resolver), resolver != null);
      });
      final controls = catalog.controls(widget.offer.functionId);
      final raw = await _preferences.load();
      final saved = <String, String>{
        for (final c in controls)
          if (c.options.contains(raw[c.id])) c.id: raw[c.id]!,
      };
      ImportedSmartChoice? imported;
      try {
        final library = await WebBackupStore(widget.root).load();
        imported = resolveImportedSmart(
          library['smart'] as JsonObject?,
          widget.offer,
          controls,
        );
      } catch (_) {
        // Local backup errors must not block ordinary Smart Play.
      }
      if (mounted) {
        setState(() {
          _catalog = catalog;
          _loadedOffline = offline;
          _imported = imported;
          _choices
            ..clear()
            ..addAll(saved);
          _status = controls.isEmpty
              ? 'No published Smart Play edits for this session.'
              : '';
        });
      }
    } on PortableStoreBusy catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } catch (_) {
      if (mounted)
        setState(
          () => _status = 'Could not verify Smart Play options. If using an offline edition, check its download. Original playback is unchanged.',
        );
    } finally {
      transfer.close();
      if (mounted) setState(() => _transfer = null);
    }
  }

  Future<void> _play() => officialCacheAccess.use(_playLeased);

  Future<void> _playLeased() async {
    final catalog = _catalog;
    if (_transfer != null ||
        catalog == null ||
        _choices.isEmpty ||
        widget.playbackActive?.value == true)
      return;
    final transfer = SmartTransfer();
    final choices = Map<String, String>.of(_choices);
    setState(() {
      _transfer = transfer;
      _status = 'Checking selected audio…';
    });
    File? ready;
    var playing = false;
    try {
      final offline = await SmartOfflineResolver.forOffer(
        widget.root,
        widget.offer,
      );
      if (_loadedOffline && offline == null) {
        throw const FormatException(
          'The offline edition is no longer available.',
        );
      }
      ready = await transfer.prepare(
        widget.root,
        widget.offer,
        catalog,
        choices,
        offline: offline,
        progress: (status) {
          if (mounted) setState(() => _status = status);
        },
      );
      if (!mounted || transfer.cancelled) return;
      if (_save) await _preferences.save(choices);
      if (!mounted || transfer.cancelled) return;
      final metadataToken = await preparePlayback(
        title: widget.offer.title,
        subtitle: '${widget.offer.voice} · Smart Play',
      );
      if (!mounted || transfer.cancelled) return;
      if (widget.playbackActive?.value == true) return;
      final start = widget.playVerifiedSmart;
      if (start == null) {
        widget.engine.playRecording(ready.path, false, 0, 0);
      } else {
        start(widget.offer, ready.path);
      }
      playing = true;
      widget.onStarted(
        widget.offer,
        'Smart Play',
        metadataToken: metadataToken,
      );
      final parent = ready.parent;
      await for (final item in parent.parent.list(followLinks: false)) {
        if (item is Directory &&
            item.path != parent.path &&
            item.uri.pathSegments.reversed
                .skip(1)
                .first
                .startsWith('session-')) {
          try {
            await item.delete(recursive: true);
          } on FileSystemException {
            /* Retry on later launch. */
          }
        }
      }
    } on PortableStoreBusy catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } catch (_) {
      if (mounted)
        setState(
          () => _status = transfer.cancelled
              ? 'Cancelled. Original audio is unchanged.'
              : 'Could not prepare Smart Play. Original audio is unchanged.',
        );
    } finally {
      if (!playing && ready != null) {
        try {
          await ready.parent.delete(recursive: true);
        } on FileSystemException {
          /* Best effort. */
        }
      }
      transfer.close();
      if (mounted) setState(() => _transfer = null);
    }
  }

  @override
  void dispose() {
    _transfer?.cancel();
    super.dispose();
  }

  String label(String value) => value.isEmpty
      ? value
      : '${value[0].toUpperCase()}${value.substring(1).replaceAll('-', ' ')}';

  @override
  Widget build(BuildContext context) {
    final playback = widget.playbackActive;
    if (playback == null) return _buildSettings(false);
    return ValueListenableBuilder<bool>(
      valueListenable: playback,
      builder: (_, active, _) => _buildSettings(active),
    );
  }

  Widget _buildSettings(bool playbackActive) {
    final busy = _transfer != null;
    final controls = _controls;
    return Scaffold(
      bottomNavigationBar: widget.transportFooter == null
          ? null
          : SafeArea(top: false, child: widget.transportFooter!),
      appBar: AppBar(
        title: Text('Smart Play: ${widget.offer.title}'),
        actions: const [AppHelpButton(AppHelpTopic.smartPlay)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (playbackActive)
              const Text('Stop the current session to start another.'),
            NavigationPath([
              'Official OCF audio',
              widget.offer.title,
              'Smart Play',
            ]),
            const Text(
              'Choose only the sections you want to change. Smart Play combines the original and shared clips on this device. The first play downloads the required audio.',
            ),
            if (_imported case final imported?) ...[
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        _choices
                          ..clear()
                          ..addAll(imported.choices);
                        _formRevision++;
                        _status = imported.choices.isEmpty
                            ? 'The website selection uses the original recording. Go back to play it.'
                            : 'Website choices loaded for review. Play to use them.';
                      }),
                child: Text(
                  imported.sessionSpecific
                      ? 'Use imported choices for this session'
                      : 'Use imported website default',
                ),
              ),
            ],
            for (final c in controls)
              DropdownButtonFormField<String>(
                key: ValueKey((c.id, _formRevision)),
                initialValue: _choices[c.id] ?? '',
                isExpanded: true,
                decoration: InputDecoration(labelText: c.label),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text('Original (${label(c.original)})'),
                  ),
                  for (final value in c.options)
                    DropdownMenuItem(value: value, child: Text(label(value))),
                ],
                onChanged: busy
                    ? null
                    : (value) => setState(() {
                        if (value == null || value.isEmpty) {
                          _choices.remove(c.id);
                        } else {
                          _choices[c.id] = value;
                        }
                      }),
              ),
            if (controls.isNotEmpty) ...[
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Remember these choices for this session'),
                value: _save,
                onChanged: busy
                    ? null
                    : (value) => setState(() => _save = value ?? false),
              ),
              FilledButton(
                onPressed: busy || playbackActive || _choices.isEmpty
                    ? null
                    : _play,
                child: const Text('Play with these choices'),
              ),
              if (_choices.isEmpty)
                const Text(
                  'To use Smart Play, change at least one section. For the original recording, go back.',
                ),
            ],
            if (busy) ...[
              const LinearProgressIndicator(
                semanticsLabel: 'Preparing Smart Play',
              ),
              OutlinedButton(
                onPressed: () => _transfer?.cancel(),
                child: const Text('Cancel'),
              ),
            ] else if (_catalog == null)
              OutlinedButton(
                onPressed: _load,
                child: const Text('Retry loading Smart Play options'),
              ),
            if (_status.isNotEmpty)
              Semantics(liveRegion: true, child: Text(_status)),
          ],
        ),
      ),
    );
  }
}
