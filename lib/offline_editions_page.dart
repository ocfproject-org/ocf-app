// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'diagnostics.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'l10n/official_copy_strings.dart';
import 'local_storage.dart';
import 'media.dart';
import 'offline_editions.dart';
import 'official.dart';
import 'official_focus_beds.dart';
import 'official_audio_export.dart';

typedef EditionEnvironment = ({int? available, bool validated, bool unmetered});
typedef EditionExport = Future<OfficialAudioExportResult?> Function(
  List<OfficialAudio> recordings,
  OfficialRecordingFormat format, {
  required OfficialCopyProgress onProgress,
});

typedef _EditionMessage = String Function(AppLocalizations strings);

enum _NetworkGate { internet, unmetered, space }

class _EditionEnvironmentException implements Exception {
  const _EditionEnvironmentException(this.gate, [this.bytes = 0]);
  final _NetworkGate gate;
  final int bytes;

  String message(AppLocalizations strings) => switch (gate) {
    _NetworkGate.internet => strings.offlineEditionInternet,
    _NetworkGate.unmetered => strings.offlineEditionUnmetered,
    _NetworkGate.space => strings.offlineEditionSpace(_size(strings, bytes)),
  };
}

String _size(AppLocalizations strings, int bytes) {
  const gib = 1024 * 1024 * 1024;
  final large = bytes >= gib;
  final formatted = NumberFormat.decimalPatternDigits(
    locale: strings.localeName,
    decimalDigits: large ? 2 : 1,
  ).format(bytes / (large ? gib : 1024 * 1024));
  return '$formatted ${large ? 'GiB' : 'MiB'}';
}

Future<EditionEnvironment> editionTransferEnvironment(Directory root) async {
  if (Platform.isAndroid) {
    final row = await ManagedLibrary.channel.invokeMapMethod<String, Object?>(
      'officialPackTransferEnvironment',
    );
    return (
      available: row?['availableBytes'] as int?,
      validated: row?['validated'] == true,
      unmetered: row?['unmetered'] == true,
    );
  }
  int? available;
  if (Platform.isLinux) {
    try {
      final run = await Process.run('df', ['-B1', '--', root.path]);
      if (run.exitCode == 0) {
        final line = (run.stdout as String).trim().split('\n').last;
        final cells = line.trim().split(RegExp(r'\s+'));
        if (cells.length >= 5) available = int.tryParse(cells[3]);
      }
    } catch (_) {
      // The file system can still reject writes; no false space guarantee.
    }
  }
  return (available: available, validated: true, unmetered: true);
}

class OfflineEditionsPage extends StatefulWidget {
  const OfflineEditionsPage({
    super.key,
    required this.root,
    required this.packs,
    required this.supplementFor,
    required this.hasSmartPlay,
    this.preferredFormat = OfficialRecordingFormat.mp3,
    this.smartRevisionFor,
    this.export,
    this.environment,
    this.createTransfer,
    this.focusBeds,
    this.showAndroidMeteredOptionForTest,
    this.androidBackgroundForTest,
  });
  final Directory root;
  final List<OfflineEdition> packs;
  final OfflineEditionSupplement? Function(
    OfflineEdition pack,
    OfficialRecordingFormat format,
    bool includeSmartPlay,
  )
  supplementFor;
  final String? Function(OfflineEdition pack)? smartRevisionFor;
  final bool Function(OfflineEdition pack) hasSmartPlay;
  final OfficialRecordingFormat preferredFormat;
  final EditionExport? export;
  final Future<EditionEnvironment> Function()? environment;
  final OfficialTransfer Function()? createTransfer;
  final OfflineEditionFocusBeds? focusBeds;

  // Exercise Android's metered option in host widget fixtures without
  // exposing the native foreground-service or network channels.
  @visibleForTesting
  final bool? showAndroidMeteredOptionForTest;

  @visibleForTesting
  final bool? androidBackgroundForTest;

  @override
  State<OfflineEditionsPage> createState() => _OfflineEditionsPageState();
}

class _OfflineEditionsPageState extends State<OfflineEditionsPage> {
  late final _store = OfflineEditionStore(widget.root);
  late OfflineEdition? _pack = widget.packs.firstOrNull;
  late OfficialRecordingFormat _format = widget.preferredFormat;
  bool _includeSmartPlay = false, _partial = false;
  bool _busy = false, _loading = true, _ready = false, _originalsReady = false;
  bool _transcriptsReady = true, _smartReady = false;
  bool _includeFocusBeds = true;
  List<OfficialFocusBed> _missingFocusBeds = const [];
  int _remainingFocusBytes = 0;
  bool get _wantsFocusBeds =>
      _includeFocusBeds && widget.focusBeds?.beds.isNotEmpty == true;
  int _bedBytes(Iterable<OfficialFocusBed> beds) =>
      beds.fold(0, (sum, bed) => sum + bed.bytes);
  List<String> _downloads = const [];
  bool _metered = false;
  int _done = 0, _total = 0, _statusRevision = 0;
  _EditionMessage? _status;
  bool _statusIsError = false;
  EditionStage? _phase;
  PendingEditionDownload? _pending;

  late final _queue = _editionQueues.putIfAbsent(
    widget.root.absolute.path,
    _EditionQueue.new,
  );

  bool get _editingLocked => _busy && _job == null;

  @override
  void initState() {
    super.initState();
    _queue.addListener(_queueChanged);
    final job = _queue.job;
    if (job == null) {
      unawaited(_restoreSelection());
    } else {
      _attach(job);
      unawaited(_reload());
    }
  }

