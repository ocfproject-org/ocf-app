// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'official.dart';
import 'smart.dart';
import 'local_storage.dart';
import 'transport_platform.dart';

class SmartPage extends StatefulWidget {
  const SmartPage({
    super.key,
    required this.root,
    required this.offer,
    required this.engine,
    required this.onStarted,
  });

  final Directory root;
  final OfficialAudio offer;
  final NativeEngine engine;
  final void Function(OfficialAudio, String, {File? temporary}) onStarted;

  @override
  State<SmartPage> createState() => _SmartPageState();
}

class _SmartPageState extends State<SmartPage> {
  SmartTransfer? _transfer;
  SmartCatalog? _catalog;
  final Map<String, String> _choices = {};
  String _status = '';
  bool _save = true;

  Directory get _settings =>
      Directory('${widget.root.path}/smart-play-settings');
  File get _preferences =>
      File('${_settings.path}/${widget.offer.assetId}.json');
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
      final catalog = await transfer.catalog();
      final controls = catalog.controls(widget.offer.functionId);
      final saved = <String, String>{};
      if (await _preferences.exists() && await _preferences.length() < 8192) {
        try {
          final raw = jsonDecode(await _preferences.readAsString());
          if (raw is Map) {
            for (final c in controls) {
              final choice = raw[c.id];
              if (choice is String && c.options.contains(choice))
                saved[c.id] = choice;
            }
          }
        } on FormatException {
          // A malformed local preference does not prevent a new session.
        }
      }
      if (mounted) {
        setState(() {
          _catalog = catalog;
          _choices
            ..clear()
            ..addAll(saved);
          _status = controls.isEmpty
              ? 'No published Smart Play edits for this session.'
              : '';
        });
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _status = 'Could not load the published Smart Play options. Original playback is unchanged.',
        );
    } finally {
      transfer.close();
      if (mounted) setState(() => _transfer = null);
    }
  }

  Future<void> _play() => officialCacheAccess.use(_playLeased);

  Future<void> _playLeased() async {
    final catalog = _catalog;
    if (_transfer != null || catalog == null || _choices.isEmpty) return;
    final transfer = SmartTransfer();
    final choices = Map<String, String>.of(_choices);
    setState(() {
      _transfer = transfer;
      _status = 'Checking selected audio…';
    });
    File? ready;
    var playing = false;
    try {
      ready = await transfer.prepare(
        widget.root,
        widget.offer,
        catalog,
        choices,
        progress: (status) {
          if (mounted) setState(() => _status = status);
        },
      );
      if (!mounted || transfer.cancelled) return;
      if (_save) {
        await _settings.create(recursive: true);
        final temporary = await _settings.createTemp('.save-');
        try {
          final file = File('${temporary.path}/choices.json');
          await file.writeAsString(jsonEncode(choices), flush: true);
          await file.rename(_preferences.path);
        } finally {
          await temporary.delete(recursive: true);
        }
      }
      if (!mounted || transfer.cancelled) return;
      await preparePlayback();
      if (!mounted || transfer.cancelled) return;
      widget.engine.playFile(ready.path, false, 0, 0);
      playing = true;
      widget.onStarted(widget.offer, 'Smart Play');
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
    final busy = _transfer != null;
    final controls = _controls;
    return Scaffold(
      appBar: AppBar(title: Text('Smart Play: ${widget.offer.title}')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Choose only the sections you want to change. Smart Play combines the original and shared clips on this device. The first play downloads the required audio.',
          ),
          for (final c in controls)
            DropdownButtonFormField<String>(
              key: ValueKey(c.id),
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
              onPressed: busy || _choices.isEmpty ? null : _play,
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
    );
  }
}
