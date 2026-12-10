// SPDX-License-Identifier: Apache-2.0
import 'l10n/app_localizations.dart';
import 'l10n/app_localizations_en.dart';
import 'l10n/strings.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'complete_text_preview.dart';
import 'engine.dart';
import 'media.dart';
import 'navigation_path.dart';
import 'personal_assembly.dart';
import 'official_template_index.dart';
import 'official_focus_beds.dart';
import 'personal_plan.dart';
import 'function_catalog_preview.dart';
import 'personal_takes.dart';
import 'recording.dart';
import 'listening_help.dart';

const spanishPersonalRecordingPreview = bool.fromEnvironment(
  'OCF_SPANISH_PERSONAL_RECORDING_PREVIEW',
);

enum _Ending { waking, wakingWithoutSleep, leaveAsleep }

class PersonalFunctionPage extends StatefulWidget {
  const PersonalFunctionPage({
    super.key,
    required this.library,
    required this.engine,
    this.template,
    this.spanishDraft = false,
    this.ptBrDraft = false,
    this.draftFunctionId,
  }) : assert(!(spanishDraft && ptBrDraft)),
       assert(!(spanishDraft || ptBrDraft) || template == null),
       assert(draftFunctionId == null || spanishDraft || ptBrDraft);
  final ManagedLibrary library;
  final NativeEngine engine;
  final OfficialTemplateSelection? template;
  final bool spanishDraft, ptBrDraft;
  final String? draftFunctionId;

  @override
  State<PersonalFunctionPage> createState() => _PersonalFunctionPageState();
}

class _PersonalFunctionPageState extends State<PersonalFunctionPage> {
  bool get _draft => widget.spanishDraft || widget.ptBrDraft;
  String get _draftLabel => widget.ptBrDraft ? 'pt-BR' : 'es';

  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  final _title = TextEditingController();
  final _edits = <String, String>{};
  PersonalFunctionCatalog? _catalog;
  var _media = <String, LocalAudio>{};
  var _accepted = <TakePrompt, AcceptedTake>{};
  String? _id, _focus10, _focus11, _premix, _error;
  var _ending = _Ending.waking;
  var _confirmedPremix = false;
  var _confirmedSleepCloser = false;
  var _busy = false;

  bool get _sleep => _ending != _Ending.wakingWithoutSleep;
  bool get _leave => _ending == _Ending.leaveAsleep;
  LocalAudio? get _chosenPremix => _confirmedPremix ? _media[_premix] : null;
  late final _index = PersonalTakeIndex(widget.library.root);

  @override
  void initState() {
    super.initState();
    _load(initial: true);
  }