  Future<void> _restoreSelection({bool preserveSelection = false}) async {
    final pending = await _store.pendingDownload();
    if (!mounted) return;
    if (preserveSelection) {
      _pending = pending;
      await _reload();
      return;
    }
    if (pending != null) {
      final pack = widget.packs
          .where(
            (pack) =>
                pack.tag == pending.tag &&
                pack.manifest == pending.manifest &&
                pack.supports(pending.format),
          )
          .firstOrNull;
      final wantsSmart = pending.smartRevision != null;
      if (pack != null &&
          (!wantsSmart ||
              (_canIncludeSmart(pack, pending.format) &&
                  widget.smartRevisionFor?.call(pack) ==
                      pending.smartRevision))) {
        setState(() {
          if (_pack?.tag != pack.tag ||
              _pack?.manifest != pack.manifest ||
              _format != pending.format) {
            _metered = false;
          }
          _pack = pack;
          _format = pending.format;
          _includeSmartPlay = wantsSmart;
          _includeFocusBeds = pending.focusBeds;
          _pending = pending;
        });
      }
    }
    // Opening the picker is read-only. An interrupted selection still wins,
    // otherwise show the downloaded encoding rather than offering it again.
    final current = _pack;
    if (_pending == null &&
        current != null &&
        await _store.verifiedOriginals(current, format: _format) == null) {
      for (final format in OfficialRecordingFormat.values) {
        if (format == _format) continue;
        if (await _store.verifiedOriginals(current, format: format) == null)
          continue;
        if (mounted) {
          setState(() {
            _format = format;
            _metered = false;
          });
        }
        break;
      }
    }
    if (!mounted) return;
    await _reload();
  }

  PendingEditionDownload _selection(OfflineEdition pack) => (
    tag: pack.tag,
    manifest: pack.manifest,
    format: _format,
    smartRevision: _needsSmart(pack, _format)
        ? widget.smartRevisionFor?.call(pack)
        : null,
    focusBeds: _wantsFocusBeds,
  );

  Future<bool> _optionalReady(
    Future<bool> Function(Directory)? verify,
    Directory? folder,
  ) async {
    if (verify == null || folder == null) return true;
    try {
      return await verify(folder);
    } on FileSystemException {
      return false;
    } on FormatException {
      return false;
    }
  }

  Future<void> _reload() async {
    final pack = _pack;
    final format = _format;
    final query = ++_statusRevision;
    setState(() => _loading = true);
    try {
      final downloads = await _store.downloadedTags();
      final wantsSmart = pack != null && _needsSmart(pack, format);
      final base = pack == null
          ? null
          : widget.supplementFor(pack, format, false);
      final s = wantsSmart ? _supplement(pack, format) : null;
      final receipt = pack == null
          ? null
          : await _store.verifiedOriginals(pack, format: format);
      final originalsReady = receipt != null;
      final folder = pack == null ? null : _store.directory(pack);
      final transcriptsReady =
          !originalsReady || await _optionalReady(base?.quickVerify, folder);
      final verifySmart = s?.quickVerifySmart ?? s?.quickVerify;
      final smartReady =
          !wantsSmart ||
          (receipt != null &&
              s?.revision != null &&
              receipt.smartRevision == s!.revision &&
              await _optionalReady(verifySmart, folder));
      final missingBeds =
          await widget.focusBeds?.missing() ?? const <OfficialFocusBed>[];
      final remainingFocusBytes =
          await widget.focusBeds?.remainingBytes(missingBeds) ?? 0;
      final ready =
          originalsReady &&
          smartReady &&
          (!_wantsFocusBeds || missingBeds.isEmpty);
      final partial =
          !originalsReady &&
          pack != null &&
          pack.supports(format) &&
          await _store.remainingOriginalBytes(pack, format: format) <
              pack.recordingBytes(format);
      if (mounted && query == _statusRevision) {
        setState(() {
          _ready = ready;
          _smartReady = smartReady;
          _missingFocusBeds = missingBeds;
          _remainingFocusBytes = remainingFocusBytes;
          _originalsReady = originalsReady;
          _transcriptsReady = transcriptsReady;
          _downloads = downloads;
          _partial = partial;
        });
      }
    } on FileSystemException {
      if (mounted && query == _statusRevision) {
        setState(() {
          _ready = _originalsReady = _partial = false;
          _transcriptsReady = true;
          _downloads = const [];
          _status = (l10n) => l10n.offlineEditionFailed;
        });
      }
    } finally {
      if (mounted && query == _statusRevision) setState(() => _loading = false);
    }
  }

  bool _canIncludeSmart(OfflineEdition pack, OfficialRecordingFormat format) =>
      format == OfficialRecordingFormat.flac &&
      widget.hasSmartPlay(pack) &&
      pack.supports(format) &&
      widget.smartRevisionFor?.call(pack) != null;

  bool _needsSmart(OfflineEdition pack, OfficialRecordingFormat format) =>
      _includeSmartPlay && _canIncludeSmart(pack, format);

  OfflineEditionSupplement? _supplement(
    OfflineEdition pack,
    OfficialRecordingFormat format,
  ) => widget.supplementFor(pack, format, _needsSmart(pack, format));

  String _downloadVersion(String tag) =>
      widget.packs.where((pack) => pack.tag == tag).firstOrNull?.version ??
      tag.substring('audio-'.length);

  void _queueChanged() {
    if (!mounted) return;
    final job = _queue.job;
    if (job != null && !identical(_job, job)) _attach(job);
    setState(() {});
  }

