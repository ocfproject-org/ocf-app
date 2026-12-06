// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show rootBundle;

import 'package:material_ui/material_ui.dart';

import 'engine.dart';
import 'media.dart';
import 'local_storage.dart';
import 'official.dart';
import 'official_template_index.dart';
import 'official_guides.dart';
import 'navigation_path.dart';
import 'imported_learning.dart';
import 'web_backup_store.dart';
import 'web_backup.dart' show nativePracticeConsent;
import 'smart.dart';
import 'smart_page.dart';
import 'transport_platform.dart';

class OfficialPage extends StatefulWidget {
  const OfficialPage({
    super.key,
    required this.library,
    required this.engine,
    required this.onStarted,
    this.parentLabel = 'Play',
    this.onCustomize,
    this.playbackActive,
    this.transportFooter,
    this.playVerifiedOriginal,
    this.practiceChanges,
  });
  final ManagedLibrary library;
  final NativeEngine engine;
  final String parentLabel;
  final OfficialPlaybackStarted onStarted;
  final ValueChanged<OfficialTemplateSelection>? onCustomize;
  final ValueListenable<bool>? playbackActive;
  final Widget? transportFooter;
  final ValueListenable<int>? practiceChanges;
  final void Function(OfficialAudio offer, String path, String? consent)?
  playVerifiedOriginal;

  @override
  State<OfficialPage> createState() => _OfficialPageState();
}

class _OfficialPageState extends State<OfficialPage> {
  List<OfficialAudio> _catalog = const [];
  OfficialAudio? _offer;
  Map<String, OfficialGuide> _guides = const {};
  String _query = '';
  OfficialBrowseFilter _filter = OfficialBrowseFilter.all;
  ImportedLearning? _learning;
  Map<String, LearnedLabel> _learnedLabels = const {};
  int _selection = 0;
  OfficialTemplateIndex? _templateIndex;

  Future<void> _choose(OfficialAudio? offer) async {
    final selection = ++_selection;
    setState(() {
      _offer = offer;
      _pinned = false;
      _status = '';
    });
    if (offer == null) return;
    if (widget.onCustomize != null && _templateIndex == null) {
      unawaited(_loadTemplates());
    }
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
  bool _pinned = false, _working = false, _loadingCatalog = true;
  double? _progress;
  String _status = '';

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
    widget.practiceChanges?.addListener(_practiceChanged);
    unawaited(_restoreLearned());
    unawaited(_restoreGuides());
  }

  Future<void>? _templateLoad;

  Future<void> _loadTemplates() => _templateLoad ??= _readTemplates();

  Future<void> _readTemplates() async {
    try {
      final index = await OfficialTemplateIndex.decodeInBackground(
        await rootBundle.loadString('assets/personal/official-0.3.0.json'),
      );
      if (mounted) setState(() => _templateIndex = index);
    } catch (_) {
      // Do not offer a substitute template when exact provenance is missing.
    }
  }

