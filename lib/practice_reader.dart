// SPDX-License-Identifier: Apache-2.0
import 'l10n/strings.dart';
import 'l10n/reality_check_strings.dart';
import 'l10n/practice_boundary_copy.dart';

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'tv_presentation.dart';

import 'function_cue_style.dart';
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

Future<PracticeCatalog> loadPracticeCatalog({
  Locale? locale,
  AssetBundle? bundle,
}) async {
  final assets = bundle ?? rootBundle;
  final asset = await assets.loadString('assets/practice/affirmations.json');
  final root = jsonDecode(asset) as JsonObject;
  if (root['schema'] != 1) throw const FormatException('Unexpected catalog.');
  final canonical = (
    categories: (root['categories'] as JsonObject).cast<String, String>(),
    lines: (root['lines'] as List).cast<JsonObject>(),
  );
  final tag = switch (locale) {
    Locale(languageCode: 'es') => 'es',
    Locale(languageCode: 'pt', countryCode: 'BR') => 'pt-BR',
    Locale(languageCode: 'fr') => 'fr',
    Locale(languageCode: 'zh', scriptCode: 'Hans') => 'zh-Hans',
    _ => null,
  };
  if (tag == null) return canonical;
  final localized = jsonDecode(
    await assets.loadString('assets/practice/affirmations-$tag.json'),
  ) as JsonObject;
  if (root['sourceSha256'] is! String ||
      localized['sourceSha256'] != root['sourceSha256']) {
    throw const FormatException('Affirmation translation source has changed.');
  }
  return projectPracticeAffirmationLocale(canonical, localized, localeTag: tag);
}

/// Apply an offline locale projection without changing canonical IDs or order.
///
/// Separate canonical rows can translate to the same wording. State and
/// ordering are keyed by stable ID, never by translated display text.
PracticeCatalog projectPracticeAffirmationLocale(
  PracticeCatalog catalog,
  JsonObject draft, {
  required String localeTag,
}) {
  final entries = draft['entries'];
  if (draft['schema'] != 1 ||
      draft['locale'] != localeTag ||
      entries is! JsonObject ||
      entries.length != catalog.lines.length) {
    throw const FormatException('Invalid affirmation locale catalog.');
  }
  final ids = <String>{};
  final translated = <JsonObject>[];
  for (final line in catalog.lines) {
    final id = line['id'];
    final text = entries[id];
    if (id is! String ||
        !ids.add(id) ||
        text is! String ||
        text.trim().isEmpty) {
      throw const FormatException('Invalid affirmation locale entry.');
    }
    translated.add({...line, 'text': text});
  }
  return (categories: catalog.categories, lines: translated);
}

/// One source of truth for displayed and recorded My Morning affirmations.
List<String> morningAffirmationSelection(
  JsonObject library,
  Iterable<String> knownIds,
) {
  final favorites =
      (library['favorites'] as List?)?.whereType<String>().toSet() ??
      <String>{};
  return nativeMorningAffirmations(library) ??
      [
        for (final id in knownIds)
          if (favorites.contains(id)) id,
        for (final id in favorites)
          if (!knownIds.contains(id)) id,
      ];
}

String? morningAffirmationScript(JsonObject library, PracticeCatalog catalog) {
  final byId = <String, String>{
    for (final row in [
      ...catalog.lines,
      ...(library['custom'] as List? ?? const []).whereType<JsonObject>(),
    ])
      if (row['id'] case final String id)
        if (row['text'] case final String wording) id: wording,
  };
  final lines = [
    for (final id in morningAffirmationSelection(library, byId.keys))
      if (byId[id] case final String wording)
        if (wording.trim().isNotEmpty) wording,
  ];
  return lines.isEmpty ? null : lines.join('\n\n');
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
    this.loadCuePresentation,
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
  final LoadMorningCuePresentation? loadCuePresentation;
  final Future<void> Function({String? wording})? recordAffirmations;
  final Widget? morningPlayback;
  final Future<void> Function()? openAffirmationLibrary;

  @override
  State<PracticeReader> createState() => _PracticeReaderState();
}

enum _AffirmationFilter { browse, favorites, personal }

enum _AffirmationSort {
  recommended,
  category,
  alphabetical,
  reverse;