  Future<void> _start({bool transcriptsOnly = false}) async {
    final pack = _pack;
    if (pack == null || _editingLocked || _loading || !pack.supports(_format))
      return;
    final format = _format;
    final selection = _selection(pack);
    final focusBeds = widget.focusBeds;
    final includeBeds = !transcriptsOnly && _wantsFocusBeds;
    final smart = !transcriptsOnly && _needsSmart(pack, format);
    final supplementFor = widget.supplementFor;
    final root = widget.root;
    final environment = widget.environment;
    final transferFor = widget.createTransfer;
    final androidBackground = widget.androidBackgroundForTest ?? Platform.isAndroid;
    final copy = ocfStrings(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final metered = _metered;
    if ((transcriptsOnly || smart) &&
        supplementFor(pack, format, smart) == null)
      return;
    final pending = await _store.pendingDownload();
    if (!mounted || _editingLocked) return;
    if (_queue.head?.identity != (pending, false) &&
        pending != null &&
        !transcriptsOnly &&
        pending != selection &&
        widget.packs.any(
          (p) => p.tag == pending.tag && p.manifest == pending.manifest,
        )) {
      await _restoreSelection();
      return;
    }
    _queue.updateNotificationCopy(ocfStrings(context));
    _queue.add(
      _EditionRequest(
        identity: _editionIdentity(selection, transcriptsOnly),
        title:
            '${pack.version} · ${format.label}'
            '${transcriptsOnly ? ' · ${copy.offlineEditionAddTranscripts}' : ''}',
        initialMetered: metered,
        begin: (approvedMetered) => _OfflineEditionJob(
          root: root,
          pack: pack,
          selection: selection,
          l10n: copy,
          androidBackground: androidBackground,
          environment: environment,
          focusBeds: focusBeds,
          includeBeds: includeBeds,
          transcriptsOnly: transcriptsOnly,
          metered: approvedMetered,
        ),
        run: (job) async {
          final transfer = transferFor?.call() ?? OfficialTransfer();
          await job.run(transfer, supplementFor(pack, format, smart));
          final notice = job.completionNotice;
          if (notice != null &&
              messenger != null &&
              messenger.mounted &&
              (!mounted || ModalRoute.isCurrentOf(context) != true)) {
            messenger.showSnackBar(SnackBar(content: Text(notice)));
          }
        },
      ),
    );
  }

  _OfflineEditionJob? _job;

  void _attach(_OfflineEditionJob job) {
    _job?.removeListener(_observeJob);
    _job = job;
    job.addListener(_observeJob);
    _observeJob();
  }

  void _observeJob() {
    if (!mounted || _job == null) return;
    final job = _job!;
    setState(() {
      _busy = job._busy;
      _status = job._status;
      _statusIsError = job._statusIsError;
      _done = job._done;
      _total = job._total;
      _phase = job._phase;
    });
    if (!job._busy && job._status != null) {
      job.removeListener(_observeJob);
      _job = null;
      unawaited(_restoreSelection(preserveSelection: true));
    }
  }

  OfflineEdition? _restorableParkedPack(_EditionIdentity identity) {
    final (plan, transcriptsOnly) = identity;
    final pack = widget.packs.where(
      (candidate) => candidate.tag == plan.tag &&
          candidate.manifest == plan.manifest &&
          candidate.supports(plan.format),
    ).firstOrNull;
    if (pack == null ||
        (plan.focusBeds && widget.focusBeds?.beds.isNotEmpty != true) ||
        (plan.smartRevision != null &&
            (!_canIncludeSmart(pack, plan.format) ||
                widget.smartRevisionFor?.call(pack) != plan.smartRevision)) ||
        (transcriptsOnly &&
            widget.supplementFor(pack, plan.format, false) == null)) {
      return null;
    }
    return pack;
  }

  void _resumeParked(_EditionIdentity identity) {
    final pack = _pack;
    if (pack == null ||
        _editionIdentity(_selection(pack), identity.$2) != identity) return;
    _queue.resume(identity: identity, metered: _metered);
  }

  void _restoreParkedOptions(_EditionIdentity identity, OfflineEdition pack) {
    if (!_queue.parked || _queue.head?.identity != identity) return;
    final plan = identity.$1;
    setState(() {
      _pack = pack;
      _format = plan.format;
      _includeFocusBeds = plan.focusBeds;
      _includeSmartPlay = plan.smartRevision != null;
      _metered = false;
      _ready = _originalsReady = _partial = false;
    });
    unawaited(_reload());
  }

  Future<void> _remove(String tag) async {
    if (_queue.hasRequests || !_downloads.contains(tag) || _busy || _loading)
      return;
    final version = _downloadVersion(tag);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(ocfStrings(context).offlineEditionRemoveTitle(version)),
        content: Text(ocfStrings(context).offlineEditionRemoveHelp),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(ocfStrings(context).offlineEditionKeep),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(ocfStrings(context).offlineEditionRemove),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy || _queue.hasRequests) return;
    setState(() {
      _busy = true;
      _statusIsError = false;
    });
    try {
      await officialCacheAccess.clear(() => _store.removeDownload(tag));
      if (_pending?.tag == tag) _pending = null;
      if (mounted)
        setState(() => _status = (l10n) => l10n.offlineEditionRemoved);
    } catch (_) {
      if (mounted)
        setState(() => _status = (l10n) => l10n.offlineEditionRemoveFailed);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        await _reload();
      }
    }
  }

  Future<void> _export() async {
    final pack = _pack;
    final export = widget.export;
    if (_queue.hasRequests ||
        pack == null ||
        export == null ||
        !_originalsReady ||
        _busy)
      return;
    final format = _format;
    final previous = _status;
    final previousError = _statusIsError;
    setState(() {
      _busy = true;
      _status = (l10n) => l10n.officialStatusVerifyingCopy(format.label);
      _statusIsError = false;
    });
    try {
      final result = await officialCacheAccess.use(
        () => export(
          pack.recordings,
          format,
          onProgress: (completed, total) {
            if (!mounted ||
                !_busy ||
                total != pack.recordings.length ||
                completed < 0 ||
                completed >= total)
              return;
            setState(
              () =>
                  _status = (l10n) =>
                      l10n.officialStatusCopyProgress(completed, total),
            );
          },
        ),
      );
      if (mounted) {
        setState(() {
          _status = result == null
              ? previous
              : (l10n) => officialCopyStatus(l10n, result);
          _statusIsError = result == null
              ? previousError
              : result.issue != null;
        });
      }
    } on OfficialAudioExportSourceException {
      if (mounted) {
        setState(() {
          _status = (l10n) => l10n.officialStatusCopyInvalid(format.label);
          _statusIsError = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _status = (l10n) => l10n.offlineEditionCopyFailed;
          _statusIsError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _queue.removeListener(_queueChanged);
    _job?.removeListener(_observeJob);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    final pack = _pack;
    final supplement = pack == null ? null : _supplement(pack, _format);
    final blocked =
        pack != null && _needsSmart(pack, _format) && supplement == null;
    final supported = pack?.supports(_format) ?? false;
    final resumeSelection = pack != null && _pending == _selection(pack);
    final originals = supported ? pack!.recordingBytes(_format) : 0;
    final additional = supplement?.bytes ?? 0;
    final focusBytes = _wantsFocusBeds ? _bedBytes(widget.focusBeds!.beds) : 0;
    final total = originals + additional + focusBytes;
    final transferring = _busy && _job?._transfer != null;
    final parkedIdentity = _queue.parked ? _queue.head?.identity : null;
    final parkedSelection = parkedIdentity?.$1;
    final sameParkedSelection =
        parkedSelection != null &&
        parkedSelection.tag == pack?.tag &&
        parkedSelection.manifest == pack?.manifest &&
        parkedSelection.format == _format;
    final transcriptsRetry = parkedIdentity?.$2 == true;
    final matchesParkedPlan = pack != null && parkedIdentity != null &&
        _editionIdentity(_selection(pack), transcriptsRetry) == parkedIdentity;
    final restorePack = parkedIdentity == null || matchesParkedPlan
        ? null
        : _restorableParkedPack(parkedIdentity);
    final canManageFiles = !_loading && !_busy && !_queue.hasRequests;
    final parkedFeedback = _queue.parkedFeedback;
    final (visibleStatus, visibleStatusIsError) = parkedFeedback == null
        ? (_status, _statusIsError)
        : sameParkedSelection || !parkedFeedback.$2
        ? parkedFeedback
        : (null, false);
    final colors = Theme.of(context).colorScheme;
    final fraction = _transferFraction(_done, _total, _phase);
    return PopScope(
      canPop: !_busy || _job != null,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.offlineEditionTitle)),
        bottomNavigationBar: pack == null && visibleStatus == null
            ? null
            : Material(
                color: colors.surfaceContainer,
                child: SafeArea(
                  top: false,
                  minimum: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                  child: Column(
                    key: const ValueKey('offline-edition-actions'),
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_loading && !transferring)
                        const LinearProgressIndicator(),
                      if (transferring)
                        LinearProgressIndicator(
                          key: const ValueKey('offline-edition-progress'),
                          minHeight: 6,
                          value: fraction,
                        ),
                      if (visibleStatus case final status?)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Semantics(
                            liveRegion: true,
                            child: visibleStatusIsError
                                ? DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: colors.errorContainer,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                            Icons.error_outline,
                                            color: colors.onErrorContainer,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              status(l10n),
                                              style: TextStyle(
                                                color: colors.onErrorContainer,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : Text(
                                    status(l10n),
                                    maxLines: transferring ? 2 : null,
                                    overflow: transferring
                                        ? TextOverflow.ellipsis
                                        : null,
                                  ),
                          ),
                        ),
                      if (transferring && fraction != null)
                        Text(
                          NumberFormat.percentPattern(l10n.localeName)
                              .format(fraction),
                          textAlign: TextAlign.end,
                        ),
                      if (transferring)
                        OutlinedButton(
                          onPressed: _job?._cancelled == true
                              ? null
                              : () => _job?._cancel(),
                          child: Text(l10n.offlineEditionPause),
                        )
                      else if (parkedIdentity != null) ...[
                        if (restorePack != null)
                          OutlinedButton(
                            onPressed: _loading ? null :
                                () => _restoreParkedOptions(parkedIdentity, restorePack),
                            child: Text(l10n.offlineEditionRestoreParkedOptions),
                          ),
                        FilledButton(
                          onPressed: matchesParkedPlan
                              ? () => _resumeParked(parkedIdentity)
                              : null,
                          child: Text(
                            transcriptsRetry
                                ? l10n.offlineEditionResumeTranscripts
                                : matchesParkedPlan &&
                                    _originalsReady &&
                                    _wantsFocusBeds &&
                                    _smartReady
                                ? l10n.offlineEditionAddFocusBeds
                                : _pending == null
                                ? l10n.offlineEditionDownload
                                : l10n.offlineEditionResume,
                          ),
                        ),
                      ]
                      else if (!_loading && pack != null && !_ready)
                        FilledButton(
                          onPressed:
                              _busy ||
                                  _queue.hasRequests ||
                                  _loading ||
                                  blocked ||
                                  !supported
                              ? null
                              : () => _start(),
                          child: Text(
                            _originalsReady &&
                                    _needsSmart(pack, _format) &&
                                    !_smartReady &&
                                    _wantsFocusBeds &&
                                    _missingFocusBeds.isNotEmpty
                                ? l10n.offlineEditionResume
                                : _originalsReady &&
                                      _needsSmart(pack, _format) &&
                                      !_smartReady
                                ? l10n.offlineEditionAddSmart
                                : _originalsReady && _wantsFocusBeds
                                ? l10n.offlineEditionAddFocusBeds
                                : resumeSelection
                                ? l10n.offlineEditionResume
                                : _partial
                                ? l10n.offlineEditionResume
                                : l10n.offlineEditionDownload,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (_downloads.isNotEmpty) ...[
                Text(
                  l10n.offlineEditionDownloadedHeading,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (final tag in _downloads)
                  OutlinedButton.icon(
                    onPressed: canManageFiles ? () => _remove(tag) : null,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(
                      l10n.offlineEditionRemoveTitle(_downloadVersion(tag)),
                    ),
                  ),
                const SizedBox(height: 20),
              ],
              if (pack == null) ...[
                Text(l10n.offlineEditionMissing),
              ] else ...[
                Text(
                  Platform.isAndroid
                      ? l10n.offlineEditionAndroidIntro
                      : l10n.offlineEditionIntro,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<OfflineEdition>(
                  key: ValueKey(pack.tag),
                  initialValue: pack,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: l10n.offlineEditionSelector,
                  ),
                  items: [
                    for (final item in widget.packs)
                      DropdownMenuItem(value: item, child: Text(item.version)),
                  ],
                  onChanged: _editingLocked || _loading
                      ? null
                      : (value) {
                          if (value == null || value == _pack) return;
                          setState(() {
                            _pack = value;
                            _metered = false;
                            _ready = _originalsReady = false;
                            _partial = false;
                            if (!_queue.hasRequests) _done = 0;
                            if (!_queue.hasRequests) _total = 0;
                            if (!_queue.hasRequests) _status = null;
                          });
                          unawaited(_reload());
                        },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<OfficialRecordingFormat>(
                  key: ValueKey(_format),
                  initialValue: _format,
                  decoration: InputDecoration(
                    labelText: l10n.offlineEditionFormat,
                  ),
                  items: [
                    for (final format in OfficialRecordingFormat.values)
                      DropdownMenuItem(
                        value: format,
                        child: Text(format.label),
                      ),
                  ],
                  onChanged: _editingLocked || _loading
                      ? null
                      : (format) {
                          if (format == null || format == _format) return;
                          setState(() {
                            _format = format;
                            _metered = false;
                            _ready = _originalsReady = _partial = false;
                            if (!_queue.hasRequests) _done = _total = 0;
                            if (!_queue.hasRequests) _status = null;
                          });
                          unawaited(_reload());
                        },
                ),
                const SizedBox(height: 12),
                if (supported) ...[
                  Text(
                    l10n.offlineEditionInventory(
                      _format.label,
                      pack.recordings.length,
                      _size(l10n, originals),
                    ),
                  ),
                  if (additional > 0)
                    Text(
                      supplement?.revision == null
                          ? l10n.offlineEditionTranscriptSize(
                              _size(l10n, additional),
                            )
                          : l10n.offlineEditionExtrasSize(
                              _size(l10n, additional),
                            ),
                    ),
                  if (focusBytes > 0)
                    Text(
                      l10n.offlineEditionFocusBedsSize(_size(l10n, focusBytes)),
                    ),
                  if (!blocked)
                    Text(l10n.offlineEditionTotalSize(_size(l10n, total))),
                ] else
                  Text(l10n.offlineEditionFormatUnavailable(_format.label)),
                Text(l10n.offlineEditionTranscripts),
                if (widget.focusBeds?.beds.isNotEmpty == true) ...[
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.offlineEditionIncludeFocusBeds),
                    subtitle: Text(l10n.offlineEditionFocusBedsHelp),
                    value: _includeFocusBeds,
                    onChanged: _editingLocked || _loading
                        ? null
                        : (value) {
                            setState(() {
                              _includeFocusBeds = value ?? true;
                              _metered = false;
                              if (!_queue.hasRequests) _status = null;
                            });
                            unawaited(_reload());
                          },
                  ),
                  if (!_loading && _missingFocusBeds.isEmpty)
                    Text(l10n.offlineEditionFocusBedsReady)
                  else if (!_loading && _wantsFocusBeds)
                    Text(
                      l10n.offlineEditionFocusBedsRemaining(
                        _size(l10n, _remainingFocusBytes),
                      ),
                    ),
                ],
                if (_canIncludeSmart(pack, _format))
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.offlineEditionIncludeSmart),
                    subtitle: Text(l10n.offlineEditionSmartDownloadHelp),
                    value: _includeSmartPlay,
                    onChanged: _editingLocked || _loading
                        ? null
                        : (value) {
                            setState(() {
                              _includeSmartPlay = value ?? false;
                              _metered = false;
                              _ready = _partial = false;
                              if (!_queue.hasRequests) _done = _total = 0;
                              if (!_queue.hasRequests) _status = null;
                            });
                            unawaited(_reload());
                          },
                  )
                else if (_format == OfficialRecordingFormat.mp3 &&
                    widget.hasSmartPlay(pack))
                  Text(l10n.offlineEditionNoMp3Smart)
                else if (!blocked)
                  Text(l10n.offlineEditionNoSmart),
                if (blocked) Text(l10n.offlineEditionSmartUnavailable),
                if (widget.showAndroidMeteredOptionForTest ??
                    Platform.isAndroid)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.offlineEditionMetered),
                    subtitle: Text(l10n.offlineEditionMeteredHelp),
                    value: _metered,
                    onChanged: _editingLocked
                        ? null
                        : (value) => setState(() {
                            _metered = value;
                            if (!_queue.hasRequests) _status = null;
                          }),
                  ),
                if (_queue.hasRequests) ...[
                  Text(l10n.offlineEditionQueueSession),
                  Text(l10n.offlineEditionFileActionsQueued),
                  Text(_queue.head!.title),
                  if (_queue.pending.isNotEmpty)
                    for (final request in _queue.pending)
                      ListTile(
                        title: Text(request.title),
                        trailing: TextButton(
                          onPressed: () => _queue.removeWaiting(request),
                          child: Text(l10n.cancel),
                        ),
                      ),
                  if ((transferring || _queue.parked) &&
                      !_loading &&
                      !blocked &&
                      supported &&
                      !_ready)
                    OutlinedButton(
                      onPressed: _queue.canAdd((_selection(pack), false))
                          ? () => _start()
                          : null,
                      child: Text(l10n.offlineEditionQueueAdd),
                    ),
                ],
                if (_originalsReady)
                  Text(
                    _ready && _transcriptsReady
                        ? l10n.offlineEditionVerified
                        : l10n.offlineEditionOriginalsReady,
                  ),
                if (!_loading && _originalsReady && !_transcriptsReady)
                  OutlinedButton(
                    onPressed:
                        _editingLocked ||
                            !_queue.canAdd(
                              _editionIdentity(_selection(pack), true),
                            )
                        ? null
                        : () => _start(transcriptsOnly: true),
                    child: Text(l10n.offlineEditionAddTranscripts),
                  ),
                if (_originalsReady && widget.export != null)
                  FilledButton(
                    onPressed: canManageFiles ? _export : null,
                    child: Text(l10n.offlineEditionCopy(_format.label)),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

double? _transferFraction(int done, int total, EditionStage? phase) {
  if (phase is EditionCheckingRecordings || total <= 0) return null;
  final ceiling = phase is EditionVerified && done == total ? 1.0 : .99;
  return (done / total).clamp(0.0, ceiling);
}

int? _backgroundPercent(int done, int total, EditionStage phase) {
  final fraction = _transferFraction(done, total, phase);
  return fraction == null ? null : (fraction * 100).floor();
}

/// The Android service still has to be alive during local verification. Only
/// the separate network poll is suspended until the next transfer check.
final class EditionNetworkWatch {
  bool _needsConnection = true;
  int _epoch = 0;

  void requireConnection() {
    if (_needsConnection) return;
    _needsConnection = true;
    _epoch++;
  }

  void checkFilesLocally() {
    if (!_needsConnection) return;
    _needsConnection = false;
    _epoch++;
  }

  Future<void> poll(
    Future<void> Function() check,
    void Function(Object) onFailure,
  ) async {
    if (!_needsConnection) return;
    final epoch = _epoch;
    try {
      await check();
    } catch (error) {
      if (_needsConnection && _epoch == epoch) onFailure(error);
    }
  }
}

typedef _EditionIdentity = (PendingEditionDownload, bool);

_EditionIdentity _editionIdentity(
  PendingEditionDownload selection,
  bool transcriptsOnly,
) => (
  transcriptsOnly
      ? (
          tag: selection.tag,
          manifest: selection.manifest,
          format: selection.format,
          smartRevision: null,
          focusBeds: false,
        )
      : selection,
  transcriptsOnly,
);

class _EditionRequest {
  const _EditionRequest({
    required this.identity,
    required this.title,
    required this.initialMetered,
    required this.begin,
    required this.run,
  });
  final _EditionIdentity identity;
  final String title;
  final bool initialMetered;
  final _OfflineEditionJob Function(bool metered) begin;
  final Future<void> Function(_OfflineEditionJob) run;
}

/// One edition writes the durable checkpoint at a time. Waiting requests
/// are deliberately session-only and the head stays parked after interruption.
final _editionQueues = <String, _EditionQueue>{};

/// The application owns download notification copy even after a route closes.
void refreshOfflineEditionNotificationCopy(AppLocalizations copy) {
  for (final queue in _editionQueues.values) {
    if (queue.hasRequests) queue.updateNotificationCopy(copy);
  }
}

class _EditionQueue extends ChangeNotifier {
  final _requests = <_EditionRequest>[];
  _OfflineEditionJob? job;
  AppLocalizations? _notificationCopy;

  void updateNotificationCopy(AppLocalizations copy) {
    _notificationCopy = copy;
    job?.updateNotificationCopy(copy);
  }

  bool parked = false;
  // A reopened chooser has no active job to supply the pause/failure reason.
  // Keep only its copy in memory with the existing parked request.
  (_EditionMessage?, bool)? parkedFeedback;
  bool get hasRequests => _requests.isNotEmpty;
  _EditionRequest? get head => _requests.firstOrNull;
  Iterable<_EditionRequest> get pending => _requests.skip(1);

  bool canAdd(_EditionIdentity identity) =>
      _requests.length < 8 && !_requests.any((r) => r.identity == identity);

  void add(_EditionRequest request) {
    if (!canAdd(request.identity)) return;
    _requests.add(request);
    notifyListeners();
    if (job == null && !parked) unawaited(_run());
  }

  void removeWaiting(_EditionRequest request) {
    if (identical(request, head)) return;
    if (_requests.remove(request)) notifyListeners();
  }

  void resume({required _EditionIdentity identity, required bool metered}) {
    if (!parked || job != null || head?.identity != identity) return;
    parked = false;
    parkedFeedback = null;
    unawaited(_run(meteredForHead: metered));
  }

  Future<void> _run({bool? meteredForHead}) async {
    if (job != null || parked || _requests.isEmpty) return;
    final request = _requests.first;
    // A retry override is one attempt on this head. Waiting jobs use only
    // the choice explicitly associated with their own enqueue action.
    final active = request.begin(meteredForHead ?? request.initialMetered);
    final copy = _notificationCopy;
    if (copy != null) active.updateNotificationCopy(copy);
    job = active;
    notifyListeners();
    try {
      await request.run(active);
      if (active._verified)
        _requests.removeAt(0);
      else
        parked = true;
    } catch (_) {
      parked = true;
    } finally {
      if (parked) {
        parkedFeedback = (active._status, active._statusIsError);
      }
      job = null;
      notifyListeners();
    }
    if (!parked) unawaited(_run());
  }
}

class _OfflineEditionJob extends ChangeNotifier {
  _OfflineEditionJob({
    required this.root,
    required this.pack,
    required this.selection,
    required AppLocalizations l10n,
    required this.androidBackground,
    required this.environment,
    required this.focusBeds,
    required this.includeBeds,
    required this.transcriptsOnly,
    required bool metered,
  }) : _metered = metered, _notificationCopy = l10n;
  final Directory root;
  final OfflineEdition pack;
  final PendingEditionDownload selection;
  AppLocalizations _notificationCopy;
  final bool androidBackground;
  final Future<EditionEnvironment> Function()? environment;
  final OfflineEditionFocusBeds? focusBeds;
  final bool includeBeds, transcriptsOnly, _metered;
  late final _store = OfflineEditionStore(root);
  bool _busy = false, _cancelled = false, _userPaused = false;
  bool _statusIsError = false;
  int _done = 0, _total = 0;
  _EditionMessage? _status;
  EditionStage? _phase;
  OfficialTransfer? _transfer;
  OfflineEditionSupplement? _activeSupplement;
  String? _backgroundToken;
  bool _verified = false;

  String? get completionNotice =>
      _verified && !_cancelled ? _status?.call(_notificationCopy) : null;

  void _update(void Function() change) {
    change();
    notifyListeners();
  }

  int _bedBytes(Iterable<OfficialFocusBed> beds) =>
      beds.fold(0, (sum, bed) => sum + bed.bytes);
  void _cancel({_EditionMessage? warning}) {
    if (_transfer == null || _cancelled) return;
    _cancelled = true;
    _userPaused = warning == null;
    diagnosticsLog.record(DiagnosticEvent.offlineEditionPaused);
    _transfer?.cancel();
    _activeSupplement?.cancel();
    _update(() {
      _status = warning ?? (l10n) => l10n.offlineEditionPausing;
      _statusIsError = warning != null;
    });
  }

  void _checkCancelled() {
    if (_cancelled) throw const TransferCancelled();
  }

  Future<void> _checkEnvironment(int bytes) async {
    _checkCancelled();
    final mode =
        await (environment?.call() ?? editionTransferEnvironment(root));
    if (!mode.validated) {
      throw const _EditionEnvironmentException(_NetworkGate.internet);
    }
    if (!_metered && !mode.unmetered) {
      throw const _EditionEnvironmentException(_NetworkGate.unmetered);
    }
    final available = mode.available;
    if (bytes > 0 &&
        available != null &&
        available < bytes + 300 * 1024 * 1024) {
      throw _EditionEnvironmentException(_NetworkGate.space, bytes);
    }
  }

  void updateNotificationCopy(AppLocalizations copy) {
    if (_notificationCopy.localeName == copy.localeName) return;
    _notificationCopy = copy;
    unawaited(_backgroundStatus());
  }

  Future<void> _backgroundStatus() async {
    final token = _backgroundToken;
    final status = _status;
    final phase = _phase;
    if (token == null || _cancelled || _transfer == null || status == null) return;
    final copy = _notificationCopy;
    try {
      await ManagedLibrary.channel.invokeMethod<void>(
        'progressOfficialPackDownloadService',
        {
          'token': token,
          'title': copy.offlineEditionTitle,
          'status': status(copy),
          'percent': phase == null ? null : _backgroundPercent(_done, _total, phase),
        },
      );
    } catch (_) {
      // The monitor will pause if Android has stopped the service.
    }
  }

  Future<void> _stopBackground() async {
    final token = _backgroundToken;
    _backgroundToken = null;
    if (token == null) return;
    try {
      await ManagedLibrary.channel.invokeMethod<void>(
        'stopOfficialPackDownloadService',
        {'token': token},
      );
    } catch (_) {
      // The Activity may already be gone. Android stops the service with it.
    }
  }

  Future<bool> _backgroundRunning(String token) async =>
      await ManagedLibrary.channel.invokeMethod<bool>(
        'officialPackDownloadServiceRunning',
        {'token': token},
      ) ??
      false;

  Future<void> run(
    OfficialTransfer transfer,
    OfflineEditionSupplement? supplement,
  ) async {
    final format = selection.format;
    final focusBeds = this.focusBeds;
    diagnosticsLog.record(DiagnosticEvent.offlineEditionRequested);
    _transfer = transfer;
    _activeSupplement = supplement;
    _cancelled = false;
    var checking = false;
    final networkWatch = EditionNetworkWatch();
    Future<void> beforeNetwork(int bytes) {
      networkWatch.requireConnection();
      return _checkEnvironment(bytes);
    }

    _update(() {
      _busy = true;
      _done = 0;
      _total = 0;
      _phase = null;
      _statusIsError = false;
      _status = (l10n) => l10n.offlineEditionCheck;
    });
    Timer? monitor;
    try {
      if (androidBackground) {
        final startingCopy = _notificationCopy;
        final token = await ManagedLibrary.channel.invokeMethod<String>(
          'startOfficialPackDownloadService',
          {
            'title': startingCopy.offlineEditionTitle,
            'status': startingCopy.offlineEditionCheck,
          },
        );
        if (token == null) {
          throw StateError('Android did not start the transfer service.');
        }
        _backgroundToken = token;
        if (_notificationCopy.localeName != startingCopy.localeName) {
          unawaited(_backgroundStatus());
        }
        var running = false;
        for (var attempt = 0; attempt < 30; attempt++) {
          _checkCancelled();
          if (await _backgroundRunning(token)) {
            running = true;
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        if (!running) {
          _update(() {
            _status = (l10n) => l10n.offlineEditionBackgroundUnavailable;
            _statusIsError = true;
          });
          diagnosticsLog.record(DiagnosticEvent.offlineEditionFailed);
          return;
        }

        monitor = Timer.periodic(const Duration(seconds: 4), (_) async {
          if (checking || _cancelled || !identical(_transfer, transfer)) return;
          checking = true;
          try {
            if (!await _backgroundRunning(token)) {
              if (identical(_transfer, transfer)) {
                _cancel(
                  warning: (l10n) => l10n.offlineEditionBackgroundUnavailable,
                );
              }
              return;
            }
            await networkWatch.poll(() => _checkEnvironment(0), (error) {
              if (!identical(_transfer, transfer)) return;
              _cancel(
                warning: error is _EditionEnvironmentException
                    ? error.message
                    : (l10n) => l10n.offlineEditionConnectionChanged,
              );
            });
          } catch (_) {
            if (identical(_transfer, transfer)) {
              _cancel(warning: (l10n) => l10n.offlineEditionConnectionChanged);
            }
          } finally {
            checking = false;
          }
        });
      }
      var bedBytes = 0;
      var packProgress = 0;
      void progress(int done, int total, EditionStage phase) {
        if (_cancelled) return;
        if (phase is EditionCheckingRecordings || phase is EditionVerified) {
          networkWatch.checkFilesLocally();
        }
        if (_phase != phase ||
            (done - _done).abs() >= 1024 * 1024 ||
            done == total) {
          _update(() {
            _done = done;
            _total = total;
            _phase = phase;
            _status = (l10n) => switch (phase) {
              EditionTrack(:final current, :final total, :final title) =>
                l10n.offlineEditionTrack(current, total, title),
              EditionSmartPlay() =>
                transcriptsOnly
                    ? l10n.offlineEditionTranscriptsProgress
                    : l10n.offlineEditionSmartProgress,
              EditionFocusBed(:final level) =>
                l10n.offlineEditionFocusBedProgress('$level'),
              EditionCheckingRecordings(:final current, :final total) =>
                l10n.offlineEditionCheckingRecordings(current, total),
              EditionVerified() => l10n.offlineEditionVerifiedProgress,
            };
          });
          unawaited(_backgroundStatus());
        }
      }

      var recorded = false;
      await officialCacheAccess.use(() async {
        if (transcriptsOnly) {
          final folder = _store.directory(pack);
          final sidecars = supplement!;
          // This action must never download or re-admit any audio, even if
          // another app or a storage failure removed an original meanwhile.
          if (await _store.verifiedOriginals(pack, format: format) == null) {
            throw const FormatException('The offline edition changed.');
          }
          await beforeNetwork(
            await (sidecars.remaining?.call(folder) ??
                Future<int>.value(sidecars.bytes)),
          );
          await sidecars.fetch(
            folder,
            () => beforeNetwork(0),
            (done) => progress(done, sidecars.bytes, const EditionSmartPlay()),
          );
          _checkCancelled();
          networkWatch.checkFilesLocally();
          await sidecars.verify(folder);
          return;
        }
        final missing = includeBeds
            ? await focusBeds!.missing()
            : const <OfficialFocusBed>[];
        bedBytes = _bedBytes(missing);
        final bedTransferBytes = await focusBeds?.remainingBytes(missing) ?? 0;
        final working = missing.fold<int>(
          0,
          (max, bed) => bed.bytes > max ? bed.bytes : max,
        );
        Future<void> checkAndRemember(int bytes) async {
          await beforeNetwork(bytes);
          if (!recorded) {
            await _store.rememberDownload(selection);
            recorded = true;
          }
        }

        final folder = _store.directory(pack);
        final verified =
            includeBeds &&
            await _store.verifiedOriginals(pack, format: format) != null;
        var extrasVerified = supplement == null;
        if (verified && supplement != null) {
          try {
            await supplement.verify(folder);
            extrasVerified = true;
          } on FormatException {
            // Missing or stale sidecars are handled by the normal download.
          } on FileSystemException {
            // Missing or stale sidecars are handled by the normal download.
          }
        }
        if (verified && extrasVerified) {
          if (await _store.verifiedOriginals(pack, format: format) == null) {
            throw const FormatException('The offline edition changed.');
          }
          if (missing.isNotEmpty) {
            await checkAndRemember(bedTransferBytes + working);
          }
        } else {
          await _store.download(
            pack,
            originals: transfer,
            format: format,
            supplement: supplement,
            checkEnvironment: (bytes) =>
                checkAndRemember(bytes + bedTransferBytes + working),
            checkCancelled: _checkCancelled,
            progress: (done, total, phase) {
              packProgress = done;
              progress(done, total + bedBytes, phase);
            },
          );
        }
        var saved = 0;
        for (var i = 0; i < missing.length; i++) {
          final bed = missing[i];
          // The checkpoint lives on this volume. Only its missing bytes
          // consume new space, but importing still writes a full second copy.
          final remaining = await focusBeds!.remainingBytes(missing.skip(i));
          await beforeNetwork(remaining + bed.bytes);
          await focusBeds.install(bed, transfer, (done, _) {
            progress(
              packProgress + saved + done,
              packProgress + bedBytes,
              EditionFocusBed(bed.level),
            );
          });
          _checkCancelled();
          saved += bed.bytes;
          progress(
            packProgress + saved,
            packProgress + bedBytes,
            EditionFocusBed(bed.level),
          );
        }
        networkWatch.checkFilesLocally();
        if (includeBeds && (await focusBeds!.missing()).isNotEmpty) {
          throw const FormatException('The Focus beds are not available.');
        }
        await _store.forgetDownload(selection);
      });
      diagnosticsLog.record(DiagnosticEvent.offlineEditionReady);
      _verified = true;
      _update(
        () => _status = (l10n) => transcriptsOnly
            ? l10n.offlineEditionTranscriptsReady
            : l10n.offlineEditionReady(pack.version),
      );
    } on _EditionEnvironmentException catch (error) {
      if (!_cancelled)
        diagnosticsLog.record(DiagnosticEvent.offlineEditionFailed);
      if (!_cancelled) {
        _update(() {
          _status = error.message;
          _statusIsError = true;
        });
      }
    } on OfficialFocusBedRoleConflict catch (error) {
      if (!_cancelled) {
        diagnosticsLog.record(DiagnosticEvent.offlineEditionFailed);
        _update(() {
          _status = error.display;
          _statusIsError = true;
        });
      }
    } catch (_) {
      if (!_cancelled) {
        diagnosticsLog.record(DiagnosticEvent.offlineEditionFailed);
        _update(() {
          _status = (l10n) => l10n.offlineEditionFailed;
          _statusIsError = true;
        });
      }
    } finally {
      monitor?.cancel();
      _transfer = null;
      _activeSupplement = null;
      supplement?.cancel();
      transfer.close();
      await _stopBackground();
      _update(() {
        _busy = false;
        if (_cancelled && _userPaused) {
          _status = (l10n) => l10n.offlineEditionPaused;
        }
      });
    }
  }
}
