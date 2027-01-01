// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'tv_text_input.dart';

import 'tv_presentation.dart';

import 'audio_source_roles.dart';
import 'audio_source_chooser.dart';
import 'audio_sources/private_picker.dart';
import 'engine.dart';
import 'media.dart';
import 'l10n/app_localizations.dart';
import 'l10n/narration_language.dart';
import 'l10n/personal_section_copy.dart';
import 'l10n/strings.dart';
import 'navigation_path.dart';
import 'personal_assembly.dart';
import 'personal_draft_catalog.dart';
import 'personal_draft_view.dart';
import 'official_template_index.dart';
import 'official_focus_beds.dart';
import 'personal_plan.dart';
import 'personal_prompt_labels.dart';
import 'personal_takes.dart';
import 'recording.dart';
import 'listening_help.dart';

enum _Ending { waking, wakingWithoutSleep, leaveAsleep }

class PersonalFunctionPage extends StatelessWidget {
  const PersonalFunctionPage({
    this.focusDownloads,
    super.key,
    required this.library,
    required this.engine,
    this.template,
    this.draftLoader = const PersonalDraftLoader(),
    this.editableDraftLoader,
  });
  final ManagedLibrary library;
  final NativeEngine engine;
  final OfficialTemplateSelection? template;
  final PersonalDraftLoader draftLoader;

  /// Private verification only until the complete locale and editing paths
  /// are approved and their exact pack receipts can safely ship.
  final PersonalDraftLoader? editableDraftLoader;

  final QuickPresetDownloads? focusDownloads;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context);
    if (locale.languageCode == 'en') {
      return _PersonalFunctionEditor(
        focusDownloads: focusDownloads,
        library: library,
        engine: engine,
        template: template,
      );
    }
    final editable = editableDraftLoader;
    if (editable != null &&
        editable.receipts.containsKey(locale.toLanguageTag())) {
      return _PersonalFunctionEditor(
        focusDownloads: focusDownloads,
        key: ValueKey(locale.toLanguageTag()),
        library: library,
        engine: engine,
        template: template,
        locale: locale.toLanguageTag(),
        localizedLoader: editable,
      );
    }
    return PersonalDraftView(
      locale: locale.toLanguageTag(),
      library: library,
      requestedId: template?.origin.functionId,
      loader: draftLoader,
    );
  }
}

class _PersonalFunctionEditor extends StatefulWidget {
  const _PersonalFunctionEditor({
    this.focusDownloads,
    super.key,
    required this.library,
    required this.engine,
    this.template,
    this.locale,
    this.localizedLoader,
  });
  final ManagedLibrary library;
  final NativeEngine engine;
  final OfficialTemplateSelection? template;
  final String? locale;
  final PersonalDraftLoader? localizedLoader;
  final QuickPresetDownloads? focusDownloads;

  @override
  State<_PersonalFunctionEditor> createState() => _PersonalFunctionPageState();
}

class _PersonalFunctionPageState extends State<_PersonalFunctionEditor> {
  final _title = TextEditingController();
  final _edits = <String, String>{};
  PersonalFunctionCatalog? _catalog;
  var _media = <String, LocalAudio>{};
  var _accepted = <TakePrompt, AcceptedTake>{};
  String? _id, _focus10, _focus11, _premix;
  final _verifiedFocusSelections = <int, String>{};
  String Function(AppLocalizations)? _error;
  var _ending = _Ending.waking;
  var _confirmedPremix = false;
  var _confirmedSleepCloser = false;
  var _busy = false;
  String? _activeAudioPicker;

  bool get _sleep => _ending != _Ending.wakingWithoutSleep;
  bool get _leave => _ending == _Ending.leaveAsleep;
  LocalAudio? get _chosenPremix => _confirmedPremix ? _media[_premix] : null;
  late final _index = PersonalTakeIndex(widget.library.root);

  @override
  void initState() {
    super.initState();
    _load(initial: true);
  }

  Future<PersonalFunctionCatalog> _loadCatalog() async {
    final timing =
        widget.template?.catalog ??
        PersonalFunctionCatalog.decode(
          await rootBundle.loadString('assets/personal/en-US.json'),
        );
    return loadPersonalRecordingCatalog(
      timing,
      locale: widget.locale,
      loader: widget.localizedLoader,
      requestedId: widget.template?.origin.functionId,
    );
  }

  String _starterTitle(PersonalFunctionPlan plan) =>
      widget.locale == null ? 'My ${plan.title}' : plan.title;