  String label(BuildContext context) => switch (this) {
    recommended => ocfStrings(context).prRecommended,
    category => ocfStrings(context).prCategory,
    alphabetical => ocfStrings(context).prAscending,
    reverse => ocfStrings(context).prDescending,
  };
}

String _categoryLabel(String category, Map<String, String> labels) =>
    labels[category] ??
    category
        .split('-')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');

class _PracticeReaderState extends State<PracticeReader> {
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

  Map<String, String> _categoryLabels(BuildContext context) {
    final copy = ocfStrings(context);
    final labels = {
      ...?_catalog?.categories,
      for (final row in _savedRows('custom'))
        if (_catalog?.categories.containsKey(row['category']) != true)
          row['category'] as String: _categoryLabel(
            row['category'] as String,
            {},
          ),
    };
    return {
      for (final entry in labels.entries)
        entry.key: practiceCategoryLabel(copy, entry.key, entry.value),
    };
  }

  Future<void> _editAffirmation([JsonObject? row, bool copy = false]) async {
    final save = widget.saveAffirmation;
    final labels = _categoryLabels(context);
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
          ? ocfStrings(context).prAdded
          : ocfStrings(context).prUpdated;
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
        setState(() => _mutationStatus = ocfStrings(context).prFavoriteFailed);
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
        title: Text(ocfStrings(context).prDeleteConfirm),
        content: Text(ocfStrings(context).prDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(ocfStrings(context).prCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(ocfStrings(context).prDelete),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _mutating = true);
    try {
      await remove(id);
      if (!mounted) return;
      setState(() => _mutationStatus = ocfStrings(context).prDeleted);
      await _load();
    } catch (_) {
      if (mounted)
        setState(() => _mutationStatus = ocfStrings(context).prDeleteFailed);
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
    }
  }

  Locale? _catalogLocale;
  MorningCuePresentation? Function(JsonObject)? _cuePresentation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.destination == PracticeReaderDestination.reality) return;
    final locale = Localizations.localeOf(context);
    if (_catalogLocale == locale) return;
    _catalogLocale = locale;
    // Do not offer old-language lines while a new catalog is loading.
    _catalog = null;
    _cuePresentation = null;
    _load();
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

    Future<void> loadCuePresentation() async {
      final load = widget.loadCuePresentation;
      if (widget.destination != PracticeReaderDestination.morning ||
          load == null || _cuePresentation != null) return;
      try {
        final resolve = await load();
        if (mounted && generation == _loadGeneration) {
          setState(() => _cuePresentation = resolve);
        }
      } catch (_) {
        // Unsupported or invalid translation sources cannot rewrite saved cues.
      }
    }

