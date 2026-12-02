// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'media.dart';
import 'local_storage.dart';
import 'official.dart';
import 'smart.dart';
import 'smart_page.dart';
import 'transport_platform.dart';

class OfficialPage extends StatefulWidget {
  const OfficialPage({
    super.key,
    required this.library,
    required this.engine,
    required this.onStarted,
  });
  final ManagedLibrary library;
  final NativeEngine engine;
  final void Function(OfficialAudio, String, {File? temporary}) onStarted;

  @override
  State<OfficialPage> createState() => _OfficialPageState();
}

class _OfficialPageState extends State<OfficialPage> {
  List<OfficialAudio> _catalog = const [];
  OfficialAudio? _offer;
  String _query = '';
  int _selection = 0;

  Future<void> _choose(OfficialAudio? offer) async {
    final selection = ++_selection;
    setState(() {
      _offer = offer;
      _pinned = false;
      _status = '';
    });
    if (offer == null) return;
    try {
      final pinned = await OfficialTransfer.isPinned(
        widget.library.root,
        offer,
      );
      if (mounted && selection == _selection) setState(() => _pinned = pinned);
    } catch (_) {
      if (mounted && selection == _selection) {
        setState(() => _status = 'Could not check the offline copy.');
      }
    }
  }

  OfficialTransfer? _transfer;
  bool _pinned = false, _working = false;
  double? _progress;
  String _status = '';

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
  }

  Future<void> _restore() async {
    try {
      final root = widget.library.root;
      final catalog = await OfficialTransfer.cachedCatalog(root);
      if (mounted && _transfer == null && _catalog.isEmpty) {
        setState(() => _catalog = catalog);
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _status = 'The saved catalog entry could not be read. Check the catalog to refresh it.',
        );
    }
  }

  Future<void> _run({required bool download}) =>
      officialCacheAccess.use(() => _runLeased(download: download));

  Future<void> _runLeased({required bool download}) async {
    if (_transfer != null) return;
    final root = widget.library.root;
    final offer = _offer;
    final transfer = OfficialTransfer();
    setState(() {
      _transfer = transfer;
      _progress = null;
      _status = download
          ? 'Checking release and starting download…'
          : 'Checking the official catalog…';
    });
    try {
      if (download && offer != null) {
        await transfer.pin(
          root,
          offer,
          progress: (done, total) {
            final step = (done * 100 ~/ total) / 100;
            if (mounted && _progress != step) {
              setState(() {
                _progress = step;
                _status = 'Downloading verified recording…';
              });
            }
          },
        );
        if (mounted)
          setState(() {
            _pinned = true;
            _status = 'Saved for offline listening.';
          });
      } else {
        final result = await transfer.refreshCatalog(root);
        if (mounted) {
          setState(() {
            _catalog = result;
            _status = 'Catalog updated. Audio downloads only when you choose a recording.';
          });
        }
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _status = transfer.cancelled
              ? 'Cancelled. Existing offline audio was kept.'
              : 'Could not reach the official release. Existing offline audio was kept.',
        );
    } finally {
      transfer.close();
      if (mounted)
        setState(() {
          _transfer = null;
          _progress = null;
        });
    }
  }

  Future<void> _play() => officialCacheAccess.use(_playLeased);

  Future<void> _playLeased() async {
    final offer = _offer;
    if (offer == null || _transfer != null || _working) return;
    final transfer = OfficialTransfer();
    setState(() {
      _transfer = transfer;
      _working = true;
      _progress = null;
      _status = 'Preparing the recording…';
    });
    File? temporary;
    var handedOff = false;
    try {
      final root = widget.library.root;
      File? file;
      if (await OfficialTransfer.isPinned(root, offer)) {
        try {
          file = await OfficialTransfer.verifiedOfflineFile(root, offer);
        } on FormatException {
          // Preserve the existing offline file; try a fresh temporary copy.
        }
      }
      if (file == null) {
        await OfficialTransfer.pruneAbandonedTemporary(root);
        if (!mounted || transfer.cancelled) return;
        temporary = await transfer.temporary(
          root,
          offer,
          progress: (done, total) {
            final step = (done * 100 ~/ total) / 100;
            if (mounted && _progress != step) {
              setState(() {
                _progress = step;
                _status = 'Downloading for this play only…';
              });
            }
          },
        );
        file = temporary;
      }
      if (!mounted || transfer.cancelled) return;
      await preparePlayback();
      if (!mounted || transfer.cancelled) return;
      widget.engine.playFile(file.path, false, 0, 0);
      widget.onStarted(offer, 'Original recording', temporary: temporary);
      handedOff = true;
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _status = transfer.cancelled ? 'Playback download cancelled.' : 'Could not play this recording. Check your connection or try a saved copy.',
        );
      }
    } finally {
      transfer.close();
      if (!handedOff && temporary != null) {
        await OfficialTransfer.discardTemporary(temporary);
      }
      if (mounted)
        setState(() {
          _working = false;
          _transfer = null;
          _progress = null;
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
    final offer = _offer;
    final busy = _transfer != null || _working;
    final groups = <String, List<OfficialAudio>>{};
    for (final item in _catalog) {
      groups.putIfAbsent(item.functionId, () => []).add(item);
    }
    final query = _query.trim().toLowerCase();
    final filtered =
        groups.values
            .where(
              (rows) => rows.any(
                (row) => '${row.title} ${row.functionId}'
                    .toLowerCase()
                    .contains(query),
              ),
            )
            .toList()
          ..sort((a, b) {
            if (a.first.isPreparation != b.first.isPreparation) {
              return a.first.isPreparation ? -1 : 1;
            }
            return a.first.title.toLowerCase().compareTo(
              b.first.title.toLowerCase(),
            );
          });
    final editions = offer == null
        ? const <OfficialAudio>[]
        : groups[offer.functionId] ?? [offer];
    return Scaffold(
      appBar: AppBar(title: const Text('Official OCF audio')),
      body: ListView.builder(
        padding: const EdgeInsets.all(24),
        itemCount: offer == null && _transfer == null ? filtered.length + 1 : 1,
        itemBuilder: (context, index) {
          if (index != 0) {
            final first = filtered[index - 1].first;
            return ListTile(
              title: Text(first.title),
              trailing: IconButton(
                tooltip: 'Play latest ${first.title}',
                icon: const Icon(Icons.play_arrow),
                onPressed: busy
                    ? null
                    : () {
                        unawaited(_choose(first));
                        unawaited(_play());
                      },
              ),
              onTap: busy ? null : () => _choose(first),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (offer == null) ...[
                const Text(
                  'Play the latest recording from the list, or open a session for older editions and Smart Play. Keep offline saves a copy for later.',
                ),
                OutlinedButton(
                  onPressed: busy ? null : () => _run(download: false),
                  child: Text(
                    _catalog.isEmpty
                        ? 'Load official catalog'
                        : 'Refresh catalog',
                  ),
                ),
                if (_catalog.isNotEmpty) ...[
                  TextFormField(
                    initialValue: _query,
                    decoration: const InputDecoration(
                      labelText: 'Search sessions',
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                  Text('${filtered.length} sessions'),
                ],
              ] else ...[
                TextButton(
                  onPressed: busy ? null : () => _choose(null),
                  child: const Text('Back to sessions'),
                ),
                Text(
                  offer.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (editions.length > 1)
                  DropdownButtonFormField<OfficialAudio>(
                    key: ValueKey(offer.assetId),
                    initialValue: editions.firstWhere(
                      (row) => row.assetId == offer.assetId,
                      orElse: () => editions.first,
                    ),
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Recording edition',
                    ),
                    items: [
                      for (final row in editions)
                        DropdownMenuItem(
                          value: row,
                          child: Text(
                            '${row.edition} · ${row.locale} · ${row.voice}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: busy ? null : _choose,
                  )
                else
                  Text(
                    'Edition ${offer.edition} · ${offer.locale} · ${offer.voice}',
                  ),
                Text(
                  'Original recording · ${(offer.bytes / 1000000).toStringAsFixed(1)} MB',
                ),
                Text('Source revision ${offer.sourceCommit.substring(0, 12)}'),
                FilledButton.icon(
                  onPressed: busy ? null : _play,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(_pinned ? 'Play offline recording' : 'Play'),
                ),
                if (_pinned) const Text('Saved on this device.'),
                if (smartEdition(offer))
                  OutlinedButton(
                    onPressed: busy
                        ? null
                        : () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => SmartPage(
                                root: widget.library.root,
                                offer: offer,
                                engine: widget.engine,
                                onStarted: widget.onStarted,
                              ),
                            ),
                          ),
                    child: const Text('Smart Play settings'),
                  ),
                OutlinedButton(
                  onPressed: busy ? null : () => _run(download: true),
                  child: Text(
                    _pinned
                        ? 'Verify or re-download offline copy'
                        : 'Keep offline',
                  ),
                ),
              ],
              if (_transfer != null) ...[
                LinearProgressIndicator(
                  value: _progress,
                  semanticsLabel: 'Official download progress',
                ),
                OutlinedButton(
                  onPressed: () => _transfer?.cancel(),
                  child: const Text('Cancel'),
                ),
              ],
              if (_status.isNotEmpty)
                Semantics(liveRegion: true, child: Text(_status)),
            ],
          );
        },
      ),
    );
  }
}