  Future<void> _load({bool initial = false}) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final catalog =
          _catalog ?? widget.template?.catalog ?? await _loadCatalog();
      final media = await widget.library.list();
      final accepted = await _index.entries();
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _media = {for (final item in media) item.key: item};
        _accepted = accepted;
        if (initial && _id == null) {
          final requestedDraft = widget.draftFunctionId;
          final starter = requestedDraft != null
              ? catalog.functions.firstWhere((f) => f.id == requestedDraft)
              : _draft
              ? catalog.functions.firstWhere(
                  (f) => f.id == 'OCF-BOD-010',
                  orElse: () => catalog.functions.first,
                )
              : catalog.functions.firstWhere(
                  (f) =>
                      f.id ==
                      (widget.template?.origin.functionId ?? 'OCF-BOD-003'),
                );
          _id = starter.id;
          _title.text = _draft
              ? '${starter.title} ($_draftLabel)'
              : 'My ${starter.title}';
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = _s.personalFunctionLocalLoadError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<PersonalFunctionCatalog> _loadCatalog() async {
    const timingAsset = 'assets/personal/en-US.json';
    if (!_draft) {
      return PersonalFunctionCatalog.decode(
        await rootBundle.loadString(timingAsset),
      );
    }
    final timing = await rootBundle.load(timingAsset);
    if (widget.ptBrDraft || spanishCatalogPreviewEnabled) {
      if (widget.ptBrDraft && !ptBrPersonalRecordingPreview) {
        throw const FormatException(
          'Portuguese recording preview is disabled.',
        );
      }
      return PersonalFunctionCatalog.localizedCatalogPreview(
        canonicalBytes: timing.buffer.asUint8List(
          timing.offsetInBytes,
          timing.lengthInBytes,
        ),
        preview: await FunctionCatalogPreview.load(_draftLabel),
      );
    }
    final script = await rootBundle.load(nativeScriptPreviewAsset);
    return PersonalFunctionCatalog.spanishNutriciaPreview(
      canonicalBytes: timing.buffer.asUint8List(
        timing.offsetInBytes,
        timing.lengthInBytes,
      ),
      scriptBytes: script.buffer.asUint8List(
        script.offsetInBytes,
        script.lengthInBytes,
      ),
    );
  }

  String _words(PersonalPromptRow p) => _edits[p.key] ?? p.text;
  LocalAudio? _take(PersonalPromptRow prompt) {
    final id = _accepted[prompt.identity(_words(prompt))]?.audio;
    final item = _media[id];
    return item?.role == MediaRole.narration ? item : null;
  }

  String _label(PersonalFunctionPlan plan, String key) {
    if (key == plan.slots['opener']) return _s.personalFunctionFunctionOpener;
    if (key == plan.slots['function_body'])
      return _s.personalFunctionFunctionBody;
    if (key == plan.slots['closer']) return _s.personalFunctionFunctionCloser;
    final parts =
        (plan.isFunctionPrompt(key)
                ? key.split('.').last
                : key.split('.').skip(2).join(' '))
            .replaceAll('-', ' ');
    return '${parts[0].toUpperCase()}${parts.substring(1)}';
  }

  Future<void> _prompt(
    PersonalFunctionPlan plan,
    PersonalPromptRow prompt,
  ) async {
    final label = _label(plan, prompt.key);
    final variants = {
      for (final e in _accepted.entries)
        if (e.key.resource == prompt.key &&
            e.key.locale == prompt.locale &&
            e.key.sourceRevision == prompt.sourceRevision &&
            e.value.wording != null &&
            _media[e.value.audio]?.role == MediaRole.narration)
          e.value.wording!: _media[e.value.audio]!.title,
    };
    final choice = await Navigator.of(context)
        .push<({String wording, bool record})>(
          MaterialPageRoute(
            builder: (_) => _PromptEditor(
              label: label,
              original: prompt.text,
              initial: _words(prompt),
              variants: variants,
            ),
          ),
        );
    if (choice == null || !mounted) return;
    setState(() {
      _edits[prompt.key] = choice.wording;
      if (prompt.key == plan.slots['closer']) _confirmedSleepCloser = false;
    });
    if (!choice.record) return;
    await Navigator.of(context).push<LocalAudio>(
      MaterialPageRoute(
        builder: (_) => RecordingPage(
          library: widget.library,
          engine: widget.engine,
          guided: (
            name: plan.isFunctionPrompt(prompt.key)
                ? '${plan.title}: $label'
                : label,
            wording: choice.wording,
            prompt: prompt.identity(choice.wording),
          ),
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _import(MediaRole role, void Function(String) select) async {
    setState(() => _busy = true);
    try {
      final item = await widget.library.pickAndImport(role);
      if (item == null || !mounted) return;
      if (item.role != role &&
          !(role == MediaRole.signalBed && item.role == MediaRole.ambience)) {
        setState(() => _error = _s.personalFunctionDifferentRole);
        return;
      }
      setState(() => select(item.key));
      await _load();
    } catch (_) {
      if (mounted) setState(() => _error = _s.personalFunctionImportError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _pickAudio(
    String label,
    List<LocalAudio> choices,
    String? selected,
    MediaRole role,
    void Function(String) select, {
    int? focus,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DropdownButtonFormField<String>(
        key: ValueKey((label, selected)),
        isExpanded: true,
        initialValue: choices.any((item) => item.key == selected)
            ? selected
            : null,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final item in choices)
            DropdownMenuItem(
              value: item.key,
              child: Text(item.title, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: _busy
            ? null
            : (key) {
                if (key != null) setState(() => select(key));
              },
      ),
      if (focus != null)
        OfficialFocusBedButton(
          library: widget.library,
          level: focus,
          enabled: !_busy,
          onSelected: (_, item) => setState(() {
            _media[item.key] = item;
            select(item.key);
          }),
        ),
      OutlinedButton(
        onPressed: _busy ? null : () => _import(role, select),
        child: Text(_s.personalFunctionImportLabeled((label).toString())),
      ),
    ],
  );

  void _assemble(PersonalFunctionPlan plan, Set<String> required) {
    try {
      final a = _media[_focus10], b = _media[_focus11];
      if (a == null ||
          b == null ||
          (_premix != null && _chosenPremix == null) ||
          (_leave && !_confirmedSleepCloser)) {
        throw const FormatException(
          'Finish selecting the sound beds and confirm your ending and preparation choices.',
        );
      }
      final takes = <String, LocalAudio>{
        for (final key in required)
          if (_take(_catalog!.prompts[key]!) case final item?) key: item,
      };
      final result = assemblePersonalFunction(
        plan: plan,
        takes: takes,
        focus10: a,
        focus11: b,
        title: _title.text.trim(),
        playSleep: _sleep,
        leaveAsleep: _leave,
        premixedPreparation: _chosenPremix,
        templateOrigin: widget.template?.origin,
      );
      Navigator.of(context).pop(result);
    } on FormatException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalog = _catalog;
    final l10n = ocfStrings(context);
    final heading = widget.ptBrDraft
        ? 'Gravação pessoal em português (prévia)'
        : widget.spanishDraft
        ? l10n.spanishRecordingPreview
        : (widget.template == null
              ? _s.personalFunctionTitle
              : _s.personalFunctionCustom);
    final back = Navigator.canPop(context)
        ? NamedPageBack(
            widget.template == null
                ? _s.personalFunctionBackToCreate
                : _s.personalFunctionBack,
          )
        : null;
    final plan = catalog?.functions.where((f) => f.id == _id).firstOrNull;
    if (catalog == null || plan == null)
      return Scaffold(
        appBar: AppBar(leading: back, title: Text(heading)),
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!),
                    TextButton(
                      onPressed: _busy ? null : () => _load(initial: true),
                      child: Text(_s.personalFunctionRetry),
                    ),
                  ],
                ),
        ),
      );
    final required = plan.requiredPrompts(
      playSleep: _sleep,
      leaveAsleep: _leave,
      premixed: _chosenPremix != null,
    );
    final beds = _media.values
        .where(
          (a) => a.role == MediaRole.signalBed || a.role == MediaRole.ambience,
        )
        .toList();
    final premixes = _media.values
        .where((a) => a.role == MediaRole.completeRecording)
        .toList();
    final extras = required
        .where(
          (key) =>
              plan.isFunctionPrompt(key) && !plan.slots.values.contains(key),
        )
        .toList();
    final shared = required
        .where((key) => !plan.isFunctionPrompt(key))
        .toList();
    int ready(Iterable<String> keys) =>
        keys.where((key) => _take(catalog.prompts[key]!) != null).length;
    final count = ready(required);
    Widget row(String key) {
      final p = catalog.prompts[key]!;
      final recorded = _take(p) != null;
      return ListTile(
        key: ValueKey(key),
        contentPadding: EdgeInsets.zero,
        title: Text(_label(plan, key)),
        subtitle: Text(
          recorded
              ? _s.personalFunctionTakeReady
              : _s.personalFunctionTakeNeeded,
        ),
        leading: Icon(recorded ? Icons.check_circle_outline : Icons.mic_none),
        onTap: _busy ? null : () => _prompt(plan, p),
        trailing: const Icon(Icons.chevron_right),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: back,
        title: Text(heading),
        actions: const [AppHelpButton(AppHelpTopic.voices)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(_s.personalFunctionSharedIntro),
            const SizedBox(height: 12),
            if (widget.spanishDraft) Text(l10n.spanishRecordingPreviewDetail),
            if (widget.ptBrDraft)
              const Text(
                'Texto provisório em português do Brasil para suas próprias gravações. '
                'Esta prévia usa o encerramento padrão para despertar e não inclui áudio oficial em português.',
              ),
            if (widget.template case final seed?)
              Text(
                _s.personalFunctionCustomBasedOn(
                  (seed.origin.label).toString(),
                ),
              )
            else if (!_draft ||
                widget.ptBrDraft ||
                spanishCatalogPreviewEnabled)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  widget.ptBrDraft
                      ? 'Função de prévia'
                      : widget.spanishDraft
                      ? 'Función de prueba'
                      : _s.personalFunctionTemplate,
                ),
                subtitle: Text(plan.title),
                trailing: const Icon(Icons.search),
                enabled: !_busy,
                onTap: () async {
                  final picked = await Navigator.of(context)
                      .push<PersonalFunctionPlan>(
                        MaterialPageRoute(
                          builder: (_) => PersonalFunctionPicker(
                            functions: catalog.functions,
                            selectedId: plan.id,
                          ),
                        ),
                      );
                  if (!mounted || picked == null || picked.id == _id) return;
                  setState(() {
                    _id = picked.id;
                    _title.text = _draft
                        ? '${picked.title} ($_draftLabel)'
                        : 'My ${picked.title}';
                    _confirmedSleepCloser = false;
                    if (!picked.supportsPremixedPreparation) {
                      _premix = null;
                      _confirmedPremix = false;
                    }
                  });
                },
              ),
            TextField(
              controller: _title,
              decoration: InputDecoration(labelText: _s.personalFunctionName),
              maxLength: 120,
            ),
            _pickAudio(
              _s.personalFunctionFocus10Bed,
              beds,
              _focus10,
              MediaRole.signalBed,
              (k) => _focus10 = k,
              focus: 10,
            ),
            _pickAudio(
              _s.personalFunctionFocus11Bed,
              beds,
              _focus11,
              MediaRole.signalBed,
              (k) => _focus11 = k,
              focus: 11,
            ),
            if (!_draft)
              DropdownButtonFormField<_Ending>(
                initialValue: _ending,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: _s.personalFunctionEnding,
                ),
                items: [
                  DropdownMenuItem(
                    value: _Ending.waking,
                    child: Text(_s.personalFunctionSleepThenWake),
                  ),
                  DropdownMenuItem(
                    value: _Ending.wakingWithoutSleep,
                    child: Text(_s.personalFunctionWakingNoSleep),
                  ),
                  DropdownMenuItem(
                    value: _Ending.leaveAsleep,
                    child: Text(_s.timelineEditorLeaveAsleep),
                  ),
                ],
                onChanged: _busy
                    ? null
                    : (v) {
                        if (v != null)
                          setState(() {
                            _ending = v;
                            _confirmedSleepCloser = false;
                          });
                      },
              ),
            if (_leave)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_s.personalFunctionVerifyCloser),
                subtitle: Text(_s.personalFunctionCloserStillPlays),
                value: _confirmedSleepCloser,
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _confirmedSleepCloser = v == true),
              ),
            if (!_draft && plan.supportsPremixedPreparation)
              ExpansionTile(
                title: Text(_s.personalFunctionPremixed),
                children: [
                  Text(_s.personalFunctionPremixedHelp),
                  _pickAudio(
                    _s.personalFunctionPreparationExcerpt,
                    premixes,
                    _premix,
                    MediaRole.completeRecording,
                    (k) {
                      _premix = k;
                      _confirmedPremix = false;
                    },
                  ),
                  if (_premix != null) ...[
                    CheckboxListTile(
                      title: Text(_s.personalFunctionVerifyPremix),
                      value: _confirmedPremix,
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _confirmedPremix = v == true),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _premix = null;
                              _confirmedPremix = false;
                            }),
                      child: Text(_s.personalFunctionUsePrompts),
                    ),
                  ],
                ],
              ),
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(
                _s.personalFunctionRequiredTakes(
                  (count).toString(),
                  (required.length).toString(),
                ),
              ),
            ),
            for (final key in plan.slots.values.where(required.contains))
              row(key),
            if (extras.isNotEmpty)
              ExpansionTile(
                title: Text(
                  _s.personalFunctionGuidedCount(
                    (ready(extras)).toString(),
                    (extras.length).toString(),
                  ),
                ),
                children: extras.map(row).toList(),
              ),
            ExpansionTile(
              title: Text(
                _s.personalFunctionSharedCount(
                  (ready(shared)).toString(),
                  (shared.length).toString(),
                ),
              ),
              children: shared.map(row).toList(),
            ),
            if (_error != null)
              Semantics(liveRegion: true, child: Text(_error!)),
            FilledButton(
              onPressed: _busy || count != required.length
                  ? null
                  : () => _assemble(plan, required),
              child: Text(_s.personalFunctionReviewTimeline),
            ),
          ],
        ),
      ),
    );
  }
}

