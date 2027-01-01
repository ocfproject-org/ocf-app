// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:typed_data';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'audio_source_roles.dart';
import 'editor_return_position.dart';
import 'media.dart';
import 'interval_cue_settings.dart';
import 'audio_source_chooser.dart';
import 'audio_sources/private_picker.dart';
import 'l10n/app_localizations.dart';
import 'l10n/library_copy.dart';
import 'l10n/strings.dart';
import 'mix.dart';
import 'recording_removal.dart';
import 'session_page.dart';
import 'timeline.dart';
import 'guided_visual_slots.dart';
import 'template_origin.dart';
import 'navigation_path.dart';
import 'official_focus_beds.dart';
import 'personal_takes.dart';
import 'listening_help.dart';
import 'timeline_reusable_blocks.dart';

part 'timeline_linked_editor.dart';

bool _backgroundEligible(LocalAudio item) => isGenericBed(item);

String _backgroundName(TimelineBackground source, AppLocalizations copy) => switch (source) {
  TimelineBackground.white => copy.timelineBackgroundWhite,
  TimelineBackground.pink => copy.timelineBackgroundPink,
  TimelineBackground.brown => copy.timelineBackgroundBrown,
  TimelineBackground.rain => copy.quickRain,
  TimelineBackground.ocean => copy.quickOcean,
  TimelineBackground.sweepingPink => copy.quickSweepingPinkNoise,
  TimelineBackground.rainFieldV1 => copy.quickRainField,
  TimelineBackground.oceanFieldV1 => copy.quickOceanField,
  TimelineBackground.seaFieldV1 => copy.quickSeaField,
};

