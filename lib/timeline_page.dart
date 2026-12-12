// SPDX-License-Identifier: Apache-2.0
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'media.dart';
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

  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

typedef TimelinePlayback = ({SessionTimeline timeline, Uint8List? artwork});

class _TimelinePageState extends State<TimelinePage> {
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
          if ((inDraft && reference.timelineTitle != _title.text) ||
              reference.index < 0 ||
              reference.index >= items.length ||
              jsonEncode(items[reference.index].toJson()) != reference.recipe) {
            setState(() => _status = 'This block changed. Go back to Library and check the recording again.');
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
          _status = 'Could not open the saved timeline. The existing file was not changed.';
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
        throw const FormatException('Add a block before saving a session.');
      saved.resolveDurations(_media);
      await save((timeline: saved, artwork: _artwork));
      if (mounted) {
        final open = widget.openSavedSessions;
        final l10n = ocfStrings(context);
        setState(
          () => _status = widget.editingNamedSession
              ? 'Saved session updated.'
              : open == null
              ? 'Named session saved. Add it in My Morning when you want.'
              : l10n.savedSessionsConfirmation,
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
      if (mounted) setState(() => _status = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _status =
              'Could not save the named session. Your draft was kept.',
        );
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
      }
      if (!mounted) return;
      if (play) {
        Navigator.of(context).pop((timeline: draft, artwork: _artwork));
      } else {
        setState(() {
          _importPreview = false;
          _status = draft.blocks.isEmpty
              ? 'Building blocks saved. Add them to Play order to listen.'
              : 'Timeline and reusable blocks saved on this device.';
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted) setState(() => _status = 'Could not save the timeline.');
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
        _title.text = selected.recipe.title;
        _artwork = selected.artwork;
        _status = widget.editingNamedSession
            ? 'Cover and name updated. Use Save changes to keep them.'
            : 'Cover and name updated. Save timeline to keep them on this device.';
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
          _status =
              'Block kept in your library. Add it to Play order to listen.';
        }
      }
    });
  }

  Future<void> _browseSavedBlocks() async {
    if (_blocks.length >= timelineMaxBlocks || _presets.isEmpty) return;
    final selected = await showDialog<SessionSegment>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Browse saved blocks'),
        children: [
          for (final block in _presets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, block),
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(block.title),
                subtitle: Text('${block.voices.length} voice clips'),
                trailing: const Icon(Icons.add),
              ),
            ),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _blocks.add(selected);
      _status = 'Added ${selected.title} to play order.';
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
          title: const Text('Set timeline levels'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Sets the same level wherever that audio is used in Play order, replacing individual levels. Premixed recordings and saved building blocks are not changed.',
              ),
              if (bedBlocks.isNotEmpty) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Set background bed level'),
                  value: changeBed,
                  onChanged: (value) =>
                      setDialogState(() => changeBed = value == true),
                ),
                if (changeBed) ...[
                  Text('Background bed: ${(bed * 100).round()}%'),
                  Slider(
                    value: bed,
                    divisions: 100,
                    label: '${(bed * 100).round()}%',
                    semanticFormatterCallback: (value) =>
                        'Background bed: ${(value * 100).round()}%',
                    onChanged: (value) => setDialogState(() => bed = value),
                  ),
                ],
              ],
              if (voices.isNotEmpty) ...[
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Set voice clip level'),
                  value: changeVoice,
                  onChanged: (value) =>
                      setDialogState(() => changeVoice = value == true),
                ),
                if (changeVoice) ...[
                  Text('Voice clips: ${(voice * 100).round()}%'),
                  Slider(
                    value: voice,
                    divisions: 100,
                    label: '${(voice * 100).round()}%',
                    semanticFormatterCallback: (value) =>
                        'Voice clips: ${(value * 100).round()}%',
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
              child: const Text('Apply levels'),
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
      _status = widget.editingNamedSession
            ? 'Play order levels updated. Use Save changes to keep them.'
            : 'Play order levels updated. Save timeline to keep them.';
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
              ? 'Starts ${_time(running)} · ${_time(d)} long'
              : 'Duration ${_time(d)}',
        );
        running += d;
      } on FormatException catch (e) {
        known = false;
        timing.add(e.message);
      }
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Session timeline'),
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
                const Text(
                  'Add a saved block to Play order to enable playback.',
                ),
              Wrap(
                spacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  if (!widget.editingNamedSession)
                    OutlinedButton(
                      onPressed: enabled ? _save : null,
                      child: Text(
                        _importPreview
                            ? 'Keep as current timeline'
                            : 'Save timeline',
                      ),
                    ),
                  if (widget.saveNamedSession != null)
                    OutlinedButton(
                      onPressed: enabled && _blocks.isNotEmpty
                          ? _saveNamed
                          : null,
                      child: Text(widget.editingNamedSession
                          ? 'Save changes'
                          : 'Save as named session'),
                    ),
                  FilledButton.icon(
                    onPressed: enabled && _blocks.isNotEmpty
                        ? () => _save(play: true)
                        : null,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Play timeline'),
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
          const NavigationPath(['Create', 'Session timeline']),
          if (_templateOrigin case final source?)
            Text('Custom based on ${source.label}'),
          const Text(
            'Make reusable blocks, then add them in the order you want. Adding one twice plays it twice.',
          ),
          if (_importPreview)
            Text(
              widget.starter == null
                  ? 'Imported timeline. Play it without replacing your current draft.'
                  : 'Custom copy. It starts with this template’s blocks only. Play it without replacing your current draft.',
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            enabled: enabled,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Timeline name'),
          ),
          TextField(
            controller: _limit,
            enabled: enabled,
            keyboardType: TextInputType.text,
            decoration: const InputDecoration(
              labelText: 'Overall time limit (optional)',
              hintText: 'For example 15:00',
              helperText: 'Leave blank to play every block in full.',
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
            dropdownMenuEntries: const [
              DropdownMenuEntry(
                value: TimelineEnding.unchanged,
                label: 'No extra signal',
              ),
              DropdownMenuEntry(
                value: TimelineEnding.leaveAsleep,
                label: 'Leave asleep',
              ),
              DropdownMenuEntry(
                value: TimelineEnding.wakingC1,
                label: 'Waking C1 signal',
              ),
            ],
          ),
          if (_ending == TimelineEnding.wakingC1 && !_legacyC1) ...[
            TextField(
              controller: _c1Tail,
              enabled: enabled,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                labelText: 'Play waking signal for the last',
                hintText: 'Seconds or minutes:seconds',
              ),
            ),
            const Text(
              'For example, 30 or 1:00. The signal fades in and out within the last playable block, without adding time. It does not add spoken instructions.',
            ),
          ],
          if (_ending == TimelineEnding.wakingC1 && _legacyC1) ...[
            const Text(
              'This timeline already has exact timing markers. Keep them or switch to a duration from the end.',
            ),
            TextButton(
              onPressed: enabled
                  ? () => setState(() => _legacyC1 = false)
                  : null,
              child: const Text('Use last-block duration instead'),
            ),
            for (final marker in [
              (_returned, 'Waking return complete'),
              (_closer, 'First closer word starts'),
              (_lastWord, 'Last closer word ends'),
            ])
              TextField(
                controller: marker.$1,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: marker.$2,
                  hintText: 'For example 1:35',
                ),
              ),
          ],
          OutlinedButton.icon(
            onPressed: enabled && _blocks.isNotEmpty ? _portability : null,
            icon: const Icon(Icons.folder_open),
            label: const Text('Export timeline or choose cover'),
          ),
          const SizedBox(height: 20),
          Text('Play order', style: Theme.of(context).textTheme.titleLarge),
          if (_blocks.any((b) => _hasSeparateBed(b) || b.voices.isNotEmpty))
            OutlinedButton.icon(
              onPressed: enabled ? _bulkLevels : null,
              icon: const Icon(Icons.tune),
              label: const Text('Set timeline levels'),
            ),
          if (_blocks.isEmpty)
            const Text(
              'Nothing is queued. Create a block or choose one from your library.',
            ),
          if (_blocks.isNotEmpty && known)
            Text('Total before time limit: ${_time(running)}'),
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
                        'Focus $level${block.sweepToNext ? ' · Stereo sweep into next block' : ''}',
                      ),
                    Wrap(
                      children: [
                        IconButton(
                          onPressed: enabled && i > 0
                              ? () => _move(i, i - 1)
                              : null,
                          tooltip: 'Move block ${i + 1} up',
                          icon: Icon(
                            Icons.arrow_upward,
                            semanticLabel: 'Move block ${i + 1} up',
                          ),
                        ),
                        IconButton(
                          onPressed: enabled && i + 1 < _blocks.length
                              ? () => _move(i, i + 1)
                              : null,
                          tooltip: 'Move block ${i + 1} down',
                          icon: Icon(
                            Icons.arrow_downward,
                            semanticLabel: 'Move block ${i + 1} down',
                          ),
                        ),
                        IconButton(
                          onPressed: enabled
                              ? () => _edit(inTimeline: i)
                              : null,
                          tooltip: 'Edit block ${i + 1}',
                          icon: Icon(
                            Icons.edit_outlined,
                            semanticLabel: 'Edit block ${i + 1}',
                          ),
                        ),
                        IconButton(
                          onPressed: enabled
                              ? () => setState(() => _blocks.removeAt(i))
                              : null,
                          tooltip: 'Remove block ${i + 1}',
                          icon: Icon(
                            Icons.remove_circle_outline,
                            semanticLabel: 'Remove block ${i + 1}',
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
            'Reusable building blocks',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            _separateLibrary
                ? 'Saved blocks stay in your library until you choose one.'
                : 'Edits here do not change blocks already added to your timeline.',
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
              label: const Text('Browse saved blocks'),
            ),
          OutlinedButton.icon(
            onPressed: enabled && _presets.length < timelineMaxBlocks
                ? () => _edit()
                : null,
            icon: const Icon(Icons.add),
            label: const Text('New building block'),
          ),
          if (_media.isEmpty)
            const Text(
              'Choose an official Focus bed in a new block, or add local audio to your Library.',
            ),
          if (!_separateLibrary)
            for (final (i, block) in _presets.indexed)
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      title: Text(block.title),
                      subtitle: Text('${block.voices.length} voice clips'),
                      trailing: IconButton(
                        onPressed: enabled ? () => _edit(inLibrary: i) : null,
                        tooltip: 'Edit saved block ${block.title}',
                        icon: Icon(
                          Icons.edit_outlined,
                          semanticLabel: 'Edit saved block ${block.title}',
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
                                  _status =
                                      'Added ${block.title} as block ${_blocks.length}.';
                                })
                              : null,
                          child: Text('Add ${block.title} to play order'),
                        ),
                        TextButton(
                          onPressed: enabled
                              ? () => setState(() => _presets.removeAt(i))
                              : null,
                          child: Text('Remove saved ${block.title}'),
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
    ValueChanged<String?> onChanged,
  ) {
    return DropdownButtonFormField<String>(
      key: label == 'Sound bed' ? ValueKey(current) : null,
      isExpanded: true,
      initialValue: current ?? '',
      decoration: InputDecoration(labelText: label),
      items: [
        const DropdownMenuItem(value: '', child: Text('None')),
        if (current != null && !widget.media.containsKey(current))
          DropdownMenuItem(value: current, child: const Text('Missing audio')),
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
      title: const Text('Building block'),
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
            decoration: const InputDecoration(labelText: 'Block name'),
          ),
          _picker(
            'Sound bed',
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
                labelText: 'Start within bed (seconds or mm:ss)',
                helperText:
                    _bed == widget.initial?.bedKey &&
                        (widget.initial?.bedOriginalFrames ?? 0) > 0
                    ? 'Time is relative to the included compact audio.'
                    : 'For example, 5:00 skips the first five minutes.',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Loop the bed if it ends early'),
              subtitle: const Text(
                'The start offset applies only on entry. Loops restart at the beginning of the source.',
              ),
              value: _repeat,
              onChanged: (value) => setState(() => _repeat = value),
            ),
            _level('Bed volume', _bedGain, (g) => setState(() => _bedGain = g)),
          ],
          const SizedBox(height: 8),
          DropdownButtonFormField<int>(
            key: ValueKey(('focus-level', _focus)),
            isExpanded: true,
            initialValue: _focus,
            decoration: const InputDecoration(
              labelText: 'Focus level (optional)',
            ),
            items: [
              const DropdownMenuItem(value: 0, child: Text('Unspecified')),
              for (final level in selectableFocusLevels)
                DropdownMenuItem(
                  value: level,
                  child: Text(
                    level == 20 ? 'Focus 20 (sleep)' : 'Focus $level',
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
              title: const Text('Stereo sweep into next block'),
              subtitle: const Text(
                'For a change between awake Focus levels. Blends the beds at the join, and the sweep fades over the next 4 seconds.',
              ),
              value: _sweep,
              onChanged: (value) => setState(() => _sweep = value),
            ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Exit signal'),
            subtitle: const Text(
              'Play the waking C1 tone near the end of this block. The next block still plays.',
            ),
            value: _exit,
            onChanged: (value) => setState(() => _exit = value),
          ),
          if (_exit)
            TextField(
              controller: _exitDuration,
              decoration: const InputDecoration(
                labelText: 'Exit signal duration (seconds or mm:ss)',
                helperText: 'For example, 30 or 1:00.',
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
                      'Voice clip ${i + 1}',
                      voice.key,
                      (key) => setState(() => voice.key = key),
                    ),
                    TextField(
                      controller: voice.start,
                      decoration: const InputDecoration(
                        labelText: 'Voice starts at (seconds or mm:ss)',
                      ),
                    ),
                    _level(
                      'Voice clip ${i + 1} volume',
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
                      child: Text('Remove voice clip ${i + 1}'),
                    ),
                  ],
                ),
              ),
            ),
          OutlinedButton(
            onPressed: _voices.length >= timelineMaxVoices
                ? null
                : () => setState(() => _voices.add(_VoiceDraft())),
            child: const Text('Add voice clip'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Fit duration to voice'),
            subtitle: const Text(
              'Use the last voice ending plus your chosen tail.',
            ),
            value: _fit,
            onChanged: (value) => setState(() => _fit = value),
          ),
          if (_fit)
            TextField(
              controller: _tail,
              decoration: const InputDecoration(
                labelText: 'Tail after last voice (seconds or mm:ss)',
              ),
            )
          else
            TextField(
              controller: _duration,
              decoration: const InputDecoration(
                labelText: 'Block length (seconds or mm:ss)',
              ),
            ),
          const SizedBox(height: 16),
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
          if (widget.canAddToOrder) ...[
            FilledButton(
              onPressed: () => _finish(addToOrder: true),
              child: const Text('Keep block and add to play order'),
            ),
            OutlinedButton(
              onPressed: _finish,
              child: const Text('Keep in building blocks only'),
            ),
          ] else
            FilledButton(onPressed: _finish, child: const Text('Save block')),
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