class PersonalFunctionPicker extends StatefulWidget {
  const PersonalFunctionPicker({
    super.key,
    required this.functions,
    required this.selectedId,
  });

  final List<PersonalFunctionPlan> functions;
  final String selectedId;

  @override
  State<PersonalFunctionPicker> createState() => _PersonalFunctionPickerState();
}

class _PersonalFunctionPickerState extends State<PersonalFunctionPicker> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  var _query = '';

  @override
  Widget build(BuildContext context) {
    final functions = [
      for (final f in widget.functions)
        if (f.title.toLowerCase().contains(_query) ||
            f.id.toLowerCase().contains(_query))
          f,
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return Scaffold(
      appBar: AppBar(title: Text(_s.personalFunctionChooseFunction)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: TextField(
                decoration: InputDecoration(
                  labelText: _s.personalFunctionSearch,
                  prefixIcon: Icon(Icons.search),
                ),
                textInputAction: TextInputAction.search,
                onChanged: (text) =>
                    setState(() => _query = text.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: functions.isEmpty
                  ? Center(child: Text(_s.personalFunctionNoMatches))
                  : ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: functions.length,
                      itemBuilder: (context, i) {
                        final f = functions[i];
                        return ListTile(
                          title: Text(f.title),
                          selected: f.id == widget.selectedId,
                          onTap: () => Navigator.of(context).pop(f),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromptEditor extends StatefulWidget {
  const _PromptEditor({
    required this.label,
    required this.original,
    required this.initial,
    required this.variants,
  });
  final String label, original, initial;
  final Map<String, String> variants;

  @override
  State<_PromptEditor> createState() => _PromptEditorState();
}

class _PromptEditorState extends State<_PromptEditor> {
  AppLocalizations _s = AppLocalizationsEn();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = ocfStrings(context);
  }

  late final _input = TextEditingController(text: widget.initial);
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _submit(bool record) {
    if (_input.text.trim().isEmpty || _input.text.length > 16000) return;
    Navigator.of(context).pop((wording: _input.text, record: record));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: NamedPageBack(_s.personalFunctionBackToFunction),
      title: Text(widget.label),
    ),
    body: SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(_s.personalFunctionWordingHelp),
          TextField(
            controller: _input,
            minLines: 4,
            maxLines: 12,
            maxLength: 16000,
            decoration: InputDecoration(labelText: _s.personalFunctionWords),
            onChanged: (_) => setState(() {}),
          ),
          TextButton(
            onPressed: () => setState(() => _input.text = widget.original),
            child: Text(_s.personalFunctionRestoreWording),
          ),
          for (final variant in widget.variants.entries)
            OutlinedButton(
              onPressed: () => setState(() => _input.text = variant.key),
              child: Text(
                _s.personalFunctionPriorWording((variant.value).toString()),
              ),
            ),
          OutlinedButton(
            onPressed: _input.text.trim().isEmpty ? null : () => _submit(false),
            child: Text(_s.personalFunctionUseWording),
          ),
          FilledButton(
            onPressed: _input.text.trim().isEmpty ? null : () => _submit(true),
            child: Text(_s.personalFunctionOpenRecorder),
          ),
        ],
      ),
    ),
  );
}
