// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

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
  AppLocalizations _s = AppLocalizationsEn();
  bool _dependenciesReady = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
    if (!_dependenciesReady) {
      _dependenciesReady = true;
      if (_status == 'Loading available Smart Play options…') {
        _status = _s.smartSettingsLoading;
      }
    }
  }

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
      _status = _s.smartSettingsLoading;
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
          _status = controls.isEmpty ? _s.smartSettingsEmpty : '';
        });
      }
    } on PortableStoreBusy catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } catch (_) {
      if (mounted) setState(() => _status = _s.smartSettingsUnverified);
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
      _status = _s.smartSettingsCheckingAudio;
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
          if (mounted) {
            setState(() => _status = _progressCopy(status));
          }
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
              ? _s.smartSettingsCanceled
              : _s.smartSettingsFailed,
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

  // Keep the backend progress contract and clip IDs unchanged. Localization
  // is applied only to recognized messages in this screen.
  String _progressCopy(String status) {
    const verifying = 'Verifying ';
    if (status == 'Verifying original audio…') {
      return _s.smartSettingsVerifyOriginal;
    }
    if (status == 'Putting your selected sections together…') {
      return _s.smartSettingsCombine;
    }
    if (status.startsWith(verifying) && status.endsWith('…')) {
      return _s.smartSettingsVerifyClip(
        status.substring(verifying.length, status.length - 1),
      );
    }
    return status;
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
        title: Text(_s.smartSettingsTitle(widget.offer.title)),
        actions: const [AppHelpButton(AppHelpTopic.smartPlay)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (playbackActive) Text(_s.smartSettingsStopCurrent),
            NavigationPath([
              _s.smartSettingsNavigationRoot,
              widget.offer.title,
              'Smart Play',
            ]),
            Text(_s.smartSettingsHow),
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
                            ? _s.smartSettingsImportOriginal
                            : _s.smartSettingsImportReview;
                      }),
                child: Text(
                  imported.sessionSpecific
                      ? _s.smartSettingsImportSession
                      : _s.smartSettingsImportDefault,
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
                    child: Text(_s.smartSettingsOriginal(label(c.original))),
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
                title: Text(_s.smartSettingsRemember),
                value: _save,
                onChanged: busy
                    ? null
                    : (value) => setState(() => _save = value ?? false),
              ),
              FilledButton(
                onPressed: busy || playbackActive || _choices.isEmpty
                    ? null
                    : _play,
                child: Text(_s.smartSettingsPlay),
              ),
              if (_choices.isEmpty) Text(_s.smartSettingsNeedChange),
            ],
            if (busy) ...[
              LinearProgressIndicator(
                semanticsLabel: _s.smartSettingsPreparing,
              ),
              OutlinedButton(
                onPressed: () => _transfer?.cancel(),
                child: Text(_s.cancel),
              ),
            ] else if (_catalog == null)
              OutlinedButton(
                onPressed: _load,
                child: Text(_s.smartSettingsRetry),
              ),
            if (_status.isNotEmpty)
              Semantics(liveRegion: true, child: Text(_status)),
          ],
        ),
      ),
    );
  }
}
