// SPDX-License-Identifier: Apache-2.0
import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show rootBundle;

import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'tv_presentation.dart';

import 'diagnostics.dart';
import 'engine.dart';
import 'function_cue_style.dart';
import 'media.dart';
import 'local_storage.dart';
import 'official.dart';
import 'local_official_catalog.dart';
import 'official_save_download.dart';
import 'official_audio_export.dart';
import 'official_audio_preference.dart';
import 'official_focus_beds.dart';
import 'offline_edition_content.dart';
import 'offline_editions.dart';
import 'offline_editions_page.dart';
import 'official_template_index.dart';
import 'official_guides.dart';
import 'official_guide_search.dart';
import 'official_function_guide.dart';
import 'official_transcript.dart';
import 'personal_draft_catalog.dart';
import 'regular_function_transcript.dart';
import 'translation_report.dart';
import 'official_edition_transcripts.dart';
import 'imported_learning.dart';
import 'web_backup_store.dart';
import 'web_backup.dart' show nativePracticeConsent;
import 'smart.dart';
import 'smart_page.dart';
import 'temporary_playback_notice.dart';
import 'playback_effects.dart';
import 'transport_platform.dart';
import 'listening_help.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'l10n/official_copy_strings.dart';

class OfficialPage extends StatefulWidget {
  const OfficialPage({
    super.key,
    required this.library,
    required this.engine,
    required this.onStarted,
    this.onPresented,
    this.onOriginalPresented,
    this.parentLabel = 'Play',
    this.favoriteSubject,
    this.onCustomize,
    this.playbackActive,
    this.transportFooter,
    this.playVerifiedOfficial,
    this.practiceChanges,
    this.loadFunctionGuides = OfficialFunctionGuides.load,
    this.localizedTranscriptLoader,
    this.createTransfer = OfficialTransfer.new,
    this.offlineDownload,
  });
  final ManagedLibrary library;
  final NativeEngine engine;
  final String parentLabel;
  final String? favoriteSubject;
  final OfficialPlaybackStarted onStarted;
  final OfficialPlaybackPresented? onPresented;
  final void Function(OfficialAudio, String, OfficialRecordingFormat, {
    File? temporary, int? metadataToken, String? localizedTitle,
  })? onOriginalPresented;
  final ValueChanged<OfficialTemplateSelection>? onCustomize;
  final ValueListenable<bool>? playbackActive;
  final Widget? transportFooter;
  final ValueListenable<int>? practiceChanges;
  final Future<OfficialFunctionGuides> Function() loadFunctionGuides;
  final PersonalDraftLoader? localizedTranscriptLoader;
  final OfficialTransfer Function() createTransfer;
  final OfficialSaveDownload? offlineDownload;
  final void Function(OfficialAudio offer, String path, String? consent)?
  playVerifiedOfficial;

  @override
  State<OfficialPage> createState() => _OfficialPageState();
}

class _OfficialPageState extends State<OfficialPage> {
  List<OfficialAudio> _catalog = const [];
  OfficialAudio? _offer;
  OfficialGuideSnapshot? _guideSnapshot;
  String _query = '';
  OfficialBrowseFilter _filter = OfficialBrowseFilter.all;
  ImportedLearning? _learning;
  Map<String, LearnedLabel> _learnedLabels = const {};
  int _selection = 0;
  OfficialTemplateIndex? _templateIndex;
  OfficialFunctionGuides? _fullGuides;

