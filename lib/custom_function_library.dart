// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tv_presentation.dart';

import 'custom_function_authoring_page.dart';
import 'custom_function_files.dart';
import 'custom_function_practice.dart';
import 'custom_function_preparation.dart';
import 'custom_function_recipe.dart';
import 'custom_function_setup_page.dart';
import 'custom_function_starter.dart';
import 'custom_function_store.dart';
import 'engine.dart';
import 'l10n/custom_function_copy.dart';
import 'l10n/focus_journey_copy.dart';
import 'l10n/strings.dart';
import 'media.dart';
import 'official_focus_beds.dart';
import 'personal_draft_catalog.dart';
import 'personal_takes.dart';
import 'timeline.dart';

/// Local editable custom recipes, independent of the official catalog and
/// ordinary compiled sessions. Only exact admitted starter text can record.
class CustomFunctionLibraryPage extends StatefulWidget {
  const CustomFunctionLibraryPage({
    super.key,
    required this.library,
    required this.engine,
    required this.locale,
    this.draftLoader,
    this.files,
    this.loadTiming,
    this.focusDownloads,
  });

  final ManagedLibrary library;
  final NativeEngine engine;
  final String locale;
  final PersonalDraftLoader? draftLoader;
  final CustomFunctionFiles? files;
  final Future<String> Function()? loadTiming;
  final QuickPresetDownloads? focusDownloads;

  @override
  State<CustomFunctionLibraryPage> createState() =>
      _CustomFunctionLibraryPageState();
}

class _CustomFunctionLibraryPageState extends State<CustomFunctionLibraryPage> {
  late final _store = CustomFunctionRecipeStore(widget.library.root);
  late final _files = widget.files ?? NativeCustomFunctionFiles(widget.library);
  final _starters = <String, CustomFunctionStarter?>{};
  List<CustomFunctionRecipe> _recipes = const [];
  bool _busy = true;
  String? _status;
  CustomFunctionStarter? _active;
  String? _timing;
  String get _locale =>
      widget.locale.startsWith('en') ? 'en-US' : widget.locale;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<CustomFunctionStarter?> _starter(String locale) async {
    if (_starters.containsKey(locale)) return _starters[locale];
    CustomFunctionStarter? starter;
    try {
      final source = _timing ??=
          await (widget.loadTiming ??
              () => rootBundle.loadString('assets/personal/en-US.json'))();
      starter = locale == 'en-US'
          ? CustomFunctionStarter.fromBundledCatalog(source)
          : widget.draftLoader == null
          ? null
          : await CustomFunctionStarter.fromAdmittedProjection(
              source,
              locale: locale,
              admittedLoader: widget.draftLoader!,
            );
    } on Exception {
      starter = null;
    }
    return _starters[locale] = starter;
  }

