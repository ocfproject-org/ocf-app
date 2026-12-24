// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show ValueListenable, visibleForTesting;
import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'official.dart';
import 'navigation_path.dart';
import 'smart.dart';
import 'imported_smart.dart';
import 'web_backup.dart';
import 'web_backup_store.dart';
import 'local_storage.dart';
import 'media.dart';
import 'playback_effects.dart';
import 'transport_platform.dart';
import 'portable_store_access.dart';
import 'smart_choice_store.dart';
import 'listening_help.dart';
import 'l10n/app_localizations.dart';
import 'l10n/playback_copy.dart';
import 'l10n/strings.dart';

class SmartPage extends StatefulWidget {
  const SmartPage({
    super.key,
    required this.root,
    required this.offer,
    this.engine,
    required this.onStarted,
    this.onPresented,
    this.transportFooter,
    this.playbackActive,
    this.playVerifiedSmart,
    this.loadCatalogForTest,
    this.displayTitle,
  }) : assert(engine != null || playVerifiedSmart != null);

  final Directory root;
  final OfficialAudio offer;
  final NativeEngine? engine;
  final OfficialPlaybackStarted onStarted;
  final OfficialPlaybackPresented? onPresented;
  final Widget? transportFooter;
  final ValueListenable<bool>? playbackActive;
  final void Function(OfficialAudio offer, String path)? playVerifiedSmart;
  final String? Function(AppLocalizations)? displayTitle;

  @visibleForTesting
  final Future<SmartCatalog> Function()? loadCatalogForTest;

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
  String Function(PlaybackCopy)? _status;

  String _title(AppLocalizations copy) =>
      widget.displayTitle?.call(copy) ?? widget.offer.title;
  int? _downloadPercent;
  bool _save = true, _saving = false, _hasOverride = false;
  Map<String, String> _defaultChoices = const {};
  String? _preferenceError;
  String? _preferenceNotice;

  SmartChoiceStore get _defaultPreferences =>
      SmartChoiceStore.appDefault(widget.root);

  Map<String, String> _applicable(
    Map<String, String>? values,
    List<SmartControl> controls,
  ) => {
    for (final c in controls)
      if (c.options.contains(values?[c.id])) c.id: values![c.id]!,
  };

