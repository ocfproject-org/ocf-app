// SPDX-License-Identifier: Apache-2.0
part of 'timeline_page.dart';

/// Independent linked content and placement editor. The parent retains the
/// existing timeline settings; this page only returns a reviewed arrangement,
/// so cancel never mutates the user's current saved document.
class _LinkedEditorPage extends StatefulWidget {
  const _LinkedEditorPage({
    required this.initial,
    required this.library,
    required this.media,
    required this.presets,
    required this.loadFocusBeds,
    this.focusDownloads,
    this.saveFocusBed,
  });
  final ReusableTimeline initial;
  final ManagedLibrary library;
  final Map<String, LocalAudio> media;
  final List<SessionSegment> presets;
  final QuickPresetDownloads? focusDownloads;
  final Future<List<OfficialFocusBed>> Function() loadFocusBeds;
  final SaveOfficialFocusBed? saveFocusBed;

  @override
  State<_LinkedEditorPage> createState() => _LinkedEditorPageState();
}

class _LinkedEditorPageState extends State<_LinkedEditorPage> {
  late ReusableTimeline _graph = widget.initial;
  String? _error;
  final _random = math.Random.secure();

  String _id(String prefix) {
    String candidate;
    do {
      candidate =
          '$prefix-${List.generate(12, (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0')).join()}';
    } while (_graph.definitions.any((d) => d.id == candidate) ||
        _graph.placements.any((p) => p.id == candidate));
    return candidate;
  }

  void _set(ReusableTimeline graph) => setState(() {
    _graph = graph;
    _error = null;
  });

  ReusableBlockDefinition _definition(TimelinePlacement placement) =>
      _graph.definitions.singleWhere((d) => d.id == placement.definitionId);

  List<TimelinePlacement> _uses(String id) =>
      _graph.placements.where((p) => p.definitionId == id).toList();

  Future<bool> _confirm(String title, String body) async {
    final copy = ocfStrings(context);
    return await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: Text(title),
            content: Text(body),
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
        ) ==
        true;
  }

  Future<void> _editDefinition([ReusableBlockDefinition? existing]) async {
    final copy = ocfStrings(context);
    final uses = existing == null ? <TimelinePlacement>[] : _uses(existing.id);
    if (uses.length > 1 &&
        !await _confirm(
          copy.timelineLinkedEditContent,
          copy.timelineLinkedSharedEdit(uses.length),
        ))
      return;
    if (!mounted) return;
    final initial = existing?.materialize(
      uses.isNotEmpty
          ? TimelinePlacement(id:uses.first.id,definitionId:existing.id,
              fixedFrames:uses.first.fixedFrames,tailFrames:uses.first.tailFrames)
          : TimelinePlacement(
              id: 'content-preview',
              definitionId: existing.id,
              fixedFrames: 2,
            ),
    );
    final names = _graph.definitions.map((d) => d.title.toLowerCase()).toSet();
    var number = 1;
    while (names.contains(copy.segDefaultBlockName(number).toLowerCase()))
      number++;
    final result = await Navigator.of(context).push<_BlockEditResult>(
      MaterialPageRoute(
        builder: (_) => _SegmentEditor(
          initial: initial,
          blankName: existing?.title ?? copy.segDefaultBlockName(number),
          canAddToOrder: false,
          contentOnly: true,
          library: widget.library,
          media: widget.media,
          focusDownloads: widget.focusDownloads,
          loadFocusBeds: widget.loadFocusBeds,
          saveFocusBed: widget.saveFocusBed,
        ),
      ),
    );
    if (!mounted || result == null) return;
    final edited = ReusableBlockDefinition.fromSegment(
      existing?.id ?? _id('definition'),
      result.block,
    );
    if (edited.bedKey == null && uses.any((p) => p.overrideIntervalCue && p.intervalCue != null)) {
      setState(() => _error = IntervalCueWords(context).removeBedConflict);
      return;
    }
    _set(
      existing == null
          ? _graph.addDefinition(edited)
          : _graph.replaceDefinition(edited),
    );
  }

  Future<void> _copyPreset() async {
    final copy = ocfStrings(context);
    final preset = await showDialog<SessionSegment>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text(copy.timelineLinkedCopyPreset),
        children: [
          for (final item in widget.presets)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, item),
              child: Text(item.title),
            ),
        ],
      ),
    );
    if (!mounted || preset == null) return;
    // This is a deliberate independent copy of the existing saved content,
    // not a link inferred from its title or identical bytes.
    _set(
      _graph.addDefinition(
        ReusableBlockDefinition.fromSegment(_id('definition'), preset),
      ),
    );
  }

  Future<void> _timing(
    ReusableBlockDefinition definition, [
    TimelinePlacement? existing,
  ]) async {
    final previous = _uses(definition.id);
    final draft =
        existing ??
        TimelinePlacement(
          id: _id('placement'),
          definitionId: definition.id,
          fixedFrames: previous.isEmpty
              ? 60 * timelineRate
              : previous.first.fixedFrames,
          tailFrames: previous.isEmpty ? 0 : previous.first.tailFrames,
        );
    final chosen = await Navigator.of(context).push<TimelinePlacement>(
      MaterialPageRoute(
        builder: (_) => _PlacementTimingPage(
          initial: draft,
          definition: definition,
          media: widget.media,
          library:widget.library,
        ),
      ),
    );
    if (!mounted || chosen == null) return;
    _set(
      existing == null
          ? _graph.addPlacement(chosen)
          : _graph.replacePlacement(chosen),
    );
  }

  Future<void> _join(TimelinePlacement from, TimelinePlacement to) async {
    final old = _graph.joins
        .where((j) => j.key == (from.id, to.id))
        .firstOrNull;
    final selected = await Navigator.of(context).push<TimelinePlacementJoin>(
      MaterialPageRoute(
        builder: (_) => _PlacementJoinPage(
          initial: old ?? TimelinePlacementJoin(fromId: from.id, toId: to.id),
          fromTitle: _definition(from).title,
          toTitle: _definition(to).title,
        ),
      ),
    );
    if (!mounted || selected == null) return;
    _set(_graph.withJoin(selected));
  }

  Future<void> _move(int index, int to) async {
    final copy = ocfStrings(context);
    final ids = _graph.placements.map((p) => p.id).toList();
    ids.insert(to, ids.removeAt(index));
    final moved = _graph.reorder(ids);
    if (moved.removedJoins.isNotEmpty &&
        !await _confirm(
          copy.timelineLinkedOrderChange,
          copy.timelineLinkedRemoveJoins(moved.removedJoins.length),
        ))
      return;
    if (mounted) _set(moved.timeline);
  }

  Future<void> _remove(TimelinePlacement placement) async {
    final copy = ocfStrings(context);
    final removed = _graph.removePlacement(placement.id);
    if (removed.removedJoins.isNotEmpty &&
        !await _confirm(
          copy.timelineLinkedOrderChange,
          copy.timelineLinkedRemoveJoins(removed.removedJoins.length),
        ))
      return;
    if (mounted) _set(removed.timeline);
  }

  void _finish() {
    final copy = ocfStrings(context);
    try {
      final used = _graph.materializeBlocks().expand((b) => b.sources).toSet();
      // As with the existing timeline editor, allow a missing-media draft
      // to be saved. Playback/export will refuse until sources are restored.
      if (widget.media.keys.toSet().containsAll(used))
        _graph.compile(widget.media);
      Navigator.of(context).pop(_graph);
    } on FormatException catch (e) {
      setState(
        () => _error = _timelineError(
          copy,
          e.message,
          _graph.definitions.map((d) => d.title),
        ),
      );
    }
  }

  String _description(SessionSegment block, AppLocalizations copy) {
    try {
      return copy.timelineBlockDuration(
        _blockClock(block.resolveFrames(widget.media)),
      );
    } on FormatException catch (e) {
      return _timelineError(copy, e.message, [block.title]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(copy.timelineLinkedEditor),
        actions: const [AppHelpButton(AppHelpTopic.create)],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null)
                Semantics(liveRegion: true, child: Text(_error!)),
              FilledButton(
                onPressed: _finish,
                child: Text(copy.timelineLinkedKeep),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(copy.timelineLinkedHelp),
          Text(
            copy.timelineLinkedDefinitions,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: _graph.definitions.length >= timelineMaxBlocks
                    ? null
                    : () => _editDefinition(),
                child: Text(copy.timelineLinkedNewDefinition),
              ),
              if (widget.presets.isNotEmpty)
                OutlinedButton(
                  onPressed: _graph.definitions.length >= timelineMaxBlocks
                      ? null
                      : _copyPreset,
                  child: Text(copy.timelineLinkedCopyPreset),
                ),
            ],
          ),
          for (final definition in _graph.definitions)
            Card(
              key: ValueKey('definition-${definition.id}'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      definition.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(copy.timelineLinkedUses(_uses(definition.id).length)),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: () => _editDefinition(definition),
                          child: Text(copy.timelineLinkedEditContent),
                        ),
                        TextButton(
                          onPressed:
                              _graph.placements.length >= timelineMaxBlocks
                              ? null
                              : () => _timing(definition),
                          child: Text(copy.timelineLinkedAddOccurrence),
                        ),
                        TextButton(
                          onPressed: _uses(definition.id).isEmpty
                              ? () => _set(
                                  _graph.removeUnusedDefinition(definition.id),
                                )
                              : null,
                          child: Text(copy.timelineLinkedDeleteDefinition),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            copy.timelineOrder,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (_graph.placements.isEmpty) Text(copy.timelineNoBlocks),
          for (final (i, placement) in _graph.placements.indexed)
            Card(
              key: ValueKey('placement-${placement.id}'),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy.timelineNumberedBlock(
                        i + 1,
                        _definition(placement).title,
                      ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(_description(_graph.materializeBlocks()[i], copy)),
                    Text(
                      copy.timelineLinkedUses(
                        _uses(placement.definitionId).length,
                      ),
                    ),
                    Wrap(
                      spacing: 4,
                      children: [
                        IconButton(
                          onPressed: i > 0 ? () => _move(i, i - 1) : null,
                          tooltip: copy.timelineMoveUp(i + 1),
                          icon: const Icon(Icons.arrow_upward),
                        ),
                        IconButton(
                          onPressed: i + 1 < _graph.placements.length
                              ? () => _move(i, i + 1)
                              : null,
                          tooltip: copy.timelineMoveDown(i + 1),
                          icon: const Icon(Icons.arrow_downward),
                        ),
                        TextButton(
                          onPressed: () =>
                              _timing(_definition(placement), placement),
                          child: Text(copy.timelineLinkedEditTiming),
                        ),
                        TextButton(
                          onPressed:
                              _graph.definitions.length < timelineMaxBlocks &&
                                  _uses(placement.definitionId).length > 1
                              ? () => _set(
                                  _graph.cloneOccurrence(
                                    placement.id,
                                    _id('definition'),
                                  ),
                                )
                              : null,
                          child: Text(copy.timelineLinkedClone),
                        ),
                        IconButton(
                          onPressed: () => _remove(placement),
                          tooltip: copy.timelineRemoveBlock(i + 1),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                      ],
                    ),
                    if (i + 1 < _graph.placements.length) ...[
                      Text(
                        copy.timelineLinkedJoinTo(
                          _definition(_graph.placements[i + 1]).title,
                        ),
                      ),
                      if (_graph.joins
                              .where(
                                (j) =>
                                    j.key ==
                                    (placement.id, _graph.placements[i + 1].id),
                              )
                              .firstOrNull
                          case final edge?) ...[
                        if (edge.sweep) Text(copy.segSweep),
                        if (edge.userSweepDirection != null)
                          Text(copy.segUserSweep),
                        Text(
                          '${copy.timelineCueLabel}: ${switch (edge.cue) {
                            PlacementCue.inherit => copy.timelineLinkedInherit,
                            PlacementCue.none => copy.timelineCueOff,
                            PlacementCue.chime => copy.timelineCueChime,
                            PlacementCue.gong => copy.timelineCueGong,
                          }}',
                        ),
                        Text(
                          '${copy.timelineBedTransitionLabel}: ${switch (edge.fade) {
                            PlacementFade.inherit => copy.timelineLinkedInherit,
                            PlacementFade.auto => copy.timelineBedTransitionAuto,
                            PlacementFade.duration => copy.timelineBedTransitionDuration(edge.fadeFrames! / timelineRate),
                          }}',
                        ),
                      ],
                      OutlinedButton(
                        onPressed: () =>
                            _join(placement, _graph.placements[i + 1]),
                        child: Text(copy.timelineLinkedEditJoin),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PlacementTimingPage extends StatefulWidget {
  const _PlacementTimingPage({
    required this.initial,
    required this.definition,
    required this.media,
    required this.library,
  });
  final ManagedLibrary library;
  final TimelinePlacement initial;
  final ReusableBlockDefinition definition;
  final Map<String, LocalAudio> media;
  @override
  State<_PlacementTimingPage> createState() => _PlacementTimingPageState();
}

class _PlacementTimingPageState extends State<_PlacementTimingPage> {
  late bool _fit = widget.initial.fixedFrames == null;
  late bool _exit = widget.initial.exitSignalFrames != null;
  late bool _override=widget.initial.overrideIntervalCue;
  bool _cueImporting=false;
  Set<String>? _acceptedCueKeys;
  @override void initState(){
    super.initState();
    PersonalTakeIndex(widget.library.root).read().then((index){
      if(mounted)setState(()=>_acceptedCueKeys=index.values.toSet());
    }).catchError((Object _){ });
  }
  late IntervalFocusCue? _cue=widget.initial.overrideIntervalCue?widget.initial.intervalCue:widget.definition.intervalCue;
  late final _duration = TextEditingController(
    text: _seconds(widget.initial.fixedFrames ?? 60 * timelineRate),
  );
  late final _tail = TextEditingController(
    text: _seconds(widget.initial.tailFrames),
  );
  late final _exitDuration = TextEditingController(
    text: _seconds(widget.initial.exitSignalFrames ?? 30 * timelineRate),
  );
  String? _error;
  @override
  void dispose() {
    _duration.dispose();
    _tail.dispose();
    _exitDuration.dispose();
    super.dispose();
  }

  void _save() {
    final copy = ocfStrings(context);
    try {
      final placement = TimelinePlacement(
        id: widget.initial.id,
        definitionId: widget.initial.definitionId,
        fixedFrames: _fit ? null : _parseTime(_duration.text),
        tailFrames: _fit ? _parseTime(_tail.text) : 0,
        exitSignalFrames: _exit ? _parseTime(_exitDuration.text) : null,
        overrideIntervalCue:_override,intervalCue:_override?_cue:null,
      );
      final block = widget.definition.materialize(placement);
      if (widget.media.keys.toSet().containsAll(block.sources))
        block.resolveFrames(widget.media);
      Navigator.of(context).pop(placement);
    } on FormatException catch (e) {
      setState(
        () =>
            _error = _timelineError(copy, e.message, [widget.definition.title]),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(title: Text(copy.timelineLinkedEditTiming)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.definition.title),
          if(widget.definition.bedKey!=null)...[
            SwitchListTile(title:Text(IntervalCueWords(context).override),
              value:_override,onChanged:(v)=>setState((){_override=v;if(!v)_cue=widget.definition.intervalCue;})),
            if(_override) IntervalCueSettings(value:_cue,media:_acceptedCueKeys==null?const []:widget.media.values,
              acceptedTakeKeys:_acceptedCueKeys??const {},
              onChanged:(v)=>setState(()=>_cue=v),
              onImport:_acceptedCueKeys==null?null:()async{
                setState(()=>_cueImporting=true);
                try {
                  final item=await widget.library.pickAndImport(MediaRole.ambience);
                  if(item!=null&&mounted)setState(()=>widget.media[item.key]=item);
                  return item;
                }finally{if(mounted)setState(()=>_cueImporting=false);}
              }),
          ],
          SwitchListTile(
            title: Text(copy.segFit),
            subtitle: Text(copy.segFitHelp),
            value: _fit,
            onChanged: (v) => setState(() => _fit = v),
          ),
          if (_fit)
            televisionTextField(
              controller: _tail,
              decoration: InputDecoration(labelText: copy.segTail),
            )
          else
            televisionTextField(
              controller: _duration,
              decoration: InputDecoration(labelText: copy.segLength),
            ),
          SwitchListTile(
            title: Text(copy.segExit),
            subtitle: Text(copy.segExitHelp),
            value: _exit,
            onChanged: (v) => setState(() => _exit = v),
          ),
          if (_exit)
            televisionTextField(
              controller: _exitDuration,
              decoration: InputDecoration(
                labelText: copy.segExitDuration,
                helperText: copy.segExitExample,
              ),
            ),
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
          FilledButton(
            onPressed: _cueImporting?null:_save,
            child: Text(copy.timelineLinkedKeepTiming),
          ),
        ],
      ),
    );
  }
}

class _PlacementJoinPage extends StatefulWidget {
  const _PlacementJoinPage({
    required this.initial,
    required this.fromTitle,
    required this.toTitle,
  });
  final TimelinePlacementJoin initial;
  final String fromTitle, toTitle;
  @override
  State<_PlacementJoinPage> createState() => _PlacementJoinPageState();
}

class _PlacementJoinPageState extends State<_PlacementJoinPage> {
  late bool _sweep = widget.initial.sweep;
  late UserStereoSweep? _userSweep = widget.initial.userSweepDirection;
  late PlacementCue _cue = widget.initial.cue;
  late PlacementFade _fade = widget.initial.fade;
  late final _duration = TextEditingController(
    text: _seconds(widget.initial.fadeFrames ?? timelineRate),
  );
  String? _error;
  @override
  void dispose() {
    _duration.dispose();
    super.dispose();
  }

  void _save() {
    final copy = ocfStrings(context);
    try {
      final fadeFrames = _fade == PlacementFade.duration
          ? _parseTime(_duration.text)
          : null;
      if (fadeFrames != null &&
          (fadeFrames < timelineBedTransitionMinFrames ||
              fadeFrames > timelineBedTransitionMaxFrames)) {
        setState(() => _error = copy.timelineLinkedFadeRange);
        return;
      }
      Navigator.of(context).pop(
        TimelinePlacementJoin(
          fromId: widget.initial.fromId,
          toId: widget.initial.toId,
          sweep: _sweep,
          userSweepDirection: _userSweep,
          cue: _cue,
          fade: _fade,
          fadeFrames: fadeFrames,
        ),
      );
    } on FormatException catch (e) {
      setState(
        () => _error = _timelineError(copy, e.message, [
          widget.fromTitle,
          widget.toTitle,
        ]),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(title: Text(copy.timelineLinkedEditJoin)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('${widget.fromTitle} → ${widget.toTitle}'),
          SwitchListTile(
            title: Text(copy.segSweep),
            subtitle: Text(copy.segSweepHelp),
            value: _sweep,
            onChanged: (v) => setState(() {
              _sweep = v;
              if (v) _userSweep = null;
            }),
          ),
          DropdownButtonFormField<int>(
            key: const ValueKey('join-user-sweep'),
            isExpanded: true,
            initialValue: _userSweep == null ? 0 : _userSweep!.index + 1,
            decoration: InputDecoration(labelText: copy.segUserSweep),
            items: [
              DropdownMenuItem(value: 0, child: Text(copy.segUserSweepOff)),
              DropdownMenuItem(value: 1, child: Text(copy.segUserSweepUp)),
              DropdownMenuItem(value: 2, child: Text(copy.segUserSweepDown)),
            ],
            onChanged: (value) => setState(() {
              _userSweep = value == null || value == 0
                  ? null
                  : UserStereoSweep.values[value - 1];
              if (_userSweep != null) _sweep = false;
            }),
          ),
          Text(copy.segUserSweepHelp),
          DropdownButtonFormField<PlacementCue>(
            isExpanded: true,
            initialValue: _cue,
            decoration: InputDecoration(labelText: copy.timelineCueLabel),
            items: [
              DropdownMenuItem(
                value: PlacementCue.inherit,
                child: Text(copy.timelineLinkedInherit),
              ),
              DropdownMenuItem(
                value: PlacementCue.none,
                child: Text(copy.timelineCueOff),
              ),
              DropdownMenuItem(
                value: PlacementCue.chime,
                child: Text(copy.timelineCueChime),
              ),
              DropdownMenuItem(
                value: PlacementCue.gong,
                child: Text(copy.timelineCueGong),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _cue = v);
            },
          ),
          DropdownButtonFormField<PlacementFade>(
            isExpanded: true,
            initialValue: _fade,
            decoration: InputDecoration(
              labelText: copy.timelineBedTransitionLabel,
            ),
            items: [
              DropdownMenuItem(
                value: PlacementFade.inherit,
                child: Text(copy.timelineLinkedInherit),
              ),
              DropdownMenuItem(
                value: PlacementFade.auto,
                child: Text(copy.timelineBedTransitionAuto),
              ),
              DropdownMenuItem(
                value: PlacementFade.duration,
                child: Text(copy.timelineLinkedExplicitFade),
              ),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _fade = v);
            },
          ),
          if (_fade == PlacementFade.duration)
            televisionTextField(
              controller: _duration,
              decoration: InputDecoration(
                labelText: copy.timelineBedTransitionLabel,
                helperText: copy.timelineLinkedFadeRange,
              ),
            ),
          if (_error != null) Semantics(liveRegion: true, child: Text(_error!)),
          FilledButton(
            onPressed: _save,
            child: Text(copy.timelineLinkedKeepJoin),
          ),
        ],
      ),
    );
  }
}