  Future<void> _load() async {
    try {
      final active = await _starter(_locale);
      final records = await _store.list();
      if (!mounted) return;
      setState(() {
        _active = active;
        _recipes = records;
      });
    } on Exception {
      if (mounted) _status = ocfStrings(context).cfFileFailed;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _operate(Future<void> Function() action) async {
    if (_busy || !mounted) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await action();
      final records = await _store.list();
      if (mounted) _recipes = records;
    } on Exception {
      if (mounted) _status = ocfStrings(context).cfFileFailed;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<CustomFunctionStarter?> _matching(CustomFunctionRecipe recipe) async {
    final starter = await _starter(recipe.locale);
    return starter != null && starter.ref.matches(recipe.template)
        ? starter
        : null;
  }

  Future<Set<TakePrompt>> _verified(
    CustomFunctionStarter starter,
    CustomFunctionRecipe? initial,
  ) async {
    final accepted = await PersonalTakeIndex(widget.library.root).entries();
    final resources = starter.sharedPromptKeys;
    final custom = initial == null
        ? <TakePrompt>{}
        : starter.requiredTakePrompts(initial).values.toSet();
    final verified = <TakePrompt>{};
    for (final entry in accepted.entries) {
      final key = entry.key;
      if (key.locale != starter.ref.locale ||
          (!resources.contains(key.resource) && !custom.contains(key))) {
        continue;
      }
      try {
        await verifyTakeMedia(widget.library.root, entry.value.audio);
        verified.add(key);
      } on Exception {
        // Invalid local media never counts as a ready take.
      }
    }
    return verified;
  }

  Future<bool> _confirm(
    BuildContext context,
    String title,
    String description,
    String action,
  ) async {
    final c = ocfStrings(context);
    return await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(child: Text(description)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialog).pop(false),
                child: Text(c.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialog).pop(true),
                child: Text(action),
              ),
            ],
          ),
        ) ==
        true;
  }

  Future<void> _edit(CustomFunctionRecipe? initial) => _operate(() async {
    final starter = initial == null ? _active : await _matching(initial);
    if (!mounted) return;
    final c = ocfStrings(context);
    if (starter == null) {
      _status = c.cfSourceUnavailable;
      return;
    }
    final ready = await _verified(starter, initial);
    if (!mounted) return;
    final words = CustomFunctionCopy(c);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'create/custom-function/edit'),
        builder: (pageContext) => CustomFunctionAuthoringPage(
          starter: starter,
          initial: initial,
          copy: words.authoring,
          sectionLabel: words.section,
          takeReadinessLabel: c.pfReadyCount,
          verifiedTakes: ready,
          onSave: (recipe) async {
            final review = await _store.review(
              recipe.encode(),
              localTemplate: starter.ref,
            );
            if (!pageContext.mounted) return;
            if (review.status == CustomFunctionImportStatus.anotherRevision &&
                !await _confirm(
                  pageContext,
                  c.cfReview,
                  c.cfRevisionNotice,
                  c.cfSaveRevision,
                )) {
              throw const FormatException('Save cancelled.');
            }
            await _store.save(
              recipe,
              allowAnotherRevision:
                  review.status == CustomFunctionImportStatus.anotherRevision,
            );
            if (mounted) _status = c.cfRecipeSaved;
            if (pageContext.mounted) Navigator.of(pageContext).pop();
          },
          onShare: (source) async {
            if (!await _confirm(
              pageContext,
              c.cfExport,
              c.cfTextOnly,
              c.cfExport,
            ))
              return false;
            return _files.export(
              CustomFunctionRecipe.decode(source),
              c.cfFileType,
            );
          },
        ),
      ),
    );
  });

  List<Widget> _details(
    CustomFunctionRecipe recipe,
    CustomFunctionCopy words, {BuildContext? readingContext}
  ) => [
    Text(words.copy.cfCommunity),
    Text('${words.copy.cfScriptLanguage}: ${recipe.locale}'),
    Text(recipe.revision),
    if (recipe.description.isNotEmpty) Text(recipe.description),
    for (final slot in CustomFunctionSlot.values) ...[
      const SizedBox(height: 12),
      Text(words.slot(slot)),
      readingContext == null ? SelectableText(recipe.slots[slot]!.text) :
          televisionReadingText(readingContext, SelectableText(recipe.slots[slot]!.text)),
      for (final id in recipe.slots[slot]!.cueIds)
        Text(recipe.cues.singleWhere((cue) => cue.id == id).display),
    ],
    for (final cue in recipe.cues) ...[
      const SizedBox(height: 8),
      Text(cue.role),
      Text('${words.copy.cfDisplayCue}: ${cue.display}'),
      Text('${words.copy.cfSpokenCue}: ${cue.spoken}'),
      if (cue.pronunciation.isNotEmpty)
        Text('${words.copy.cfPronunciation}: ${cue.pronunciation}'),
    ],
  ];

  Future<void> _showRecipe(CustomFunctionRecipe recipe) => _operate(() async {
    final starter = await _matching(recipe);
    if (!mounted) return;
    final c = ocfStrings(context);
    final words = CustomFunctionCopy(c);
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: Text(recipe.title)),
          body: SafeArea(
            child: TelevisionReaderScroll(
              label: recipe.title, compactFocusCue: true,
              child: ListView(
                primary: MediaQuery.navigationModeOf(context) == NavigationMode.directional ? true : null,
                padding: const EdgeInsets.all(16),
                children: [
                  ..._details(recipe, words, readingContext: context),
                  if (starter == null) Text(c.cfSourceUnavailable),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  });

  Future<void> _import() => _operate(() async {
    final c = ocfStrings(context);
    final recipe = await _files.pick(c.cfFileType);
    if (!mounted) return;
    if (recipe == null) {
      _status = c.fjCancelled;
      return;
    }
    final starter = await _matching(recipe);
    final review = await _store.review(
      recipe.encode(),
      localTemplate: starter?.ref,
    );
    if (!mounted) return;
    final words = CustomFunctionCopy(c);
    final save = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(recipe.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.cfImportReview),
              Text(c.cfTextOnly),
              if (!review.templateAvailable) Text(c.cfSourceUnavailable),
              if (review.status == CustomFunctionImportStatus.identical)
                Text(c.cfAlreadySaved),
              if (review.status == CustomFunctionImportStatus.anotherRevision)
                Text(c.cfRevisionNotice),
              ..._details(recipe, words),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(c.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(
              review.status == CustomFunctionImportStatus.anotherRevision
                  ? c.cfSaveRevision
                  : c.cfSave,
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (save != true) {
      _status = c.fjCancelled;
      return;
    }
    await _store.save(
      recipe,
      allowAnotherRevision:
          review.status == CustomFunctionImportStatus.anotherRevision,
    );
    _status = c.cfRecipeSaved;
  });

  Future<void> _export(CustomFunctionRecipe recipe) => _operate(() async {
    final c = ocfStrings(context);
    if (!await _confirm(context, c.cfExport, c.cfTextOnly, c.cfExport)) {
      _status = c.fjCancelled;
      return;
    }
    if (!mounted) return;
    final exact = await _store.reopen(recipe.id, recipe.revision);
    _status = await _files.export(exact, c.cfFileType)
        ? c.cfRecipeExported
        : c.fjCancelled;
  });

  Future<void> _prepare(CustomFunctionRecipe recipe) => _operate(() async {
    final starter = await _matching(recipe);
    if (!mounted) return;
    final c = ocfStrings(context);
    if (starter == null) {
      _status = c.cfSourceUnavailable;
      return;
    }
    final exact = await _store.reopen(recipe.id, recipe.revision);
    if (!mounted) return;
    final words = CustomFunctionCopy(c);
    final ordered = starter.recordingPrompts(exact).keys.toList();
    final timeline = await Navigator.of(context).push<SessionTimeline>(
      MaterialPageRoute(
        settings: const RouteSettings(name: 'create/custom-function/record'),
        builder: (pageContext) => CustomFunctionSetupPage.native(
          practice: CustomFunctionPractice(
            library: widget.library,
            starter: starter,
            recipe: exact,
          ),
          engine: widget.engine,
          focusDownloads: widget.focusDownloads,
          editPreparation: (ctx, practice) => openCustomFunctionPreparation(
            bedAudition: widget.focusDownloads?.bedAudition,
            ctx,
            engine: widget.engine,
            practice: practice,
            timingSource: _timing!,
            draftLoader: widget.draftLoader,
          ),
          preparationTitle: (part) =>
              FocusJourneyCopy(c).label('part.${part.id}', part.label),
          preparationDefaultLabel: c.cfPreparationDefault,
          preparationCustomLabel: c.cfPreparationCustom,
          preparationHelp: c.cfPreparationHelp,
          copy: words.setup,
          promptLabel: (prompt) => words.prompt(
            prompt,
            number: ordered.indexOf(prompt.identity.resource) + 1,
          ),
          sectionLabel: words.section,
          readinessLabel: c.pfReadyCount,
          onAssembled: (assembled) async {
            if (pageContext.mounted)
              Navigator.of(pageContext).pop(assembled.timeline);
          },
        ),
      ),
    );
    if (timeline != null && mounted) Navigator.of(context).pop(timeline);
  });

  @override
  Widget build(BuildContext context) {
    final c = ocfStrings(context);
    return Scaffold(
      appBar: AppBar(title: Text(c.cfShelf)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(c.cfCommunity),
            FilledButton(
              onPressed: _busy || _active == null ? null : () => _edit(null),
              child: Text(c.cfNew),
            ),
            if (!_busy && _active == null) Text(c.cfSourceUnavailable),
            OutlinedButton(
              onPressed: _busy ? null : _import,
              child: Text(c.cfImport),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_status case final status?)
              Semantics(liveRegion: true, child: Text(status)),
            if (!_busy && _recipes.isEmpty) Text(c.cfEmpty),
            for (final recipe in _recipes)
              Card(
                key: ValueKey(recipe.revision),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      title: Text(recipe.title),
                      subtitle: Text(
                        '${recipe.locale} · ${recipe.revision.substring(0, 12)}',
                      ),
                      onTap: _busy ? null : () => _showRecipe(recipe),
                    ),
                    Wrap(
                      alignment: WrapAlignment.end,
                      children: [
                        TextButton(
                          onPressed: _busy ? null : () => _edit(recipe),
                          child: Text(c.cfEdit),
                        ),
                        TextButton(
                          onPressed: _busy ? null : () => _prepare(recipe),
                          child: Text(c.cfPrepare),
                        ),
                        TextButton(
                          onPressed: _busy ? null : () => _export(recipe),
                          child: Text(c.cfExport),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
