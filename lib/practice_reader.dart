// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

import 'l10n/strings.dart';
import 'l10n/reality_check_strings.dart';

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'navigation_path.dart';
import 'reminder_schedule.dart';
import 'morning_routine_editor.dart';
import 'morning_cue_catalog.dart';
import 'web_backup.dart';
import 'listening_help.dart';
import 'reality_practice.dart';

enum PracticeReaderDestination {
  affirmations,
  morning,
  reality;

  String get title => switch (this) {
    affirmations => 'Affirmations',
    morning => 'My Morning',
    reality => 'Reality check',
  };

  String get route => 'practice/$name';

  static PracticeReaderDestination? fromAction(String action) =>
      switch (action) {
        'affirmations' => affirmations,
        'morning' => morning,
        'reality' || 'bedtime' => reality,
        _ => null,
      };
}

typedef PracticeCatalog = ({
  Map<String, String> categories,
  List<JsonObject> lines,
});

Future<PracticeCatalog> loadPracticeCatalog() async {
  final asset = await rootBundle.loadString(
    'assets/practice/affirmations.json',
  );
  final root = jsonDecode(asset) as JsonObject;
  if (root['schema'] != 1) throw const FormatException('Unexpected catalog.');
  return (
    categories: (root['categories'] as JsonObject).cast<String, String>(),
    lines: (root['lines'] as List).cast<JsonObject>(),
  );
}

typedef SaveAffirmation = Future<String> Function({
  String? id,
  required String text,
  required String category,
});

class PracticeReader extends StatefulWidget {
  const PracticeReader({
    super.key,
    required this.destination,
    required this.loadLibrary,
    required this.importBackup,
    this.loadCatalog = loadPracticeCatalog,
    this.openReminders,
    this.loadRealityCheck,
    this.loadRealitySelection,
    this.openRealitySettings,
    this.saveAffirmation,
    this.removeAffirmation,
    this.setFavorite,
    this.saveRoutine,
    this.saveRoutineWithAffirmations,
    this.loadCueChoices = loadMorningCues,
    this.recordAffirmations,
    this.morningPlayback,
    this.openAffirmationLibrary,
  });

  final PracticeReaderDestination destination;
  final Future<JsonObject> Function() loadLibrary;
  final Future<void> Function() importBackup;
  final Future<PracticeCatalog> Function() loadCatalog;
  final VoidCallback? openReminders;
  final Future<RealityCheckType> Function()? loadRealityCheck;
  final Future<RealitySelection?> Function()? loadRealitySelection;
  final Future<void> Function()? openRealitySettings;
  final SaveAffirmation? saveAffirmation;
  final Future<void> Function(String id)? removeAffirmation;
  final Future<void> Function(String id, bool enabled)? setFavorite;
  final SaveMorningRoutine? saveRoutine;
  final SaveMorningWithAffirmations? saveRoutineWithAffirmations;
  final LoadMorningCues loadCueChoices;
  final Future<void> Function({String? wording})? recordAffirmations;
  final Widget? morningPlayback;
  final Future<void> Function()? openAffirmationLibrary;

  @override
  State<PracticeReader> createState() => _PracticeReaderState();
}

enum _AffirmationFilter { browse, favorites, personal }

enum _AffirmationSort {
  recommended('Recommended'),
  category('Category'),
  alphabetical('A–Z'),
  reverse('Z–A');

  const _AffirmationSort(this.label);
  final String label;
}

String _categoryLabel(String category, Map<String, String> labels) =>
    labels[category] ??
    category
        .split('-')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');