String _time(int frames) {
  final seconds = frames ~/ timelineRate;
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

String _blockClock(int frames) {
  final whole = _time(frames);
  final rem = frames % timelineRate;
  if (rem == 0) return whole;
  final millis = (rem * 1000 ~/ timelineRate).toString().padLeft(3, '0');
  return '$whole.$millis';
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

String _sweepValidationCopy(AppLocalizations copy, String message) {
  const suffix =
      '” needs a different awake Focus level in the next block for its sweep.';
  if (message.startsWith('“') && message.endsWith(suffix)) {
    return copy.segSweepNextInvalid(
      message.substring(1, message.length - suffix.length),
    );
  }
  const userSuffix = '” needs a next block for its stereo sweep.';
  if (message.startsWith('“') && message.endsWith(userSuffix)) {
    return copy.segUserSweepNextInvalid(
      message.substring(1, message.length - userSuffix.length),
    );
  }
  return message;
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
    this.loadFocusBeds = loadTimelineFocusBeds,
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

class _TimelinePageState extends State<TimelinePage> {
  late final _store = TimelineStore(widget.library.root);
  static const _defaultWorkingTitle = 'My timeline';
  final _title = TextEditingController(text: _defaultWorkingTitle);
  bool _usesSynthesizedTitle = false;

  String get _workingTitle =>
      _usesSynthesizedTitle ? _defaultWorkingTitle : _title.text;

  String _newTitle(BuildContext context) =>
      ocfStrings(context).timelineDefaultName;
  final _limit = TextEditingController();
  final _returned = TextEditingController();
  final _closer = TextEditingController();
  final _lastWord = TextEditingController();
  final _c1Tail = TextEditingController(text: '30');
  bool _legacyC1 = false;
  bool get _separateLibrary =>
      widget.starter != null || widget.imported != null;
  TimelineEnding _ending = TimelineEnding.unchanged;
  int? _bedTransitionFrames;
  int? _endFadeFrames;
  ReusableTimeline? _arrangement;
  TimelineBackground? _background;
  String? _backgroundAudioKey;
  TimelineTransitionCue? _transitionCue;
  final _blocks = <SessionSegment>[];
  final _presets = <SessionSegment>[];
  final _scroll = ScrollController();
  final _blockAnchors = <GlobalKey>[];
  final _presetAnchors = <GlobalKey>[];
  final _newBlockAnchor = GlobalKey();
  final _linkedAnchor = GlobalKey();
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
    if (_usesSynthesizedTitle) {
      final next = _newTitle(context);
      if (_title.text != next) _title.text = next;
    }
  }

  Future<void> _load() async {
    try {
      final (draft: data, :isNew) = await _store.readForEditor();
      if (!mounted) return;
      _reviewedDraft = data;
      final incoming = widget.imported;
      final timeline =
          widget.starter ?? incoming?.recipe.timeline ?? data.timeline;
      setState(() {
        _usesSynthesizedTitle = !_separateLibrary && isNew;
        _title.text = _usesSynthesizedTitle
            ? _newTitle(context)
            : timeline.title;
        final limit = timeline.limitFrames;
        _limit.text = limit == 0 ? '' : _seconds(limit);
        _ending = timeline.ending;
        _bedTransitionFrames = timeline.bedTransitionFrames;
        _endFadeFrames = timeline.endFadeFrames;
        _background = timeline.background;
        _backgroundAudioKey = timeline.backgroundAudioKey;
        _transitionCue = timeline.transitionCue;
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
        _blockAnchors.addAll(timeline.blocks.map((_) => GlobalKey()));
        _arrangement = timeline.arrangement;
        _presets.addAll(data.presets);
        _presetAnchors.addAll(data.presets.map((_) => GlobalKey()));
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
          if ((inDraft && reference.timelineTitle != _workingTitle) ||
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

  SessionTimeline _document({bool creatingNamed = false}) {
    final graph = _arrangement;
    final settings = SessionTimeline(
    templateOrigin: _templateOrigin,
    personalFunctionId: _personalFunctionId,
    title: creatingNamed ? _title.text : _workingTitle,
    blocks: graph == null ? _blocks : [],
    limitFrames: _limit.text.trim().isEmpty ? 0 : _parseTime(_limit.text),
    ending: _ending,
    bedTransitionFrames: _bedTransitionFrames,
    endFadeFrames: _endFadeFrames,
    background: _background,
    backgroundAudioKey: _backgroundAudioKey,
    transitionCue: _transitionCue,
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
    return graph == null
        ? settings
        : SessionTimeline.fromArrangement(graph.withSettings(settings));
  }

  Future<void> _saveNamed() async {
    final save = widget.saveNamedSession;
    if (save == null || !_ready || _busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final saved = _document(creatingNamed: !widget.editingNamedSession);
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
              // material_ui defaults action snackbars to persistent. This is
              // a noncritical success notice that the root messenger can
              // carry into Now Playing, so keep it finite even with an action.
              persist: false,
              duration: Duration(
                seconds: MediaQuery.accessibleNavigationOf(context) ? 12 : 6,
              ),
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
            media: _media.values.toList(),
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
        _usesSynthesizedTitle = false;
        _title.text = selected.recipe.title;
        _artwork = selected.artwork;
        _status = (copy) => widget.editingNamedSession
            ? copy.timelineCoverNamed
            : copy.timelineCoverWorking;
      });
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = _errorCopy(e.message));
    }
  }

  Future<void> _editLinked() async {
    final position = EditorReturnPosition.capture(_scroll, _linkedAnchor);
    try {
      final current = _document();
      final graph = current.arrangement ?? ReusableTimeline.fromLegacy(current);
      final copy = ocfStrings(context);
      if (_arrangement == null) {
        final accepted = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(copy.timelineLinkedEditor),
            content: Text(copy.timelineLinkedConvertHelp),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(copy.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(copy.timelineLinkedContinue),
              ),
            ],
          ),
        );
        if (!mounted || accepted != true) return;
      }
      final updated = await Navigator.of(context).push<ReusableTimeline>(
        MaterialPageRoute(
          builder: (_) => _LinkedEditorPage(
            initial: graph,
            library: widget.library,
            media: _media,
            presets: _presets,
            focusDownloads: widget.focusDownloads,
            loadFocusBeds: widget.loadFocusBeds,
            saveFocusBed: widget.saveFocusBed,
          ),
        ),
      );
      if (!mounted || updated == null) return;
      setState(() {
        _arrangement = updated;
        _blocks
          ..clear()
          ..addAll(updated.materializeBlocks());
        _blockAnchors
          ..clear()
          ..addAll(_blocks.map((_) => GlobalKey()));
        _status = null;
      });
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = _errorCopy(e.message));
    } finally {
      position.restore(() => mounted);
    }
  }

  Future<void> _edit({int? inTimeline, int? inLibrary}) async {
    if (_arrangement != null && inTimeline != null) {
      await _editLinked();
      return;
    }
    final initial = inTimeline != null
        ? _blocks[inTimeline]
        : inLibrary != null
        ? _presets[inLibrary]
        : null;
    final copy = ocfStrings(context);
    final usedNames = {
      for (final block in [..._blocks, ..._presets]) block.title.toLowerCase(),
    };
    var number = 1;
    while (usedNames.contains(copy.segDefaultBlockName(number).toLowerCase())) {
      number++;
    }
    final blankName = initial?.title ?? copy.segDefaultBlockName(number);
    final position = EditorReturnPosition.capture(_scroll, inTimeline != null
        ? _blockAnchors[inTimeline] : inLibrary != null ? _presetAnchors[inLibrary] : _newBlockAnchor);
    final result = await Navigator.of(context).push<_BlockEditResult>(
      MaterialPageRoute(
        builder: (_) => _SegmentEditor(
          focusDownloads: widget.focusDownloads,
          library: widget.library,
          loadFocusBeds: widget.loadFocusBeds,
          saveFocusBed: widget.saveFocusBed,
          media: _media,
          initial: initial,
          blankName: blankName,
          canAddToOrder: initial == null && _blocks.length < timelineMaxBlocks,
        ),
      ),
    );
    if (!mounted) return;
    if (result == null) {
      position.restore(() => mounted);
      return;
    }
    setState(() {
      _status = null;
      if (inTimeline != null) {
        _blocks[inTimeline] = result.block;
      } else if (inLibrary != null) {
        _presets[inLibrary] = result.block;
      } else {
        _presets.add(result.block);
        _presetAnchors.add(GlobalKey());
        if (result.addToOrder) {
          _blocks.add(result.block);
          _blockAnchors.add(GlobalKey());
        } else if (_blocks.isEmpty) {
          _status = (copy) => copy.timelineBlockKept;
        }
      }
    });
    position.restore(() => mounted);
  }

  Future<void> _browseSavedBlocks() async {
    if (_blocks.length >= timelineMaxBlocks || _presets.isEmpty) return;
    final optionCopy = ocfStrings(context);
    final selected = await showDialog<SessionSegment>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(optionCopy.timelineBrowseSaved),
        children: [
          for (final block in _presets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, block),
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(block.title),
                subtitle: Text(
                  optionCopy.timelineVoiceCount(block.voices.length),
                ),
                trailing: const Icon(Icons.add),
              ),
            ),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _blocks.add(selected);
      _blockAnchors.add(GlobalKey());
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
    try {
      final changed = [
        for (final block in _blocks)
          block.withLevels(
            bed: _hasSeparateBed(block) ? levels.bed : null,
            voice: levels.voice,
          ),
      ];
      final graph = _arrangement?.replaceMaterializedContent(changed);
      setState(() {
        _blocks
          ..clear()
          ..addAll(changed);
        _arrangement = graph;
        _status = (copy) => widget.editingNamedSession
            ? copy.timelineLevelsNamed
            : copy.timelineLevelsWorking;
      });
    } on FormatException catch (e) {
      setState(() => _status = _errorCopy(e.message));
    }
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
        _usesSynthesizedTitle = false;
        _title.text = fresh.timeline.title;
        _limit.clear();
        _returned.clear();
        _closer.clear();
        _lastWord.clear();
        _c1Tail.text = '30';
        _legacyC1 = false;
        _blocks.clear();
        _blockAnchors.clear();
        if (!hasPresetEdits) {
          _presets
            ..clear()
            ..addAll(fresh.presets);
          _presetAnchors
            ..clear()
            ..addAll(fresh.presets.map((_) => GlobalKey()));
        }
        _artwork = null;
        _templateOrigin = null;
        _personalFunctionId = null;
        _ending = TimelineEnding.unchanged;
        _bedTransitionFrames = null;
        _endFadeFrames = null;
        _arrangement = null;
        _background = null;
        _backgroundAudioKey = null;
        _transitionCue = null;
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
      _blockAnchors.insert(to, _blockAnchors.removeAt(from));
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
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
    final optionCopy = ocfStrings(context);
    final transitionCopy = ocfStrings(context);
    final enabled = _ready && !_busy;
    var running = 0;
    var known = true;
    final timing = <String>[];
    for (final entry in _blocks) {
      try {
        final d = entry.resolveFrames(_media);
        timing.add(
          known
              ? transitionCopy.timelineBlockClock(
                  _blockClock(running),
                  _blockClock(running + d),
                  _blockClock(d),
                )
              : transitionCopy.timelineBlockDuration(_blockClock(d)),
        );
        running += d;
      } on FormatException catch (e) {
        known = false;
        timing.add(_timelineError(optionCopy, e.message, [entry.title]));
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(optionCopy.timelineTitle),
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
                Semantics(liveRegion: true, child: Text(_status!(optionCopy)))
              else if (enabled && _blocks.isEmpty && _presets.isNotEmpty)
                Text(optionCopy.timelineAddSavedHint),
              Wrap(
                spacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  if (!widget.editingNamedSession)
                    OutlinedButton(
                      onPressed: enabled ? _save : null,
                      child: Text(
                        _importPreview
                            ? optionCopy.timelineKeepCurrent
                            : optionCopy.timelineSave,
                      ),
                    ),
                  if (widget.saveNamedSession != null)
                    OutlinedButton(
                      onPressed: enabled && _blocks.isNotEmpty
                          ? _saveNamed
                          : null,
                      child: Text(
                        widget.editingNamedSession
                            ? optionCopy.savedMixSave
                            : optionCopy.timelineSaveNamed,
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: enabled && _blocks.isNotEmpty
                        ? () => _save(play: true)
                        : null,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(optionCopy.timelinePlay),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(24),
        children: [
          NavigationPath([optionCopy.tabCreate, optionCopy.timelineTitle]),
          if (_templateOrigin case final source?)
            Text(optionCopy.timelineTemplate(source.label)),
          Text(optionCopy.timelineIntro),
          if (_importPreview)
            Text(
              widget.starter == null
                  ? optionCopy.timelineImported
                  : optionCopy.timelineCustomCopy,
            ),
          const SizedBox(height: 12),
          televisionTextField(
            controller: _title,
            onChanged: (_) => _usesSynthesizedTitle = false,
            enabled: enabled,
            maxLength: 120,
            decoration: InputDecoration(labelText: optionCopy.timelineName),
          ),
          televisionTextField(
            controller: _limit,
            enabled: enabled,
            keyboardType: TextInputType.text,
            decoration: InputDecoration(
              labelText: optionCopy.timelineLimit,
              hintText: optionCopy.timelineLimitExample,
              helperText: optionCopy.timelineLimitHelp,
            ),
          ),
          const SizedBox(height: 12),
          DropdownMenu<int>(
            key: ValueKey(('timeline-bed-transition', _bedTransitionFrames)),
            initialSelection: _bedTransitionFrames ?? 0,
            enabled: enabled,
            label: Text(transitionCopy.timelineBedTransitionLabel),
            onSelected: (frames) {
              if (frames != null) {
                setState(
                  () => _bedTransitionFrames = frames == 0 ? null : frames,
                );
              }
            },
            dropdownMenuEntries: [
              DropdownMenuEntry(
                value: 0,
                label: transitionCopy.timelineBedTransitionAuto,
              ),
              for (final frames in ({
                timelineRate ~/ 4,
                timelineRate ~/ 2,
                timelineRate,
                3 * timelineRate ~/ 2,
                for (final seconds in [2, 3, 4, 5, 6, 8, 10])
                  seconds * timelineRate,
                if (_bedTransitionFrames case final current?) current,
              }.toList()..sort()))
                DropdownMenuEntry(
                  value: frames,
                  label: transitionCopy.timelineBedTransitionDuration(
                    frames / timelineRate,
                  ),
                ),
            ],
          ),
          Text(transitionCopy.timelineBedTransitionHelp),
          const SizedBox(height: 12),
          DropdownMenu<int>(
            key: ValueKey(('timeline-end-fade', _endFadeFrames)),
            initialSelection: _endFadeFrames ?? 0,
            enabled: enabled,
            label: Text(optionCopy.timelineEndFadeLabel),
            onSelected: (frames) {
              if (frames != null) {
                setState(() => _endFadeFrames = frames == 0 ? null : frames);
              }
            },
            dropdownMenuEntries: [
              DropdownMenuEntry(value: 0, label: optionCopy.timelineEndFadeOff),
              for (final frames in ({
                for (final seconds in [1, 5, 10, 15, 30, 60, 120, 300])
                  seconds * timelineRate,
                if (_endFadeFrames case final current?) current,
              }.toList()..sort()))
                DropdownMenuEntry(
                  value: frames,
                  label: transitionCopy.timelineBedTransitionDuration(
                    frames / timelineRate,
                  ),
                ),
            ],
          ),
          Text(optionCopy.timelineEndFadeHelp),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(transitionCopy.timelineOptionalSounds),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AudioSourceChooser<Object>(
                key: const ValueKey('timeline-background'),
                label: transitionCopy.timelineBackgroundLabel,
                selection: _backgroundAudioKey != null
                    ? AudioSourceChoice(_backgroundAudioKey!,
                        _media[_backgroundAudioKey]?.title ?? transitionCopy.segMissing,
                        AudioSourceKind.library,localAudio:_media[_backgroundAudioKey])
                    : _background == null ? null : AudioSourceChoice(
                        _background!, _backgroundName(_background!, transitionCopy),
                        AudioSourceKind.preset),
                libraryChoices: [
                  for (final item in _media.values)
                    if (_backgroundEligible(item))
                      AudioSourceChoice(item.key, item.title, AudioSourceKind.library,localAudio:item),
                ],
                auditionSettings: widget.focusDownloads?.bedAudition,
                canAudition: (choice) => switch (_media[choice.value]) {
                  final item? when _backgroundEligible(item) && widget.library.isStandalone(item) => true,
                  _ => false,
                },
                resolveAudition: (choice) => verifyStandaloneBedForAudition(
                    widget.library, choice.value as String),
                presetChoices: [
                  for (final preset in TimelineBackground.values)
                    AudioSourceChoice(preset, _backgroundName(preset, transitionCopy), AudioSourceKind.preset),
                ],
                chooseSources:privateSourcePickerEnabled?(ctx)async{
                  final item=await pickManagedPrivateSource(ctx,widget.library,const {MediaRole.ambience},audition:widget.focusDownloads?.bedAudition,accepts:_backgroundEligible);
                  if(item==null||!mounted)return null;_media[item.key]=item;return AudioSourceChoice<Object>(item.key,item.title,AudioSourceKind.library,localAudio:item);
                }:null,
                chooseFile: () async {
                  final item = await widget.library.pickAndImport(MediaRole.ambience);
                  if (item == null) return null;
                  if (!_backgroundEligible(item)) throw const FormatException('Incompatible audio role.');
                  _media[item.key] = item;
                  return AudioSourceChoice(item.key, item.title, AudioSourceKind.file,localAudio:item);
                },
                allowNone: true,
                enabled: enabled,
                emptyLabel: transitionCopy.timelineBackgroundOff,
                onChanged: (choice) => setState(() {
                  final value = choice?.value;
                  _background = value is TimelineBackground ? value : null;
                  _backgroundAudioKey = value is String ? value : null;
                }),
              ),
              Text(transitionCopy.timelineBackgroundHelp),
              DropdownButtonFormField<int>(
                key: ValueKey(('timeline-transition-cue', _transitionCue)),
                initialValue: _transitionCue?.index ?? -1,
                decoration: InputDecoration(
                  labelText: transitionCopy.timelineCueLabel,
                ),
                isExpanded: true,
                items: [
                  DropdownMenuItem(
                    value: -1,
                    child: Text(transitionCopy.timelineCueOff),
                  ),
                  DropdownMenuItem(
                    value: 0,
                    child: Text(transitionCopy.timelineCueChime),
                  ),
                  DropdownMenuItem(
                    value: 1,
                    child: Text(transitionCopy.timelineCueGong),
                  ),
                ],
                onChanged: !enabled
                    ? null
                    : (value) {
                        if (value != null)
                          setState(
                            () => _transitionCue = value < 0
                                ? null
                                : TimelineTransitionCue.values[value],
                          );
                      },
              ),
              Text(transitionCopy.timelineCueHelp),
            ],
          ),
          const SizedBox(height: 12),
          DropdownMenu<TimelineEnding>(
            key: ValueKey(_ending),
            initialSelection: _ending,
            enabled: enabled,
            label: Text(optionCopy.timelineEnding),
            onSelected: (ending) {
              if (ending != null) setState(() => _ending = ending);
            },
            dropdownMenuEntries: [
              DropdownMenuEntry(
                value: TimelineEnding.unchanged,
                label: optionCopy.timelineNoSignal,
              ),
              DropdownMenuEntry(
                value: TimelineEnding.leaveAsleep,
                label: optionCopy.timelineLeaveAsleep,
              ),
              DropdownMenuEntry(
                value: TimelineEnding.wakingC1,
                label: optionCopy.timelineWakingSignal,
              ),
            ],
          ),
          if (_ending == TimelineEnding.wakingC1 && !_legacyC1) ...[
            televisionTextField(
              controller: _c1Tail,
              enabled: enabled,
              keyboardType: TextInputType.text,
              decoration: InputDecoration(
                labelText: optionCopy.timelineWakingTail,
                hintText: optionCopy.timelineTimeFormat,
              ),
            ),
            Text(optionCopy.timelineWakingHelp),
          ],
          if (_ending == TimelineEnding.wakingC1 && _legacyC1) ...[
            Text(optionCopy.timelineLegacyHelp),
            TextButton(
              onPressed: enabled
                  ? () => setState(() => _legacyC1 = false)
                  : null,
              child: Text(optionCopy.timelineUseLastDuration),
            ),
            for (final marker in [
              (_returned, optionCopy.timelineWakingReturnComplete),
              (_closer, optionCopy.timelineCloserStarts),
              (_lastWord, optionCopy.timelineCloserEnds),
            ])
              televisionTextField(
                controller: marker.$1,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: marker.$2,
                  hintText: optionCopy.timelineMarkerExample,
                ),
              ),
          ],
          OutlinedButton.icon(
            onPressed: enabled && _blocks.isNotEmpty ? _portability : null,
            icon: const Icon(Icons.folder_open),
            label: Text(optionCopy.timelinePortability),
          ),
          const SizedBox(height: 20),
          Text(
            optionCopy.timelineOrder,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          OutlinedButton.icon(
            key: _linkedAnchor,
            onPressed: enabled ? _editLinked : null,
            icon: const Icon(Icons.link),
            label: Text(optionCopy.timelineLinkedEditor),
          ),
          if (_arrangement != null) Text(optionCopy.timelineLinkedActive),
          if (_blocks.any((b) => _hasSeparateBed(b) || b.voices.isNotEmpty))
            OutlinedButton.icon(
              onPressed: enabled ? _bulkLevels : null,
              icon: const Icon(Icons.tune),
              label: Text(optionCopy.timelineSetLevels),
            ),
          if (_blocks.isEmpty) Text(optionCopy.timelineNoBlocks),
          if (_blocks.isNotEmpty && known)
            Text(optionCopy.timelineTotal(_time(running))),
          for (final (i, block) in _blocks.indexed)
            Card(
              key: _blockAnchors[i],
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      optionCopy.timelineNumberedBlock(i + 1, block.title),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(timing[i]),
                    if (i > 0 && _transitionCue != null)
                      Text(transitionCopy.timelineCueTimingHint),
                    if (block.focusLevel case final level?)
                      Text(
                        'Focus $level${block.sweepToNext ? ' · ${ocfStrings(context).segSweep}' : ''}',
                      ),
                    if (block.userSweepDirection != null)
                      Text(ocfStrings(context).segUserSweep),
                    if (_arrangement == null)
                      Wrap(
                        children: [
                          IconButton(
                            onPressed: enabled && i > 0
                                ? () => _move(i, i - 1)
                                : null,
                            tooltip: optionCopy.timelineMoveUp(i + 1),
                            icon: Icon(
                              Icons.arrow_upward,
                              semanticLabel: optionCopy.timelineMoveUp(i + 1),
                            ),
                          ),
                          IconButton(
                            onPressed: enabled && i + 1 < _blocks.length
                                ? () => _move(i, i + 1)
                                : null,
                            tooltip: optionCopy.timelineMoveDown(i + 1),
                            icon: Icon(
                              Icons.arrow_downward,
                              semanticLabel: optionCopy.timelineMoveDown(i + 1),
                            ),
                          ),
                          IconButton(
                            onPressed: enabled
                                ? () => _edit(inTimeline: i)
                                : null,
                            tooltip: optionCopy.timelineEditBlock(i + 1),
                            icon: Icon(
                              Icons.edit_outlined,
                              semanticLabel: optionCopy.timelineEditBlock(
                                i + 1,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: enabled
                                ? () => setState(() { _blocks.removeAt(i); _blockAnchors.removeAt(i); })
                                : null,
                            tooltip: optionCopy.timelineRemoveBlock(i + 1),
                            icon: Icon(
                              Icons.remove_circle_outline,
                              semanticLabel: optionCopy.timelineRemoveBlock(
                                i + 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          if (_arrangement == null) ...[
            const SizedBox(height: 18),
            Text(
              optionCopy.timelineReusable,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              _separateLibrary
                  ? optionCopy.timelineSavedStay
                  : optionCopy.timelineEditsLocal,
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
                label: Text(optionCopy.timelineBrowseSaved),
              ),
            OutlinedButton.icon(
              key: _newBlockAnchor,
              onPressed: enabled && _presets.length < timelineMaxBlocks
                  ? () => _edit()
                  : null,
              icon: const Icon(Icons.add),
              label: Text(optionCopy.timelineNewBlock),
            ),
            if (_media.isEmpty) Text(optionCopy.timelineNoMedia),
            if (!_separateLibrary)
              for (final (i, block) in _presets.indexed)
                Card(
                  key: _presetAnchors[i],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        title: Text(block.title),
                        subtitle: Text(
                          optionCopy.timelineVoiceCount(block.voices.length),
                        ),
                        trailing: IconButton(
                          onPressed: enabled ? () => _edit(inLibrary: i) : null,
                          tooltip: optionCopy.timelineEditSaved(block.title),
                          icon: Icon(
                            Icons.edit_outlined,
                            semanticLabel: optionCopy.timelineEditSaved(
                              block.title,
                            ),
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
                                    _blockAnchors.add(GlobalKey());
                                    final number = _blocks.length;
                                    _status = (copy) =>
                                        copy.timelineAddedNumber(
                                          block.title,
                                          number,
                                        );
                                  })
                                : null,
                            child: Text(
                              optionCopy.timelineAddSaved(block.title),
                            ),
                          ),
                          TextButton(
                            onPressed: enabled
                                ? () => setState(() { _presets.removeAt(i); _presetAnchors.removeAt(i); })
                                : null,
                            child: Text(
                              optionCopy.timelineRemoveSaved(block.title),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
          ],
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
    required this.blankName,
    required this.loadFocusBeds,
    required this.saveFocusBed,
    this.initial,
    this.contentOnly = false,
  });

  final bool contentOnly;
  final ManagedLibrary library;
  final Map<String, LocalAudio> media;
  final SessionSegment? initial;
  final QuickPresetDownloads? focusDownloads;
  final bool canAddToOrder;
  final String blankName;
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
  late IntervalFocusCue? _intervalCue=widget.initial?.intervalCue;
  bool _cueImporting=false;
  late final _voices = [
    for (final voice in widget.initial?.voices ?? <SegmentVoice>[])
      _VoiceDraft(voice),
  ];
  late String? _bed = widget.initial?.bedKey;
  // Defaults apply only when authoring a new block. Existing explicit false
  // settings remain false, even after selecting a different bed.
  late bool _repeat = widget.initial?.loopBed ?? true;
  late int _focus = widget.initial?.focusLevel ?? 0;
  late bool _sweep = widget.initial?.sweepToNext ?? false;
  late UserStereoSweep? _userSweep = widget.initial?.userSweepDirection;
  late double _bedGain = widget.initial?.bedGain ?? .65;
  late bool _fit =
      widget.initial != null && widget.initial!.fixedFrames == null;
  String Function(AppLocalizations)? _error;
  // Pre-origin accepted takes are still prompt-bound. Read their existing
  // index before offering new choices, but never remove a stored reference.
  Set<String>? _acceptedTakeKeys;
  bool _acceptedTakeIndexUnavailable = false;

  @override
  void initState() {
    super.initState();
    _loadAcceptedTakeKeys();
  }

  Future<void> _loadAcceptedTakeKeys() async {
    try {
      final keys = (await PersonalTakeIndex(
        widget.library.root,
      ).read()).values.toSet();
      if (mounted) setState(() => _acceptedTakeKeys = keys);
    } catch (_) {
      // A corrupt index does not prevent editing the existing block or its bed.
      // Do not offer potentially prompt-bound old takes as new voice choices.
      if (mounted)
        setState(() {
          _acceptedTakeIndexUnavailable = true;
          _acceptedTakeKeys = const {};
        });
    }
  }

  Widget _picker(
    String label,
    String? current,
    ValueChanged<String?> onChanged, {
    bool bed = false,
  }) {
    final copy = ocfStrings(context);
    final acceptedKeys = _acceptedTakeKeys ?? const <String>{};
    bool promptBound(LocalAudio item) =>
        isScriptedTake(item, acceptedTakeKeys: acceptedKeys);
    bool eligible(LocalAudio item) => bed
        ? isGenericBed(item, acceptedTakeKeys: acceptedKeys)
        : !_acceptedTakeIndexUnavailable && _acceptedTakeKeys != null &&
          !promptBound(item) &&
          const {MediaRole.narration, MediaRole.affirmation}.contains(item.role);
    final existing = widget.media[current];
    final legacy = existing != null && !eligible(existing);
    return AudioSourceChooser<({String key, int? focus})>(
      label: label,
      selection: current == null ? null : AudioSourceChoice(
        (key: current, focus: null),
        legacy ? '${existing.title} · ${promptBound(existing) ? copy.libraryUseAcceptedTake : libraryRoleName(copy, existing.role)}' : existing?.title ?? copy.segMissing,
        AudioSourceKind.library,
        subtitle: legacy ? copy.fjLegacySourceHelp : null,localAudio:existing,
      ),
      libraryChoices: [
        for (final item in widget.media.values)
          if (eligible(item))
            AudioSourceChoice((key: item.key, focus: null), item.title, AudioSourceKind.library,localAudio:item),
      ],
      auditionSettings: bed ? widget.focusDownloads?.bedAudition : null,
      canAudition: (choice) => switch (widget.media[choice.value.key]) {
        final item? when eligible(item) && widget.library.isStandalone(item) => true,
        _ => false,
      },
      resolveAudition: (choice) => verifyStandaloneBedForAudition(widget.library, choice.value.key),
      choosePreset: !bed ? null : (context) async {
        final picked = await pickOfficialFocusBed(context,
          quickDownloads: widget.focusDownloads, library: widget.library,
          load: widget.loadFocusBeds, save: widget.saveFocusBed,
        );
        if (!context.mounted || picked == null) return null;
        final (official, item) = picked;
        if (!eligible(item)) return null;
        widget.media[item.key] = item;
        return AudioSourceChoice(
          (key: item.key, focus: official.preset?.relatedFocusLevel ?? official.level),
          item.title, AudioSourceKind.preset);
      },
      chooseSources:bed&&privateSourcePickerEnabled?(ctx)async{
        final item=await pickManagedPrivateSource(ctx,widget.library,const {MediaRole.signalBed},audition:widget.focusDownloads?.bedAudition,accepts:eligible);
        if(item==null||!mounted)return null;widget.media[item.key]=item;return AudioSourceChoice((key:item.key,focus:null),item.title,AudioSourceKind.library,localAudio:item);
      }:null,
      chooseFile: () async {
        final item = await widget.library.pickAndImport(bed ? MediaRole.signalBed : MediaRole.narration);
        if (item == null) return null;
        if (!eligible(item)) throw const FormatException('Incompatible audio role.');
        widget.media[item.key] = item;
        return AudioSourceChoice((key: item.key, focus: null), item.title, AudioSourceKind.file,localAudio:item);
      },
      allowNone: true,
      emptyLabel: copy.segNone,
      enabled: bed || _acceptedTakeKeys != null,
      onChanged: (choice) {
        onChanged(choice?.value.key);
        if (choice?.value.focus case final level?) {
          setState(() {
            _focus = selectableFocusLevels.contains(level) ? level : 0;
            if (_focus == 0 || _focus == 20) _sweep = false;
          });
        }
      },
    );
  }

  void _finish({bool addToOrder = false}) {
    final title = _name.text.trim().isEmpty ? widget.blankName : _name.text;
    try {
      final block = SessionSegment(
        title: title,
        focusLevel: _focus == 0 ? null : _focus,
        sweepToNext: !widget.contentOnly && _sweep,
        userSweepDirection: widget.contentOnly ? null : _userSweep,
        exitSignalFrames: !widget.contentOnly && _exit
            ? _parseTime(_exitDuration.text)
            : null,
        bedKey: _bed,
        intervalCue:_bed==null?null:_intervalCue,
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
        fixedFrames: widget.contentOnly
            ? 2
            : _fit
            ? null
            : _parseTime(_duration.text),
        tailFrames: !widget.contentOnly && _fit ? _parseTime(_tail.text) : 0,
      );
      if (!widget.contentOnly) block.resolveFrames(widget.media);
      Navigator.of(context).pop((
        block: widget.initial == null
            ? block
            : withGuidedFocusLevel(
                withGuidedPreparationSlot(block, guidedPreparationSlot(widget.initial!)),
                // Retain the original explicit Journey hold only if its
                // typed Focus selection was not changed in the editor.
                block.focusLevel == widget.initial!.focusLevel
                    ? guidedFocusLevel(widget.initial!)
                    : null,
              ),
        addToOrder: addToOrder,
      ));
    } on FormatException catch (e) {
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

  List<Widget> _bedLengthGuidance(AppLocalizations copy) {
    final audio = widget.media[_bed];
    if (audio == null) return [];
    final measured = timelineFramesForSeconds(audio.seconds);
    var available = measured;
    try {
      final offset = _parseTime(_bedOffset.text);
      available = offset < measured ? measured - offset : 0;
    } on FormatException {
      return [Text(copy.segBedMeasuredLength(_blockClock(measured)))];
    }
    var hold = 0;
    try {
      if (_fit) {
        for (final voice in _voices) {
          final clip = widget.media[voice.key];
          if (clip == null) continue;
          final end =
              _parseTime(voice.start.text) +
              timelineFramesForSeconds(clip.seconds);
          if (end > hold) hold = end;
        }
        hold += _parseTime(_tail.text);
      } else {
        hold = _parseTime(_duration.text);
      }
    } on FormatException {
      // A partially edited time is not a resolved hold length.
      hold = 0;
    }
    final compact =
        _bed == widget.initial?.bedKey &&
        (widget.initial?.bedOriginalFrames ?? 0) > 0;
    return [
      Text(copy.segBedMeasuredLength(_blockClock(measured))),
      Text(copy.segBedRemainingLength(_blockClock(available))),
      if (!widget.contentOnly && hold > available && available > 0)
        Text(
          compact
              ? copy.segBedCompactExceeds
              : _repeat
              ? copy.segBedHoldLoops
              : copy.segBedHoldEnds,
        ),
    ];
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
            televisionTextField(
              controller: _name,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: copy.segBlockName,
                hintText: widget.initial == null ? widget.blankName : null,
              ),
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
            if (_bed != null) ...[
              _level(
                copy.segBedVolume,
                _bedGain,
                (g) => setState(() => _bedGain = g),
              ),
              IntervalCueSettings(value:_intervalCue,media:_acceptedTakeKeys!=null&&!_acceptedTakeIndexUnavailable?widget.media.values:const [],
                acceptedTakeKeys:_acceptedTakeKeys??const {},
                onChanged:(cue)=>setState(()=>_intervalCue=cue),
                onImport:_acceptedTakeKeys==null||_acceptedTakeIndexUnavailable?null:() async {
                  setState(()=>_cueImporting=true);
                  try {
                    final item=await widget.library.pickAndImport(MediaRole.ambience);
                    if(item!=null && mounted) setState(()=>widget.media[item.key]=item);
                    return item;
                  }finally{if(mounted)setState(()=>_cueImporting=false);}
                }),

              televisionTextField(
                controller: _bedOffset,
                onChanged: (_) => setState(() {}),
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
              // Keep the changing guidance in one list-child slot. When an
              // edited duration crosses the available bed length, the optional
              // warning appears or disappears without moving the downstream
              // editable fields to different sliver indices (and losing focus).
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: _bedLengthGuidance(copy),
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
            if (!widget.contentOnly && _focus != 0 && _focus != 20)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.segSweep),
                subtitle: Text(copy.segSweepHelp),
                value: _sweep,
                onChanged: (value) => setState(() {
                  _sweep = value;
                  if (value) _userSweep = null;
                }),
              ),
            if (!widget.contentOnly) ...[
              DropdownButtonFormField<int>(
                key: const ValueKey('seg-user-sweep'),
                isExpanded: true,
                initialValue: _userSweep == null ? 0 : _userSweep!.index + 1,
                decoration: InputDecoration(labelText: copy.segUserSweep),
                items: [
                  DropdownMenuItem(value: 0, child: Text(copy.segUserSweepOff)),
                  DropdownMenuItem(value: 1, child: Text(copy.segUserSweepUp)),
                  DropdownMenuItem(
                    value: 2,
                    child: Text(copy.segUserSweepDown),
                  ),
                ],
                onChanged: (value) => setState(() {
                  _userSweep = value == null || value == 0
                      ? null
                      : UserStereoSweep.values[value - 1];
                  if (_userSweep != null) _sweep = false;
                }),
              ),
              Text(copy.segUserSweepHelp),
            ],
            if (!widget.contentOnly)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.segExit),
                subtitle: Text(copy.segExitHelp),
                value: _exit,
                onChanged: (value) => setState(() => _exit = value),
              ),
            if (!widget.contentOnly && _exit)
              televisionTextField(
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
                      _level(
                        copy.segVoiceVolume(i + 1),
                        voice.gain,
                        (g) => setState(() => voice.gain = g),
                      ),
                      televisionTextField(
                        controller: voice.start,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: copy.segVoiceStart,
                        ),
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
            if (!widget.contentOnly) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.segFit),
                subtitle: Text(copy.segFitHelp),
                value: _fit,
                onChanged: (value) => setState(() => _fit = value),
              ),
              if (!_fit &&
                  _bed == null &&
                  _voices.isEmpty &&
                  !_sweep &&
                  _userSweep == null &&
                  !_exit)
                Text(copy.timelineSilentBlockHint),
              if (_fit)
                televisionTextField(
                  controller: _tail,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: copy.segTail),
                )
              else
                televisionTextField(
                  controller: _duration,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: copy.segLength),
                ),
            ],
            const SizedBox(height: 16),
            if (_error != null)
              Semantics(liveRegion: true, child: Text(_error!(copy))),
            if (widget.canAddToOrder) ...[
              FilledButton(
                onPressed: _cueImporting?null:() => _finish(addToOrder: true),
                child: Text(copy.segKeepOrder),
              ),
              OutlinedButton(onPressed: _cueImporting?null:_finish, child: Text(copy.segKeepOnly)),
            ] else
              FilledButton(onPressed: _cueImporting?null:_finish, child: Text(copy.segSave)),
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
  final sweep = _sweepValidationCopy(copy, message);
  if (sweep != message || copy.localeName == 'en') return sweep;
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
    'End fade must be between 1 and 300 seconds.' => copy.timelineEndFadeRange,
    'End fade is longer than the timeline.' => copy.timelineEndFadeLong,
    'End fade overlaps a waking signal or Focus sweep. Shorten the fade or add a later block.' =>
      copy.timelineEndFadeSignalOverlap,
    'End fade overlaps a transition sound. Shorten the fade or add a later block.' =>
      copy.timelineEndFadeTransitionOverlap,
    'Invalid reusable timeline duration.' => copy.segTimeInvalid,
    'Invalid reusable timeline join.' => copy.timelineLinkedFadeRange,
    'Invalid Personal Function identity.' => copy.timelineErrorIdentity,
    'Add a block before saving this session.' => copy.timelineNeedBlockNamed,
    'Restore the missing or incompatible timeline background audio.' => copy.audioSourceUnavailable,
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
