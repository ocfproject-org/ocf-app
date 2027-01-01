// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'custom_function_recipe.dart';
import 'custom_function_starter.dart';
import 'personal_takes.dart';

/// Caller-supplied UI strings. Integration must localize every key and the
/// exact shared section label; no generated locale output changes here.
enum CustomFunctionAuthoringText {
  pageTitle,
  notOfficial,
  name,
  description,
  opener,
  body,
  closer,
  cues,
  addCue,
  removeCue,
  cueRole,
  displayCue,
  spokenCue,
  pronunciation,
  usedIn,
  review,
  orderedSections,
  edit,
  save,
  share,
  saved,
  shared,
  invalidDraft,
  saveFailed,
  shareFailed,
  shareCancelled,
}

typedef CustomFunctionAuthoringCopy = String Function(
  CustomFunctionAuthoringText,
);
typedef CustomFunctionSectionLabel = String Function(String sectionId);

class _CueFields {
  _CueFields(this.id, {CustomFunctionCue? cue, Set<CustomFunctionSlot>? used})
    : role = TextEditingController(text: cue?.role),
      display = TextEditingController(text: cue?.display),
      spoken = TextEditingController(text: cue?.spoken),
      pronunciation = TextEditingController(text: cue?.pronunciation),
      used = used ?? <CustomFunctionSlot>{};

  final String id;
  final TextEditingController role, display, spoken, pronunciation;
  final Set<CustomFunctionSlot> used;

  CustomFunctionCue toCue() => CustomFunctionCue(
    id: id,
    role: role.text,
    display: display.text,
    spoken: spoken.text,
    pronunciation: pronunciation.text,
  );

  void dispose() {
    role.dispose();
    display.dispose();
    spoken.dispose();
    pronunciation.dispose();
  }
}

/// Standalone real authoring/review page. Its caller supplies persistence and
/// explicit file sharing after review. It does not touch Create navigation,
/// official library learning, recording or playback.
class CustomFunctionAuthoringPage extends StatefulWidget {
  const CustomFunctionAuthoringPage({
    super.key,
    required this.starter,
    required this.copy,
    required this.sectionLabel,
    required this.takeReadinessLabel,
    this.verifiedTakes = const <TakePrompt>{},
    required this.onSave,
    this.onShare,
    this.initial,
  });

  final CustomFunctionStarter starter;
  final CustomFunctionAuthoringCopy copy;
  final CustomFunctionSectionLabel sectionLabel;
  final String Function(int ready, int total) takeReadinessLabel;

  /// Exact identities backed by independently verified accepted media.
  final Set<TakePrompt> verifiedTakes;
  final Future<void> Function(CustomFunctionRecipe) onSave;

  /// True only when the caller actually completed the explicit export.
  /// A canceled file picker returns false and must not report success.
  final Future<bool> Function(String recipeJson)? onShare;
  final CustomFunctionRecipe? initial;

  @override
  State<CustomFunctionAuthoringPage> createState() =>
      _CustomFunctionAuthoringPageState();
}