    await Future.wait([loadLibrary(), loadCatalog(), loadCuePresentation()]);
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
    label: Text(ocfStrings(context).importWebsiteBackup),
  );

  String _destinationTitle(BuildContext context) =>
      switch (widget.destination) {
        PracticeReaderDestination.affirmations => ocfStrings(
          context,
        ).affirmations,
        PracticeReaderDestination.morning => ocfStrings(context).myMorning,
        PracticeReaderDestination.reality =>
          ocfStrings(context).reminderRealityPath,
      };

  Widget _header(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      NavigationPath([ocfStrings(context).tabPlay, _destinationTitle(context)]),
      if (widget.openReminders case final action?)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: action,
            icon: const Icon(Icons.notifications_outlined),
            label: Text(ocfStrings(context).practiceReminders),
          ),
        ),
      if (_readFailed) Text(ocfStrings(context).prSavedItemsError),
      if (_catalogFailed) Text(ocfStrings(context).prOfflineCatalogError),
      if (_readFailed || _catalogFailed)
        TextButton(onPressed: _load, child: Text(ocfStrings(context).prRetry)),
      if (_loading)
        LinearProgressIndicator(semanticsLabel: ocfStrings(context).prLoading),
    ],
  );

  Widget _affirmations(BuildContext context) {
    final saved = _savedRows('custom');
    final favorites =
        (_library?['favorites'] as List?)?.whereType<String>().toSet() ??
        <String>{};
    final catalog = _catalog;
    final labels = _categoryLabels(context);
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
                Text(ocfStrings(context).prEditOrCopy),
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
                        label: Text(ocfStrings(context).prAdd),
                      ),
                    if (widget.recordAffirmations case final record?)
                      OutlinedButton.icon(
                        onPressed: () => record(),
                        icon: const Icon(Icons.mic_none),
                        label: Text(ocfStrings(context).prRecord),
                      ),
                    _importButton(),
                  ],
                ),
                if (_mutationStatus case final status?)
                  Semantics(liveRegion: true, child: Text(status)),
                const SizedBox(height: 12),
                TelevisionSearchField(
                  controller: _search,
                  decoration: InputDecoration(
                    labelText: ocfStrings(context).prSearch,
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
                      (_AffirmationFilter.browse, ocfStrings(context).prBrowse),
                      (
                        _AffirmationFilter.favorites,
                        ocfStrings(context).prFavorites,
                      ),
                      (
                        _AffirmationFilter.personal,
                        ocfStrings(context).prPersonal,
                      ),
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
                              labelText: ocfStrings(context).prCategory,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: '',
                                child: Text(
                                  ocfStrings(context).prAllCategories,
                                ),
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
                              labelText: ocfStrings(context).prSort,
                            ),
                            items: [
                              for (final sort in _AffirmationSort.values)
                                DropdownMenuItem(
                                  value: sort,
                                  child: Text(sort.label(context)),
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
                  Text(ocfStrings(context).prMissingFavorites(unresolved)),
                if (!_loading && rows.isEmpty)
                  Text(
                    (_query.isNotEmpty || usableCategory != null)
                        ? ocfStrings(context).prNoMatch
                        : switch (_filter) {
                            _AffirmationFilter.favorites => ocfStrings(
                              context,
                            ).prNoFavorites,
                            _AffirmationFilter.personal => ocfStrings(
                              context,
                            ).prNoPersonal,
                            _AffirmationFilter.browse => ocfStrings(
                              context,
                            ).prNoAffirmations,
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
                    '${favorites.contains(id) ? ocfStrings(context).prFavoriteSuffix : ''}',
                  ),
                  trailing: editable || copyable || widget.setFavorite != null
                      ? PopupMenuButton<String>(
                          enabled: !_mutating && !_loading && !_readFailed,
                          tooltip: editable
                              ? ocfStrings(context).prPersonalOptions
                              : ocfStrings(context).prOptions,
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
                                child: Text(ocfStrings(context).prEdit),
                              ),
                            if (copyable)
                              PopupMenuItem(
                                value: 'copy',
                                child: Text(ocfStrings(context).prCopy),
                              ),
                            if (widget.setFavorite != null)
                              PopupMenuItem(
                                value: 'favorite',
                                child: Text(
                                  favorite
                                      ? ocfStrings(context).prUnfavorite
                                      : ocfStrings(context).prFavorite,
                                ),
                              ),
                            if (widget.recordAffirmations != null)
                              PopupMenuItem(
                                value: 'record',
                                child: Text(ocfStrings(context).prRecordThis),
                              ),
                            if (editable && widget.removeAffirmation != null)
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(ocfStrings(context).prDelete),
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

  String? _cueKey(JsonObject row) =>
      row['kind'] != 'function' || _cuePresentation?.call(row) == null
      ? morningChoiceKey(row)
      : canonical(['localized-morning-cue', row['subject'], row['command']]);

  Future<List<MorningCueChoice>> _cueChoices() async {
    final choices = await widget.loadCueChoices(_library ?? {});
    final resolve = _cuePresentation;
    if (resolve == null) return choices;
    final tag = _catalogLocale?.toLanguageTag();
    final known = <String, MorningCueChoice>{};
    final historical = <String, MorningCueChoice>{};
    for (final choice in choices) {
      final display = resolve(choice.row);
      if (choice.row['kind'] == 'hplus') {
        if (display != null) {
          historical[choice.row['command'] as String] = (
            title: display.label,
            text: display.text,
            group: choice.group,
            row: choice.row,
          );
        }
        continue;
      }
      if (display != null) {
        final key = _cueKey(choice.row)!;
        final guide = choice.row['guide'] as JsonObject;
        if (!known.containsKey(key) || guide['locale'] == tag) {
          known[key] = choice;
        }
      }
    }
    final added = <String>{};
    return [
      for (final choice in choices)
        if (choice.row['kind'] == 'hplus')
          historical[choice.row['command']] ?? choice
        else if (resolve(choice.row) == null)
          choice
        else if (added.add(_cueKey(choice.row)!))
          known[_cueKey(choice.row)!]!,
    ];
  }

  MorningCuePresentation _cue(JsonObject row) {
    final presentation = _cuePresentation?.call(row);
    if (presentation != null) return presentation;
    return switch (row['kind']) {
      'function' => (
        text: _guideCue(row) ?? ocfStrings(context).prCueMissing,
        label: row['subject']?.toString() ?? ocfStrings(context).prOcfFunction,
      ),
      'hplus' => (
        text: row['text']?.toString() ?? ocfStrings(context).prCueMissing,
        label: ocfStrings(context).prHistorical,
      ),
      _ => (
        text: row['text']?.toString() ?? '',
        label: ocfStrings(context).prCustomCue,
      ),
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
    final selected = morningAffirmationSelection(_library ?? {}, all.keys);
    final affirmations = selected
        .map((id) => all[id])
        .whereType<JsonObject>()
        .toList();
    final leading = <Widget>[
      _header(context),
      Text(ocfStrings(context).prRoutineIntro),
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
                        cueKey: _cueKey,
                        loadChoices: _cueChoices,
                      ),
                    ),
                  );
                  if (mounted && changed == true) await _load();
                },
          icon: const Icon(Icons.edit_outlined),
          label: Text(ocfStrings(context).prEditMorning),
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
              ? ocfStrings(context).prEmptyMorningImport
              : ocfStrings(context).prEmptyMorningEdit,
        ),
      for (final (index, row) in rows.indexed)
        Card(
          child: ListTile(
            title: SelectableText(
              _cue(row).text,
              style: functionCueStyle(context),
            ),
            subtitle: Text('${index + 1}. ${_cue(row).label}'),
          ),
        ),
      const SizedBox(height: 24),
      Semantics(
        header: true,
        child: Text(
          ocfStrings(context).prMorningAffirmations,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      if (!_loading && !_readFailed && !_catalogFailed && affirmations.isEmpty)
        Text(
          widget.saveRoutineWithAffirmations == null
              ? ocfStrings(context).prFavoriteToAdd
              : ocfStrings(context).prEditToAdd,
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
            child: Text(ocfStrings(context).prOpenAffirmations),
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

  Widget _reality(BuildContext context) =>
      _realityGuide(
        context,
        realityGuideCopy(Localizations.localeOf(context).toLanguageTag()),
      );

  Widget _realityGuide(BuildContext context, RealityGuideCopy copy) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    children: [
      _header(context),
      Text(copy.question, style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      Text(copy.intro),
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
            label: Text(copy.choose),
          ),
        ),
      const SizedBox(height: 12),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(copy.heading),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (title, tip) in copy.tips)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(title),
              subtitle: Text(tip),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Text(
        copy.other,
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
      leading: NamedPageBack(ocfStrings(context).prBack),
      title: Text(_destinationTitle(context)),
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
      setState(() => _error = ocfStrings(context).prEnterAffirmation);
      return;
    }
    if (value.length > 500) {
      setState(() => _error = ocfStrings(context).prLength);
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
          _error = affirmationEditorError(ocfStrings(context), error);
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _saving = false;
          _error = ocfStrings(context).prSaveFailed;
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
              ? ocfStrings(context).prNew
              : ocfStrings(context).prEdit,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ocfStrings(context).prPrivateWording),
            const SizedBox(height: 12),
            televisionTextField(
              controller: _text,
              enabled: !_saving,
              minLines: 2,
              maxLines: 5,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: ocfStrings(context).prYourAffirmation,
              ),
            ),
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: ocfStrings(context).prAffirmationCategory,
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
            child: Text(ocfStrings(context).prCancel),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(
              _saving
                  ? ocfStrings(context).prSaving
                  : ocfStrings(context).prSave,
            ),
          ),
        ],
      ),
    );
  }
}