class _PracticeReaderState extends State<PracticeReader> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  JsonObject? _library;
  PracticeCatalog? _catalog;
  bool _loading = true;
  RealityCheckType _selectedCheck = RealityCheckType.standard;
  RealitySelection? _realitySelection;
  bool _readFailed = false;
  bool _catalogFailed = false;
  var _loadGeneration = 0;
  String _query = '';
  final _search = TextEditingController();
  String? _category;
  var _filter = _AffirmationFilter.browse;
  var _sort = _AffirmationSort.recommended;
  String? _mutationStatus;
  bool _mutating = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Map<String, String> get _categoryLabels => {
    ...?_catalog?.categories,
    for (final row in _savedRows('custom'))
      if (_catalog?.categories.containsKey(row['category']) != true)
        row['category'] as String: _categoryLabel(
          row['category'] as String,
          {},
        ),
  };

  Future<void> _editAffirmation([JsonObject? row, bool copy = false]) async {
    final save = widget.saveAffirmation;
    final labels = _categoryLabels;
    if (save == null || labels.isEmpty || _mutating) return;
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _AffirmationEditor(
        labels: labels,
        initial: copy && row != null ? ({...row}..remove('id')) : row,
        save: save,
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      _category = null;
      _filter = _AffirmationFilter.personal;
      _query = '';
      _search.clear();
      _mutationStatus = row == null || copy
          ? _s.practiceReaderAdded
          : _s.practiceReaderUpdated;
    });
    await _load();
  }

  Future<void> _setFavorite(String id, bool value) async {
    final save = widget.setFavorite;
    if (save == null || _mutating) return;
    setState(() => _mutating = true);
    try {
      await save(id, value);
      if (mounted) await _load();
    } catch (_) {
      if (mounted)
        setState(() => _mutationStatus = _s.practiceReaderFavoriteError);
    } finally {
      if (mounted) setState(() => _mutating = false);
    }
  }

  Future<void> _deleteAffirmation(String id) async {
    final remove = widget.removeAffirmation;
    if (remove == null || _mutating) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_s.practiceReaderDeleteConfirm),
        content: Text(_s.practiceReaderDeleteExplanation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_s.practiceReaderDelete),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _mutating = true);
    try {
      await remove(id);
      if (!mounted) return;
      setState(() => _mutationStatus = _s.practiceReaderDeleted);
      await _load();
    } catch (_) {
      if (mounted)
        setState(() => _mutationStatus = _s.practiceReaderDeleteError);
    } finally {
      if (mounted) setState(() => _mutating = false);
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.destination == PracticeReaderDestination.reality) {
      _loading = false;
      _loadRealityCheck();
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    setState(() {
      _loading = true;
      _readFailed = false;
      _catalogFailed = false;
    });
    Future<void> loadLibrary() async {
      try {
        final library = await widget.loadLibrary();
        if (mounted && generation == _loadGeneration) {
          setState(() => _library = library);
        }
      } catch (_) {
        if (mounted && generation == _loadGeneration) {
          setState(() => _readFailed = true);
        }
      }
    }

    Future<void> loadCatalog() async {
      try {
        final catalog = await widget.loadCatalog();
        if (mounted && generation == _loadGeneration) {
          setState(() => _catalog = catalog);
        }
      } catch (_) {
        if (mounted && generation == _loadGeneration) {
          setState(() => _catalogFailed = true);
        }
      }
    }

    await Future.wait([loadLibrary(), loadCatalog()]);
    if (mounted && generation == _loadGeneration) {
      setState(() => _loading = false);
    }
  }

  List<JsonObject> _savedRows(String key) =>
      (_library?[key] as List?)?.whereType<JsonObject>().toList() ?? [];

  Future<void> _import() async {
    await widget.importBackup();
    if (mounted) await _load();
  }

  Widget _importButton() => OutlinedButton.icon(
    onPressed: _loading ? null : _import,
    icon: const Icon(Icons.file_open_outlined),
    label: Text(_s.importWebsiteBackup),
  );

  Widget _header(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      NavigationPath(['Play', widget.destination.title]),
      if (widget.openReminders case final action?)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: action,
            icon: const Icon(Icons.notifications_outlined),
            label: Text(_s.practiceReminders),
          ),
        ),
      if (_readFailed) Text(_s.practiceReaderSavedOpenError),
      if (_catalogFailed) Text(_s.practiceReaderCatalogOpenError),
      if (_readFailed || _catalogFailed)
        TextButton(onPressed: _load, child: Text(_s.sharedVoiceSetupRetry)),
      if (_loading)
        LinearProgressIndicator(semanticsLabel: _s.practiceReaderLoading),
    ],
  );

  Widget _affirmations(BuildContext context) {
    final saved = _savedRows('custom');
    final favorites =
        (_library?['favorites'] as List?)?.whereType<String>().toSet() ??
        <String>{};
    final catalog = _catalog;
    final labels = _categoryLabels;
    String label(String category) => _categoryLabel(category, labels);
    final usableCategory = labels.containsKey(_category) ? _category : null;
    final categories = labels.keys.toList()
      ..sort(
        (a, b) => label(a).toLowerCase().compareTo(label(b).toLowerCase()),
      );
    final allPublic = catalog?.lines ?? <JsonObject>[];
    final public = _filter == _AffirmationFilter.favorites
        ? allPublic.where((row) => favorites.contains(row['id']))
        : allPublic.where((row) => row['archived'] != true);
    final rows =
        <JsonObject>[
          if (_filter != _AffirmationFilter.personal) ...public,
          ...saved.where(
            (row) =>
                _filter != _AffirmationFilter.favorites ||
                favorites.contains(row['id']),
          ),
        ].where((row) {
          final category = row['category'] as String;
          if (usableCategory != null && category != usableCategory)
            return false;
          return _query.isEmpty ||
              '${row['text']} ${label(category)}'.toLowerCase().contains(
                _query,
              );
        }).toList();
    if (_sort != _AffirmationSort.recommended) {
      rows.sort((a, b) {
        if (_sort == _AffirmationSort.category) {
          final group = label(a['category'] as String)
              .toLowerCase()
              .compareTo(label(b['category'] as String).toLowerCase());
          if (group != 0) return group;
        }
        final text = (a['text'] as String).toLowerCase().compareTo(
          (b['text'] as String).toLowerCase(),
        );
        if (text == 0) return (a['id'] as String).compareTo(b['id'] as String);
        return _sort == _AffirmationSort.reverse ? -text : text;
      });
    }
    final known = {...allPublic, ...saved}.map((row) => row['id']).toSet();
    final unresolved = favorites.where((id) => !known.contains(id)).length;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _header(context),
                Text(_s.practiceReaderEditHelp),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    if (widget.saveAffirmation != null)
                      FilledButton.icon(
                        onPressed:
                            _loading ||
                                _mutating ||
                                _readFailed ||
                                labels.isEmpty
                            ? null
                            : () => _editAffirmation(),
                        icon: const Icon(Icons.add),
                        label: Text(_s.practiceReaderAdd),
                      ),
                    if (widget.recordAffirmations case final record?)
                      OutlinedButton.icon(
                        onPressed: () => record(),
                        icon: const Icon(Icons.mic_none),
                        label: Text(_s.practiceReaderRecordTrack),
                      ),
                    _importButton(),
                  ],
                ),
                if (_mutationStatus case final status?)
                  Semantics(liveRegion: true, child: Text(status)),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  decoration: InputDecoration(
                    labelText: _s.practiceReaderSearch,
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final (filter, label) in [
                      (_AffirmationFilter.browse, _s.practiceReaderBrowse),
                      (_AffirmationFilter.favorites, _s.browseFavorites),
                      (_AffirmationFilter.personal, _s.practiceReaderPersonal),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: _filter == filter,
                        onSelected: (_) => setState(() => _filter = filter),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                LayoutBuilder(
                  builder: (context, bounds) {
                    final wide =
                        bounds.maxWidth >= 540 &&
                        MediaQuery.textScalerOf(context).scale(16) < 25;
                    final fieldWidth = wide
                        ? (bounds.maxWidth - 12) / 2
                        : bounds.maxWidth;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        SizedBox(
                          width: fieldWidth,
                          child: DropdownButtonFormField<String>(
                            key: ValueKey((
                              'affirmation-category',
                              usableCategory,
                            )),
                            initialValue: usableCategory ?? '',
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: _s.practiceReaderCategory,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: '',
                                child: Text(_s.practiceReaderAllCategories),
                              ),
                              for (final category in categories)
                                DropdownMenuItem(
                                  value: category,
                                  child: Text(label(category)),
                                ),
                            ],
                            onChanged: categories.isEmpty
                                ? null
                                : (value) => setState(
                                    () =>
                                        _category = value == '' ? null : value,
                                  ),
                          ),
                        ),
                        SizedBox(
                          width: fieldWidth,
                          child: DropdownButtonFormField<_AffirmationSort>(
                            initialValue: _sort,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: _s.practiceReaderSort,
                            ),
                            items: [
                              for (final sort in _AffirmationSort.values)
                                DropdownMenuItem(
                                  value: sort,
                                  child: Text(sort.label),
                                ),
                            ],
                            onChanged: (value) =>
                                setState(() => _sort = value ?? _sort),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                if (_filter == _AffirmationFilter.favorites && unresolved > 0)
                  Text(_s.practiceReaderUnresolved((unresolved).toString())),
                if (!_loading && rows.isEmpty)
                  Text(
                    (_query.isNotEmpty || usableCategory != null)
                        ? _s.practiceReaderNoMatching
                        : switch (_filter) {
                            _AffirmationFilter.favorites =>
                              _s.practiceReaderNoFavorites,
                            _AffirmationFilter.personal =>
                              _s.practiceReaderNoPersonal,
                            _AffirmationFilter.browse => _s.practiceReaderNone,
                          },
                  ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          sliver: SliverList.builder(
            itemCount: rows.length,
            itemBuilder: (context, index) {
              final row = rows[index];
              final category = row['category'] as String;
              final id = row['id'] as String;
              final editable =
                  id.startsWith('custom:') && widget.saveAffirmation != null;
              final copyable = !editable && widget.saveAffirmation != null;
              final favorite = favorites.contains(id);
              return Card(
                key: ValueKey(id),
                child: ListTile(
                  title: SelectableText(row['text'] as String),
                  subtitle: Text(
                    '${label(category)}'
                    '${favorites.contains(id) ? ' · Favorite' : ''}',
                  ),
                  trailing: editable || copyable || widget.setFavorite != null
                      ? PopupMenuButton<String>(
                          enabled: !_mutating && !_loading && !_readFailed,
                          tooltip: editable
                              ? _s.practiceReaderPersonalOptions
                              : _s.practiceReaderOptions,
                          onSelected: (value) {
                            if (value == 'edit') _editAffirmation(row);
                            if (value == 'copy') _editAffirmation(row, true);
                            if (value == 'favorite')
                              _setFavorite(id, !favorite);
                            if (value == 'delete') _deleteAffirmation(id);
                            if (value == 'record') {
                              widget.recordAffirmations?.call(
                                wording: row['text'] as String,
                              );
                            }
                          },
                          itemBuilder: (_) => [
                            if (editable)
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(_s.practiceReaderEdit),
                              ),
                            if (copyable)
                              PopupMenuItem(
                                value: 'copy',
                                child: Text(_s.practiceReaderMakeCopy),
                              ),
                            if (widget.setFavorite != null)
                              PopupMenuItem(
                                value: 'favorite',
                                child: Text(
                                  favorite
                                      ? _s.practiceReaderRemoveFavorite
                                      : _s.practiceReaderAddFavorite,
                                ),
                              ),
                            if (widget.recordAffirmations != null)
                              PopupMenuItem(
                                value: 'record',
                                child: Text(_s.practiceReaderRecordThis),
                              ),
                            if (editable && widget.removeAffirmation != null)
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(_s.practiceReaderDelete),
                              ),
                          ],
                        )
                      : null,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  ({String text, String label}) _cue(JsonObject row) {
    return switch (row['kind']) {
      'function' => (
        text: _guideCue(row) ?? _s.practiceReaderUnavailableCue,
        label: row['subject']?.toString() ?? _s.practiceReaderOcfFunction,
      ),
      'hplus' => (
        text: row['text']?.toString() ?? _s.practiceReaderUnavailableCue,
        label: _s.webBackupHistoricalHumanPlus,
      ),
      _ => (text: row['text']?.toString() ?? '', label: _s.webBackupCustomCue),
    };
  }

  String? _guideCue(JsonObject row) {
    final guide = row['guide'];
    if (guide is! JsonObject) return null;
    final snapshot = guide['snapshot'];
    if (snapshot is! JsonObject) return null;
    final fields = snapshot['fields'];
    final command = row['command'];
    if (fields is! JsonObject || command is! String) return null;
    return fields['command.$command.spoken_cue'] as String?;
  }

  Widget _morning(BuildContext context) {
    final rows = _savedRows('routine');
    final favorites =
        (_library?['favorites'] as List?)?.whereType<String>().toSet() ??
        <String>{};
    final personal = _savedRows('custom');
    final catalog = _catalog?.lines ?? <JsonObject>[];
    final all = <String, JsonObject>{
      for (final row in [...catalog, ...personal]) row['id'] as String: row,
    };
    final ordered = nativeMorningAffirmations(_library ?? {});
    final selected =
        ordered ??
        [
          for (final id in all.keys)
            if (favorites.contains(id)) id,
          for (final id in favorites)
            if (!all.containsKey(id)) id,
        ];
    final affirmations = selected
        .map((id) => all[id])
        .whereType<JsonObject>()
        .toList();
    final leading = <Widget>[
      _header(context),
      Text(_s.practiceReaderMorningIntro),
      if (widget.saveRoutine case final save?)
        OutlinedButton.icon(
          onPressed: _loading || _readFailed
              ? null
              : () async {
                  final changed = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => MorningRoutineEditor(
                        initial: rows,
                        save: save,
                        saveWithAffirmations:
                            widget.saveRoutineWithAffirmations,
                        affirmationBaseline: ordered,
                        initialAffirmations: selected,
                        affirmations: {
                          for (final row in [...personal, ...catalog])
                            if (row['archived'] != true ||
                                favorites.contains(row['id']) ||
                                selected.contains(row['id']))
                              row['id'] as String: row['text'] as String,
                        },
                        cue: _cue,
                        loadChoices: () =>
                            widget.loadCueChoices(_library ?? {}),
                      ),
                    ),
                  );
                  if (mounted && changed == true) await _load();
                },
          icon: const Icon(Icons.edit_outlined),
          label: Text(_s.practiceReaderEditRoutine),
        ),
      _importButton(),
      if (widget.morningPlayback case final playback?) ...[
        const SizedBox(height: 16),
        playback,
      ],
      const SizedBox(height: 12),
      if (!_loading && rows.isEmpty)
        Text(
          widget.saveRoutine == null
              ? _s.practiceReaderNoRoutineReadOnly
              : _s.practiceReaderNoRoutine,
        ),
      for (final (index, row) in rows.indexed)
        Card(
          child: ListTile(
            title: SelectableText(_cue(row).text),
            subtitle: Text('${index + 1}. ${_cue(row).label}'),
          ),
        ),
      const SizedBox(height: 24),
      Semantics(
        header: true,
        child: Text(
          _s.practiceReaderMorningAffirmations,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      if (!_loading && !_readFailed && !_catalogFailed && affirmations.isEmpty)
        Text(
          widget.saveRoutineWithAffirmations == null
              ? _s.practiceReaderFavoriteHelp
              : _s.practiceReaderChooseRoutineHelp,
        ),
      if (widget.openAffirmationLibrary case final open?)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: _loading
                ? null
                : () async {
                    await open();
                    if (mounted) await _load();
                  },
            child: Text(_s.practiceReaderOpenAffirmations),
          ),
        ),
    ];
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      itemCount: leading.length + affirmations.length,
      itemBuilder: (context, index) {
        if (index < leading.length) return leading[index];
        final row = affirmations[index - leading.length];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SelectableText(
              row['text'] as String,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        );
      },
    );
  }

  Future<void> _loadRealityCheck() async {
    try {
      final type = await widget.loadRealityCheck?.call();
      final selection = await widget.loadRealitySelection?.call();
      if (mounted) {
        setState(() {
          if (type != null) _selectedCheck = type;
          _realitySelection = selection;
        });
      }
    } catch (_) {
      // A failed settings read still leaves a usable, safe practice guide.
    }
  }

  Widget _reality(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    children: [
      _header(context),
      Text(
        _s.practiceReaderDreaming,
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 12),
      Text(_s.practiceReaderDreamCheckSafety),
      const SizedBox(height: 12),
      if (_realitySelection case final selection?)
        for (final id in selection.ids)
          Card(
            child: ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text(
                selectedRealityCheckLabel(ocfStrings(context), selection, id),
              ),
              subtitle: Text(
                selectedRealityCheckPreview(ocfStrings(context), selection, [
                  id,
                ]),
              ),
            ),
          )
      else
        Card(
          child: ListTile(
            leading: const Icon(Icons.check_circle_outline),
            title: Text(
              realityCheckCopy(ocfStrings(context), _selectedCheck).label,
            ),
            subtitle: Text(
              realityCheckCopy(ocfStrings(context), _selectedCheck).prompt,
            ),
          ),
        ),
      if (widget.openRealitySettings case final open?)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: () async {
              await open();
              if (mounted) await _loadRealityCheck();
            },
            icon: const Icon(Icons.notifications_outlined),
            label: Text(_s.practiceReaderChooseCheck),
          ),
        ),
      const SizedBox(height: 12),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(_s.practiceReaderHabit),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (title, tip) in const [
            (realityHabitHeading, realityHabitTip),
            (realityFlightHeading, realityFlightTip),
            (realityNightmareHeading, realityNightmareTip),
          ])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(title),
              subtitle: Text(tip),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Text(
        _s.practiceReaderOtherChecks,
        style: Theme.of(context).textTheme.titleMedium,
      ),
      for (final check in RealityCheckType.values.where(
        (type) =>
            _realitySelection?.ids.contains(type.name) != true &&
            (_realitySelection != null || type != _selectedCheck),
      ))
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(realityCheckCopy(ocfStrings(context), check).label),
          subtitle: Text(realityCheckCopy(ocfStrings(context), check).prompt),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: NamedPageBack(_s.reminderBack),
      title: Text(widget.destination.title),
      actions: [
        AppHelpButton(
          widget.destination == PracticeReaderDestination.reality
              ? AppHelpTopic.reality
              : AppHelpTopic.practice,
        ),
      ],
    ),
    body: SafeArea(
      top: false,
      child: switch (widget.destination) {
        PracticeReaderDestination.affirmations => _affirmations(context),
        PracticeReaderDestination.morning => _morning(context),
        PracticeReaderDestination.reality => _reality(context),
      },
    ),
  );
}

