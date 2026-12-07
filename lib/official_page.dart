// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show rootBundle;

import 'package:material_ui/material_ui.dart';

import 'diagnostics.dart';
import 'engine.dart';
import 'media.dart';
import 'local_storage.dart';
import 'official.dart';
import 'official_audio_export.dart';
import 'official_audio_preference.dart';
import 'offline_edition_content.dart';
import 'offline_editions.dart';
import 'offline_editions_page.dart';
import 'official_template_index.dart';
import 'official_guides.dart';
import 'official_function_guide.dart';
import 'official_transcript.dart';
import 'official_edition_transcripts.dart';
import 'navigation_path.dart';
import 'imported_learning.dart';
import 'web_backup_store.dart';
import 'web_backup.dart' show nativePracticeConsent;
import 'smart.dart';
import 'smart_page.dart';
import 'transport_platform.dart';
import 'listening_help.dart';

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
    this.playVerifiedOfficial,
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
  playVerifiedOfficial;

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
  OfficialFunctionGuides? _fullGuides;

  Future<void> _loadFullGuides() async {
    try {
      final bundle = await OfficialFunctionGuides.load();
      if (mounted) setState(() => _fullGuides = bundle);
    } catch (_) {
      // A damaged or missing guide bundle must not prevent playing audio.
    }
  }

  Future<void> _showFunctionGuide({String? id}) async {
    final content = _fullGuides;
    if (content == null) return;
    if (_learning == null) await _restoreLearned();
    if (!mounted) return;
    diagnosticsLog.record(DiagnosticEvent.officialGuideOpened);
    final selected = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => OfficialFunctionGuidePage(
          content: content,
          id: id,
          hasRecording: _catalog.map((audio) => audio.functionId).toSet(),
          preparationId: preparationLearningId,
          preparationAcknowledged: _learning?.preparationAcknowledged ?? false,
        ),
      ),
    );
    if (!mounted || selected == null || selected == _offer?.functionId) return;
    final recording = _catalog
        .where((audio) => audio.functionId == selected)
        .firstOrNull;
    if (recording != null) await _choose(recording);
  }

  Future<void> _choose(OfficialAudio? offer) async {
    final selection = ++_selection;
    setState(() {
      _offer = offer;
      _savedFormats = const {};
      _status = '';
    });
    if (offer == null) return;
    diagnosticsLog.record(DiagnosticEvent.officialDetailsRequested);
    if (widget.onCustomize != null && _templateIndex == null) {
      unawaited(_loadTemplates());
    }
    try {
      final saved = await _findSavedFormats(offer);
      if (mounted && selection == _selection) {
        setState(() => _savedFormats = saved);
        diagnosticsLog.record(DiagnosticEvent.officialDetailsRendered);
      }
    } catch (_, stack) {
      diagnosticsLog.record(
        DiagnosticEvent.officialDetailsFailed,
        stack: stack,
      );
      if (mounted && selection == _selection) {
        setState(() => _status = 'Could not check the offline copy.');
      }
    }
  }

  OfficialTransfer? _transfer;
  OfficialRecordingFormat? _preferredFormat;
  bool _formatLoadFailed = false;
  Set<OfficialRecordingFormat> _savedFormats = const {};
  bool _working = false, _loadingCatalog = true;

  Future<Set<OfficialRecordingFormat>> _findSavedFormats(
    OfficialAudio offer,
  ) async => {
    for (final format in OfficialRecordingFormat.values)
      if (await OfficialTransfer.isPinned(
        widget.library.root,
        offer,
        format: format,
      ))
        format,
  };

  bool _canUse(OfficialAudio offer, OfficialRecordingFormat? format) =>
      format != null && offer.encoding(format) != null;

  Future<void> _restoreFormat() async {
    try {
      final format = await OfficialAudioPreferenceStore(widget.library.root)
          .load();
      if (mounted)
        setState(() {
          _preferredFormat = format;
          _formatLoadFailed = false;
        });
    } catch (_) {
      if (mounted) setState(() => _formatLoadFailed = true);
    }
  }

  double? _progress;
  String _status = '';

  @override
  void initState() {
    super.initState();
    unawaited(_restore());
    unawaited(_restoreFormat());
    widget.practiceChanges?.addListener(_practiceChanged);
    unawaited(_restoreLearned());
    unawaited(_restoreGuides());
    unawaited(_loadFullGuides());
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

  Future<List<OfficialAudio>> _mergeSavedEditions(
    List<OfficialAudio> current,
  ) async {
    try {
      final saved = await OfflineEditionStore(widget.library.root)
          .savedRecordings();
      final byAsset = {for (final item in current) item.assetId: item};
      for (final item in saved) {
        byAsset.putIfAbsent(item.assetId, () => item);
      }
      return byAsset.values.toList()..sort((a, b) {
        final v1 = a.edition.split('.').map(int.tryParse).toList();
        final v2 = b.edition.split('.').map(int.tryParse).toList();
        for (var i = 0; i < 3; i++) {
          final order = (v2.elementAtOrNull(i) ?? 0).compareTo(
            v1.elementAtOrNull(i) ?? 0,
          );
          if (order != 0) return order;
        }
        return a.assetId.compareTo(b.assetId);
      });
    } catch (_) {
      return current;
    }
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
    catalog = await _mergeSavedEditions(catalog);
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

  Future<void> _run({
    required bool download,
    OfficialRecordingFormat? format,
  }) => officialCacheAccess.use(
    () => _runLeased(download: download, format: format),
  );

  Future<void> _runLeased({
    required bool download,
    OfficialRecordingFormat? format,
  }) async {
    if (_transfer != null) return;
    final root = widget.library.root;
    final offer = _offer;
    if (download && (offer == null || !_canUse(offer, format))) return;
    final transfer = OfficialTransfer();
    setState(() {
      _transfer = transfer;
      _progress = null;
      _status = download
          ? 'Checking release and starting ${format!.label} download…'
          : 'Checking the official catalog…';
    });
    try {
      if (download && offer != null) {
        await transfer.pin(
          root,
          offer,
          format: format!,
          progress: (done, total) {
            final step = (done * 100 ~/ total) / 100;
            if (mounted && _progress != step) {
              setState(() {
                _progress = step;
                _status = 'Downloading verified ${format.label}…';
              });
            }
          },
        );
        if (mounted)
          setState(() {
            _savedFormats = {..._savedFormats, format};
            _status = '${format.label} saved for offline listening.';
          });
      } else {
        final result = await _mergeSavedEditions(
          await transfer.refreshCatalog(root),
        );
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

  bool get _canCopyOffline =>
      Platform.isAndroid || Platform.isLinux || Platform.isWindows;

  Future<String?> _copyRecordings(List<OfficialAudio> assets) async {
    final copied = await exportOfflineOfficialRecordings(
      widget.library.root,
      assets,
      resolveSource: OfficialTransfer.resolveVerifiedOfflineFile,
    );
    if (copied == null) return null;
    if (copied.issue case final issue?) {
      return '${copied.filenames.length} copied. $issue';
    }
    return copied.filenames.length == 1
        ? 'Copied ${copied.filenames.single} to ${copied.destination}.'
        : 'Copied ${copied.filenames.length} MP3s to ${copied.destination}.';
  }

  Future<void> _openOfflineEditions() async {
    final guides = _fullGuides;
    if (guides == null ||
        _catalog.isEmpty ||
        _working ||
        _transfer != null ||
        widget.playbackActive?.value == true)
      return;
    try {
      final editions = OfflineEdition.fromCatalog(_catalog);
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => OfflineEditionsPage(
            root: widget.library.root,
            packs: editions,
            supplementFor: (pack) => offlineEditionContent(pack, guides),
            smartRequired: (pack) => pack.recordings.any(smartEdition),
            export: _canCopyOffline ? _copyRecordings : null,
          ),
        ),
      );
      final selected = _offer;
      if (mounted && selected != null) {
        final saved = await _findSavedFormats(selected);
        if (mounted && _offer == selected)
          setState(() => _savedFormats = saved);
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    }
  }

  Future<void> _copyCurrent(
    OfficialAudio offer,
    OfficialRecordingFormat preferred,
  ) async {
    if (_working || _transfer != null) return;
    final format = await showDialog<OfficialRecordingFormat>(
      context: context,
      builder: (_) => _CopyRecordingFormatDialog(
        offer: offer,
        preferred: preferred,
        saved: _savedFormats,
      ),
    );
    if (!mounted ||
        format == null ||
        _offer != offer ||
        _working ||
        _transfer != null)
      return;
    if (!_savedFormats.contains(format)) {
      await _run(download: true, format: format);
      if (!mounted || _offer != offer || !_savedFormats.contains(format)) return;
    }
    setState(() {
      _working = true;
      _status = 'Verifying the saved ${format.label}…';
    });
    try {
      final copied = await officialCacheAccess.use(
        () => exportOfflineOfficialRecordings(widget.library.root, [
          offer,
        ], format: format),
      );
      if (mounted)
        setState(
          () => _status = copied == null
              ? ''
              : copied.issue ??
                    'Copied ${copied.filenames.single} to ${copied.destination}.',
        );
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _status =
              'Could not copy this ${format.label}. Check the destination and free space.',
        );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _play(
    OfficialRecordingFormat format, {
    bool savedOnly = false,
  }) =>
      officialCacheAccess.use(() => _playLeased(format, savedOnly: savedOnly));

  Future<void> _playLeased(
    OfficialRecordingFormat format, {
    required bool savedOnly,
  }) async {
    final offer = _offer;
    if (offer == null ||
        !_canUse(offer, format) ||
        _transfer != null ||
        _working ||
        widget.playbackActive?.value == true)
      return;
    diagnosticsLog.record(DiagnosticEvent.officialPlaybackRequested);
    final transfer = OfficialTransfer();
    setState(() {
      _transfer = transfer;
      _working = true;
      _progress = null;
      _status = 'Preparing ${format.label}…';
    });
    File? temporary;
    var handedOff = false;
    try {
      final root = widget.library.root;
      File? file;
      if (await OfficialTransfer.isPinned(root, offer, format: format)) {
        try {
          file = await OfficialTransfer.verifiedOfflineFile(
            root,
            offer,
            format: format,
          );
        } on FormatException {
          // Preserve the existing offline file; try a fresh temporary copy.
        }
      }
      if (file == null) {
        if (savedOnly) {
          if (mounted)
            setState(
              () => _status =
                  'The saved ${format.label} could not be verified. No download started.',
            );
          return;
        }
        await OfficialTransfer.pruneAbandonedTemporary(root);
        if (!mounted || transfer.cancelled) return;
        temporary = await transfer.temporary(
          root,
          offer,
          format: format,
          progress: (done, total) {
            final step = (done * 100 ~/ total) / 100;
            if (mounted && _progress != step) {
              setState(() {
                _progress = step;
                _status = 'Downloading ${format.label} for this play only…';
              });
            }
          },
        );
        file = temporary;
      }
      if (!mounted || transfer.cancelled) return;
      String? consent;
      if (widget.playVerifiedOfficial != null) {
        try {
          consent = nativePracticeConsent(await WebBackupStore(root).load());
        } catch (_) {
          // Optional history is not a playback prerequisite.
        }
      }
      if (!mounted || transfer.cancelled) return;
      final metadataToken = await preparePlayback(
        title: offer.title,
        subtitle: '${offer.voice} · ${format.label} original recording',
      );
      if (!mounted || transfer.cancelled) return;
      if (widget.playbackActive?.value == true) return;
      final start = widget.playVerifiedOfficial;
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
    } on FormatException catch (e, stack) {
      diagnosticsLog.record(
        DiagnosticEvent.officialPlaybackFailed,
        stack: stack,
      );
      if (mounted) setState(() => _status = e.message);
    } catch (_, stack) {
      if (!transfer.cancelled)
        diagnosticsLog.record(
          DiagnosticEvent.officialPlaybackFailed,
          stack: stack,
        );
      if (mounted) {
        setState(
          () => _status = transfer.cancelled
              ? 'Playback download cancelled.'
              : 'Could not play the ${format.label} recording. Check your connection or choose a saved format.',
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
    final preferred = _preferredFormat;
    final selectedFormat = preferred == null || offer == null
        ? null
        : offer.encoding(preferred);
    final pinned = preferred != null && _savedFormats.contains(preferred);
    final reading = offer == null ? null : _fullGuides?.recording(offer);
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
          actions: const [AppHelpButton(AppHelpTopic.offline)],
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
                      onPressed:
                          busy || playbackActive || !_canUse(first, preferred)
                          ? null
                          : () {
                              unawaited(_choose(first));
                              unawaited(_play(preferred!));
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
                    if (_formatLoadFailed)
                      TextButton(
                        onPressed: _restoreFormat,
                        child: const Text(
                          'Retry reading the audio format preference',
                        ),
                      ),
                    if (_fullGuides != null)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.menu_book_outlined),
                        onPressed: busy ? null : () => _showFunctionGuide(),
                        label: const Text('Function guides and chains'),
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
                    if (_catalog.isNotEmpty && _fullGuides != null)
                      OutlinedButton.icon(
                        onPressed: busy || playbackActive
                            ? null
                            : _openOfflineEditions,
                        icon: const Icon(Icons.download_for_offline_outlined),
                        label: const Text('Download a whole edition'),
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
                          key: PageStorageKey('cues-${offer.assetId}'),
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
                    if (offer.locale == 'en-US' &&
                        (_fullGuides?.contains(offer.functionId) ?? false))
                      OutlinedButton.icon(
                        icon: const Icon(Icons.menu_book_outlined),
                        onPressed: busy
                            ? null
                            : () => _showFunctionGuide(id: offer.functionId),
                        label: const Text('How to use this function'),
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
                    if (_formatLoadFailed)
                      TextButton(
                        onPressed: _restoreFormat,
                        child: const Text(
                          'Retry reading the audio format preference',
                        ),
                      )
                    else if (preferred == null)
                      const Text('Reading preferred audio format…')
                    else if (selectedFormat != null)
                      Text(
                        'Original recording · ${preferred.label} · ${(selectedFormat.bytes / 1000000).toStringAsFixed(1)} MB',
                      )
                    else
                      Text(
                        '${preferred.label} is not available for this recording. You can choose another published format below.',
                      ),
                    Text(
                      'Source revision ${offer.sourceCommit.substring(0, 12)}',
                    ),
                    FilledButton.icon(
                      onPressed:
                          busy || playbackActive || selectedFormat == null
                          ? null
                          : () => _play(preferred!),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(pinned ? 'Play offline recording' : 'Play'),
                    ),
                    if (preferred != null && selectedFormat != null && !pinned)
                      Text(
                        'Playing will fetch ${preferred.label} unless you keep it offline first.',
                      ),
                    for (final other in OfficialRecordingFormat.values)
                      if (preferred != null &&
                          other != preferred &&
                          offer.encoding(other) != null &&
                          (_savedFormats.contains(other) ||
                              selectedFormat == null))
                        OutlinedButton(
                          onPressed: busy || playbackActive
                              ? null
                              : () => _play(
                                  other,
                                  savedOnly: _savedFormats.contains(other),
                                ),
                          child: Text(
                            _savedFormats.contains(other)
                                ? 'Play saved ${other.label} instead'
                                : 'Play published ${other.label} instead',
                          ),
                        ),
                    if (reading?.transcript case final transcript?)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.article_outlined),
                        label: Text(
                          'Read transcript · edition ${offer.edition}',
                        ),
                        onPressed: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => OfficialTranscriptPage(
                              asset: offer,
                              transcript: transcript,
                              loadLocal: (item) =>
                                  OfficialEditionTranscripts.readReady(
                                    widget.library.root,
                                    offer,
                                    item,
                                    guides: _fullGuides!,
                                  ),
                            ),
                          ),
                        ),
                      )
                    else
                      const Text(
                        'No verified transcript is listed in the app for this recording.',
                      ),
                    ExpansionTile(
                      key: PageStorageKey('release-notes-${offer.assetId}'),
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Recording release notes'),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Audio release: ${offer.tag}. These notes cover the release, not necessarily this function.',
                        ),
                        if (reading == null || reading.notes.isEmpty)
                          const Text(
                            'No audio release notes are available in the app for this edition.',
                          )
                        else
                          for (final note in reading.notes)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text('• $note'),
                            ),
                      ],
                    ),
                    if (_savedFormats.isNotEmpty)
                      Text(
                        'Saved on this device: ${_savedFormats.map((format) => format.label).join(', ')}.',
                      ),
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
                                    playVerifiedSmart:
                                        widget.playVerifiedOfficial == null
                                        ? null
                                        : (offer, path) =>
                                              widget.playVerifiedOfficial!(
                                                offer,
                                                path,
                                                null,
                                              ),
                                  ),
                                ),
                              ),
                        child: const Text('Smart Play settings'),
                      ),
                    if (_canCopyOffline && preferred != null)
                      OutlinedButton.icon(
                        onPressed: busy
                            ? null
                            : () => _copyCurrent(offer, preferred),
                        icon: const Icon(Icons.folder_open_outlined),
                        label: const Text('Copy recording to a folder'),
                      ),
                    OutlinedButton(
                      onPressed: busy || selectedFormat == null
                          ? null
                          : () => _run(download: true, format: preferred),
                      child: Text(
                        selectedFormat == null
                            ? 'Keep offline'
                            : pinned
                            ? 'Verify or re-download ${selectedFormat.format.label}'
                            : 'Keep ${selectedFormat.format.label} offline',
                      ),
                    ),
                    if (preferred != null && selectedFormat == null)
                      for (final other in OfficialRecordingFormat.values)
                        if (other != preferred &&
                            offer.encoding(other) != null &&
                            !_savedFormats.contains(other))
                          OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => _run(download: true, format: other),
                            child: Text('Keep ${other.label} offline instead'),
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

