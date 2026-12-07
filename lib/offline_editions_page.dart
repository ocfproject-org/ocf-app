// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'diagnostics.dart';
import 'local_storage.dart';
import 'media.dart';
import 'offline_editions.dart';
import 'official.dart';

typedef EditionEnvironment = ({int? available, bool validated, bool unmetered});
typedef EditionExport = Future<String?> Function(
  List<OfficialAudio> recordings,
);

String _size(int bytes) => bytes >= 1024 * 1024 * 1024
    ? '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GiB'
    : '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MiB';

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
    required this.smartRequired,
    this.export,
    this.environment,
  });
  final Directory root;
  final List<OfflineEdition> packs;
  final OfflineEditionSupplement? Function(OfflineEdition pack) supplementFor;
  final bool Function(OfflineEdition pack) smartRequired;
  final EditionExport? export;
  final Future<EditionEnvironment> Function()? environment;

  @override
  State<OfflineEditionsPage> createState() => _OfflineEditionsPageState();
}

class _OfflineEditionsPageState extends State<OfflineEditionsPage> {
  late final _store = OfflineEditionStore(widget.root);
  late OfflineEdition? _pack = widget.packs.firstOrNull;
  bool _busy = false, _loading = false, _ready = false, _exists = false;
  bool _metered = false, _cancelled = false;
  int _done = 0, _total = 0, _statusRevision = 0;
  String? _status;
  OfficialTransfer? _transfer;
  OfflineEditionSupplement? _activeSupplement;

  @override
  void initState() {
    super.initState();
    unawaited(_reload());
  }

  Future<void> _reload() async {
    final pack = _pack;
    if (pack == null) return;
    final query = ++_statusRevision;
    setState(() => _loading = true);
    final s = widget.supplementFor(pack);
    try {
      final ready =
          !(widget.smartRequired(pack) && s == null) &&
          await _store.isReady(pack, smartRevision: s?.revision) &&
          (s?.quickVerify == null ||
              await s!.quickVerify!(_store.directory(pack)));
      final exists =
          await FileSystemEntity.type(
            _store.directory(pack).path,
            followLinks: false,
          ) ==
          FileSystemEntityType.directory;
      if (mounted && query == _statusRevision) {
        setState(() {
          _ready = ready;
          _exists = exists;
        });
      }
    } finally {
      if (mounted && query == _statusRevision) setState(() => _loading = false);
    }
  }

  void _cancel([String? message]) {
    if (_transfer == null || _cancelled) return;
    _cancelled = true;
    diagnosticsLog.record(DiagnosticEvent.offlineEditionPaused);
    _transfer?.cancel();
    _activeSupplement?.cancel();
    if (mounted) {
      setState(
        () => _status = message ?? 'Pausing. Completed files will be kept.',
      );
    }
  }

  void _checkCancelled() {
    if (_cancelled) throw const TransferCancelled();
  }

  Future<void> _checkEnvironment(int bytes) async {
    _checkCancelled();
    final mode =
        await (widget.environment?.call() ??
            editionTransferEnvironment(widget.root));
    if (!mode.validated) {
      throw const FormatException(
        'Connect to a network with internet access to continue.',
      );
    }
    if (!_metered && !mode.unmetered) {
      throw const FormatException(
        'Use an unmetered network or choose Allow a metered download.',
      );
    }
    final available = mode.available;
    if (bytes > 0 &&
        available != null &&
        available < bytes + 300 * 1024 * 1024) {
      throw FormatException(
        'Not enough free space. The download still needs about ${_size(bytes)} plus working space.',
      );
    }
  }

  Future<void> _start() async {
    final pack = _pack;
    if (pack == null || _busy || _loading) return;
    final supplement = widget.supplementFor(pack);
    if (widget.smartRequired(pack) && supplement == null) return;
    final transfer = OfficialTransfer();
    diagnosticsLog.record(DiagnosticEvent.offlineEditionRequested);
    _transfer = transfer;
    _activeSupplement = supplement;
    _cancelled = false;
    var checking = false;
    setState(() {
      _busy = true;
      _done = 0;
      _status = 'Checking the release and available space…';
    });
    final monitor = Platform.isAndroid
        ? Timer.periodic(const Duration(seconds: 4), (_) async {
            if (checking || _cancelled || !identical(_transfer, transfer))
              return;
            checking = true;
            try {
              await _checkEnvironment(0);
            } catch (_) {
              if (identical(_transfer, transfer)) {
                _cancel(
                  'Connection changed. Completed files are kept; resume on an allowed network.',
                );
              }
            } finally {
              checking = false;
            }
          })
        : null;
    try {
      await officialCacheAccess.use(
        () => _store.download(
          pack,
          originals: transfer,
          supplement: supplement,
          checkEnvironment: _checkEnvironment,
          checkCancelled: _checkCancelled,
          progress: (done, total, text) {
            if (!mounted) return;
            if (_status != text ||
                (done - _done).abs() >= 1024 * 1024 ||
                done == total) {
              setState(() {
                _done = done;
                _total = total;
                _status = text;
              });
            }
          },
        ),
      );
      diagnosticsLog.record(DiagnosticEvent.offlineEditionReady);
      if (mounted)
        setState(
          () => _status = 'Edition ${pack.version} is ready to use offline.',
        );
    } on FormatException catch (error) {
      if (!_cancelled)
        diagnosticsLog.record(DiagnosticEvent.offlineEditionFailed);
      if (mounted && !_cancelled) setState(() => _status = error.message);
    } catch (_) {
      if (mounted && !_cancelled) {
        setState(
          () => _status = 'Download stopped. Check the connection and free space, then resume. Completed files are kept.',
        );
      }
    } finally {
      monitor?.cancel();
      _transfer = null;
      _activeSupplement = null;
      supplement?.cancel();
      transfer.close();
      if (mounted) {
        setState(() {
          _busy = false;
          if (_cancelled &&
              _status == 'Pausing. Completed files will be kept.') {
            _status = 'Paused. You can resume without re-downloading completed files.';
          }
        });
        await _reload();
      }
    }
  }