class _AffirmationEditor extends StatefulWidget {
  const _AffirmationEditor({
    required this.labels,
    required this.initial,
    required this.save,
  });
  final Map<String, String> labels;
  final JsonObject? initial;
  final SaveAffirmation save;
  @override
  State<_AffirmationEditor> createState() => _AffirmationEditorState();
}

class _AffirmationEditorState extends State<_AffirmationEditor> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  late final _text = TextEditingController(
    text: widget.initial?['text'] as String?,
  );
  late String _category =
      (widget.initial?['category'] as String?) ??
      (widget.labels.containsKey('calm') ? 'calm' : widget.labels.keys.first);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final value = _text.text.trim();
    if (value.isEmpty) {
      setState(() => _error = _s.practiceReaderAffirmationRequired);
      return;
    }
    if (value.length > 500) {
      setState(() => _error = _s.practiceReaderAffirmationLength);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.save(
        id: widget.initial?['id'] as String?,
        text: value,
        category: _category,
      );
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.of(context).pop(saved);
    } on FormatException catch (error) {
      if (mounted)
        setState(() {
          _saving = false;
          _error = error.message;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _saving = false;
          _error = _s.practiceReaderSaveError;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.labels.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        scrollable: true,
        title: Text(
          widget.initial?['id'] == null
              ? _s.practiceReaderNewAffirmation
              : _s.practiceReaderEdit,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_s.practiceReaderPrivateWords),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              enabled: !_saving,
              minLines: 2,
              maxLines: 5,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: _s.practiceReaderYourAffirmation,
              ),
            ),
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _s.practiceReaderAffirmationCategory,
              ),
              items: [
                for (final category in categories)
                  DropdownMenuItem(
                    value: category.key,
                    child: Text(category.value),
                  ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _category = value ?? _category),
            ),
            if (_error case final error?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Semantics(liveRegion: true, child: Text(error)),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: Text(_s.cancel),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _saving ? _s.practiceReaderSaving : _s.practiceReaderSave,
            ),
          ),
        ],
      ),
    );
  }
}