class _CopyRecordingFormatDialog extends StatefulWidget {
  const _CopyRecordingFormatDialog({
    required this.offer,
    required this.preferred,
    required this.saved,
  });
  final OfficialAudio offer;
  final OfficialRecordingFormat preferred;
  final Set<OfficialRecordingFormat> saved;

  @override
  State<_CopyRecordingFormatDialog> createState() =>
      _CopyRecordingFormatDialogState();
}

class _CopyRecordingFormatDialogState
    extends State<_CopyRecordingFormatDialog> {
  late OfficialRecordingFormat _selected = widget.preferred;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Copy recording'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose the format for this copy. Your audio preference will not change.',
        ),
        DropdownButtonFormField<OfficialRecordingFormat>(
          isExpanded: true,
          initialValue: _selected,
          decoration: const InputDecoration(labelText: 'Copy format'),
          items: [
            for (final format in OfficialRecordingFormat.values)
              DropdownMenuItem(value: format, child: Text(format.label)),
          ],
          onChanged: (format) {
            if (format != null) setState(() => _selected = format);
          },
        ),
        if (widget.offer.encoding(_selected) == null)
          Text('No published ${_selected.label} for this recording.')
        else if (!widget.saved.contains(_selected))
          Text(
            'Download and keep the original ${_selected.label} for offline listening, then choose where to copy it.',
          )
        else
          Text('Copy the original ${_selected.label} without converting it.'),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: widget.offer.encoding(_selected) != null
            ? () => Navigator.pop(context, _selected)
            : null,
        child: Text(
          widget.saved.contains(_selected)
              ? 'Choose folder'
              : 'Download and copy',
        ),
      ),
    ],
  );
}