  Future<void> _loadFullGuides() async {
    try {
      final bundle = await widget.loadFunctionGuides();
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
          learnedFunctions: {
            for (final recording in _catalog)
              if (_learnedLabels[recording.assetId]?.countsAsLearned ?? false)
                recording.functionId,
          },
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
      _checkingOffline = offer != null;
      _status = null;
    });
    if (offer == null) return;
    diagnosticsLog.record(DiagnosticEvent.officialDetailsRequested);
    if (widget.onCustomize != null && _templateIndex == null) {
      unawaited(_loadTemplates());
    }
    try {
      final saved = await _findSavedFormats(offer);
      if (mounted && selection == _selection) {
        setState(() {
          _savedFormats = saved;
          _checkingOffline = false;
        });
        diagnosticsLog.record(DiagnosticEvent.officialDetailsRendered);
      }
    } catch (_, stack) {
      diagnosticsLog.record(
        DiagnosticEvent.officialDetailsFailed,
        stack: stack,
      );
      if (mounted && selection == _selection) {
        setState(() {
          _checkingOffline = false;
          _status = (l10n) => l10n.officialStatusCheckOffline;
        });
      }
    }
  }

  OfficialTransfer? _transfer;
  OfficialRecordingFormat? _preferredFormat;
  bool _formatLoadFailed = false;
  Set<OfficialRecordingFormat> _savedFormats = const {};
  bool _checkingOffline = false;
  bool _working = false, _loadingCatalog = true;

  Future<Set<OfficialRecordingFormat>> _findSavedFormats(
    OfficialAudio offer,
  ) async => {
    for (final format in OfficialRecordingFormat.values)
      if (await OfficialTransfer.resolveVerifiedOfflineFile(
            widget.library.root,
            offer,
            format: format,
          ) !=
          null)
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
  String Function(AppLocalizations)? _status;

  @override
  void initState() {
    super.initState();
    if (widget.favoriteSubject != null) _filter = OfficialBrowseFilter.favorite;
    unawaited(_restore());
    _downloadRevision = widget.offlineDownload?.completedRevision ?? 0;
    _queueState = (widget.offlineDownload?.busy ?? false, widget.offlineDownload?.waitingCount ?? 0);
    widget.offlineDownload?.addListener(_downloadChanged);
    unawaited(_restoreFormat());
    widget.practiceChanges?.addListener(_practiceChanged);
    unawaited(_restoreLearned());
    unawaited(_restoreGuides());
    unawaited(_loadFullGuides());
  }

  int _downloadRevision = 0;
  (bool, int) _queueState = (false, 0);

  void _downloadChanged() {
    if (!mounted) return;
    final job = widget.offlineDownload;
    final next = (job?.busy ?? false, job?.waitingCount ?? 0);
    final revision = job?.completedRevision ?? 0;
    if (next == _queueState && revision == _downloadRevision) return;
    setState(() => _queueState = next);
    if (revision == _downloadRevision) return;
    _downloadRevision = revision;
    final offer = _offer;
    if (offer != null) unawaited(_refreshAfterSave(offer));
  }

  Future<void> _refreshAfterSave(OfficialAudio offer) async {
    final selection = _selection;
    try {
      final saved = await _findSavedFormats(offer);
      if (mounted && selection == _selection) {
        setState(() => _savedFormats = saved);
      }
    } catch (_) {
      // Keep the existing offline availability indicator if a refresh fails.
    }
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
    var snapshot = await OfficialTransfer.cachedGuideSnapshot(
      widget.library.root,
    );
    if (snapshot == null) {
      try {
        final data = await rootBundle.load(
          'assets/catalog/documentation-index.json',
        );
        snapshot = OfficialGuideSnapshot.read(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      } catch (_) {
        // Descriptions are optional; recording metadata can still be used.
      }
    }
    if (mounted && _guideSnapshot == null)
      setState(() => _guideSnapshot = snapshot);
  }

  OfficialGuide? _guide(OfficialAudio offer) =>
      offer.locale == 'en-US' ? _guideSnapshot?.guides[offer.functionId] : null;

  OfficialGuide? _reviewedBrowseGuide(OfficialAudio offer, String locale) {
    final full = _fullGuides;
    final snapshot = _guideSnapshot;
    if (offer.locale != 'en-US' ||
        full == null ||
        snapshot == null)
      return null;
    final regular = full.regularGuide(
      offer.functionId, locale, sourceSnapshotSha: snapshot.sha256Hex,
    );
    if (regular != null) return regular;
    if (full.locales?.sourceSha256 != snapshot.sha256Hex) return null;
    return full.translated(offer.functionId, locale)?.guide;
  }

  String? _localizedPlaybackTitle(OfficialAudio offer, AppLocalizations copy) {
    final locale = copy.localeName.replaceAll('_', '-');
    final content = _fullGuides;
    if (offer.locale != 'en-US' ||
        content?.regularGuides?.badge(locale) == null) {
      return null;
    }
    if (offer.isPreparation) {
      return content!.regularGuides!.preparation(locale)?.title;
    }
    final snapshot = _guideSnapshot;
    if (snapshot == null) return null;
    return content!.regularGuide(
      offer.functionId, locale, sourceSnapshotSha: snapshot.sha256Hex,
    )?.title;
  }

  String _playbackTitle(OfficialAudio offer, AppLocalizations copy) =>
      _localizedPlaybackTitle(offer, copy) ?? offer.title;

  String _summary(OfficialAudio offer, {bool showLearned = true, String? locale, String? categoryOverride}) {
    final category = categoryOverride ?? _guide(offer)?.category ?? '';
    final seconds = offer.durationSeconds;
    return [
      if (offer.isPreparation)
        locale == 'zh-Hans' ? "入门会话" : locale == 'es' ? 'Sesión introductoria' : locale == 'pt-BR' ? 'Sessão introdutória' : locale == 'fr' ? 'Séance d’introduction' : 'Introductory session'
      else if (category.isNotEmpty)
        category,
      if (seconds != null) locale == 'zh-Hans' ? '${(seconds / 60).ceil()} 分钟' : '${(seconds / 60).ceil()} min',
      if (showLearned)
        if (_learnedLabels[offer.assetId] case final label?) _localizedLearnedLabel(locale, label),
      if (_practiceLabel(offer, locale: locale) case final label?) label,
    ].join(' · ');
  }

  static String _localizedLearnedLabel(String? locale, LearnedLabel label) => switch (locale) {
    'es' => switch (label) {
      LearnedLabel.exactRecording => 'Grabación aprendida',
      LearnedLabel.personalFunction => 'Aprendida con tu función personal',
      LearnedLabel.anotherEdition => 'Otra edición en el historial de aprendizaje',
      LearnedLabel.guide => 'Guía en el historial de aprendizaje',
    },
    'pt-BR' => switch (label) {
      LearnedLabel.exactRecording => 'Gravação aprendida',
      LearnedLabel.personalFunction => 'Aprendida com sua função pessoal',
      LearnedLabel.anotherEdition => 'Outra edição no histórico de aprendizagem',
      LearnedLabel.guide => 'Guia no histórico de aprendizagem',
    },
    'fr' => switch (label) {
      LearnedLabel.exactRecording => 'Enregistrement appris',
      LearnedLabel.personalFunction => 'Appris avec votre fonction personnelle',
      LearnedLabel.anotherEdition => 'Autre édition dans l’historique d’apprentissage',
      LearnedLabel.guide => 'Guide dans l’historique d’apprentissage',
    },
    'zh-Hans' => switch (label) {
      LearnedLabel.exactRecording => "录音已掌握",
      LearnedLabel.personalFunction => "通过您的个人功能掌握",
      LearnedLabel.anotherEdition => "掌握历史中的其他版本",
      LearnedLabel.guide => "掌握历史中的指南",
    },
    _ => label.text,
  };

  int _learningRead = 0;

  void _practiceChanged() => unawaited(_restoreLearned());

  String? _practiceLabel(OfficialAudio offer, {String? locale}) {
    final count = _learning?.completedPractices(offer) ?? 0;
    if (count > 0 && locale == 'es') return count == 1 ? '1 escucha completa' : '$count escuchas completas';
    if (count > 0 && locale == 'pt-BR') return count == 1 ? '1 reprodução completa' : '$count reproduções completas';
    if (count > 0 && locale == 'zh-Hans') return '$count 次完整收听';
    if (count > 0 && locale == 'fr') return count == 1 ? '1 écoute complète' : '$count écoutes complètes';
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
          _status = null;
        });
    } catch (_) {
      if (mounted)
        setState(() => _status = (l10n) => l10n.officialStatusListFailed);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _clearPersonalLearned(OfficialAudio offer) async {
    final l10n = ocfStrings(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.detailClearPersonalLearnedTitle),
        content: Text(l10n.detailClearPersonalLearnedConfirm(offer.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.detailClearPersonalLearnedCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.detailClearPersonalLearned),
          ),
        ],
      ),
    );
    if (!mounted ||
        confirmed != true ||
        _offer?.functionId != offer.functionId ||
        (widget.playbackActive?.value ?? false))
      return;
    await _updateLearning(
      (store) => store.clearPersonalFunctionLearned(offer.functionId),
    );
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
    final catalog = await loadLocalOfficialCatalog(widget.library.root);
    if (!mounted) return;
    setState(() {
      _loadingCatalog = false;
      if (_transfer == null && _catalog.isEmpty) {
        _replaceCatalog(catalog);
        if (catalog.isEmpty)
          _status = (l10n) => l10n.officialStatusMissingCatalog;
      }
    });
    final subject = widget.favoriteSubject;
    if (subject != null && _offer == null) {
      final match = _catalog
          .where(
            (row) =>
                (row.isPreparation ? 'preparation:ocf' : row.functionId) ==
                subject,
          )
          .firstOrNull;
      if (match != null) await _choose(match);
    }
  }

  Future<void> _run({
    required bool download,
    OfficialRecordingFormat? format,
  }) async {
    final job = widget.offlineDownload;
    final offer = _offer;
    if (download && job != null) {
      if (_transfer != null || offer == null || format == null ||
          !_canUse(offer, format) || _checkingOffline ||
          _savedFormats.contains(format)) return;
      final selection = _selection;
      final saved = await job.save(
        widget.library.root, offer, format, widget.createTransfer, ocfStrings(context),
      );
      if (saved && mounted && selection == _selection) {
        setState(() {
          _savedFormats = {..._savedFormats, format};
          _status = null;
        });
      }
      return;
    }
    await officialCacheAccess.use(
      () => _runLeased(download: download, format: format),
    );
  }

  Future<void> _runLeased({
    required bool download,
    OfficialRecordingFormat? format,
  }) async {
    if (_transfer != null) return;
    final root = widget.library.root;
    final offer = _offer;
    if (download &&
        (offer == null ||
            !_canUse(offer, format) ||
            _checkingOffline ||
            _savedFormats.contains(format))) {
      return;
    }
    final transfer = widget.createTransfer();
    setState(() {
      _transfer = transfer;
      _progress = null;
      _status = (l10n) => download
          ? l10n.officialStatusCheckRelease(format!.label)
          : l10n.officialStatusCheckCatalog;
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
                _status = (l10n) =>
                    l10n.officialStatusDownloading(format.label);
              });
            }
          },
        );
        if (mounted)
          setState(() {
            _savedFormats = {..._savedFormats, format};
            _status = null;
          });
      } else {
        final result = await mergeLocalSavedEditions(root,
          await transfer.refreshCatalog(root),
        );
        if (mounted) {
          setState(() {
            _replaceCatalog(result);
            _status = (l10n) => l10n.officialStatusCatalogCheckingGuides;
          });
        }
        try {
          final guides = await transfer.refreshGuideSnapshot(root);
          if (mounted) {
            setState(() {
              _guideSnapshot = guides;
              _status = (l10n) => l10n.officialStatusCatalogUpdated;
            });
          }
        } catch (_) {
          if (mounted) {
            setState(
              () => _status = (l10n) => transfer.cancelled
                  ? l10n.officialStatusGuidesCancelled
                  : l10n.officialStatusGuidesFailed,
            );
          }
        }
      }
    } on FormatException {
      if (mounted)
        setState(() => _status = (l10n) => l10n.officialStatusReleaseInvalid);
    } catch (_) {
      if (mounted)
        setState(
          () => _status = (l10n) => transfer.cancelled
              ? l10n.officialStatusCancelled
              : l10n.officialStatusReleaseFailed,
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
      Platform.isAndroid || Platform.isLinux || Platform.isWindows || Platform.isIOS || Platform.isMacOS;

  Future<OfficialAudioExportResult?> _copyRecordings(
    List<OfficialAudio> assets,
    OfficialRecordingFormat format, {
    required OfficialCopyProgress onProgress,
  }) => exportOfflineOfficialRecordings(
    widget.library.root,
    assets,
    format: format,
    onProgress: onProgress,
  );

  Future<void> _openOfflineEditions() async {
    final guides = _fullGuides;
    final preferred = _preferredFormat;
    if (preferred == null ||
        guides == null ||
        _catalog.isEmpty ||
        _working ||
        _transfer != null ||
        widget.playbackActive?.value == true)
      return;
    try {
      final editions = OfflineEdition.fromCatalog(_catalog);
      final beds = await loadOfficialFocusBeds();
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => OfflineEditionsPage(
            root: widget.library.root,
            packs: editions,
            focusBeds: OfflineEditionFocusBeds(widget.library, beds),
            preferredFormat: preferred,
            supplementFor: (pack, format, includeSmartPlay) =>
                offlineEditionContent(
                  pack,
                  guides,
                  format: format,
                  includeSmartPlay: includeSmartPlay,
                ),
            smartRevisionFor: (pack) => smartOfflineRevision(pack.version),
            hasSmartPlay: (pack) => pack.recordings.any(smartEdition),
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
    } on FormatException {
      if (mounted)
        setState(() => _status = (l10n) => l10n.officialStatusEditionInvalid);
    }
  }

  Future<void> _copyCurrent(
    OfficialAudio offer,
    OfficialRecordingFormat preferred,
  ) async {
    if (_working || _transfer != null) return;
    setState(() => _working = true);
    try {
      final saved = await _findSavedFormats(offer);
      if (!mounted || _offer != offer) return;
      setState(() => _savedFormats = saved);
    } catch (_) {
      if (mounted) {
        setState(() => _status = (l10n) => l10n.officialStatusCheckOffline);
      }
      return;
    } finally {
      if (mounted) setState(() => _working = false);
    }
    final offeredDeferred = widget.offlineDownload?.busy ?? false;
    final format = await showDialog<OfficialRecordingFormat>(
      context: context,
      builder: (_) => _CopyRecordingFormatDialog(
        offer: offer,
        preferred: preferred,
        saved: _savedFormats,
        deferCopy: offeredDeferred,
      ),
    );
    if (!mounted ||
        format == null ||
        _offer != offer ||
        _working ||
        _transfer != null)
      return;
    if (!_savedFormats.contains(format)) {
      final requestedSelection = _selection;
      // A queued save is not a later grant to open an OS dialog, even if
      // the same recording is opened again before the transfer finishes.
      final deferred = offeredDeferred || widget.offlineDownload?.busy == true;
      await _run(download: true, format: format);
      if (deferred || !mounted || requestedSelection != _selection ||
          _offer != offer || !_savedFormats.contains(format) ||
          ModalRoute.of(context)?.isCurrent != true)
        return;
    }
    setState(() {
      _working = true;
      _status = (l10n) => l10n.officialStatusVerifyingCopy(format.label);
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
              ? null
              : (l10n) => officialCopyStatus(l10n, copied),
        );
    } on FormatException {
      if (mounted)
        setState(
          () =>
              _status = (l10n) => l10n.officialStatusCopyInvalid(format.label),
        );
    } catch (_) {
      if (mounted)
        setState(
          () => _status = (l10n) => l10n.officialStatusCopyFailed(format.label),
        );
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  bool _preparingOriginal = false;
  TemporaryPlaybackNotice? _temporaryNotice;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _temporaryNotice?.updateCopy(ocfStrings(context));
  }

  void _leaveDetails() {
    if (_preparingOriginal) _transfer?.cancel();
    unawaited(_choose(null));
  }

  Future<void> _play(OfficialRecordingFormat format) =>
      officialCacheAccess.use(() => _playLeased(format));

  Future<void> _playLeased(OfficialRecordingFormat format) async {
    final offer = _offer;
    if (offer == null ||
        !_canUse(offer, format) ||
        _transfer != null ||
        _working ||
        widget.playbackActive?.value == true)
      return;
    diagnosticsLog.record(DiagnosticEvent.officialPlaybackRequested);
    final transfer = widget.createTransfer();
    final selection = _selection;
    TemporaryPlaybackNotice? notice;
    Future<void> closeDownloadNotice() async {
      final closing = notice;
      notice = null;
      if (identical(_temporaryNotice, closing)) _temporaryNotice = null;
      if (closing != null) await closing.close();
    }

    bool canPlay() => mounted && !transfer.cancelled &&
        selection == _selection && ModalRoute.of(context)?.isCurrent == true;
    setState(() {
      _transfer = transfer;
      _working = true;
      _preparingOriginal = true;
      _progress = null;
      _status = (l10n) => '${_playbackTitle(offer, l10n)}: ${l10n.officialStatusPreparing(format.label)}';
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
          // Preserve the old file, but make the offline action available again.
          if (mounted && _savedFormats.contains(format)) {
            setState(
              () => _savedFormats = {..._savedFormats}..remove(format),
            );
          }
        }
      }
      if (file == null) {
        await OfficialTransfer.pruneAbandonedTemporary(root);
        if (!mounted || !canPlay()) return;
        if (Platform.isAndroid) {
          final activeNotice = TemporaryPlaybackNotice(
            ManagedLibrary.channel,
            ocfStrings(context),
            (copy) => copy.officialStatusDownloadingTemporary(format.label),
            active: () => mounted && !transfer.cancelled &&
                selection == _selection,
          );
          notice = activeNotice;
          _temporaryNotice = activeNotice;
          await activeNotice.start(_playbackTitle(offer, ocfStrings(context)));
        }
        if (!canPlay()) return;
        temporary = await transfer.temporary(
          root,
          offer,
          format: format,
          progress: (done, total) {
            if (total <= 0 || !mounted || selection != _selection) return;
            final step = (done * 100 ~/ total) / 100;
            if (_progress != step) {
              String phase(AppLocalizations l10n) => step == 1
                  ? l10n.officialStatusPreparing(format.label)
                  : l10n.officialStatusDownloadingTemporary(format.label);
              setState(() {
                _progress = step;
                _status = (l10n) => '${_playbackTitle(offer, l10n)}: ${phase(l10n)}';
              });
              notice?.setProgress(
                phase, step == 1 ? null : (step * 100).round(),
              );
            }
          },
        );
        file = temporary;
        await closeDownloadNotice();
      }
      if (!canPlay()) return;
      String? consent;
      if (widget.playVerifiedOfficial != null) {
        try {
          consent = nativePracticeConsent(await WebBackupStore(root).load());
        } catch (_) {
          // Optional history is not a playback prerequisite.
        }
      }
      if (!canPlay()) return;
      if (!await playbackEffects.allow(context)) return;
      if (!canPlay()) return;
      final copy = ocfStrings(context);
      final localizedTitle = _localizedPlaybackTitle(offer, copy);
      final metadataToken = await preparePlayback(
        title: localizedTitle ?? offer.title,
        subtitle: localizedTitle == null
            ? '${offer.voice} · ${format.label} original recording'
            : '${offer.voice} · ${format.label} · ${copy.officialEnglishRecording}',
      );
      if (!canPlay()) return;
      if (widget.playbackActive?.value == true) return;
      final start = widget.playVerifiedOfficial;
      if (start == null) {
        widget.engine.playRecording(file.path, false, 0, 0);
      } else {
        start(offer, file.path, consent);
      }
      final presented = widget.onPresented;
      final originalPresented = widget.onOriginalPresented;
      if (originalPresented != null) {
        originalPresented(offer, 'Original recording', format,
          temporary: temporary, metadataToken: metadataToken,
          localizedTitle: localizedTitle);
      } else if (presented == null) {
        widget.onStarted(
          offer, 'Original recording',
          temporary: temporary, metadataToken: metadataToken,
        );
      } else {
        presented(
          offer, 'Original recording',
          temporary: temporary, metadataToken: metadataToken,
          localizedTitle: localizedTitle,
        );
      }
      handedOff = true;
    } on FormatException catch (_, stack) {
      diagnosticsLog.record(
        DiagnosticEvent.officialPlaybackFailed,
        stack: stack,
      );
      if (mounted && selection == _selection)
        setState(
          () =>
              _status = (l10n) =>
                  l10n.officialStatusPlaybackInvalid(format.label),
        );
    } catch (_, stack) {
      if (!transfer.cancelled)
        diagnosticsLog.record(
          DiagnosticEvent.officialPlaybackFailed,
          stack: stack,
        );
      if (mounted && selection == _selection) {
        setState(
          () => _status = (l10n) => transfer.cancelled
              ? l10n.officialStatusPlaybackCancelled
              : l10n.officialStatusPlaybackFailed(format.label),
        );
      }
    } finally {
      await closeDownloadNotice();
      transfer.close();
      if (!handedOff && temporary != null) {
        await OfficialTransfer.discardTemporary(temporary);
      }
      if (mounted)
        setState(() {
          _working = false;
          _preparingOriginal = false;
          _transfer = null;
          _progress = null;
        });
    }
  }

  @override
  void dispose() {
    widget.offlineDownload?.removeListener(_downloadChanged);
    widget.practiceChanges?.removeListener(_practiceChanged);
    _transfer?.cancel();
    final closing = _temporaryNotice;
    _temporaryNotice = null;
    if (closing != null) unawaited(closing.close());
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
    final l10n = ocfStrings(context);
    final offer = _offer;
    final busy = _transfer != null || _working;
    final colors = Theme.of(context).colorScheme;
    final groups = <String, List<OfficialAudio>>{};
    for (final item in _catalog) {
      groups.putIfAbsent(item.functionId, () => []).add(item);
    }
    final locale = Localizations.localeOf(context).toLanguageTag();
    final preparation = _fullGuides?.regularGuides?.preparation(locale);
    final localizedBrowse = _fullGuides?.regularGuides?.badge(locale) != null;
    final query = _query.trim().toLowerCase();
    final foldedQuery = foldPriorityGuideSearch(query, french: locale == "fr");
    final reviewed = <String, OfficialGuide?>{};
    OfficialGuide? reviewedFor(OfficialAudio row) => row.locale != 'en-US'
        ? null
        : reviewed.putIfAbsent(
            row.functionId,
            () => _reviewedBrowseGuide(row, locale),
          );
    String displayTitle(OfficialAudio row) =>
        (row.isPreparation && row.locale == 'en-US' ? preparation?.title :
          localizedBrowse ? reviewedFor(row)?.title : null) ?? row.title;
    bool matchesQuery(OfficialAudio row) {
      final guide = _guide(row);
      final localized = reviewedFor(row);
      return [
            row.title,
            if (row.isPreparation && preparation != null) ...[preparation.title, preparation.category],
            row.functionId,
            if (guide != null) ...[
              guide.title,
              guide.category,
              guide.description,
              ...guide.cues,
            ],
          ].any((text) => text.toLowerCase().contains(query)) ||
          (localized != null &&
              [localized.title, localized.description,
                if (localizedBrowse) ...[localized.category, ...localized.cues]].any(
                (text) => foldPriorityGuideSearch(text, french: locale == "fr").contains(foldedQuery),
              ));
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
            return displayTitle(a).toLowerCase().compareTo(displayTitle(b).toLowerCase());
          });
    final preferred = _preferredFormat;
    final selectedFormat = preferred == null || offer == null
        ? null
        : offer.encoding(preferred);
    final offerGuide = offer == null ? null : _guide(offer);
    final guideForQuickUse = offer?.locale == 'en-US' &&
            Localizations.localeOf(context).languageCode == 'en'
        ? _fullGuides
        : null;
    final quickSteps =
        guideForQuickUse?.quickSteps(offer!.functionId) ?? const <String>[];
    final recommended = guideForQuickUse?.recommendedPrior(offer!.functionId);
    final offerCues = offer == null
        ? const <String>[]
        : reviewedFor(offer)?.cues ?? offerGuide?.cues ?? const <String>[];
    final offerDescription = offer == null
        ? ''
        : reviewedFor(offer)?.description ?? offerGuide?.description ?? '';
    final reading = offer == null ? null : _fullGuides?.recording(offer);
    final editions = offer == null
        ? const <OfficialAudio>[]
        : groups[offer.functionId] ?? [offer];
    final desktopActions =
        offer != null &&
        switch (Theme.of(context).platform) {
          TargetPlatform.linux ||
          TargetPlatform.macOS ||
          TargetPlatform.windows => true,
          _ => false,
        };
    Widget playAction() => FilledButton.icon(
      onPressed: busy || playbackActive || selectedFormat == null
          ? null
          : () => _play(preferred!),
      icon: const Icon(Icons.play_arrow),
      label: Text(l10n.tabPlay),
    );
    final preferredIsSaved =
        preferred != null && _savedFormats.contains(preferred);
    final requested = offer != null && preferred != null &&
        widget.offlineDownload?.isRequested(widget.library.root, offer, preferred) == true;
    final queued = offer != null && preferred != null &&
        widget.offlineDownload?.isWaiting(widget.library.root, offer, preferred) == true;
    Widget keepAction() => preferredIsSaved
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Semantics(
              liveRegion: true,
              child: Text(l10n.officialStatusSaved(preferred.label)),
            ),
          )
        : OutlinedButton(
            onPressed: busy || selectedFormat == null || requested
                ? null
                : () => _run(download: true, format: preferred),
            child: Text(queued ? l10n.officialSaveQueued : l10n.detailKeepOffline),
          );
    return PopScope(
      canPop: offer == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && offer != null && (!busy || _preparingOriginal)) {
          _leaveDetails();
        }
      },
      child: Scaffold(
        bottomNavigationBar: widget.transportFooter == null
            ? null
            : SafeArea(top: false, child: widget.transportFooter!),
        appBar: AppBar(
          title: Text(offer == null ? l10n.officialAudio : displayTitle(offer)),
          actions: const [AppHelpButton(AppHelpTopic.offline)],
          leading: offer == null
              ? Navigator.canPop(context)
                    ? IconButton(
                        onPressed: () => Navigator.maybePop(context),
                        tooltip: l10n.backToDestination(widget.parentLabel),
                        icon: Icon(
                          Icons.adaptive.arrow_back,
                          semanticLabel: l10n.backToDestination(
                            widget.parentLabel,
                          ),
                        ),
                      )
                    : null
              : IconButton(
                  onPressed: busy && !_preparingOriginal ? null : _leaveDetails,
                  tooltip: l10n.browseBack,
                  icon: Icon(
                    Icons.adaptive.arrow_back,
                    semanticLabel: l10n.browseBack,
                  ),
                ),
        ),
        body: _OfficialTransferBody(
          actions: desktopActions
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [playAction(), if (!_checkingOffline) keepAction()],
                    ),
                  ),
                )
              : null,
          notice: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.offlineDownload case final job?)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: OfficialSaveDownloadStatus(download: job),
                ),
              if (_transfer != null || _status != null)
                _OfficialTransferNotice(
                  status: _status?.call(l10n),
                  progress: _progress,
                  onCancel: _transfer?.cancel,
                ),
            ],
          ),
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
                final reviewed = reviewedFor(first);
                final description = reviewed?.description ?? guide?.description ?? '';
                final sentenceEnd = RegExp(r'[.!?](?:\s|$)').firstMatch(description);
                final intro = sentenceEnd == null
                    ? description
                    : description.substring(0, sentenceEnd.start + 1);
                final cues = reviewed?.cues ?? guide?.cues ?? const <String>[];
                final summary = _summary(first, showLearned: false,
                  locale: localizedBrowse ? locale : null,
                  categoryOverride: localizedBrowse ? reviewed?.category : null);
                final learned = _learnedLabels[first.assetId];
                final favorite = _learning?.hasFlag(first, 'favorite') ?? false;
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  color: colors.surfaceContainerHigh,
                  surfaceTintColor: Colors.transparent,
                  child: ListTile(
                    textColor: colors.onSurface,
                    iconColor: colors.onSurface,
                    leading: Tooltip(
                      message: learned == null ? l10n.browseUnlearned :
                          _localizedLearnedLabel(localizedBrowse ? locale : null, learned),
                      child: CircleAvatar(child: Icon(_learningIcon(learned))),
                    ),
                    title: Text(
                      displayTitle(first),
                      style: TextStyle(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (favorite)
                          Tooltip(
                            message: l10n.detailFavorite,
                            child: Icon(
                              Icons.favorite,
                              size: 16,
                              color: colors.primary,
                              semanticLabel: l10n.detailFavorite,
                            ),
                          ),
                        if (cues.isNotEmpty)
                          Text(
                            cues.join(' · '),
                            style: functionCueStyle(context),
                          ),
                        if (intro.isNotEmpty)
                          Text(
                            intro,
                            style: TextStyle(color: colors.onSurface),
                          ),
                        if (summary.isNotEmpty)
                          Text(
                            summary,
                            style: TextStyle(color: colors.onSurface),
                          ),
                      ],
                    ),
                    trailing: IconButton(
                      tooltip: _filter == OfficialBrowseFilter.all
                          ? l10n.browsePlayLatest(displayTitle(first))
                          : l10n.browsePlayEdition(displayTitle(first), first.edition),
                      icon: Icon(
                        Icons.play_arrow,
                        semanticLabel: _filter == OfficialBrowseFilter.all
                            ? l10n.browsePlayLatest(displayTitle(first))
                            : l10n.browsePlayEdition(
                                displayTitle(first),
                                first.edition,
                              ),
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
                    Text(l10n.browseHelp),
                    if (_formatLoadFailed)
                      TextButton(
                        onPressed: _restoreFormat,
                        child: Text(l10n.browseRetryFormat),
                      ),
                    if (_fullGuides != null)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.menu_book_outlined),
                        onPressed: busy ? null : () => _showFunctionGuide(),
                        label: Text(ocfStrings(context).guideIndexButton),
                      ),
                    if (_loadingCatalog)
                      LinearProgressIndicator(
                        semanticsLabel: l10n.browseCatalogOpening,
                      ),
                    OutlinedButton(
                      onPressed: busy || _loadingCatalog
                          ? null
                          : () => _run(download: false),
                      child: Text(
                        _catalog.isEmpty
                            ? l10n.browseCatalogLoad
                            : l10n.browseCatalogRefresh,
                      ),
                    ),
                    if (_catalog.isNotEmpty && _fullGuides != null)
                      OutlinedButton.icon(
                        onPressed:
                            busy || playbackActive || _preferredFormat == null
                            ? null
                            : _openOfflineEditions,
                        icon: const Icon(Icons.offline_pin_outlined),
                        label: Text(l10n.browseEditionDownload),
                      ),
                    if (_learning?.externalPreparation == true)
                      Text(l10n.browseExternalPreparationLearned),
                    if (_catalog.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            _statusKey(
                              _learningIcon(LearnedLabel.exactRecording),
                              l10n.browseLearned,
                            ),
                            _statusKey(_learningIcon(null), l10n.browseUnlearned),
                            if (_learnedLabels.values.any(
                              (label) => !label.countsAsLearned,
                            ))
                              _statusKey(
                                _learningIcon(LearnedLabel.guide),
                                LearnedLabel.guide.text,
                              ),
                            _statusKey(Icons.favorite, l10n.detailFavorite),
                          ],
                        ),
                      ),
                      if (MediaQuery.navigationModeOf(context) == NavigationMode.directional)
                        TelevisionSearchField(
                          initialValue: _query,
                          decoration: InputDecoration(labelText: l10n.browseSearch),
                          onChanged: (value) => setState(() => _query = value),
                        )
                      else
                        televisionTextFormField(
                          initialValue: _query,
                          decoration: InputDecoration(
                            labelText: l10n.browseSearch,
                          ),
                          onChanged: (value) => setState(() => _query = value),
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: DropdownButtonFormField<OfficialBrowseFilter>(
                          initialValue: _filter,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: l10n.browseFilter,
                          ),
                          items: [
                            for (final filter in OfficialBrowseFilter.values)
                              if (!filter.isPractice ||
                                  filter == _filter ||
                                  (_learning?.showsPracticeFilters ?? false))
                                DropdownMenuItem(
                                  value: filter,
                                  child: Text(switch (filter) {
                                    OfficialBrowseFilter.all => l10n.browseAll,
                                    OfficialBrowseFilter.unlearned =>
                                      l10n.browseUnlearned,
                                    OfficialBrowseFilter.learned =>
                                      l10n.browseLearned,
                                    OfficialBrowseFilter.todo =>
                                      l10n.browseTodo,
                                    OfficialBrowseFilter.favorite =>
                                      l10n.browseFavorites,
                                    OfficialBrowseFilter.noCompletions =>
                                      l10n.browseNoListens,
                                    OfficialBrowseFilter.completedOnce =>
                                      l10n.browseListenedOnce,
                                    OfficialBrowseFilter.repeated =>
                                      l10n.browseListenedAgain,
                                  }),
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
                        label: Text(l10n.browseSurprise),
                      ),
                      if (_filter == OfficialBrowseFilter.learned)
                        Text(l10n.browseLearnedDescription),
                      if (_filter == OfficialBrowseFilter.unlearned)
                        Text(l10n.browseUnlearnedDescription),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          filtered.isEmpty
                              ? l10n.browseNoMatches
                              : l10n.browseCount(filtered.length),
                        ),
                      ),
                    ],
                  ] else ...[
                    if (offerCues.isNotEmpty)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(l10n.detailCues),
                        subtitle: Text(
                          offerCues.join(' · '),
                          style: functionCueStyle(context),
                        ),
                      ),
                    if (offerDescription.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(offerDescription),
                      ),
                    if (_summary(offer, locale: localizedBrowse ? locale : null,
                        categoryOverride: localizedBrowse ? reviewedFor(offer)?.category : null).isNotEmpty)
                      Text(_summary(offer, locale: localizedBrowse ? locale : null,
                        categoryOverride: localizedBrowse ? reviewedFor(offer)?.category : null)),
                    if (localizedBrowse && offer.locale == 'en-US')
                      Text(l10n.officialEnglishRecording),
                    if (!desktopActions) ...[
                      playAction(),
                      if (!_checkingOffline) keepAction(),
                    ],
                    if (_formatLoadFailed)
                      TextButton(
                        onPressed: _restoreFormat,
                        child: Text(l10n.browseRetryFormat),
                      )
                    else if (preferred == null)
                      Text(l10n.detailReadingFormat)
                    else if (selectedFormat == null)
                      Text(l10n.detailFormatUnavailable(preferred.label)),
                    if (offer.locale == 'en-US' &&
                        (_fullGuides?.contains(offer.functionId) ?? false))
                      OutlinedButton.icon(
                        icon: const Icon(Icons.menu_book_outlined),
                        onPressed: busy
                            ? null
                            : () => _showFunctionGuide(id: offer.functionId),
                        label: Text(l10n.guideHowTo),
                      ),
                    if (offer.isPreparation && offer.locale == 'en-US' && preparation != null)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.article_outlined),
                        label: Text(locale == 'zh-Hans' ? "阅读简体中文引导脚本" : locale == 'es' ? 'Leer el guion en español' : locale == 'fr' ? 'Lire le texte guidé en français' : 'Ler o roteiro em português'),
                        onPressed: () => Navigator.push<void>(context, MaterialPageRoute(
                          builder: (context) => Scaffold(
                            appBar: AppBar(title: Text(preparation.title)),
                            body: TelevisionReaderScroll(
                              label: preparation.title, compactFocusCue: true,
                              child: ListView(
                              primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional ? true : null,
                              padding: const EdgeInsets.all(24),
                              children: [
                                Text(locale == 'zh-Hans' ? "暂定翻译的引导脚本。它不是英语官方录音的同步文字稿。" : locale == 'es'
                                  ? 'Guion provisional. No es la transcripción sincronizada de la grabación oficial en inglés.'
                                  : locale == 'fr' ? 'Texte guidé provisoire. Il ne s’agit pas de la transcription synchronisée de l’enregistrement officiel en anglais.' : 'Roteiro provisório. Não é a transcrição sincronizada da gravação oficial em inglês.'),
                                TranslationReportEntry(
                                  scope: TranslationReviewScope.forView(
                                    locale: locale,
                                    resolvedLocale: locale,
                                    provisional: true,
                                    contextId: 'preparation-learning',
                                    surface: TranslationSurface.preparationScript,
                                  ),
                                  showLabel: false,
                                ),
                                const SizedBox(height: 16),
                                televisionReadingText(context, SelectableText(preparation.transcript)),
                              ],
                            ),
                            ),
                          ),
                        )),
                      ),
                    if (!offer.isPreparation && offer.locale == 'en-US' &&
                        _fullGuides?.regularGuide(offer.functionId, locale,
                          sourceSnapshotSha: _guideSnapshot?.sha256Hex ?? '') != null &&
                        widget.localizedTranscriptLoader != null)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.article_outlined),
                        label: Text(locale == 'zh-Hans' ? "阅读完整简体中文引导脚本" : locale == 'es' ? 'Leer el guion completo en español' : locale == 'fr' ? 'Lire le texte guidé complet en français' : 'Ler o roteiro completo em português'),
                        onPressed: () => Navigator.push<void>(context, MaterialPageRoute(
                          builder: (_) => RegularFunctionTranscriptPage(
                            id: offer.functionId,
                            title: displayTitle(offer),
                            locale: locale,
                            loader: widget.localizedTranscriptLoader!,
                          ),
                        )),
                      ),
                    if (reading?.transcript case final transcript?)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.article_outlined),
                        label: Text(localizedBrowse && offer.locale == 'en-US'
                            ? '${l10n.detailReadTranscript(offer.edition)} · ${locale == 'zh-Hans' ? '英语' : locale == 'es' ? 'Inglés' : locale == 'fr' ? 'Anglais' : 'Inglês'}'
                            : l10n.detailReadTranscript(offer.edition)),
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
                      ),
                    if (editions.length > 1)
                      DropdownButtonFormField<OfficialAudio>(
                        key: ValueKey(offer.assetId),
                        initialValue: editions.firstWhere(
                          (row) => row.assetId == offer.assetId,
                          orElse: () => editions.first,
                        ),
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: l10n.detailEditionLabel,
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
                      ),
                    if (quickSteps.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(l10n.detailQuickUse, style: Theme.of(context).textTheme.titleMedium),
                      for (final (index, step) in quickSteps.indexed)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text('${index + 1}. $step'),
                        ),
                    ],
                    if (recommended case final prior?)
                      OutlinedButton(
                        onPressed: busy ? null : () => _showFunctionGuide(id: prior.id),
                        child: Text(l10n.detailRecommendedFirst(prior.title)),
                      ),
                    ExpansionTile(
                      key: PageStorageKey('release-notes-${offer.assetId}'),
                      tilePadding: EdgeInsets.zero,
                      title: Text(l10n.detailMoreRecordingDetails),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (selectedFormat != null)
                          Text(
                            l10n.detailOriginal(
                              selectedFormat.format.label,
                              selectedFormat.bytes / 1000000,
                            ),
                          ),
                        if (editions.length <= 1)
                            Text(
                              l10n.detailEditionIdentity(
                                offer.edition,
                                offer.locale,
                                offer.voice,
                              ),
                            ),
                        if (reading?.transcript == null)
                          Text(l10n.detailNoTranscript),
                        if (offerGuide case final guide?)
                          for (final example in guide.examples.take(3))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(example),
                            ),
                        Text(l10n.detailSource(offer.sourceCommit.substring(0, 12))),
                        const SizedBox(height: 12),
                        Text(l10n.detailReleaseNotes),
                        Text(l10n.detailReleaseScope(offer.tag)),
                        if (reading == null || reading.notes.isEmpty)
                          Text(l10n.detailNoReleaseNotes)
                        else
                          for (final note in reading.notes)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text('• $note'),
                            ),
                      ],
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (kind, label) in [
                          ('todo', l10n.browseTodo),
                          ('favorite', l10n.detailFavorite),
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
                    if (_learning?.hasPersonalMark(offer.functionId) ??
                        false) ...[
                      Text(LearnedLabel.personalFunction.text),
                      TextButton(
                        onPressed: busy || playbackActive
                            ? null
                            : () => _clearPersonalLearned(offer),
                        child: Text(l10n.detailClearPersonalLearned),
                      ),
                    ],
                    if (_learning?.hasImportedMark(offer) ?? false)
                      Text(l10n.detailImportedLearned)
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
                              ? l10n.detailUnmarkLearned
                              : l10n.detailMarkLearned,
                        ),
                      ),
                    if (playbackActive) Text(l10n.detailPlaybackActive),
                    if (_templateIndex?.originFor(offer) != null)
                      OutlinedButton.icon(
                        onPressed: busy || playbackActive
                            ? null
                            : () {
                                try {
                                  widget.onCustomize?.call(
                                    _templateIndex!.select(offer),
                                  );
                                } on FormatException {
                                  setState(
                                    () =>
                                        _status = (l10n) =>
                                            l10n.officialStatusTemplateInvalid,
                                  );
                                }
                              },
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(l10n.detailEditableCopy),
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
                                    displayTitle: (copy) =>
                                        _localizedPlaybackTitle(offer, copy),
                                    onPresented: widget.onPresented,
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
                        child: Text(l10n.detailSmartSettings),
                      ),
                    if (_canCopyOffline && preferred != null)
                      OutlinedButton.icon(
                        onPressed: busy || _checkingOffline
                            ? null
                            : () => _copyCurrent(offer, preferred),
                        icon: const Icon(Icons.folder_open_outlined),
                        label: Text(l10n.detailCopyToFolder),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _OfficialTransferBody extends StatelessWidget {
  const _OfficialTransferBody({
    required this.actions,
    required this.notice,
    required this.child,
  });
  final Widget? actions;
  final Widget? notice;
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Column(
      children: [
        if (actions != null) actions!,
        if (notice != null) notice!,
        Expanded(child: child),
      ],
    ),
  );
}

