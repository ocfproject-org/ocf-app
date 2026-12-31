// SPDX-License-Identifier: Apache-2.0
import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'tv_presentation.dart';

import 'function_cue_style.dart';
import 'l10n/practice_boundary_copy.dart';
import 'l10n/strings.dart';
import 'web_backup.dart';
import 'morning_cue_catalog.dart';
import 'morning_cue_picker.dart';
import 'web_backup_store.dart';

typedef SaveMorningRoutine = Future<void> Function(
  List<JsonObject> baseline,
  List<JsonObject> draft,
);

typedef SaveMorningWithAffirmations = Future<void> Function(
  List<JsonObject> baseline,
  List<JsonObject> draft, {
  List<String>? affirmationBaseline,
  List<String>? affirmationDraft,
});

class MorningRoutineEditor extends StatefulWidget {
  const MorningRoutineEditor({
    super.key,
    required this.initial,
    required this.save,
    required this.cue,
    this.loadChoices,
    this.cueKey = morningChoiceKey,
    this.saveWithAffirmations,
    this.affirmationBaseline,
    this.initialAffirmations = const [],
    this.affirmations = const {},
  });

  final List<JsonObject> initial;
  final SaveMorningRoutine save;
  final SaveMorningWithAffirmations? saveWithAffirmations;
  final List<String>? affirmationBaseline;
  final List<String> initialAffirmations;
  final Map<String, String> affirmations;
  final Future<List<MorningCueChoice>> Function()? loadChoices;
  final ({String text, String label}) Function(JsonObject) cue;
  final String? Function(JsonObject) cueKey;

  @override
  State<MorningRoutineEditor> createState() => _MorningRoutineEditorState();
}

class _MorningRoutineEditorState extends State<MorningRoutineEditor> {
  late final _rows = widget.initial.map((row) => {...row}).toList();
  late final _affirmations = [...widget.initialAffirmations];
  bool _saving = false;

