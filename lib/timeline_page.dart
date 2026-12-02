// SPDX-License-Identifier: Apache-2.0
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'media.dart';
import 'mix.dart';
import 'session_page.dart';
import 'timeline.dart';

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
  });

  final ManagedLibrary library;
  final List<LocalAudio> media;
  final SessionSelection? imported;
  final SessionTimeline? starter;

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
  TimelineEnding _ending = TimelineEnding.unchanged;
  final _blocks = <SessionSegment>[];
  final _presets = <SessionSegment>[];
  bool _ready = false;
  bool _busy = false;
  bool _importPreview = false;
  String? _status;
  Uint8List? _artwork;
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
          _status = 'Could not open the saved timeline. The existing file was not changed.';
        });
      }
    }
  }

  SessionTimeline _document() => SessionTimeline(
    title: _title.text,
    blocks: _blocks,
    limitFrames: _limit.text.trim().isEmpty ? 0 : _parseTime(_limit.text),
    ending: _ending,
    wakingMarkers: _ending != TimelineEnding.wakingC1
        ? null
        : (
            returned: _parseTime(_returned.text),
            closer: _parseTime(_closer.text),
            lastWord: _parseTime(_lastWord.text),
          ),
  );

  Future<void> _save({bool play = false}) async {
    if (!_ready || _busy) return;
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
        _status = 'Cover and name updated. Save timeline to keep them on this device.';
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
      appBar: AppBar(title: const Text('Session timeline')),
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
                  OutlinedButton(
                    onPressed: enabled ? _save : null,
                    child: Text(
                      _importPreview
                          ? 'Keep as current timeline'
                          : 'Save timeline',
                    ),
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
          const Text(
            'Make reusable blocks, then add them in the order you want. Adding one twice plays it twice.',
          ),
          if (_importPreview)
            Text(
              widget.starter == null
                  ? 'Imported timeline. Play it without replacing your current draft.'
                  : 'Personal Function preview. Play it without replacing your current draft.',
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
          if (_ending == TimelineEnding.wakingC1) ...[
            const Text(
              'Add the OCF stereo waking signal underneath your closer and for 30 seconds after the last spoken word. It does not add a spoken return or extend your timeline.',
            ),
            const Text(
              'Enter times from the start of the timeline, not from the start of the clip. Mark the last spoken word, not the end of the file. Recheck these times if you move or trim blocks.',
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
          if (_blocks.isEmpty)
            const Text(
              'Nothing is queued. Use Add to play order on a building block below.',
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
                          icon: const Icon(Icons.arrow_upward),
                        ),
                        IconButton(
                          onPressed: enabled && i + 1 < _blocks.length
                              ? () => _move(i, i + 1)
                              : null,
                          tooltip: 'Move block ${i + 1} down',
                          icon: const Icon(Icons.arrow_downward),
                        ),
                        IconButton(
                          onPressed: enabled
                              ? () => _edit(inTimeline: i)
                              : null,
                          tooltip: 'Edit block ${i + 1}',
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          onPressed: enabled
                              ? () => setState(() => _blocks.removeAt(i))
                              : null,
                          tooltip: 'Remove block ${i + 1}',
                          icon: const Icon(Icons.remove_circle_outline),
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
          const Text(
            'Edits here do not change blocks already added to your timeline.',
          ),
          OutlinedButton.icon(
            onPressed:
                enabled &&
                    _presets.length < timelineMaxBlocks &&
                    _media.isNotEmpty
                ? () => _edit()
                : null,
            icon: const Icon(Icons.add),
            label: const Text('New building block'),
          ),
          if (_media.isEmpty)
            const Text(
              'Add or record audio in your library to create a block.',
            ),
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
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: enabled && _blocks.length < timelineMaxBlocks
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
    required this.media,
    required this.canAddToOrder,
    this.initial,
  });

  final Map<String, LocalAudio> media;
  final SessionSegment? initial;
  final bool canAddToOrder;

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
    for (final voice in _voices) {
      voice.start.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Building block')),
    body: ListView(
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
              'A loop wraps to the beginning of the source. Voice timing stays the same.',
            ),
            value: _repeat,
            onChanged: (value) => setState(() => _repeat = value),
          ),
          _level('Bed volume', _bedGain, (g) => setState(() => _bedGain = g)),
        ],
        const SizedBox(height: 8),
        DropdownButtonFormField<int>(
          initialValue: _focus,
          decoration: const InputDecoration(
            labelText: 'Focus level (optional)',
          ),
          items: [
            const DropdownMenuItem(value: 0, child: Text('Unspecified')),
            for (final level in selectableFocusLevels)
              DropdownMenuItem(
                value: level,
                child: Text(level == 20 ? 'Focus 20 (sleep)' : 'Focus $level'),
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