  Future<void> _load({bool initial = false}) async {
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final catalog = _catalog ?? await _loadCatalog();
      final media = await widget.library.list();
      final accepted = await _index.entries();
      if (!mounted) return;
      setState(() {
        _catalog = catalog;
        _media = {for (final item in media) item.key: item};
        _accepted = accepted;
        if (initial && _id == null) {
          final requested = widget.template?.origin.functionId;
          final starter = catalog.functions.firstWhere(
            (f) => f.id == (requested ?? 'OCF-BOD-003'),
            orElse: widget.locale == null
                ? null
                : () => catalog.functions.first,
          );
          _id = starter.id;
          _title.text = _starterTitle(starter);
        }
      });
    } on PersonalDraftUnavailable catch (error) {
      if (mounted) {
        setState(
          () => _error = (copy) => switch (error.reason) {
            PersonalDraftFailure.gatedReference => copy.personalDraftGated(
              error.reference ?? '',
            ),
            PersonalDraftFailure.functionUnavailable =>
              copy.personalDraftFunctionUnavailable,
            _ => copy.personalDraftInvalid,
          },
        );
      }
    } catch (_) {
      if (mounted) setState(() => _error = (copy) => copy.pfLoadFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _words(PersonalPromptRow p) => _edits[p.key] ?? p.text;
  LocalAudio? _take(PersonalPromptRow prompt) {
    final id = _accepted[prompt.identity(_words(prompt))]?.audio;
    final item = _media[id];
    return item?.role == MediaRole.narration ? item : null;
  }

  String _englishLabel(PersonalFunctionPlan plan, String key) {
    if (key == plan.slots['opener']) return 'Function opener';
    if (key == plan.slots['function_body']) return 'Function body';
    if (key == plan.slots['closer']) return 'Function closer';
    final parts =
        (plan.isFunctionPrompt(key)
                ? key.split('.').last
                : key.split('.').skip(2).join(' '))
            .replaceAll('-', ' ');
    return '${parts[0].toUpperCase()}${parts.substring(1)}';
  }

  String _displayLabel(
    AppLocalizations copy,
    PersonalFunctionPlan plan,
    String key,
  ) {
    if (key == plan.slots['opener']) return copy.pfOpener;
    if (key == plan.slots['function_body']) return copy.pfBody;
    if (key == plan.slots['closer']) return copy.pfCloser;
    final source = plan.isFunctionPrompt(key)
        ? key.split('.').last
        : key.split('.').skip(2).join(' ');
    return localizedPersonalPromptLabel(copy, source) ??
        _englishLabel(plan, key);
  }

  Future<void> _prompt(
    PersonalFunctionPlan plan,
    PersonalPromptRow prompt,
  ) async {
    final displayLabel = _displayLabel(ocfStrings(context), plan, prompt.key);
    final sourceCopy = switch (prompt.locale) {
      'es' => lookupAppLocalizations(const Locale('es')),
      'pt-BR' => lookupAppLocalizations(const Locale('pt', 'BR')),
      'fr' => lookupAppLocalizations(const Locale('fr')),
      'zh-Hans' => lookupAppLocalizations(const Locale.fromSubtags(languageCode:'zh',scriptCode:'Hans')),
      _ => null,
    };
    final label = widget.locale == prompt.locale && sourceCopy != null
        ? _displayLabel(sourceCopy, plan, prompt.key)
        : _englishLabel(plan, prompt.key);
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
              label: displayLabel,
              original: prompt.text,
              initial: _words(prompt),
              wordingLocale: narrationLanguage(prompt.locale),
              variants: variants,
              pinRecorder: widget.locale != null,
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
          guidedDisplayName: widget.locale == null
              ? null
              : plan.isFunctionPrompt(prompt.key)
              ? '${plan.title}: $displayLabel'
              : displayLabel,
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

  bool _eligibleAudio(LocalAudio item, MediaRole role) =>
      item.role == role && !isScriptedTake(item,
        acceptedTakeKeys: _accepted.values.map((take) => take.audio).toSet());

  Future<AudioSourceChoice<String>?> _pickAudioFile(
    MediaRole role,
    String label,
  ) async {
    if (_busy) return null;
    setState(() {
      _busy = true;
      _activeAudioPicker = label;
    });
    try {
      final item = await widget.library.pickAndImport(role);
      if (item == null || !mounted) return null;
      if (!_eligibleAudio(item, role)) {
        setState(() => _error = (copy) => copy.pfRoleConflict);
        throw const FormatException('Incompatible audio role.');
      }
      setState(() => _media[item.key] = item);
      return AudioSourceChoice(item.key, item.title, AudioSourceKind.file,localAudio:item);
    } finally {
      if (mounted)
        setState(() {
          _busy = false;
          _activeAudioPicker = null;
        });
    }
  }

  Widget _pickAudio(
    String label,
    List<LocalAudio> choices,
    String? selected,
    MediaRole role,
    ValueChanged<String?> select, {
    int? focus,
  }) {
    final verified = focus != null && selected != null && _verifiedFocusSelections[focus] == selected;
    final legacy = selected != null && !verified && !choices.any((item) => item.key == selected);
    return AudioSourceChooser<String>(
    key: ValueKey('personal-source-${focus ?? 'premix'}'),
    label: label,
    selection: selected == null
        ? null
        : AudioSourceChoice(
            selected,
            '${legacy ? '${ocfStrings(context).fjLegacySelected}: ' : ''}${_media[selected]?.title ?? ocfStrings(context).segMissing}',
            verified ? AudioSourceKind.preset : AudioSourceKind.library,
            subtitle: legacy ? ocfStrings(context).fjLegacySourceHelp : null,localAudio:_media[selected],
          ),
    libraryChoices: [
      for (final item in choices)
        AudioSourceChoice(item.key, item.title, AudioSourceKind.library,localAudio:item),
    ],
    auditionSettings: focus == null ? null : widget.focusDownloads?.bedAudition,
    canAudition: (choice) => choices.any((item) => item.key == choice.value &&
        widget.library.isStandalone(item)),
    resolveAudition: (choice) => verifyStandaloneBedForAudition(
        widget.library, choice.value),
    choosePreset: focus == null
        ? null
        : (context) async {
            if (_busy) return null;
            final picked = await pickOfficialFocusBed(context,
              quickDownloads: widget.focusDownloads, library: widget.library,
              level: focus,
            );
            if (!mounted || _busy || picked == null) return null;
            final item = picked.$2;
            if (!isGenericBed(item, acceptedTakeKeys: _accepted.values.map((take) => take.audio).toSet())) return null;
            setState(() {
              _media[item.key] = item;
              _verifiedFocusSelections[focus] = item.key;
            });
            return AudioSourceChoice(item.key, item.title, AudioSourceKind.preset,localAudio:item);
          },
    chooseSources:privateSourceRolesEligible({role})?(ctx)async{
      final item=await pickManagedPrivateSource(ctx,widget.library,{role},audition:widget.focusDownloads?.bedAudition,accepts:(item)=>_eligibleAudio(item,role));
      if(item==null||!mounted)return null;setState(()=>_media[item.key]=item);return AudioSourceChoice(item.key,item.title,AudioSourceKind.library,localAudio:item);
    }:null,
    chooseFile: () => _pickAudioFile(role, label),
    allowNone: true,
    enabled: !_busy || _activeAudioPicker == label,
    onChanged: (choice) => setState(() {
      _error = null;
      select(choice?.value);
    }),
  );
  }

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
      final copy = ocfStrings(context);
      final result = assemblePersonalFunction(
        plan: plan,
        takes: takes,
        focus10: a,
        focus11: b,
        title: _title.text.trim(),
        sectionTitle: copy.localeName == 'en'
            ? null
            : (section) => personalSectionTitle(copy, section),
        playSleep: _sleep,
        leaveAsleep: _leave,
        premixedPreparation: _chosenPremix,
        templateOrigin: widget.template?.origin,
      );
      Navigator.of(context).pop(result);
    } on FormatException catch (e) {
      setState(() => _error = (copy) => _assemblyError(copy, e.message));
    }
  }

  String _assemblyError(AppLocalizations copy, String message) {
    if (copy.localeName == 'en') return message;
    final voiceBoundary = RegExp(
      r'^A voice clip runs past the end of “(.+)”\.$',
    ).firstMatch(message);
    if (voiceBoundary != null)
      return copy.pfVoicePastEnd(voiceBoundary.group(1)!);
    return switch (message) {
      'Finish selecting the sound beds and confirm your ending and preparation choices.' =>
        copy.pfChooseOptions,
      'Choose usable local sound beds for Focus 10 and 11.' =>
        copy.pfChooseBeds,
      'Choose a premixed preparation recording.' => copy.pfChoosePremix,
      'A spoken line crosses an editable block boundary.' =>
        copy.pfTimingOverlap,
      'Unknown OCF session section.' => copy.pfUnknownSection,
      'Record the preparation for this function to keep its guided exercises in order.' =>
        copy.pfRequiresOwnPrep,
      'Leave asleep requires the sleep stage.' => copy.pfNeedsSleep,
      'The selected premixed preparation cannot fit.' =>
        copy.pfPremixDoesNotFit,
      'The Personal Function plan has broken timing links.' =>
        copy.pfTimingLinks,
      'A required spoken take is missing.' => copy.pfMissingTake,
      'The recorded takes overlap or exceed the timeline limit.' =>
        copy.pfTakesOverlap,
      'Use a name between 1 and 120 characters.' => copy.pfInvalidName,
      'Select an audio file from the library.' => copy.pfInvalidAudio,
      'Set a time between zero and 24 hours.' => copy.pfInvalidTime,
      'Set audio levels between zero and 100%.' => copy.pfInvalidLevels,
      'Choose a bed and duration, or add voice to fit.' => copy.pfInvalidBlock,
      _ => copy.pfAssembleFailed,
    };
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final catalog = _catalog;
    final back = Navigator.canPop(context)
        ? NamedPageBack(
            widget.template == null ? copy.pfBackCreate : copy.pfBack,
          )
        : null;
    final plan = catalog?.functions.where((f) => f.id == _id).firstOrNull;
    if (catalog == null || plan == null)
      return Scaffold(
        appBar: AppBar(
          leading: back,
          title: Text(widget.template == null ? copy.pfTitle : copy.pfCustom),
        ),
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!(copy)),
                    TextButton(
                      onPressed: _busy ? null : () => _load(initial: true),
                      child: Text(copy.pfRetry),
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
    final acceptedKeys = _accepted.values.map((take) => take.audio).toSet();
    final beds = _media.values
        .where((a) => isSignalBed(a, acceptedTakeKeys: acceptedKeys))
        .toList();
    final premixes = _media.values
        .where(
          (a) =>
              a.role == MediaRole.completeRecording &&
              !isScriptedTake(a, acceptedTakeKeys: acceptedKeys),
        )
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
        title: Text(_displayLabel(copy, plan, key)),
        subtitle: Text(recorded ? copy.pfAcceptedTake : copy.pfNeedsTake),
        leading: Icon(recorded ? Icons.check_circle_outline : Icons.mic_none),
        onTap: _busy ? null : () => _prompt(plan, p),
        trailing: const Icon(Icons.chevron_right),
      );
    }

    return Scaffold(
      appBar: AppBar(
        leading: back,
        title: Text(widget.template == null ? copy.pfTitle : copy.pfCustom),
        actions: const [AppHelpButton(AppHelpTopic.voices)],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(copy.pfSetupHelp),
            const SizedBox(height: 12),
            if (widget.template case final seed?)
              Text(copy.pfSeedHelp(seed.origin.label))
            else
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.pfTemplate),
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
                    _title.text = _starterTitle(picked);
                    _confirmedSleepCloser = false;
                    if (!picked.supportsPremixedPreparation) {
                      _premix = null;
                      _confirmedPremix = false;
                    }
                  });
                },
              ),
            televisionTextField(
              controller: _title,
              decoration: InputDecoration(labelText: copy.pfSessionName),
              maxLength: 120,
            ),
            Text(copy.managedSourceImportHelp),
            _pickAudio(
              copy.pfFocusBed(10),
              beds,
              _focus10,
              MediaRole.signalBed,
              (k) => _focus10 = k,
              focus: 10,
            ),
            _pickAudio(
              copy.pfFocusBed(11),
              beds,
              _focus11,
              MediaRole.signalBed,
              (k) => _focus11 = k,
              focus: 11,
            ),
            DropdownButtonFormField<_Ending>(
              initialValue: _ending,
              isExpanded: true,
              decoration: InputDecoration(labelText: copy.pfEnding),
              items: [
                DropdownMenuItem(
                  value: _Ending.waking,
                  child: Text(copy.pfSleepWake),
                ),
                DropdownMenuItem(
                  value: _Ending.wakingWithoutSleep,
                  child: Text(copy.pfWakeOnly),
                ),
                DropdownMenuItem(
                  value: _Ending.leaveAsleep,
                  child: Text(copy.pfLeaveAsleep),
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
                title: Text(copy.pfSleepConfirm),
                subtitle: Text(copy.pfSleepHelp),
                value: _confirmedSleepCloser,
                onChanged: _busy
                    ? null
                    : (v) => setState(() => _confirmedSleepCloser = v == true),
              ),
            if (plan.supportsPremixedPreparation)
              ExpansionTile(
                title: Text(copy.pfPremix),
                children: [
                  Text(copy.pfPremixHelp),
                  _pickAudio(
                    copy.pfPrepExcerpt,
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
                      title: Text(copy.pfPremixConfirm),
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
                      child: Text(copy.pfUsePrompts),
                    ),
                  ],
                ],
              ),
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(copy.pfReadyCount(count, required.length)),
            ),
            for (final key in plan.slots.values.where(required.contains))
              row(key),
            if (extras.isNotEmpty)
              ExpansionTile(
                title: Text(copy.pfPracticeCount(ready(extras), extras.length)),
                children: extras.map(row).toList(),
              ),
            ExpansionTile(
              title: Text(copy.pfSharedCount(ready(shared), shared.length)),
              children: shared.map(row).toList(),
            ),
            if (_error != null)
              Semantics(liveRegion: true, child: Text(_error!(copy))),
            FilledButton(
              onPressed: _busy || count != required.length
                  ? null
                  : () => _assemble(plan, required),
              child: Text(copy.pfReview),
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
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final functions = [
      for (final f in widget.functions)
        if (f.title.toLowerCase().contains(_query) ||
            f.id.toLowerCase().contains(_query))
          f,
    ]..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    return Scaffold(
      appBar: AppBar(title: Text(copy.pfChoose)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: TelevisionSearchField(
                decoration: InputDecoration(
                  labelText: copy.pfSearch,
                  prefixIcon: const Icon(Icons.search),
                ),
                textInputAction: TextInputAction.search,
                onChanged: (text) =>
                    setState(() => _query = text.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: functions.isEmpty
                  ? Center(child: Text(copy.pfNoMatch))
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
    required this.wordingLocale,
    required this.variants,
    required this.pinRecorder,
  });
  final String label, original, initial;
  final Locale? wordingLocale;
  final Map<String, String> variants;
  final bool pinRecorder;

  @override
  State<_PromptEditor> createState() => _PromptEditorState();
}

/// Attribute only the known source text, not the form's UI-language label,
/// buttons, or arbitrary edited words whose language has not been declared.
class _SourceWordingController extends TextEditingController {
  _SourceWordingController({
    required String initial,
    required this.original,
    required this.sourceLocale,
  }) : super(text: initial);

  final String original;
  final Locale? sourceLocale;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final span = super.buildTextSpan(
      context: context,
      style: style,
      withComposing: withComposing,
    );
    // Keep the controller's selection/composing spans and styling intact.
    return sourceLocale != null && text == original
        ? TextSpan(locale: sourceLocale, children: [span])
        : span;
  }
}

class _PromptEditorState extends State<_PromptEditor> {
  late final _input = _SourceWordingController(
    initial: widget.initial,
    original: widget.original,
    sourceLocale: widget.wordingLocale,
  );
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
  Widget build(BuildContext context) {
    final copy = ocfStrings(context);
    final open = FilledButton(
      onPressed: _input.text.trim().isEmpty ? null : () => _submit(true),
      child: Text(copy.pfOpenRecorder),
    );
    return Scaffold(
      bottomNavigationBar: widget.pinRecorder
          ? SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: open,
            )
          : null,
      appBar: AppBar(
        leading: NamedPageBack(copy.pfBackSetup),
        title: Text(widget.label),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(copy.pfWordingHelp),
            televisionTextField(
              controller: _input,
              minLines: 4,
              maxLines: 12,
              maxLength: 16000,
              decoration: InputDecoration(labelText: copy.pfWords),
              onChanged: (_) => setState(() {}),
            ),
            TextButton(
              onPressed: () => setState(() => _input.text = widget.original),
              child: Text(copy.pfRestore),
            ),
            for (final variant in widget.variants.entries)
              OutlinedButton(
                onPressed: () => setState(() => _input.text = variant.key),
                child: Text(copy.pfAcceptedWords(variant.value)),
              ),
            OutlinedButton(
              onPressed: _input.text.trim().isEmpty
                  ? null
                  : () => _submit(false),
              child: Text(copy.pfUseWords),
            ),
            if (!widget.pinRecorder) open,
          ],
        ),
      ),
    );
  }
}