  Future<void> _chooseAffirmations() async {
    final choices = {...widget.affirmations};
    for (final id in _affirmations) {
      choices.remove(id);
    }
    final selected = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => _MorningAffirmationPicker(
          choices: choices,
          remaining: 3500 - _affirmations.length,
        ),
      ),
    );
    if (mounted && selected != null) {
      setState(() => _affirmations.addAll(selected));
    }
  }

  String? _error;

  Future<void> _editCue([int? index]) async {
    var text = index == null ? '' : _rows[index]['text'] as String;
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(
          index == null
              ? ocfStrings(context).mrAddCue
              : ocfStrings(context).mrEditCue,
        ),
        content: televisionTextFormField(
          initialValue: text,
          maxLength: 500,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(labelText: ocfStrings(context).mrCueText),
          onChanged: (value) => text = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(ocfStrings(context).prCancel),
          ),
          FilledButton(
            onPressed: () {
              final clean = text.trim();
              if (clean.isNotEmpty) Navigator.pop(context, clean);
            },
            child: Text(ocfStrings(context).mrKeepCue),
          ),
        ],
      ),
    );
    if (!mounted || value == null) return;
    setState(() {
      if (index == null) {
        _rows.add({'id': newPracticeUuid(), 'kind': 'custom', 'text': value});
      } else {
        _rows[index] = {..._rows[index], 'text': value};
      }
    });
  }

  Future<void> _chooseCue() async {
    final load = widget.loadChoices;
    if (load == null) return;
    final existing = _rows.map(widget.cueKey).whereType<String>().toSet();
    final choice = await Navigator.of(context).push<MorningCueChoice>(
      MaterialPageRoute(
        builder: (_) => MorningCuePicker(load: load, existing: existing, choiceKey: widget.cueKey),
      ),
    );
    if (!mounted || choice == null) return;
    setState(() => _rows.add(newMorningCue(choice)));
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final save = widget.saveWithAffirmations;
      if (save == null) {
        await widget.save(widget.initial, _rows);
      } else {
        await save(
          widget.initial,
          _rows,
          affirmationBaseline: widget.affirmationBaseline,
          affirmationDraft:
              canonical(_affirmations) == canonical(widget.initialAffirmations)
              ? null
              : _affirmations,
        );
      }
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.pop(context, true);
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = morningRoutineError(ocfStrings(context), error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = ocfStrings(context).mrSaveError;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(title: Text(ocfStrings(context).prEditMorning)),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (widget.loadChoices != null)
                OutlinedButton.icon(
                  onPressed: _saving || _rows.length >= 50 ? null : _chooseCue,
                  icon: const Icon(Icons.list),
                  label: Text(ocfStrings(context).mrChooseCue),
                ),
              OutlinedButton.icon(
                onPressed: _saving || _rows.length >= 50
                    ? null
                    : () => _editCue(),
                icon: const Icon(Icons.add),
                label: Text(ocfStrings(context).mrAddCue),
              ),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: Text(
                  _saving
                      ? ocfStrings(context).prSaving
                      : ocfStrings(context).mrSave,
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(ocfStrings(context).mrReorderHelp),
            if (_error case final error?)
              Semantics(liveRegion: true, child: Text(error)),
            for (final (index, row) in _rows.indexed)
              Card(
                key: ValueKey(row['id']),
                child: ListTile(
                  title: Text(
                    widget.cue(row).text,
                    style: functionCueStyle(context),
                  ),
                  subtitle: Text('${index + 1}. ${widget.cue(row).label}'),
                  trailing: _orderActions(
                    wording: widget.cue(row).text,
                    index: index,
                    count: _rows.length,
                    move: (delta) => _move(_rows, index, delta),
                    menu: PopupMenuButton<String>(
                      tooltip: ocfStrings(context)
                          .mrOptionsFor(widget.cue(row).text),
                      enabled: !_saving,
                      onSelected: (action) {
                        if (action == 'edit') {
                          _editCue(index);
                        } else {
                          setState(() => _rows.removeAt(index));
                        }
                      },
                      itemBuilder: (_) => [
                        if (row['kind'] == 'custom')
                          PopupMenuItem(
                            value: 'edit',
                            child: Text(ocfStrings(context).mrEditShort),
                          ),
                        PopupMenuItem(
                          value: 'remove',
                          child: Text(ocfStrings(context).mrRemove),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            if (widget.saveWithAffirmations != null) ...[
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text(
                  ocfStrings(context).prMorningAffirmations,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Text(ocfStrings(context).mrAffirmationHelp),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _saving || _affirmations.length >= 3500
                      ? null
                      : _chooseAffirmations,
                  icon: const Icon(Icons.add),
                  label: Text(ocfStrings(context).mrAddAffirmations),
                ),
              ),
              for (final (index, id) in _affirmations.indexed)
                _affirmationCard(index, id),
            ],
          ],
        ),
      ),
    ),
  );

  Widget _affirmationCard(int index, String id) {
    final wording =
        widget.affirmations[id] ?? ocfStrings(context).mrUnavailable;
    return Card(
      key: ValueKey('affirmation:$id'),
      child: ListTile(
        title: Text(wording),
        subtitle: Text(ocfStrings(context).mrAffirmationOrdinal(index + 1)),
        trailing: _orderActions(
          wording: wording,
          index: index,
          count: _affirmations.length,
          move: (delta) => _move(_affirmations, index, delta),
          menu: PopupMenuButton<String>(
            tooltip: ocfStrings(context).mrOptionsFor(wording),
            enabled: !_saving,
            onSelected: (_) => setState(() => _affirmations.removeAt(index)),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'remove',
                child: Text(ocfStrings(context).mrRemove),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _move<T>(List<T> items, int index, int delta) {
    setState(() {
      final item = items.removeAt(index);
      items.insert(index + delta, item);
    });
  }

  Widget _orderActions({
    required String wording,
    required int index,
    required int count,
    required ValueChanged<int> move,
    required Widget menu,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: ocfStrings(context).mrMoveUp(wording),
        onPressed: _saving || index == 0 ? null : () => move(-1),
        icon: const Icon(Icons.arrow_upward),
      ),
      IconButton(
        tooltip: ocfStrings(context).mrMoveDown(wording),
        onPressed: _saving || index + 1 >= count ? null : () => move(1),
        icon: const Icon(Icons.arrow_downward),
      ),
      menu,
    ],
  );
}

class _MorningAffirmationPicker extends StatefulWidget {
  const _MorningAffirmationPicker({
    required this.choices,
    required this.remaining,
  });
  final Map<String, String> choices;
  final int remaining;

  @override
  State<_MorningAffirmationPicker> createState() =>
      _MorningAffirmationPickerState();
}

class _MorningAffirmationPickerState extends State<_MorningAffirmationPicker> {
  final _selected = <String>{};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final rows = widget.choices.entries
        .where((row) => row.value.toLowerCase().contains(_query))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(ocfStrings(context).mrChooseAffirmations)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TelevisionSearchField(
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                decoration: InputDecoration(
                  labelText: ocfStrings(context).prSearch,
                ),
              ),
            ),
            Expanded(
              child: rows.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(ocfStrings(context).mrNoMore),
                    )
                  : ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, index) {
                        final row = rows[index];
                        final isSelected = _selected.contains(row.key);
                        return CheckboxListTile(
                          title: Text(row.value),
                          value: isSelected,
                          onChanged:
                              !isSelected &&
                                  _selected.length >= widget.remaining
                              ? null
                              : (value) => setState(() {
                                  if (value == true) {
                                    _selected.add(row.key);
                                  } else {
                                    _selected.remove(row.key);
                                  }
                                }),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.pop(context, _selected.toList()),
            child: Text(ocfStrings(context).mrAddSelected(_selected.length)),
          ),
        ),
      ),
    );
  }
}
