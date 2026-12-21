// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'media.dart';
import 'l10n/app_localizations.dart';
import 'l10n/strings.dart';
import 'mix.dart';
import 'recording_removal.dart';
import 'session_page.dart';
import 'timeline.dart';
import 'template_origin.dart';
import 'navigation_path.dart';
import 'official_focus_beds.dart';
import 'listening_help.dart';

String _time(int frames) {
  final seconds = frames ~/ timelineRate;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

String _seconds(int frames) => (frames / timelineRate)
    .toStringAsFixed(6)
    .replaceFirst(RegExp(r'\.?0+$'), '');

int _parseTime(String text) {
  final raw = text.trim();
  final parts = raw.split(':');
  double? seconds;
  if (parts.length == 1) {
    seconds = double.tryParse(raw);
  } else if (parts.length == 2) {
    final minutes = int.tryParse(parts.first);
    final tail = double.tryParse(parts.last);
    if (minutes != null &&
        minutes >= 0 &&
        tail != null &&
        tail >= 0 &&
        tail < 60) {
      seconds = minutes * 60.0 + tail;
    }
  }
  if (seconds == null) {
    throw const FormatException(
      'Use seconds or minutes:seconds, for example 5:00.',
    );
  }
  return timelineFramesForSeconds(seconds);
}

class TimelinePage extends StatefulWidget {
  const TimelinePage({
    this.focusDownloads,
    super.key,
    required this.library,
    required this.media,
    this.imported,
    this.starter,
    this.saveNamedSession,
    this.starterArtwork,
    this.editingNamedSession = false,
    this.openSavedSessions,
    this.audioReference,
    this.loadFocusBeds = loadOfficialFocusBeds,
    this.saveFocusBed,
  });

  final ManagedLibrary library;
  final List<LocalAudio> media;
  final SessionSelection? imported;
  final Future<List<OfficialFocusBed>> Function() loadFocusBeds;
  final SaveOfficialFocusBed? saveFocusBed;
  final SessionTimeline? starter;
  final Uint8List? starterArtwork;
  final bool editingNamedSession;
  final Future<void> Function(TimelinePlayback selection)? saveNamedSession;
  final Future<void> Function()? openSavedSessions;
  final TimelineAudioReference? audioReference;

  final QuickPresetDownloads? focusDownloads;

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

typedef TimelinePlayback = ({SessionTimeline timeline, Uint8List? artwork});
typedef _TimelineStatus = String Function(AppLocalizations);

const _defaultWorkingTitle = 'My timeline';

class _TimelinePageState extends State<TimelinePage> {
  late final _store = TimelineStore(widget.library.root);
  final _title = TextEditingController(text: _defaultWorkingTitle);
  // Only the unedited working placeholder is display copy. Explicit titles
  // and the default portable title are retained exactly as stored.
  String? _titleAlias;
  String get _savedTitle =>
      _title.text == _titleAlias ? _defaultWorkingTitle : _title.text;

  void _showTitle(String value, {bool defaultWorkingTitle = false}) {
    _titleAlias = defaultWorkingTitle
        ? ocfStrings(context).timelineDefaultName
        : null;
    _title.text = _titleAlias ?? value;
  }

  final _limit = TextEditingController();
  final _returned = TextEditingController();
  final _closer = TextEditingController();
  final _lastWord = TextEditingController();
  final _c1Tail = TextEditingController(text: '30');
  bool _legacyC1 = false;
  bool get _separateLibrary =>
      widget.starter != null || widget.imported != null;
  TimelineEnding _ending = TimelineEnding.unchanged;
  final _blocks = <SessionSegment>[];
  final _presets = <SessionSegment>[];
  WorkingTimeline? _reviewedDraft;
  bool _ready = false;
  bool _busy = false;
  bool _importPreview = false;
  _TimelineStatus? _status;
  Uint8List? _artwork;
  TemplateOrigin? _templateOrigin;
  String? _personalFunctionId;
  late final _media = {for (final item in widget.media) item.key: item};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_titleAlias != null && _title.text == _titleAlias) {
      final next = ocfStrings(context).timelineDefaultName;
      if (next != _titleAlias) _showTitle(next, defaultWorkingTitle: true);
    }
  }

  Future<void> _load() async {
    try {
      final data = await _store.read();
      if (!mounted) return;
      _reviewedDraft = data;
      final incoming = widget.imported;
      final timeline =
          widget.starter ?? incoming?.recipe.timeline ?? data.timeline;
      setState(() {
        _showTitle(
          timeline.title,
          defaultWorkingTitle:
              !_separateLibrary &&
              timeline.title == _defaultWorkingTitle &&
              timeline.blocks.isEmpty &&
              timeline.limitFrames == 0 &&
              timeline.ending == TimelineEnding.unchanged &&
              timeline.templateOrigin == null &&
              timeline.personalFunctionId == null &&
              data.artwork == null,
        );
        final limit = timeline.limitFrames;
        _limit.text = limit == 0 ? '' : _seconds(limit);
        _ending = timeline.ending;
        _templateOrigin = timeline.templateOrigin;
        _personalFunctionId = timeline.personalFunctionId;
        _legacyC1 = timeline.wakingMarkers != null;
        if (timeline.wakingTailFrames case final tail?)
          _c1Tail.text = _seconds(tail);
        if (timeline.wakingMarkers case final markers?) {
          _returned.text = _seconds(markers.returned);
          _closer.text = _seconds(markers.closer);
          _lastWord.text = _seconds(markers.lastWord);
        }
        _blocks.addAll(timeline.blocks);
        _presets.addAll(data.presets);
        _artwork = widget.starter != null
            ? widget.starterArtwork
            : incoming == null
            ? data.artwork
            : incoming.artwork;
        _importPreview = incoming != null || widget.starter != null;
        _ready = true;
      });
      if (widget.audioReference case final reference?) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final inDraft = reference.timelineTitle != null;
          final items = inDraft ? _blocks : _presets;
          if ((inDraft && reference.timelineTitle != _savedTitle) ||
              reference.index < 0 ||
              reference.index >= items.length ||
              jsonEncode(items[reference.index].toJson()) != reference.recipe) {
            setState(() => _status = (copy) => copy.timelineChangedBlock);
            return;
          }
          if (inDraft) {
            _edit(inTimeline: reference.index);
          } else {
            _edit(inLibrary: reference.index);
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _status = (copy) => copy.timelineOpenFailed;
        });
      }
    }
  }

  SessionTimeline _document() => SessionTimeline(
    templateOrigin: _templateOrigin,
    personalFunctionId: _personalFunctionId,
    title: _savedTitle,
    blocks: _blocks,
    limitFrames: _limit.text.trim().isEmpty ? 0 : _parseTime(_limit.text),
    ending: _ending,
    wakingTailFrames: _ending == TimelineEnding.wakingC1 && !_legacyC1
        ? _parseTime(_c1Tail.text)
        : null,
    wakingMarkers: _ending != TimelineEnding.wakingC1 || !_legacyC1
        ? null
        : (
            returned: _parseTime(_returned.text),
            closer: _parseTime(_closer.text),
            lastWord: _parseTime(_lastWord.text),
          ),
  );

  Future<void> _saveNamed() async {
    final save = widget.saveNamedSession;
    if (save == null || !_ready || _busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final saved = _document();
      if (saved.blocks.isEmpty)
        throw const FormatException('Add a block before saving a session.');
      saved.resolveDurations(_media);
      await save((timeline: saved, artwork: _artwork));
      if (mounted) {
        final open = widget.openSavedSessions;
        final l10n = ocfStrings(context);
        setState(
          () => _status = (copy) => widget.editingNamedSession
              ? copy.timelineUpdated
              : open == null
              ? copy.timelineNamedSaved
              : copy.savedSessionsConfirmation,
        );
        if (open != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.savedSessionsConfirmation),
              action: SnackBarAction(
                label: l10n.savedSessionsTitle,
                onPressed: () async {
                  if (mounted) await open();
                },
              ),
            ),
          );
        }
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = _errorCopy(e.message));
    } catch (_) {
      if (mounted)
        setState(() => _status = (copy) => copy.timelineSaveNamedFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save({bool play = false}) async {
    if (!_ready || _busy || (widget.editingNamedSession && !play)) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final draft = _document();
      if (play && draft.blocks.isEmpty) {
        throw const FormatException('Add a building block before playing.');
      }
      if (play || _media.keys.toSet().containsAll(draft.sources)) {
        draft.resolveDurations(_media);
      }
      if (!widget.editingNamedSession && (!play || !_importPreview)) {
        await _store.write(draft, _presets, artwork: _artwork);
        _reviewedDraft = await _store.read();
      }
      if (!mounted) return;
      if (play) {
        Navigator.of(context).pop((timeline: draft, artwork: _artwork));
      } else {
        setState(() {
          _importPreview = false;
          _status = (copy) => draft.blocks.isEmpty
              ? copy.timelineBlocksSaved
              : copy.timelineDraftSaved;
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = _errorCopy(error.message));
    } catch (_) {
      if (mounted) setState(() => _status = (copy) => copy.timelineSaveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _portability() async {
    try {
      final document = _document();
      if (document.blocks.isEmpty) {
        throw const FormatException('Add a building block before exporting.');
      }
      final selected = await Navigator.of(context).push<SessionSelection>(
        MaterialPageRoute(
          builder: (_) => SessionPage(
            library: widget.library,
            media: widget.media,
            mix: MixDraft()..noise = null,
            initialTitle: document.title,
            initialArtwork: _artwork,
            extensions: const {},
            timeline: document,
          ),
        ),
      );
      if (selected == null || !mounted) return;
      setState(() {
        _showTitle(selected.recipe.title);
        _artwork = selected.artwork;
        _status = (copy) => widget.editingNamedSession
            ? copy.timelineCoverNamed
            : copy.timelineCoverWorking;
      });
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = _errorCopy(e.message));
    }
  }

  Future<void> _edit({int? inTimeline, int? inLibrary}) async {
    final initial = inTimeline != null
        ? _blocks[inTimeline]
        : inLibrary != null
        ? _presets[inLibrary]
        : null;
    final result = await Navigator.of(context).push<_BlockEditResult>(
      MaterialPageRoute(
        builder: (_) => _SegmentEditor(
          focusDownloads: widget.focusDownloads,
          library: widget.library,
          loadFocusBeds: widget.loadFocusBeds,
          saveFocusBed: widget.saveFocusBed,
          media: _media,
          initial: initial,
          canAddToOrder: initial == null && _blocks.length < timelineMaxBlocks,
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _status = null;
      if (inTimeline != null) {
        _blocks[inTimeline] = result.block;
      } else if (inLibrary != null) {
        _presets[inLibrary] = result.block;
      } else {
        _presets.add(result.block);
        if (result.addToOrder) {
          _blocks.add(result.block);
        } else if (_blocks.isEmpty) {
          _status = (copy) => copy.timelineBlockKept;
        }
      }
    });
  }

  Future<void> _browseSavedBlocks() async {
    if (_blocks.length >= timelineMaxBlocks || _presets.isEmpty) return;
    final copy = ocfStrings(context);
    final selected = await showDialog<SessionSegment>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(copy.timelineBrowseSaved),
        children: [
          for (final block in _presets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, block),
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(block.title),
                subtitle: Text(copy.timelineVoiceCount(block.voices.length)),
                trailing: const Icon(Icons.add),
              ),
            ),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _blocks.add(selected);
      _status = (copy) => copy.timelineBlockAdded(selected.title);
    });
  }

  _TimelineStatus _errorCopy(String message) {
    final titles = _blocks.map((block) => block.title).toList(growable: false);
    return (copy) => _timelineError(copy, message, titles);
  }

  bool _hasSeparateBed(SessionSegment block) {
    final role = _media[block.bedKey]?.role;
    return role == MediaRole.signalBed || role == MediaRole.ambience;
  }

  Future<void> _bulkLevels() async {
    final bedBlocks = _blocks.where(_hasSeparateBed).toList();
    final voices = _blocks.expand((b) => b.voices).toList();
    if (bedBlocks.isEmpty && voices.isEmpty) return;

    var changeBed = false;
    var changeVoice = false;
    var bed = bedBlocks.isEmpty ? .65 : bedBlocks.first.bedGain;
    var voice = voices.isEmpty ? 1.0 : voices.first.gain;
    final copy = ocfStrings(context);
    final levels = await showDialog<({double? bed, double? voice})>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(copy.timelineSetLevels),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(copy.timelineSetLevelsHelp),
              if (bedBlocks.isNotEmpty) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(copy.timelineSetBedLevel),
                  value: changeBed,
                  onChanged: (value) =>
                      setDialogState(() => changeBed = value == true),
                ),
                if (changeBed) ...[
                  Text(copy.timelineBedLevel((bed * 100).round())),
                  Slider(
                    value: bed,
                    divisions: 100,
                    label: copy.timelinePercent((bed * 100).round()),
                    semanticFormatterCallback: (value) =>
                        copy.timelineBedLevel((value * 100).round()),
                    onChanged: (value) => setDialogState(() => bed = value),
                  ),
                ],
              ],
              if (voices.isNotEmpty) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(copy.timelineSetVoiceLevel),
                  value: changeVoice,
                  onChanged: (value) =>
                      setDialogState(() => changeVoice = value == true),
                ),
                if (changeVoice) ...[
                  Text(copy.timelineVoiceLevel((voice * 100).round())),
                  Slider(
                    value: voice,
                    divisions: 100,
                    label: copy.timelinePercent((voice * 100).round()),
                    semanticFormatterCallback: (value) =>
                        copy.timelineVoiceLevel((value * 100).round()),
                    onChanged: (value) => setDialogState(() => voice = value),
                  ),
                ],
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(copy.cancel),
            ),
            FilledButton(
              onPressed: !changeBed && !changeVoice
                  ? null
                  : () => Navigator.pop(context, (
                      bed: changeBed ? bed : null,
                      voice: changeVoice ? voice : null,
                    )),
              child: Text(copy.timelineApplyLevels),
            ),
          ],
        ),
      ),
    );
    if (!mounted || levels == null) return;
    setState(() {
      for (var i = 0; i < _blocks.length; i++) {
        _blocks[i] = _blocks[i].withLevels(
          bed: _hasSeparateBed(_blocks[i]) ? levels.bed : null,
          voice: levels.voice,
        );
      }
      _status = (copy) => widget.editingNamedSession
          ? copy.timelineLevelsNamed
          : copy.timelineLevelsWorking;
    });
  }

  Future<void> _resetWorking() async {
    final reviewed = _reviewedDraft;
    if (!_ready || _busy || widget.editingNamedSession || reviewed == null)
      return;
    final copy = ocfStrings(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(copy.workingTimelineReset),
        content: Text(copy.workingTimelineResetHelp),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(copy.workingTimelineResetApply),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _busy) return;
    setState(() => _busy = true);
    try {
      final hasPresetEdits =
          jsonEncode(_presets.map((p) => p.toJson()).toList()) !=
          jsonEncode(reviewed.presets.map((p) => p.toJson()).toList());
      final fresh = await _store.resetWorking(reviewed);
      if (!mounted) return;
      setState(() {
        _reviewedDraft = fresh;
        _showTitle(fresh.timeline.title, defaultWorkingTitle: true);
        _limit.clear();
        _returned.clear();
        _closer.clear();
        _lastWord.clear();
        _c1Tail.text = '30';
        _legacyC1 = false;
        _blocks.clear();
        if (!hasPresetEdits) {
          _presets
            ..clear()
            ..addAll(fresh.presets);
        }
        _artwork = null;
        _templateOrigin = null;
        _personalFunctionId = null;
        _ending = TimelineEnding.unchanged;
        _importPreview = false;
        _status = (copy) => copy.workingTimelineResetDone;
      });
    } on WorkingTimelineChanged {
      if (mounted)
        setState(() => _status = (copy) => copy.workingTimelineChanged);
    } on Exception {
      if (mounted)
        setState(() => _status = (copy) => copy.workingTimelineResetFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _move(int from, int to) {
    if (to < 0 || to >= _blocks.length) return;
    setState(() {
      final item = _blocks.removeAt(from);
      _blocks.insert(to, item);
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _limit.dispose();
    _returned.dispose();
    _closer.dispose();
    _lastWord.dispose();
    _c1Tail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final enabled = _ready && !_busy;
    var running = 0;
    var known = true;
    final timing = <String>[];
    for (final entry in _blocks) {
      try {
        final d = entry.resolveFrames(_media);
        timing.add(
          known
              ? copy.timelineBlockTiming(_time(running), _time(d))
              : copy.timelineBlockDuration(_time(d)),
        );
        running += d;
      } on FormatException catch (e) {
        known = false;
        timing.add(_timelineError(copy, e.message, [entry.title]));
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(copy.timelineTitle),
        actions: [
          if (!widget.editingNamedSession)
            PopupMenuButton<String>(
              enabled: enabled,
              onSelected: (_) => _resetWorking(),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'reset-working-timeline',
                  child: Text(ocfStrings(context).workingTimelineReset),
                ),
              ],
            ),
          const AppHelpButton(AppHelpTopic.create),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_status != null)
                Semantics(liveRegion: true, child: Text(_status!(copy)))
              else if (enabled && _blocks.isEmpty && _presets.isNotEmpty)
                Text(copy.timelineAddSavedHint),
              Wrap(
                spacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  if (!widget.editingNamedSession)
                    OutlinedButton(
                      onPressed: enabled ? _save : null,
                      child: Text(
                        _importPreview
                            ? copy.timelineKeepCurrent
                            : copy.timelineSave,
                      ),
                    ),
                  if (widget.saveNamedSession != null)
                    OutlinedButton(
                      onPressed: enabled && _blocks.isNotEmpty
                          ? _saveNamed
                          : null,
                      child: Text(
                        widget.editingNamedSession
                            ? copy.savedMixSave
                            : copy.timelineSaveNamed,
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: enabled && _blocks.isNotEmpty
                        ? () => _save(play: true)
                        : null,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(copy.timelinePlay),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          NavigationPath(
            [copy.tabCreate, copy.timelineTitle],
            semanticLabel: copy.timelineLocation(
              copy.tabCreate,
              copy.timelineTitle,
            ),
          ),
          if (_templateOrigin case final source?)
            Text(copy.timelineTemplate(source.label)),
          Text(copy.timelineIntro),
          if (_importPreview)
            Text(
              widget.starter == null
                  ? copy.timelineImported
                  : copy.timelineCustomCopy,
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            enabled: enabled,
            maxLength: 120,
            onChanged: (_) => _titleAlias = null,
            decoration: InputDecoration(labelText: copy.timelineName),
          ),
          TextField(
            controller: _limit,
            enabled: enabled,
            keyboardType: TextInputType.text,
            decoration: InputDecoration(
              labelText: copy.timelineLimit,
              hintText: copy.timelineLimitExample,
              helperText: copy.timelineLimitHelp,
            ),
          ),
          const SizedBox(height: 12),
          DropdownMenu<TimelineEnding>(
            key: ValueKey(_ending),
            initialSelection: _ending,
            enabled: enabled,
            label: Text(copy.timelineEnding),
            onSelected: (ending) {
              if (ending != null) setState(() => _ending = ending);
            },
            dropdownMenuEntries: [
              DropdownMenuEntry(
                value: TimelineEnding.unchanged,
                label: copy.timelineNoSignal,
              ),
              DropdownMenuEntry(
                value: TimelineEnding.leaveAsleep,
                label: copy.timelineLeaveAsleep,
              ),
              DropdownMenuEntry(
                value: TimelineEnding.wakingC1,
                label: copy.timelineWakingSignal,
              ),
            ],
          ),
          if (_ending == TimelineEnding.wakingC1 && !_legacyC1) ...[
            TextField(
              controller: _c1Tail,
              enabled: enabled,
              keyboardType: TextInputType.text,
              decoration: InputDecoration(
                labelText: copy.timelineWakingTail,
                hintText: copy.timelineTimeFormat,
              ),
            ),
            Text(copy.timelineWakingHelp),
          ],
          if (_ending == TimelineEnding.wakingC1 && _legacyC1) ...[
            Text(copy.timelineLegacyHelp),
            TextButton(
              onPressed: enabled
                  ? () => setState(() => _legacyC1 = false)
                  : null,
              child: Text(copy.timelineUseLastDuration),
            ),
            for (final marker in [
              (_returned, copy.timelineWakingReturnComplete),
              (_closer, copy.timelineCloserStarts),
              (_lastWord, copy.timelineCloserEnds),
            ])
              TextField(
                controller: marker.$1,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: marker.$2,
                  hintText: copy.timelineMarkerExample,
                ),
              ),
          ],
          OutlinedButton.icon(
            onPressed: enabled && _blocks.isNotEmpty ? _portability : null,
            icon: const Icon(Icons.folder_open),
            label: Text(copy.timelinePortability),
          ),
          const SizedBox(height: 20),
          Text(
            copy.timelineOrder,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (_blocks.any((b) => _hasSeparateBed(b) || b.voices.isNotEmpty))
            OutlinedButton.icon(
              onPressed: enabled ? _bulkLevels : null,
              icon: const Icon(Icons.tune),
              label: Text(copy.timelineSetLevels),
            ),
          if (_blocks.isEmpty) Text(copy.timelineNoBlocks),
          if (_blocks.isNotEmpty && known)
            Text(copy.timelineTotal(_time(running))),
          for (final (i, block) in _blocks.indexed)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy.timelineNumberedBlock(i + 1, block.title),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(timing[i]),
                    if (block.focusLevel case final level?)
                      Text(
                        block.sweepToNext
                            ? copy.timelineFocusSweep(level)
                            : copy.segFocus(level),
                      ),
                    Wrap(
                      children: [
                        IconButton(
                          onPressed: enabled && i > 0
                              ? () => _move(i, i - 1)
                              : null,
                          tooltip: copy.timelineMoveUp(i + 1),
                          icon: Icon(
                            Icons.arrow_upward,
                            semanticLabel: copy.timelineMoveUp(i + 1),
                          ),
                        ),
                        IconButton(
                          onPressed: enabled && i + 1 < _blocks.length
                              ? () => _move(i, i + 1)
                              : null,
                          tooltip: copy.timelineMoveDown(i + 1),
                          icon: Icon(
                            Icons.arrow_downward,
                            semanticLabel: copy.timelineMoveDown(i + 1),
                          ),
                        ),
                        IconButton(
                          onPressed: enabled
                              ? () => _edit(inTimeline: i)
                              : null,
                          tooltip: copy.timelineEditBlock(i + 1),
                          icon: Icon(
                            Icons.edit_outlined,
                            semanticLabel: copy.timelineEditBlock(i + 1),
                          ),
                        ),
                        IconButton(
                          onPressed: enabled
                              ? () => setState(() => _blocks.removeAt(i))
                              : null,
                          tooltip: copy.timelineRemoveBlock(i + 1),
                          icon: Icon(
                            Icons.remove_circle_outline,
                            semanticLabel: copy.timelineRemoveBlock(i + 1),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 18),
          Text(
            copy.timelineReusable,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            _separateLibrary ? copy.timelineSavedStay : copy.timelineEditsLocal,
          ),
          if (_separateLibrary)
            OutlinedButton.icon(
              onPressed:
                  enabled &&
                      _presets.isNotEmpty &&
                      _blocks.length < timelineMaxBlocks
                  ? _browseSavedBlocks
                  : null,
              icon: const Icon(Icons.inventory_2_outlined),
              label: Text(copy.timelineBrowseSaved),
            ),
          OutlinedButton.icon(
            onPressed: enabled && _presets.length < timelineMaxBlocks
                ? () => _edit()
                : null,
            icon: const Icon(Icons.add),
            label: Text(copy.timelineNewBlock),
          ),
          if (_media.isEmpty) Text(copy.timelineNoMedia),
          if (!_separateLibrary)
            for (final (i, block) in _presets.indexed)
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      title: Text(block.title),
                      subtitle: Text(
                        copy.timelineVoiceCount(block.voices.length),
                      ),
                      trailing: IconButton(
                        onPressed: enabled ? () => _edit(inLibrary: i) : null,
                        tooltip: copy.timelineEditSaved(block.title),
                        icon: Icon(
                          Icons.edit_outlined,
                          semanticLabel: copy.timelineEditSaved(block.title),
                        ),
                      ),
                    ),
                    Wrap(
                      children: [
                        TextButton(
                          onPressed:
                              enabled && _blocks.length < timelineMaxBlocks
                              ? () => setState(() {
                                  _blocks.add(block);
                                  final number = _blocks.length;
                                  _status = (copy) => copy.timelineAddedNumber(
                                    block.title,
                                    number,
                                  );
                                })
                              : null,
                          child: Text(copy.timelineAddSaved(block.title)),
                        ),
                        TextButton(
                          onPressed: enabled
                              ? () => setState(() => _presets.removeAt(i))
                              : null,
                          child: Text(copy.timelineRemoveSaved(block.title)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _VoiceDraft {
  _VoiceDraft([SegmentVoice? voice])
    : key = voice?.audioKey,
      gain = voice?.gain ?? .7,
      start = TextEditingController(text: _seconds(voice?.startFrame ?? 0));
  String? key;
  double gain;
  final TextEditingController start;
}

typedef _BlockEditResult = ({SessionSegment block, bool addToOrder});

class _SegmentEditor extends StatefulWidget {
  const _SegmentEditor({
    this.focusDownloads,
    required this.library,
    required this.media,
    required this.canAddToOrder,
    required this.loadFocusBeds,
    required this.saveFocusBed,
    this.initial,
  });

  final ManagedLibrary library;
  final Map<String, LocalAudio> media;
  final SessionSegment? initial;
  final QuickPresetDownloads? focusDownloads;
  final bool canAddToOrder;
  final Future<List<OfficialFocusBed>> Function() loadFocusBeds;
  final SaveOfficialFocusBed? saveFocusBed;

  @override
  State<_SegmentEditor> createState() => _SegmentEditorState();
}

class _SegmentEditorState extends State<_SegmentEditor> {
  late final _name = TextEditingController(text: widget.initial?.title ?? '');
  late final _duration = TextEditingController(
    text: _seconds(widget.initial?.fixedFrames ?? 60 * timelineRate),
  );
  late final _bedOffset = TextEditingController(
    text: _seconds(widget.initial?.bedOffsetFrames ?? 0),
  );
  late final _tail = TextEditingController(
    text: _seconds(widget.initial?.tailFrames ?? 5 * timelineRate),
  );
  late final _exitDuration = TextEditingController(
    text: _seconds(widget.initial?.exitSignalFrames ?? 30 * timelineRate),
  );
  late bool _exit = widget.initial?.exitSignalFrames != null;
  late final _voices = [
    for (final voice in widget.initial?.voices ?? <SegmentVoice>[])
      _VoiceDraft(voice),
  ];
  late String? _bed = widget.initial?.bedKey;
  late bool _repeat = widget.initial?.loopBed ?? false;
  late int _focus = widget.initial?.focusLevel ?? 0;
  late bool _sweep = widget.initial?.sweepToNext ?? false;
  late double _bedGain = widget.initial?.bedGain ?? .65;
  late bool _fit =
      widget.initial != null && widget.initial!.fixedFrames == null;
  String Function(AppLocalizations)? _error;

  Widget _picker(
    String label,
    String? current,
    ValueChanged<String?> onChanged, {
    bool bed = false,
  }) {
    final copy = ocfStrings(context);
    return DropdownButtonFormField<String>(
      key: bed ? ValueKey(current) : null,
      isExpanded: true,
      initialValue: current ?? '',
      decoration: InputDecoration(labelText: label),
      items: [
        DropdownMenuItem(value: '', child: Text(copy.segNone)),
        if (current != null && !widget.media.containsKey(current))
          DropdownMenuItem(value: current, child: Text(copy.segMissing)),
        for (final item in widget.media.values)
          DropdownMenuItem(
            value: item.key,
            child: Text(item.title, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (value) => onChanged(value == '' ? null : value),
    );
  }

  void _finish({bool addToOrder = false}) {
    try {
      final block = SessionSegment(
        title: _name.text,
        focusLevel: _focus == 0 ? null : _focus,
        sweepToNext: _sweep,
        exitSignalFrames: _exit ? _parseTime(_exitDuration.text) : null,
        bedKey: _bed,
        loopBed: _bed != null && _repeat,
        bedGain: _bedGain,
        bedOffsetFrames: _bed == null ? 0 : _parseTime(_bedOffset.text),
        bedWindowStart: _bed == widget.initial?.bedKey
            ? widget.initial?.bedWindowStart ?? 0
            : 0,
        bedOriginalFrames: _bed == widget.initial?.bedKey
            ? widget.initial?.bedOriginalFrames ?? 0
            : 0,
        bedOriginalKey: _bed == widget.initial?.bedKey
            ? widget.initial?.bedOriginalKey
            : null,
        voices: [
          for (final voice in _voices)
            SegmentVoice(
              voice.key ??
                  (throw const FormatException(
                    'Pick an audio file for each voice clip.',
                  )),
              _parseTime(voice.start.text),
              voice.gain,
            ),
        ],
        fixedFrames: _fit ? null : _parseTime(_duration.text),
        tailFrames: _fit ? _parseTime(_tail.text) : 0,
      );
      block.resolveFrames(widget.media);
      Navigator.of(context).pop((block: block, addToOrder: addToOrder));
    } on FormatException catch (e) {
      final title = _name.text.trim();
      setState(
        () =>
            _error = (copy) =>
                _blockError(copy, e.message, title) ?? copy.segSaveFailed,
      );
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _duration.dispose();
    _bedOffset.dispose();
    _tail.dispose();
    _exitDuration.dispose();
    for (final voice in _voices) {
      voice.start.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(copy.segName),
        actions: const [AppHelpButton(AppHelpTopic.create)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            TextField(
              controller: _name,
              maxLength: 120,
              decoration: InputDecoration(labelText: copy.segBlockName),
            ),
            _picker(
              copy.segBed,
              _bed,
              (s) => setState(() {
                _bed = s;
                _bedOffset.text = s == widget.initial?.bedKey
                    ? _seconds(widget.initial?.bedOffsetFrames ?? 0)
                    : s != null && s == widget.initial?.bedOriginalKey
                    ? _seconds(
                        widget.initial!.bedWindowStart +
                            widget.initial!.bedOffsetFrames,
                      )
                    : '0';
              }),
              bed: true,
            ),
            OfficialFocusBedButton(
              quickDownloads: widget.focusDownloads,
              library: widget.library,
              load: widget.loadFocusBeds,
              save: widget.saveFocusBed,
              onSelected: (bed, item) => setState(() {
                widget.media[item.key] = item;
                _bed = item.key;
                _bedOffset.text = '0';
                _repeat = true;
                _focus = selectableFocusLevels.contains(bed.level)
                    ? bed.level
                    : 0;
                if (_focus == 0 || _focus == 20) _sweep = false;
              }),
            ),
            if (_bed != null) ...[
              TextField(
                controller: _bedOffset,
                decoration: InputDecoration(
                  labelText: copy.segBedStart,
                  helperText:
                      _bed == widget.initial?.bedKey &&
                          (widget.initial?.bedOriginalFrames ?? 0) > 0
                      ? copy.segCompactTime
                      : copy.segBedExample,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.segLoop),
                subtitle: Text(copy.segLoopHelp),
                value: _repeat,
                onChanged: (value) => setState(() => _repeat = value),
              ),
              _level(
                copy.segBedVolume,
                _bedGain,
                (g) => setState(() => _bedGain = g),
              ),
            ],
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              key: ValueKey(('focus-level', _focus)),
              isExpanded: true,
              initialValue: _focus,
              decoration: InputDecoration(labelText: copy.segFocusLevel),
              items: [
                DropdownMenuItem(value: 0, child: Text(copy.segUnspecified)),
                for (final level in selectableFocusLevels)
                  DropdownMenuItem(
                    value: level,
                    child: Text(
                      level == 20 ? copy.segSleepFocus : copy.segFocus(level),
                    ),
                  ),
              ],
              onChanged: (level) => setState(() {
                _focus = level ?? 0;
                if (_focus == 0 || _focus == 20) _sweep = false;
              }),
            ),
            if (_focus != 0 && _focus != 20)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.segSweep),
                subtitle: Text(copy.segSweepHelp),
                value: _sweep,
                onChanged: (value) => setState(() => _sweep = value),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(copy.segExit),
              subtitle: Text(copy.segExitHelp),
              value: _exit,
              onChanged: (value) => setState(() => _exit = value),
            ),
            if (_exit)
              TextField(
                controller: _exitDuration,
                decoration: InputDecoration(
                  labelText: copy.segExitDuration,
                  helperText: copy.segExitExample,
                ),
              ),
            const SizedBox(height: 8),
            for (final (i, voice) in _voices.indexed)
              Card(
                key: ObjectKey(voice),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      _picker(
                        copy.segVoice(i + 1),
                        voice.key,
                        (key) => setState(() => voice.key = key),
                      ),
                      TextField(
                        controller: voice.start,
                        decoration: InputDecoration(
                          labelText: copy.segVoiceStart,
                        ),
                      ),
                      _level(
                        copy.segVoiceVolume(i + 1),
                        voice.gain,
                        (g) => setState(() => voice.gain = g),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _voices.remove(voice));
                          WidgetsBinding.instance.addPostFrameCallback(
                            (_) => voice.start.dispose(),
                          );
                        },
                        child: Text(copy.segRemoveVoice(i + 1)),
                      ),
                    ],
                  ),
                ),
              ),
            OutlinedButton(
              onPressed: _voices.length >= timelineMaxVoices
                  ? null
                  : () => setState(() => _voices.add(_VoiceDraft())),
              child: Text(copy.segAddVoice),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(copy.segFit),
              subtitle: Text(copy.segFitHelp),
              value: _fit,
              onChanged: (value) => setState(() => _fit = value),
            ),
            if (_fit)
              TextField(
                controller: _tail,
                decoration: InputDecoration(labelText: copy.segTail),
              )
            else
              TextField(
                controller: _duration,
                decoration: InputDecoration(labelText: copy.segLength),
              ),
            const SizedBox(height: 16),
            if (_error != null)
              Semantics(liveRegion: true, child: Text(_error!(copy))),
            if (widget.canAddToOrder) ...[
              FilledButton(
                onPressed: () => _finish(addToOrder: true),
                child: Text(copy.segKeepOrder),
              ),
              OutlinedButton(onPressed: _finish, child: Text(copy.segKeepOnly)),
            ] else
              FilledButton(onPressed: _finish, child: Text(copy.segSave)),
          ],
        ),
      ),
    );
  }

  Widget _level(String label, double value, ValueChanged<double> change) =>
      Semantics(
        label: label,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ocfStrings(context).segPercent(label, (value * 100).round())),
            Slider(value: value, onChanged: change),
          ],
        ),
      );
}

// Keep the shared parser and serialized recipe's error contract unchanged.
String? _blockError(AppLocalizations copy, String message, String title) {
  if (copy.localeName == 'en') return message;
  return switch (message) {
    'Use a name between 1 and 120 characters.' => copy.pfInvalidName,
    'Select an audio file from the library.' => copy.pfInvalidAudio,
    'Set a time between zero and 24 hours.' => copy.pfInvalidTime,
    'Set audio levels between zero and 100%.' => copy.pfInvalidLevels,
    'Choose a bed and duration, or add voice to fit.' => copy.pfInvalidBlock,
    'Pick an audio file for each voice clip.' => copy.segNeedVoice,
    'Use seconds or minutes:seconds, for example 5:00.' => copy.segTimeInvalid,
    'This timeline has too many items or is invalid.' => copy.segItemsInvalid,
    'Choose a supported awake Focus level for the outgoing sweep.' =>
      copy.segSweepInvalid,
    'Choose either an exit signal or a stereo sweep at this block’s end.' =>
      copy.segSweepOrExit,
    _ when message == 'Restore the missing bed for “$title”.' =>
      copy.segMissingBed(title),
    _ when message == 'The bed start or range is unavailable in “$title”.' =>
      copy.segBadBedRange(title),
    _ when message == 'Restore the missing voice clip for “$title”.' =>
      copy.segMissingVoice(title),
    _
        when message ==
            '“$title” needs more audio than this compact copy includes. Choose the full bed or shorten the block.' =>
      copy.segCompactShort(title),
    _ when message == 'A voice clip runs past the end of “$title”.' =>
      copy.pfVoicePastEnd(title),
    _ => null,
  };
}

// Keep FormatException text, portable data, and engine behavior stable. Resolve
// known messages into display copy at the widget boundary, using original titles.
String _timelineError(
  AppLocalizations copy,
  String message,
  Iterable<String> titles,
) {
  if (copy.localeName == 'en') return message;
  final known = switch (message) {
    'Add a block before saving a session.' => copy.timelineNeedBlockNamed,
    'Add a building block before playing.' => copy.timelineNeedBlockPlay,
    'Add a building block before exporting.' => copy.timelineNeedBlockExport,
    'Choose one Waking C1 timing method.' => copy.timelineErrorTimingMethod,
    'Put the closer after the waking return, and its last word after the closer starts.' =>
      copy.timelineErrorMarkerOrder,
    'The timeline timing is incomplete.' => copy.timelineErrorIncomplete,
    'Turn off the last block’s exit signal to leave the session asleep.' =>
      copy.timelineErrorFinalExit,
    'The last playable block is Focus 20 sleep. Choose Leave asleep or add an awake ending.' =>
      copy.timelineErrorSleepBlock,
    'The waking signal would overlap a stereo sweep. Shorten its duration or turn off the sweep.' =>
      copy.timelineErrorWakingSweep,
    'Add a final block for the Waking C1 signal.' =>
      copy.timelineErrorFinalBlock,
    'Waking C1 cannot run during or before a Focus 20 sleep block. Put the waking return after that block or choose Leave asleep.' =>
      copy.timelineErrorC1Sleep,
    'Waking C1 overlaps a stereo sweep. Adjust the ending timing or turn off that sweep.' =>
      copy.timelineErrorC1Sweep,
    'The timeline library is too large.' => copy.timelineErrorTooLarge,
    'This timeline item has an invalid format.' => copy.timelineErrorInvalid,
    'Invalid Personal Function identity.' => copy.timelineErrorIdentity,
    'Add a block before saving this session.' => copy.timelineNeedBlockNamed,
    'Restore the missing audio before saving this session.' =>
      copy.timelineErrorNamedAudio,
    'Restore the saved cover artwork before editing this session.' =>
      copy.timelineErrorNamedCover,
    'This session recipe is too large.' => copy.timelineErrorNamedSize,
    'Saved session does not match its ID.' => copy.timelineErrorNamedIdentity,
    _ => _blockError(copy, message, ''),
  };
  if (known != null) return known;
  for (final title in titles) {
    final local =
        _blockError(copy, message, title) ??
        switch (message) {
          _
              when message ==
                  '“$title” needs a different awake Focus level in the next block for its sweep.' =>
            copy.timelineErrorNeedAwake(title),
          _
              when message ==
                  '“$title” needs 30 seconds before the join and 4 seconds in the next block for its sweep.' =>
            copy.timelineErrorSweepLength(title),
          _
              when message ==
                  'The sweep after “$title” overlaps another sweep or the time limit. Adjust the timeline or turn off the sweep.' =>
            copy.timelineErrorSweepOverlap(title),
          _
              when message ==
                  'The exit signal in “$title” overlaps a stereo sweep.' =>
            copy.timelineErrorExitSweep(title),
          _
              when message ==
                  'The exit signal in “$title” overlaps the session’s waking return.' =>
            copy.timelineErrorExitWaking(title),
          _ => null,
        };
    if (local != null) return local;
  }
  final short = RegExp(
    r'^Waking C1 needs 30 seconds after the last spoken word\. Add or allow at least (\d+\.\d{3}) more seconds, or turn the signal off\.$',
  ).firstMatch(message);
  if (short != null) return copy.timelineErrorNeedTail(short[1]!);
  return copy.timelineErrorInvalid;
}