  Future<void> _remove() async {
    final pack = _pack;
    if (pack == null || _busy || _loading) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove edition ${pack.version}?'),
        content: const Text(
          'This removes its in-app download. Individual Keep offline recordings and folders you exported are unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove edition'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await officialCacheAccess.clear(() => _store.remove(pack));
      if (mounted) setState(() => _status = 'Edition removed.');
    } catch (_) {
      if (mounted)
        setState(
          () => _status = 'Could not remove this edition. Stop playback or transfers and try again.',
        );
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
    if (pack == null || export == null || !_ready || _busy) return;
    setState(() => _busy = true);
    try {
      final result = await officialCacheAccess.use(
        () => export(pack.recordings),
      );
      if (mounted && result != null) setState(() => _status = result);
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _status = 'Could not copy the edition. Check your destination and free space.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _transfer?.cancel();
    _activeSupplement?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pack = _pack;
    final supplement = pack == null ? null : widget.supplementFor(pack);
    final blocked =
        pack != null && widget.smartRequired(pack) && supplement == null;
    final total = (pack?.originalBytes ?? 0) + (supplement?.bytes ?? 0);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Download an offline edition')),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (pack == null)
                const Text(
                  'Load the official catalog to choose a recording edition.',
                )
              else ...[
                const Text(
                  'Choose one release to keep in OCF. Keep the app open while downloading, or pause and resume later. Once verified, its recordings can play without internet.',
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<OfflineEdition>(
                  initialValue: pack,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Recording edition',
                  ),
                  items: [
                    for (final item in widget.packs)
                      DropdownMenuItem(value: item, child: Text(item.version)),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) {
                          if (value == null) return;
                          setState(() {
                            _pack = value;
                            _ready = false;
                            _exists = false;
                            _done = 0;
                            _total = 0;
                            _status = null;
                          });
                          unawaited(_reload());
                        },
                ),
                const SizedBox(height: 12),
                Text(
                  '${pack.recordings.length} original MP3s · ${_size(total)} total',
                ),
                const Text(
                  'Includes matching published transcripts when listed.',
                ),
                if (supplement?.revision != null)
                  const Text(
                    'Also includes the audio and indexes for this edition’s Smart Play choices.',
                  )
                else if (!blocked)
                  const Text(
                    'This edition has no supported Smart Play download.',
                  ),
                if (blocked)
                  const Text(
                    'The verified Smart Play inventory for this edition is not available in this build.',
                  ),
                if (Platform.isAndroid)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Allow a metered download'),
                    subtitle: const Text(
                      'Off by default. Mobile data can count against your plan.',
                    ),
                    value: _metered,
                    onChanged: _busy
                        ? null
                        : (value) => setState(() => _metered = value),
                  ),
                if (_loading) const LinearProgressIndicator(),
                if (_busy && _transfer != null)
                  LinearProgressIndicator(
                    value: _total > 0
                        ? (_done / _total).clamp(0, 1).toDouble()
                        : null,
                  ),
                if (_status != null)
                  Semantics(liveRegion: true, child: Text(_status!)),
                if (_ready) const Text('Downloaded and verified.'),
                if (!_ready)
                  FilledButton(
                    onPressed: _busy || _loading || blocked ? null : _start,
                    child: Text(
                      _exists
                          ? 'Resume or repair edition'
                          : 'Download this edition',
                    ),
                  ),
                if (_busy && _transfer != null)
                  OutlinedButton(
                    onPressed: _cancelled ? null : () => _cancel(),
                    child: const Text('Pause download'),
                  ),
                if (_ready && widget.export != null)
                  FilledButton(
                    onPressed: _busy ? null : _export,
                    child: const Text('Copy MP3s to a folder'),
                  ),
                if (_exists)
                  TextButton(
                    onPressed: _busy || _loading ? null : _remove,
                    child: const Text('Remove edition download'),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