class _OfficialTransferNotice extends StatelessWidget {
  const _OfficialTransferNotice({
    required this.status,
    required this.progress,
    required this.onCancel,
  });

  final String? status;
  final double? progress;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (onCancel != null)
              Row(
                children: [
                  Expanded(
                    child: LinearProgressIndicator(
                      value: progress,
                      semanticsLabel: l10n.detailProgress,
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(onPressed: onCancel, child: Text(l10n.cancel)),
                ],
              ),
            Semantics(
              liveRegion: true,
              child: Text(status ?? l10n.detailProgress),
            ),
          ],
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
    required this.deferCopy,
  });
  final OfficialAudio offer;
  final OfficialRecordingFormat preferred;
  final Set<OfficialRecordingFormat> saved;
  final bool deferCopy;

  @override
  State<_CopyRecordingFormatDialog> createState() =>
      _CopyRecordingFormatDialogState();
}

class _CopyRecordingFormatDialogState
    extends State<_CopyRecordingFormatDialog> {
  late OfficialRecordingFormat _selected = widget.preferred;

  @override
  Widget build(BuildContext context) {
    final l10n = ocfStrings(context);
    return AlertDialog(
      title: Text(l10n.detailCopyTitle),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.detailCopyIntro),
          DropdownButtonFormField<OfficialRecordingFormat>(
            isExpanded: true,
            initialValue: _selected,
            decoration: InputDecoration(labelText: l10n.detailCopyFormat),
            items: [
              for (final format in OfficialRecordingFormat.values)
                DropdownMenuItem(value: format, child: Text(format.label)),
            ],
            onChanged: (format) {
              if (format != null) setState(() => _selected = format);
            },
          ),
          if (widget.offer.encoding(_selected) == null)
            Text(l10n.detailCopyNotPublished(_selected.label))
          else if (!widget.saved.contains(_selected))
            Text(widget.deferCopy ? l10n.officialSaveQueuedCopy : l10n.detailCopyDownloadFirst(_selected.label))
          else
            Text(l10n.detailCopyWithoutConversion(_selected.label)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: widget.offer.encoding(_selected) != null
              ? () => Navigator.pop(context, _selected)
              : null,
          child: Text(
            widget.saved.contains(_selected)
                ? l10n.detailCopyChooseFolder
                : widget.deferCopy ? l10n.detailKeepOffline : l10n.detailCopyDownloadAndCopy,
          ),
        ),
      ],
    );
  }
}

IconData _learningIcon(LearnedLabel? label) => switch (label) {
  LearnedLabel.exactRecording || LearnedLabel.personalFunction =>
    Icons.check_circle,
  LearnedLabel.anotherEdition || LearnedLabel.guide => Icons.history,
  null => Icons.radio_button_unchecked,
};

Widget _statusKey(IconData icon, String label) => Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(icon, size: 16),
    const SizedBox(width: 4),
    Flexible(child: Text(label)),
  ],
);
