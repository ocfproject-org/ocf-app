// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'media.dart';
import 'mix.dart';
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
    super.key,
    required this.library,
    required this.media,
    this.imported,
    this.starter,
    this.saveNamedSession,
    this.loadFocusBeds = loadOfficialFocusBeds,
    this.saveFocusBed,
  });

  final ManagedLibrary library;
  final List<LocalAudio> media;
  final SessionSelection? imported;
  final Future<List<OfficialFocusBed>> Function() loadFocusBeds;
  final SaveOfficialFocusBed? saveFocusBed;
  final SessionTimeline? starter;
  final Future<void> Function(TimelinePlayback selection)? saveNamedSession;

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

typedef TimelinePlayback = ({SessionTimeline timeline, Uint8List? artwork});

class _TimelinePageState extends State<TimelinePage> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  late final _store = TimelineStore(widget.library.root);
  final _title = TextEditingController(text: 'My timeline');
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
  bool _ready = false;
  bool _busy = false;
  bool _importPreview = false;
  String? _status;
  Uint8List? _artwork;
  TemplateOrigin? _templateOrigin;
  late final _media = {for (final item in widget.media) item.key: item};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await _store.read();
      if (!mounted) return;
      final incoming = widget.imported;
      final timeline =
          widget.starter ?? incoming?.recipe.timeline ?? data.timeline;
      setState(() {
        _title.text = timeline.title;
        final limit = timeline.limitFrames;
        _limit.text = limit == 0 ? '' : _seconds(limit);
        _ending = timeline.ending;
        _templateOrigin = timeline.templateOrigin;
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
            ? null
            : incoming == null
            ? data.artwork
            : incoming.artwork;
        _importPreview = incoming != null || widget.starter != null;
        _ready = true;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _status = _s.timelineEditorOpenError;
        });
      }
    }
  }

  SessionTimeline _document() => SessionTimeline(
    templateOrigin: _templateOrigin,
    title: _title.text,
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
        throw FormatException(_s.timelineEditorNeedBlockSave);
      saved.resolveDurations(_media);
      await save((timeline: saved, artwork: _artwork));
      if (mounted) setState(() => _status = _s.timelineEditorNamedSaved);
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
    } catch (_) {
      if (mounted) setState(() => _status = _s.timelineEditorNamedSaveError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save({bool play = false}) async {
    if (!_ready || _busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final draft = _document();
      if (play && draft.blocks.isEmpty) {
        throw FormatException(_s.timelineEditorNeedBlockPlay);
      }
      if (play || _media.keys.toSet().containsAll(draft.sources)) {
        draft.resolveDurations(_media);
      }
      if (!play || !_importPreview) {
        await _store.write(draft, _presets, artwork: _artwork);
      }
      if (!mounted) return;
      if (play) {
        Navigator.of(context).pop((timeline: draft, artwork: _artwork));
      } else {
        setState(() {
          _importPreview = false;
          _status = draft.blocks.isEmpty
              ? _s.timelineEditorBlocksSaved
              : _s.timelineEditorTimelineSaved;
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted) setState(() => _status = _s.timelineEditorTimelineSaveError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _portability() async {
    try {
      final document = _document();
      if (document.blocks.isEmpty) {
        throw FormatException(_s.timelineEditorNeedBlockExport);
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
        _title.text = selected.recipe.title;
        _artwork = selected.artwork;
        _status = _s.timelineEditorCoverUpdated;
      });
    } on FormatException catch (e) {
      if (mounted) setState(() => _status = e.message);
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
          _status = _s.timelineEditorKeepBlock;
        }
      }
    });
  }

  Future<void> _browseSavedBlocks() async {
    if (_blocks.length >= timelineMaxBlocks || _presets.isEmpty) return;
    final selected = await showDialog<SessionSegment>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(_s.timelineEditorBrowseBlocks),
        children: [
          for (final block in _presets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, block),
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(block.title),
                subtitle: Text(
                  _s.createTimelineVoiceCount(block.voices.length),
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
      _status = _s.timelineEditorAddedToOrder((selected.title).toString());
    });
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
    final levels = await showDialog<({double? bed, double? voice})>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          scrollable: true,
          title: Text(_s.timelineEditorSetLevels),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_s.timelineEditorSetLevelsHelp),
              if (bedBlocks.isNotEmpty) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_s.timelineEditorSetBed),
                  value: changeBed,
                  onChanged: (value) =>
                      setDialogState(() => changeBed = value == true),
                ),
                if (changeBed) ...[
                  Text(
                    _s.timelineEditorBedPercent((bed * 100).round().toString()),
                  ),
                  Slider(
                    value: bed,
                    divisions: 100,
                    label: '${(bed * 100).round()}%',
                    semanticFormatterCallback: (value) =>
                        _s.timelineEditorBedPercent(
                          (value * 100).round().toString(),
                        ),
                    onChanged: (value) => setDialogState(() => bed = value),
                  ),
                ],
              ],
              if (voices.isNotEmpty) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(_s.timelineEditorSetVoice),
                  value: changeVoice,
                  onChanged: (value) =>
                      setDialogState(() => changeVoice = value == true),
                ),
                if (changeVoice) ...[
                  Text(
                    _s.timelineEditorVoicePercent(
                      (voice * 100).round().toString(),
                    ),
                  ),
                  Slider(
                    value: voice,
                    divisions: 100,
                    label: '${(voice * 100).round()}%',
                    semanticFormatterCallback: (value) =>
                        _s.timelineEditorVoicePercent(
                          (value * 100).round().toString(),
                        ),
                    onChanged: (value) => setDialogState(() => voice = value),
                  ),
                ],
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: !changeBed && !changeVoice
                  ? null
                  : () => Navigator.pop(context, (
                      bed: changeBed ? bed : null,
                      voice: changeVoice ? voice : null,
                    )),
              child: Text(_s.timelineEditorApplyLevels),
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
      _status = _s.timelineEditorLevelsUpdated;
    });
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
    final enabled = _ready && !_busy;
    var running = 0;
    var known = true;
    final timing = <String>[];
    for (final entry in _blocks) {
      try {
        final d = entry.resolveFrames(_media);
        timing.add(
          known
              ? _s.timelineEditorStartsAndLasts(
                  (_time(running)).toString(),
                  (_time(d)).toString(),
                )
              : _s.timelineEditorDuration((_time(d)).toString()),
        );
        running += d;
      } on FormatException catch (e) {
        known = false;
        timing.add(e.message);
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(_s.timelineEditorTitle),
        actions: const [AppHelpButton(AppHelpTopic.create)],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_status != null)
                Semantics(liveRegion: true, child: Text(_status!))
              else if (enabled && _blocks.isEmpty && _presets.isNotEmpty)
                Text(_s.timelineEditorNeedQueue),
              Wrap(
                spacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: enabled ? _save : null,
                    child: Text(
                      _importPreview
                          ? _s.timelineEditorKeepCurrent
                          : _s.timelineEditorSave,
                    ),
                  ),
                  if (widget.saveNamedSession != null)
                    OutlinedButton(
                      onPressed: enabled && _blocks.isNotEmpty
                          ? _saveNamed
                          : null,
                      child: Text(_s.timelineEditorSaveNamed),
                    ),
                  FilledButton.icon(
                    onPressed: enabled && _blocks.isNotEmpty
                        ? () => _save(play: true)
                        : null,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(_s.timelineEditorPlay),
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
          NavigationPath(['Create', _s.timelineEditorTitle]),
          if (_templateOrigin case final source?)
            Text(_s.timelineEditorCustomBasedOn((source.label).toString())),
          Text(_s.timelineEditorExplanation),
          if (_importPreview)
            Text(
              widget.starter == null
                  ? _s.timelineEditorImportedHelp
                  : _s.timelineEditorCustomHelp,
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            enabled: enabled,
            maxLength: 120,
            decoration: InputDecoration(labelText: _s.timelineEditorName),
          ),
          TextField(
            controller: _limit,
            enabled: enabled,
            keyboardType: TextInputType.text,
            decoration: InputDecoration(
              labelText: _s.timelineEditorTimeLimit,
              hintText: _s.timelineEditorLimitExample,
              helperText: _s.timelineEditorLimitHelp,
            ),
          ),
          const SizedBox(height: 12),
          DropdownMenu<TimelineEnding>(
            key: ValueKey(_ending),
            initialSelection: _ending,
            enabled: enabled,
            label: const Text('Ending'),
            onSelected: (ending) {
              if (ending != null) setState(() => _ending = ending);
            },
            dropdownMenuEntries: [
              DropdownMenuEntry(
                value: TimelineEnding.unchanged,
                label: _s.timelineEditorNoSignal,
              ),
              DropdownMenuEntry(
                value: TimelineEnding.leaveAsleep,
                label: _s.timelineEditorLeaveAsleep,
              ),
              DropdownMenuEntry(
                value: TimelineEnding.wakingC1,
                label: _s.timelineEditorWakeSignal,
              ),
            ],
          ),
          if (_ending == TimelineEnding.wakingC1 && !_legacyC1) ...[
            TextField(
              controller: _c1Tail,
              enabled: enabled,
              keyboardType: TextInputType.text,
              decoration: InputDecoration(
                labelText: _s.timelineEditorWakeLast,
                hintText: _s.timelineEditorSecondsMinutes,
              ),
            ),
            Text(_s.timelineEditorWakeLastHelp),
          ],
          if (_ending == TimelineEnding.wakingC1 && _legacyC1) ...[
            Text(_s.timelineEditorExactMarkers),
            TextButton(
              onPressed: enabled
                  ? () => setState(() => _legacyC1 = false)
                  : null,
              child: Text(_s.timelineEditorUseLastDuration),
            ),
            for (final marker in [
              (_returned, _s.timelineEditorReturnComplete),
              (_closer, _s.timelineEditorCloserStarts),
              (_lastWord, _s.timelineEditorCloserEnds),
            ])
              TextField(
                controller: marker.$1,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: marker.$2,
                  hintText: _s.timelineEditorMarkerExample,
                ),
              ),
          ],
          OutlinedButton.icon(
            onPressed: enabled && _blocks.isNotEmpty ? _portability : null,
            icon: const Icon(Icons.folder_open),
            label: Text(_s.timelineEditorExportCover),
          ),
          const SizedBox(height: 20),
          Text(
            _s.timelineEditorOrder,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (_blocks.any((b) => _hasSeparateBed(b) || b.voices.isNotEmpty))
            OutlinedButton.icon(
              onPressed: enabled ? _bulkLevels : null,
              icon: const Icon(Icons.tune),
              label: Text(_s.timelineEditorSetLevels),
            ),
          if (_blocks.isEmpty) Text(_s.timelineEditorEmptyQueue),
          if (_blocks.isNotEmpty && known)
            Text(_s.timelineEditorTotal((_time(running)).toString())),
          for (final (i, block) in _blocks.indexed)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${i + 1}. ${block.title}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(timing[i]),
                    if (block.focusLevel case final level?)
                      Text(
                        block.sweepToNext
                            ? _s.timelineEditorFocusSweep(level.toString())
                            : _s.timelineEditorFocus(level.toString()),
                      ),
                    Wrap(
                      children: [
                        IconButton(
                          onPressed: enabled && i > 0
                              ? () => _move(i, i - 1)
                              : null,
                          tooltip: _s.timelineEditorMoveUp((i + 1).toString()),
                          icon: Icon(
                            Icons.arrow_upward,
                            semanticLabel: _s.timelineEditorMoveUp(
                              (i + 1).toString(),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: enabled && i + 1 < _blocks.length
                              ? () => _move(i, i + 1)
                              : null,
                          tooltip: _s.timelineEditorMoveDown(
                            (i + 1).toString(),
                          ),
                          icon: Icon(
                            Icons.arrow_downward,
                            semanticLabel: _s.timelineEditorMoveDown(
                              (i + 1).toString(),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: enabled
                              ? () => _edit(inTimeline: i)
                              : null,
                          tooltip: _s.timelineEditorEditBlock(
                            (i + 1).toString(),
                          ),
                          icon: Icon(
                            Icons.edit_outlined,
                            semanticLabel: _s.timelineEditorEditBlock(
                              (i + 1).toString(),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: enabled
                              ? () => setState(() => _blocks.removeAt(i))
                              : null,
                          tooltip: _s.timelineEditorRemoveBlock(
                            (i + 1).toString(),
                          ),
                          icon: Icon(
                            Icons.remove_circle_outline,
                            semanticLabel: _s.timelineEditorRemoveBlock(
                              (i + 1).toString(),
                            ),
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
            _s.timelineEditorReusable,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            _separateLibrary
                ? _s.timelineEditorReusableEmptyHelp
                : _s.timelineEditorReusableEditHelp,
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
              label: Text(_s.timelineEditorBrowseBlocks),
            ),
          OutlinedButton.icon(
            onPressed: enabled && _presets.length < timelineMaxBlocks
                ? () => _edit()
                : null,
            icon: const Icon(Icons.add),
            label: Text(_s.timelineEditorNewBlock),
          ),
          if (_media.isEmpty) Text(_s.timelineEditorBedHelp),
          if (!_separateLibrary)
            for (final (i, block) in _presets.indexed)
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      title: Text(block.title),
                      subtitle: Text(
                        _s.createTimelineVoiceCount(block.voices.length),
                      ),
                      trailing: IconButton(
                        onPressed: enabled ? () => _edit(inLibrary: i) : null,
                        tooltip: _s.timelineEditorEditSaved(
                          (block.title).toString(),
                        ),
                        icon: Icon(
                          Icons.edit_outlined,
                          semanticLabel: _s.timelineEditorEditSaved(
                            (block.title).toString(),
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
                                  _status = _s.timelineEditorAddedAs(
                                    (block.title).toString(),
                                    (_blocks.length).toString(),
                                  );
                                })
                              : null,
                          child: Text(
                            _s.timelineEditorAddSaved((block.title).toString()),
                          ),
                        ),
                        TextButton(
                          onPressed: enabled
                              ? () => setState(() => _presets.removeAt(i))
                              : null,
                          child: Text(
                            _s.timelineEditorRemoveSaved(
                              (block.title).toString(),
                            ),
                          ),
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
  final bool canAddToOrder;
  final Future<List<OfficialFocusBed>> Function() loadFocusBeds;
  final SaveOfficialFocusBed? saveFocusBed;

  @override
  State<_SegmentEditor> createState() => _SegmentEditorState();
}

class _SegmentEditorState extends State<_SegmentEditor> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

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
  String? _error;

  Widget _picker(
    String label,
    String? current,
    ValueChanged<String?> onChanged, {
    bool keyBySelection = false,
  }) {
    return DropdownButtonFormField<String>(
      key: keyBySelection ? ValueKey(current) : null,
      isExpanded: true,
      initialValue: current ?? '',
      decoration: InputDecoration(labelText: label),
      items: [
        DropdownMenuItem(value: '', child: Text(_s.timelineEditorNone)),
        if (current != null && !widget.media.containsKey(current))
          DropdownMenuItem(
            value: current,
            child: Text(_s.timelineEditorMissingAudio),
          ),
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
                  (throw FormatException(_s.timelineEditorVoiceRequired)),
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
      setState(() => _error = e.message);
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_s.timelineEditorBlockTitle),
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
            decoration: InputDecoration(labelText: _s.timelineEditorBlockName),
          ),
          _picker(
            _s.timelineEditorSoundBed,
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
            keyBySelection: true,
          ),
          OfficialFocusBedButton(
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
                labelText: _s.timelineEditorBedStart,
                helperText:
                    _bed == widget.initial?.bedKey &&
                        (widget.initial?.bedOriginalFrames ?? 0) > 0
                    ? _s.timelineEditorBedStartRelative
                    : _s.timelineEditorBedStartExample,
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_s.timelineEditorLoopBed),
              subtitle: Text(_s.timelineEditorLoopBedHelp),
              value: _repeat,
              onChanged: (value) => setState(() => _repeat = value),
            ),
            _level(
              _s.timelineEditorBedVolume,
              _bedGain,
              (g) => setState(() => _bedGain = g),
            ),
          ],
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            key: ValueKey(('focus-level', _focus)),
            isExpanded: true,
            initialValue: _focus,
            decoration: InputDecoration(
              labelText: _s.timelineEditorFocusOptional,
            ),
            items: [
              DropdownMenuItem(
                value: 0,
                child: Text(_s.createTimelineUnspecified),
              ),
              for (final level in selectableFocusLevels)
                DropdownMenuItem(
                  value: level,
                  child: Text(
                    level == 20
                        ? _s.timelineEditorFocus20
                        : _s.timelineEditorFocus((level).toString()),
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
              title: Text(_s.timelineEditorSweep),
              subtitle: Text(_s.timelineEditorSweepHelp),
              value: _sweep,
              onChanged: (value) => setState(() => _sweep = value),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_s.timelineEditorExitSignal),
            subtitle: Text(_s.timelineEditorExitHelp),
            value: _exit,
            onChanged: (value) => setState(() => _exit = value),
          ),
          if (_exit)
            TextField(
              controller: _exitDuration,
              decoration: InputDecoration(
                labelText: _s.timelineEditorExitDuration,
                helperText: _s.timelineEditorExitExample,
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
                      _s.timelineEditorVoiceClip((i + 1).toString()),
                      voice.key,
                      (key) => setState(() => voice.key = key),
                    ),
                    TextField(
                      controller: voice.start,
                      decoration: InputDecoration(
                        labelText: _s.timelineEditorVoiceStart,
                      ),
                    ),
                    _level(
                      _s.timelineEditorVoiceVolume((i + 1).toString()),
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
                      child: Text(
                        _s.timelineEditorRemoveVoice((i + 1).toString()),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          OutlinedButton(
            onPressed: _voices.length >= timelineMaxVoices
                ? null
                : () => setState(() => _voices.add(_VoiceDraft())),
            child: Text(_s.timelineEditorAddVoice),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_s.timelineEditorFitVoice),
            subtitle: Text(_s.timelineEditorFitVoiceHelp),
            value: _fit,
            onChanged: (value) => setState(() => _fit = value),
          ),
          if (_fit)
            TextField(
              controller: _tail,
              decoration: InputDecoration(labelText: _s.timelineEditorTail),
            )
          else
            TextField(
              controller: _duration,
              decoration: InputDecoration(
                labelText: _s.timelineEditorBlockLength,
              ),
            ),
          const SizedBox(height: 16),
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
          if (widget.canAddToOrder) ...[
            FilledButton(
              onPressed: () => _finish(addToOrder: true),
              child: Text(_s.timelineEditorKeepAndAdd),
            ),
            OutlinedButton(
              onPressed: _finish,
              child: Text(_s.timelineEditorKeepOnly),
            ),
          ] else
            FilledButton(
              onPressed: _finish,
              child: Text(_s.timelineEditorSaveBlock),
            ),
        ],
      ),
    ),
  );

  Widget _level(String label, double value, ValueChanged<double> change) =>
      Semantics(
        label: label,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$label: ${(value * 100).round()}%'),
            Slider(value: value, onChanged: change),
          ],
        ),
      );
}