class _CustomFunctionAuthoringPageState
    extends State<CustomFunctionAuthoringPage> {
  late final TextEditingController _title, _description;
  late final Map<CustomFunctionSlot, TextEditingController> _slots;
  final _cues = <_CueFields>[];
  int _nextCue = 1;
  CustomFunctionRecipe? _review, _committed;
  CustomFunctionAuthoringText? _status;
  bool _busy = false;

  String _word(CustomFunctionAuthoringText key) => widget.copy(key);

  CustomFunctionAuthoringText _slotKey(CustomFunctionSlot slot) =>
      switch (slot) {
        CustomFunctionSlot.opener => CustomFunctionAuthoringText.opener,
        CustomFunctionSlot.body => CustomFunctionAuthoringText.body,
        CustomFunctionSlot.closer => CustomFunctionAuthoringText.closer,
      };

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _title = TextEditingController(text: initial?.title);
    _description = TextEditingController(text: initial?.description);
    _slots = {
      for (final slot in CustomFunctionSlot.values)
        slot: TextEditingController(text: initial?.slots[slot]?.text),
    };
    if (initial != null) {
      for (final cue in initial.cues) {
        _cues.add(
          _CueFields(
            cue.id,
            cue: cue,
            used: {
              for (final slot in CustomFunctionSlot.values)
                if (initial.slots[slot]!.cueIds.contains(cue.id)) slot,
            },
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    for (final controller in _slots.values) {
      controller.dispose();
    }
    for (final cue in _cues) {
      cue.dispose();
    }
    super.dispose();
  }

  void _addCue() {
    if (_cues.length >= customFunctionCueLimit) return;
    String id;
    do {
      id = 'cue.custom-' + (_nextCue++).toString();
    } while (_cues.any((cue) => cue.id == id));
    setState(() => _cues.add(_CueFields(id)));
  }

  void _showReview() {
    try {
      final slots = {
        for (final slot in CustomFunctionSlot.values)
          slot: CustomFunctionWording(
            _slots[slot]!.text,
            _cues.where((cue) => cue.used.contains(slot)).map((cue) => cue.id),
          ),
      };
      final cues = _cues.map((cue) => cue.toCue()).toList();
      final recipe =
          (_committed ?? widget.initial)?.revise(
            title: _title.text,
            description: _description.text,
            slots: slots,
            cues: cues,
          ) ??
          CustomFunctionRecipe.create(
            title: _title.text,
            description: _description.text,
            template: widget.starter.ref,
            slots: slots,
            cues: cues,
          );
      widget.starter.materialize(recipe);
      setState(() {
        _review = recipe;
        _status = null;
      });
    } on FormatException {
      setState(() => _status = CustomFunctionAuthoringText.invalidDraft);
    }
  }

  Future<void> _commit({required bool share}) async {
    final recipe = _review;
    if (recipe == null || _busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      if (share) {
        if (!await widget.onShare!(recipe.encode())) {
          if (mounted) {
            setState(
              () => _status = CustomFunctionAuthoringText.shareCancelled,
            );
          }
          return;
        }
      } else {
        await widget.onSave(recipe);
      }
      if (mounted) {
        setState(() {
          _committed = recipe;
          _status = share
              ? CustomFunctionAuthoringText.shared
              : CustomFunctionAuthoringText.saved;
        });
      }
    } on Exception {
      if (mounted) {
        setState(
          () => _status = share
              ? CustomFunctionAuthoringText.shareFailed
              : CustomFunctionAuthoringText.saveFailed,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String id,
    TextEditingController controller,
    CustomFunctionAuthoringText key,
    int limit, {
    int? lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: televisionTextField(
      key: ValueKey(id),
      controller: controller,
      decoration: InputDecoration(labelText: _word(key)),
      maxLength: limit,
      maxLines: lines,
      minLines: lines == null ? 3 : 1,
    ),
  );

  Widget _cueEditor(_CueFields cue) => Card(
    key: ValueKey(cue.id),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _field(
            cue.id + '.role',
            cue.role,
            CustomFunctionAuthoringText.cueRole,
            80,
          ),
          _field(
            cue.id + '.display',
            cue.display,
            CustomFunctionAuthoringText.displayCue,
            160,
          ),
          _field(
            cue.id + '.spoken',
            cue.spoken,
            CustomFunctionAuthoringText.spokenCue,
            160,
          ),
          _field(
            cue.id + '.pronunciation',
            cue.pronunciation,
            CustomFunctionAuthoringText.pronunciation,
            160,
          ),
          Text(_word(CustomFunctionAuthoringText.usedIn)),
          for (final slot in CustomFunctionSlot.values)
            CheckboxListTile(
              key: ValueKey(cue.id + '.' + slot.name),
              title: Text(_word(_slotKey(slot))),
              value: cue.used.contains(slot),
              onChanged: (value) => setState(() {
                if (value == true) {
                  cue.used.add(slot);
                } else {
                  cue.used.remove(slot);
                }
              }),
            ),
          TextButton(
            onPressed: () {
              setState(() => _cues.remove(cue));
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => cue.dispose(),
              );
            },
            child: Text(_word(CustomFunctionAuthoringText.removeCue)),
          ),
        ],
      ),
    ),
  );

  List<Widget> _editor() => [
    _field('name', _title, CustomFunctionAuthoringText.name, 120),
    _field(
      'description',
      _description,
      CustomFunctionAuthoringText.description,
      4000,
      lines: null,
    ),
    for (final slot in CustomFunctionSlot.values)
      _field(
        'slot.' + slot.name,
        _slots[slot]!,
        _slotKey(slot),
        16000,
        lines: null,
      ),
    Text(_word(CustomFunctionAuthoringText.cues)),
    for (final cue in _cues) _cueEditor(cue),
    OutlinedButton(
      onPressed: _cues.length >= customFunctionCueLimit ? null : _addCue,
      child: Text(_word(CustomFunctionAuthoringText.addCue)),
    ),
    FilledButton(
      onPressed: _showReview,
      child: Text(_word(CustomFunctionAuthoringText.review)),
    ),
  ];

  List<Widget> _preview(CustomFunctionRecipe recipe) {
    final readiness = widget.starter.readiness(recipe, widget.verifiedTakes);
    return [
      Text(recipe.title),
      Text(widget.takeReadinessLabel(readiness.ready, readiness.total)),
      if (recipe.description.isNotEmpty) Text(recipe.description),
      Text(_word(CustomFunctionAuthoringText.orderedSections)),
      for (final id in widget.starter.sectionIds)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(widget.sectionLabel(id)),
        ),
      for (final slot in CustomFunctionSlot.values) ...[
        Text(_word(_slotKey(slot))),
        SelectableText(recipe.slots[slot]!.text),
        for (final id in recipe.slots[slot]!.cueIds)
          Text(recipe.cues.singleWhere((cue) => cue.id == id).display),
      ],
      for (final cue in recipe.cues) ...[
        Text(cue.role),
        Text(_word(CustomFunctionAuthoringText.displayCue)),
        SelectableText(cue.display),
        Text(_word(CustomFunctionAuthoringText.spokenCue)),
        SelectableText(cue.spoken),
        if (cue.pronunciation.isNotEmpty) ...[
          Text(_word(CustomFunctionAuthoringText.pronunciation)),
          SelectableText(cue.pronunciation),
        ],
      ],
      OutlinedButton(
        onPressed: _busy
            ? null
            : () => setState(() {
                _review = null;
                _status = null;
              }),
        child: Text(_word(CustomFunctionAuthoringText.edit)),
      ),
      FilledButton(
        onPressed: _busy ? null : () => _commit(share: false),
        child: Text(_word(CustomFunctionAuthoringText.save)),
      ),
      if (widget.onShare != null)
        OutlinedButton(
          onPressed: _busy ? null : () => _commit(share: true),
          child: Text(_word(CustomFunctionAuthoringText.share)),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_word(CustomFunctionAuthoringText.pageTitle))),
    body: SafeArea(
      child: SingleChildScrollView(
        key: ValueKey(_review == null ? 'editing' : 'reviewing'),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_word(CustomFunctionAuthoringText.notOfficial)),
            const SizedBox(height: 12),
            if (_review case final recipe?)
              ..._preview(recipe)
            else
              ..._editor(),
            if (_status case final status?)
              Semantics(liveRegion: true, child: Text(_word(status))),
          ],
        ),
      ),
    ),
  );
}