  Future<void> _changePreference(
    Future<void> Function() write,
    void Function() apply,
    String notice,
  ) async {
    if (_transfer != null || _saving) return;
    setState(() {
      _saving = true;
      _preferenceError = _preferenceNotice = null;
    });
    try {
      await write();
      if (mounted)
        setState(() {
          apply();
          _preferenceNotice = notice;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _preferenceError = ocfStrings(context).smartDefaultSaveFailed;
        });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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
      _status = (copy) => copy.smartLoading;
    });
    try {
      final (catalog, offline) = await officialCacheAccess.use(() async {
        final fixture = widget.loadCatalogForTest;
        if (fixture != null) return (await fixture(), true);
        final resolver = await SmartOfflineResolver.forOffer(
          widget.root,
          widget.offer,
        );
        return (await transfer.catalog(offline: resolver), resolver != null);
      });
      final controls = catalog.controls(widget.offer.functionId);
      final raw = await _preferences.load();
      final saved = _applicable(raw, controls);
      final defaults = _applicable(await _defaultPreferences.load(), controls);
      // Legacy maps are full recording selections, not patches. An explicit
      // empty map records Original; wholly stale nonempty maps do not apply.
      final hasOverride = raw?.isEmpty == true || saved.isNotEmpty;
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
          _defaultChoices = defaults;
          _hasOverride = hasOverride;
          _save = hasOverride || defaults.isEmpty;
          _choices
            ..clear()
            ..addAll(hasOverride ? saved : defaults);
          _status = controls.isEmpty ? (copy) => copy.smartEmpty : null;
        });
      }
    } on PortableStoreBusy {
      if (mounted) setState(() => _status = (copy) => copy.core.recStoreBusy);
    } catch (_) {
      if (mounted)
        setState(
          () => _status = (copy) => copy.smartVerifyFailed,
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
        _saving ||
        catalog == null ||
        _choices.isEmpty ||
        widget.playbackActive?.value == true)
      return;
    final transfer = SmartTransfer();
    final copy = ocfStrings(context);
    final words = PlaybackCopy(copy);
    String? token;
    var attempted = false;
    String downloadLabel(SmartSourceDownload event, PlaybackCopy labels) {
      final key = event.key;
      // Use the function name rather than the internal recording ID.
      final asset = key.startsWith('original-')
          ? _title(labels.core)
          : labels.sharedSource(key);
      return labels.core.smartDownloadAudio(asset);
    }
    Future<void> closeNotice() async {
      final active = token;
      token = null;
      if (active == null) return;
      try {
        await ManagedLibrary.channel.invokeMethod<void>(
          'stopOfficialPackDownloadService', {'token': active},
        );
      } catch (_) {
        // In-app progress is independent of the notification.
      }
    }
    Future<void> nativeProgress(String status, int? percent) async {
      final active = token;
      if (active == null || transfer.cancelled) return;
      try {
        await ManagedLibrary.channel.invokeMethod<void>(
          'progressOfficialPackDownloadService',
          {'token': active, 'status': status, 'percent': percent},
        );
      } catch (_) {
        // In-app progress is independent of the notification.
      }
    }
    final choices = Map<String, String>.of(_choices);
    setState(() {
      _transfer = transfer;
      _status = (copy) => copy.smartChecking;
      _downloadPercent = null;
    });
    File? ready;
    var playing = false;
    try {
      final offline = await SmartOfflineResolver.forOffer(
        widget.root,
        widget.offer,
      );
      if (_loadedOffline && offline == null) {
        throw const FormatException('The offline edition is no longer available.');
      }
      ready = await transfer.prepare(
        widget.root,
        widget.offer,
        catalog,
        choices,
        offline: offline,
        sourceProgress: (source) {
          String status(PlaybackCopy labels) => source == null
              ? labels.smartAssembly
              : source.startsWith('original-')
              ? labels.smartOriginalVerification
              : labels.smartVerifySource(source);
          if (mounted) setState(() {
            _status = status;
            _downloadPercent = null;
          });
          unawaited(nativeProgress(status(mounted ? PlaybackCopy(ocfStrings(context)) : words), null));
        },
        downloadStarted: (event) async {
          final currentWords = mounted ? PlaybackCopy(ocfStrings(context)) : words;
          final status = downloadLabel(event, currentWords);
          if (mounted) setState(() {
            _status = (labels) => downloadLabel(event, labels);
            _downloadPercent = 0;
          });
          if (!attempted && Platform.isAndroid && mounted && !transfer.cancelled) {
            attempted = true;
            try {
              token = await ManagedLibrary.channel.invokeMethod<String>(
                'startOfficialPackDownloadService',
                {'title': _title(currentWords.core), 'status': status},
              );
            } catch (_) {
              // Another transfer or system settings can prevent a notice.
            }
          } else {
            unawaited(nativeProgress(status, 0));
          }
        },
        downloadProgress: (event) {
          final next = event.received * 100 ~/ event.total;
          if (!mounted || next == _downloadPercent) return;
          String status(PlaybackCopy labels) => next == 100
              ? labels.core.ofbedVerifying : downloadLabel(event, labels);
          setState(() {
            _status = status;
            _downloadPercent = next;
          });
          unawaited(nativeProgress(status(PlaybackCopy(ocfStrings(context))), next == 100 ? null : next));
        },
      );
      await closeNotice();
      if (!mounted || transfer.cancelled ||
          ModalRoute.of(context)?.isCurrent != true) return;
      if (_save) {
        await _preferences.save(choices);
        if (mounted) setState(() => _hasOverride = true);
      }
      if (!mounted || transfer.cancelled) return;
      if (!mounted || !await playbackEffects.allow(context)) return;
      if (!mounted || transfer.cancelled ||
          ModalRoute.of(context)?.isCurrent != true) return;
      final copy = ocfStrings(context);
      final localizedTitle = widget.displayTitle?.call(copy);
      final metadataToken = await preparePlayback(
        title: localizedTitle ?? widget.offer.title,
        subtitle: localizedTitle == null
            ? '${widget.offer.voice} · Smart Play'
            : '${widget.offer.voice} · Smart Play · ${copy.officialEnglishRecording}',
      );
      if (!mounted || transfer.cancelled) return;
      if (widget.playbackActive?.value == true ||
          ModalRoute.of(context)?.isCurrent != true) return;
      final start = widget.playVerifiedSmart;
      if (start == null) {
        widget.engine!.playRecording(ready.path, false, 0, 0);
      } else {
        start(widget.offer, ready.path);
      }
      playing = true;
      final presented = widget.onPresented;
      if (presented == null) {
        widget.onStarted(
          widget.offer, 'Smart Play', metadataToken: metadataToken,
        );
      } else {
        presented(
          widget.offer, 'Smart Play', metadataToken: metadataToken,
          localizedTitle: localizedTitle,
        );
      }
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
    } on PortableStoreBusy {
      if (mounted) setState(() => _status = (copy) => copy.core.recStoreBusy);
    } catch (_) {
      if (mounted)
        setState(
          () => _status = (copy) => transfer.cancelled
              ? copy.smartCancelled
              : copy.smartPrepareFailed,
        );
    } finally {
      await closeNotice();
      if (!playing && ready != null) {
        try {
          await ready.parent.delete(recursive: true);
        } on FileSystemException {
          /* Best effort. */
        }
      }
      transfer.close();
      if (mounted) setState(() {
        _transfer = null;
        _downloadPercent = null;
      });
    }
  }

  @override
  void dispose() {
    _transfer?.cancel();
    super.dispose();
  }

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
    final busy = _transfer != null || _saving;
    final copy = ocfStrings(context);
    final controls = _controls;
    final words = PlaybackCopy(copy);
    final status = _status?.call(words);
    return Scaffold(
      bottomNavigationBar: widget.transportFooter == null
          ? null
          : SafeArea(top: false, child: widget.transportFooter!),
      appBar: AppBar(
        title: Text(words.smartTitle(_title(copy))),
        actions: const [AppHelpButton(AppHelpTopic.smartPlay)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            if (playbackActive)
              Text(copy.detailPlaybackActive),
            NavigationPath([
              copy.officialAudio,
              _title(copy),
              'Smart Play',
            ]),
            Text(words.smartInstructions),
            if (_imported case final imported?) ...[
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => setState(() {
                        _choices
                          ..clear()
                          ..addAll(imported.choices);
                        _formRevision++;
                        _status = (copy) => imported.choices.isEmpty
                            ? copy.smartWebsiteOriginal
                            : copy.smartWebsiteReview;
                      }),
                child: Text(
                  imported.sessionSpecific
                      ? words.smartImportSession
                      : words.smartImportDefault,
                ),
              ),
            ],
            if (_preferenceError ?? _preferenceNotice case final message?)
              Semantics(liveRegion: true, child: Text(message)),
            if (_hasOverride)
              Text(copy.smartSessionOverrideHelp)
            else if (_defaultChoices.isNotEmpty)
              Text(copy.smartDefaultApplied),
            for (final c in controls)
              DropdownButtonFormField<String>(
                key: ValueKey((c.id, _formRevision)),
                initialValue: _choices[c.id] ?? '',
                isExpanded: true,
                decoration: InputDecoration(labelText: words.smartControl(c.id, english: c.label)),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: Text(words.smartOriginal(c.original)),
                  ),
                  for (final value in c.options)
                    DropdownMenuItem(value: value, child: Text(words.smartOption(value))),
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
                title: Text(words.smartRemember),
                value: _save,
                onChanged: busy
                    ? null
                    : (value) => setState(() => _save = value ?? false),
              ),
              FilledButton(
                onPressed: busy || playbackActive || _choices.isEmpty
                    ? null
                    : _play,
                child: Text(words.smartPlaySelection),
              ),
              if (_choices.isNotEmpty)
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () {
                          final choices = Map<String, String>.of(_choices);
                          unawaited(
                            _changePreference(
                              () => _defaultPreferences.save(choices),
                              () {
                                _defaultChoices = choices;
                                if (!_hasOverride) _save = false;
                              },
                              copy.smartDefaultSaved,
                            ),
                          );
                        },
                  child: Text(copy.smartDefaultUse),
                ),
              if (_hasOverride)
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => unawaited(
                          _changePreference(_preferences.clear, () {
                            _hasOverride = false;
                            _save = _defaultChoices.isEmpty;
                            _choices
                              ..clear()
                              ..addAll(_defaultChoices);
                            _formRevision++;
                          }, copy.smartSessionReset),
                        ),
                  child: Text(copy.smartSessionUseDefault),
                ),
              if (_choices.isEmpty && _defaultChoices.isNotEmpty)
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => unawaited(
                          _changePreference(
                            () => _preferences.save(const {}),
                            () {
                              _hasOverride = true;
                              _save = true;
                            },
                            copy.smartSessionOriginalSaved,
                          ),
                        ),
                  child: Text(copy.smartSessionRememberOriginal),
                ),
              if (_choices.isEmpty)
                Text(words.smartChooseChange),
            ],
            if (_transfer != null) ...[
              LinearProgressIndicator(
                value: _downloadPercent == null ? null : _downloadPercent! / 100,
                semanticsLabel: status,
              ),
              OutlinedButton(
                onPressed: () => _transfer?.cancel(),
                child: Text(copy.cancel),
              ),
            ] else if (_catalog == null)
              OutlinedButton(
                onPressed: _load,
                child: Text(words.smartRetry),
              ),
            if (status != null)
              Semantics(liveRegion: true, child: Text(status)),
          ],
        ),
      ),
    );
  }
}