  Future<void> _restoreGuides() async {
    var guides = await OfficialTransfer.cachedGuides(widget.library.root);
    if (guides.isEmpty) {
      try {
        final data = await rootBundle.load(
          'assets/catalog/documentation-index.json',
        );
        guides = OfficialGuide.read(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      } catch (_) {
        // Descriptions are optional; recording metadata can still be used.
      }
    }
    if (mounted && _guides.isEmpty) setState(() => _guides = guides);
  }

  OfficialGuide? _guide(OfficialAudio offer) =>
      offer.locale == 'en-US' ? _guides[offer.functionId] : null;

  String _summary(OfficialAudio offer) {
    final category = _guide(offer)?.category ?? '';
    final seconds = offer.durationSeconds;
    return [
      if (offer.isPreparation)
        'Introductory session'
      else if (category.isNotEmpty)
        category,
      if (seconds != null) '${(seconds / 60).ceil()} min',
      if (_learnedLabels[offer.assetId] case final label?) label.text,
      if (_practiceLabel(offer) case final label?) label,
    ].join(' · ');
  }

  int _learningRead = 0;

  void _practiceChanged() => unawaited(_restoreLearned());

  String? _practiceLabel(OfficialAudio offer) {
    final count = _learning?.completedPractices(offer) ?? 0;
    return switch (count) {
      0 => null,
      1 => '1 completed listen',
      _ => '$count completed listens',
    };
  }

  Future<void> _restoreLearned() async {
    final revision = ++_learningRead;
    try {
      final learning = ImportedLearning(
        await WebBackupStore(widget.library.root).load(),
      );
      if (!mounted || revision != _learningRead) return;
      setState(() {
        _learning = learning;
        _learnedLabels = learning.labelsFor(_catalog);
      });
    } catch (_) {
      // A damaged optional progress backup must not prevent playback.
    }
  }

  Future<void> _updateLearning(
    Future<void> Function(WebBackupStore) change,
  ) async {
    if (_working || _transfer != null) return;
    setState(() => _working = true);
    final store = WebBackupStore(widget.library.root);
    try {
      await change(store);
      final revision = ++_learningRead;
      final library = ImportedLearning(await store.load());
      if (mounted && revision == _learningRead)
        setState(() {
          _learning = library;
          _learnedLabels = library.labelsFor(_catalog);
          _status = '';
        });
    } catch (_) {
      if (mounted)
        setState(() => _status = 'Could not save this list change. Try again.');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _setBrowseFlag(
    OfficialAudio offer,
    String kind,
    bool selected,
  ) => _updateLearning(
    (store) => store.setBrowseFlag(
      offer.isPreparation ? 'preparation:ocf' : offer.functionId,
      kind,
      selected,
    ),
  );

  void _replaceCatalog(List<OfficialAudio> catalog) {
    _catalog = catalog;
    _learnedLabels = _learning?.labelsFor(catalog) ?? const {};
  }

  Future<void> _restore() async {
    var catalog = <OfficialAudio>[];
    try {
      catalog = await OfficialTransfer.cachedCatalog(widget.library.root);
    } catch (_) {
      // A bad local cache does not hide the bundled list.
    }
    if (catalog.length <= 1) {
      try {
        final data = await rootBundle.load('assets/catalog/catalog.json');
        catalog = await OfficialAudio.browseInBackground(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      } catch (_) {
        // Keep any independently cached legacy entry and offer Refresh.
      }
    }
    if (mounted) {
      setState(() {
        _loadingCatalog = false;
        if (_transfer == null && _catalog.isEmpty) {
          _replaceCatalog(catalog);
          if (catalog.isEmpty) _status = 'No local catalog is available. Try loading the official catalog.';
        }
      });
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
            _replaceCatalog(result);
            _status = 'Catalog updated. Checking session guides…';
          });
        }
        try {
          final guides = await transfer.refreshGuides(root);
          if (mounted) {
            setState(() {
              _guides = guides;
              _status = 'Catalog and guides updated. No audio downloaded.';
            });
          }
        } catch (_) {
          if (mounted) {
            setState(
              () => _status = transfer.cancelled
                  ? 'Guide refresh cancelled. Existing guides were kept.'
                  : 'Catalog updated. Could not refresh the session guides.',
            );
          }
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
    if (offer == null ||
        _transfer != null ||
        _working ||
        widget.playbackActive?.value == true)
      return;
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
      String? consent;
      if (widget.playVerifiedOriginal != null) {
        try {
          consent = nativePracticeConsent(await WebBackupStore(root).load());
        } catch (_) {
          // Optional history is not a playback prerequisite.
        }
      }
      if (!mounted || transfer.cancelled) return;
      final metadataToken = await preparePlayback(
        title: offer.title,
        subtitle: '${offer.voice} · Original recording',
      );
      if (!mounted || transfer.cancelled) return;
      if (widget.playbackActive?.value == true) return;
      final start = widget.playVerifiedOriginal;
      if (start == null) {
        widget.engine.playFile(file.path, false, 0, 0);
      } else {
        start(offer, file.path, consent);
      }
      widget.onStarted(
        offer,
        'Original recording',
        temporary: temporary,
        metadataToken: metadataToken,
      );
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
    widget.practiceChanges?.removeListener(_practiceChanged);
    _transfer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playback = widget.playbackActive;
    if (playback == null) return _buildCatalog(context, false);
    return ValueListenableBuilder<bool>(
      valueListenable: playback,
      builder: (context, active, _) => _buildCatalog(context, active),
    );
  }

  Widget _buildCatalog(BuildContext context, bool playbackActive) {
    final offer = _offer;
    final busy = _transfer != null || _working;
    final colors = Theme.of(context).colorScheme;
    final groups = <String, List<OfficialAudio>>{};
    for (final item in _catalog) {
      groups.putIfAbsent(item.functionId, () => []).add(item);
    }
    final query = _query.trim().toLowerCase();
    bool matchesQuery(OfficialAudio row) {
      final guide = _guide(row);
      return [
        row.title,
        row.functionId,
        if (guide != null) ...[
          guide.title,
          guide.category,
          guide.description,
          ...guide.cues,
        ],
      ].any((text) => text.toLowerCase().contains(query));
    }

    final filtered =
        groups.values
            .map(
              (rows) => _filter.pick(
                rows.where(matchesQuery),
                _learnedLabels,
                _learning,
              ),
            )
            .whereType<OfficialAudio>()
            .toList()
          ..sort((a, b) {
            if (a.isPreparation != b.isPreparation) {
              return a.isPreparation ? -1 : 1;
            }
            return a.title.toLowerCase().compareTo(b.title.toLowerCase());
          });
    final editions = offer == null
        ? const <OfficialAudio>[]
        : groups[offer.functionId] ?? [offer];
    return PopScope(
      canPop: offer == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && offer != null && !busy) unawaited(_choose(null));
      },
      child: Scaffold(
        bottomNavigationBar: widget.transportFooter == null
            ? null
            : SafeArea(top: false, child: widget.transportFooter!),
        appBar: AppBar(
          title: Text(offer?.title ?? 'Official OCF audio'),
          leading: offer == null
              ? Navigator.canPop(context)
                    ? IconButton(
                        onPressed: () => Navigator.maybePop(context),
                        tooltip: 'Back to ${widget.parentLabel}',
                        icon: Icon(
                          Icons.adaptive.arrow_back,
                          semanticLabel: 'Back to ${widget.parentLabel}',
                        ),
                      )
                    : null
              : IconButton(
                  onPressed: busy ? null : () => _choose(null),
                  tooltip: 'Back to sessions',
                  icon: Icon(
                    Icons.adaptive.arrow_back,
                    semanticLabel: 'Back to sessions',
                  ),
                ),
        ),
        body: SafeArea(
          top: false,
          child: ListView.builder(
            key: PageStorageKey(
              offer == null ? 'official-browse' : 'official-detail',
            ),
            padding: const EdgeInsets.all(24),
            itemCount: offer == null && _transfer == null
                ? filtered.length + 1
                : 1,
            itemBuilder: (context, index) {
              if (index != 0) {
                final first = filtered[index - 1];
                final guide = _guide(first);
                final summary = _summary(first);
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  color: colors.surfaceContainerHigh,
                  surfaceTintColor: Colors.transparent,
                  child: ListTile(
                    textColor: colors.onSurface,
                    iconColor: colors.onSurface,
                    leading: CircleAvatar(
                      child: Icon(
                        first.isPreparation
                            ? Icons.school_outlined
                            : Icons.headphones,
                      ),
                    ),
                    title: Text(
                      first.title,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (summary.isNotEmpty)
                          Text(
                            summary,
                            style: TextStyle(color: colors.onSurface),
                          ),
                        if (guide != null && guide.description.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              guide.description,
                              style: TextStyle(color: colors.onSurface),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                    ),
                    trailing: IconButton(
                      tooltip: _filter == OfficialBrowseFilter.all
                          ? 'Play latest ${first.title}'
                          : 'Play ${first.title}, edition ${first.edition}',
                      icon: Icon(
                        Icons.play_arrow,
                        semanticLabel: _filter == OfficialBrowseFilter.all
                            ? 'Play latest ${first.title}'
                            : 'Play ${first.title}, edition ${first.edition}',
                      ),
                      onPressed: busy || playbackActive
                          ? null
                          : () {
                              unawaited(_choose(first));
                              unawaited(_play());
                            },
                    ),
                    onTap: busy ? null : () => _choose(first),
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (offer == null) ...[
                    const Text(
                      'Play the latest recording from the list, or open a session for older editions and Smart Play. Keep offline saves a copy for later.',
                    ),
                    if (_loadingCatalog)
                      const LinearProgressIndicator(
                        semanticsLabel: 'Opening official catalog',
                      ),
                    OutlinedButton(
                      onPressed: busy || _loadingCatalog
                          ? null
                          : () => _run(download: false),
                      child: Text(
                        _catalog.isEmpty
                            ? 'Load official catalog'
                            : 'Refresh catalog',
                      ),
                    ),
                    if (_learning?.externalPreparation == true)
                      const Text(
                        'Official Human Plus preparation marked learned',
                      ),
                    if (_catalog.isNotEmpty) ...[
                      TextFormField(
                        initialValue: _query,
                        decoration: const InputDecoration(
                          labelText: 'Search sessions',
                        ),
                        onChanged: (value) => setState(() => _query = value),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: DropdownButtonFormField<OfficialBrowseFilter>(
                          initialValue: _filter,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Filter sessions',
                          ),
                          items: [
                            for (final filter in OfficialBrowseFilter.values)
                              if (!filter.isPractice ||
                                  filter == _filter ||
                                  (_learning?.showsPracticeFilters ?? false))
                                DropdownMenuItem(
                                  value: filter,
                                  child: Text(filter.label),
                                ),
                          ],
                          onChanged: busy
                              ? null
                              : (filter) {
                                  if (filter != null)
                                    setState(() => _filter = filter);
                                },
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: busy || filtered.isEmpty
                            ? null
                            : () => _choose(
                                filtered[Random().nextInt(filtered.length)],
                              ),
                        icon: const Icon(Icons.shuffle),
                        label: const Text('Surprise me'),
                      ),
                      if (_filter == OfficialBrowseFilter.learned)
                        const Text(
                          'Shows the newest marked edition of each session.',
                        ),
                      if (_filter == OfficialBrowseFilter.unlearned)
                        const Text(
                          'Shows sessions whose latest edition is not marked learned.',
                        ),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          filtered.isEmpty
                              ? 'No sessions match this search and filter.'
                              : '${filtered.length} sessions',
                        ),
                      ),
                    ],
                  ] else ...[
                    NavigationPath([
                      widget.parentLabel,
                      'Official OCF audio',
                      offer.title,
                    ]),
                    if (_summary(offer).isNotEmpty) Text(_summary(offer)),
                    if (_guide(offer) case final guide?) ...[
                      if (guide.description.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(guide.description),
                        ),
                      if (guide.cues.isNotEmpty || guide.examples.isNotEmpty)
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text('Cues and ways to practice'),
                          expandedCrossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (guide.cues.isNotEmpty)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('Cues'),
                                subtitle: Text(guide.cues.join(' · ')),
                              ),
                            for (final example in guide.examples.take(3))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(example),
                              ),
                          ],
                        ),
                    ],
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
                    Text(
                      'Source revision ${offer.sourceCommit.substring(0, 12)}',
                    ),
                    FilledButton.icon(
                      onPressed: busy || playbackActive ? null : _play,
                      icon: const Icon(Icons.play_arrow),
                      label: Text(_pinned ? 'Play offline recording' : 'Play'),
                    ),
                    if (_pinned) const Text('Saved on this device.'),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (kind, label) in [
                          ('todo', 'To do'),
                          ('favorite', 'Favorite'),
                        ])
                          FilterChip(
                            label: Text(label),
                            selected: _learning?.hasFlag(offer, kind) ?? false,
                            onSelected: busy
                                ? null
                                : (value) => _setBrowseFlag(offer, kind, value),
                          ),
                      ],
                    ),
                    if (_learning?.hasImportedMark(offer) ?? false)
                      const Text(
                        'This edition was marked learned in an imported library.',
                      )
                    else
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => _updateLearning(
                                (store) => store.setRecordingLearned(
                                  offer,
                                  !(_learning?.hasNativeMark(offer) ?? false),
                                ),
                              ),
                        child: Text(
                          (_learning?.hasNativeMark(offer) ?? false)
                              ? 'Unmark this edition as learned'
                              : 'Mark this edition learned',
                        ),
                      ),
                    if (playbackActive)
                      const Text('Stop the current session to start another.'),
                    if (_templateIndex?.originFor(offer) != null)
                      OutlinedButton.icon(
                        onPressed: busy || playbackActive
                            ? null
                            : () {
                                try {
                                  widget.onCustomize?.call(
                                    _templateIndex!.select(offer),
                                  );
                                } on FormatException catch (error) {
                                  setState(() => _status = error.message);
                                }
                              },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Build an editable copy'),
                      ),
                    if (smartEdition(offer))
                      OutlinedButton(
                        onPressed: busy || playbackActive
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => SmartPage(
                                    root: widget.library.root,
                                    offer: offer,
                                    engine: widget.engine,
                                    onStarted: widget.onStarted,
                                    transportFooter: widget.transportFooter,
                                    playbackActive: widget.playbackActive,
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
        ),
      ),
    );
  }
}
