// SPDX-License-Identifier: Apache-2.0
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'accepted_voice_takes_page.dart';
import 'engine.dart';
import 'l10n/strings.dart';
import 'listening_help.dart';
import 'media.dart';
import 'personal_draft_catalog.dart';
import 'personal_plan.dart';
import 'personal_takes.dart';
import 'recording.dart';

List<PersonalPromptRow> reusableVoicePrompts(PersonalFunctionCatalog catalog) =>
    [
      for (final key in {
        for (final plan in catalog.functions)
          for (final key in plan.promptKeys)
            if (!plan.isFunctionPrompt(key) &&
                (key.startsWith('hplus.shared.') ||
                    key.startsWith('hplus.optional.')))
              key,
      })
        catalog.prompts[key]!,
    ];

typedef SharedVoiceProgress = ({
  List<PersonalPromptRow> prompts,
  Set<TakePrompt> ready,
});

SharedVoiceProgress inspectSharedVoiceProgress(
  PersonalFunctionCatalog catalog,
  Map<TakePrompt, AcceptedTake> takes,
  Set<String> savedNarration,
) {
  final prompts = reusableVoicePrompts(catalog);
  return (
    prompts: prompts,
    ready: {
      for (final prompt in prompts)
        if (savedNarration.contains(takes[prompt.identity()]?.audio))
          prompt.identity(),
    },
  );
}

Future<void> openSharedVoiceSetup(
  BuildContext context,
  ManagedLibrary library,
  NativeEngine engine, {
  PersonalDraftLoader? draftLoader,
}) async {
  final locale = Localizations.localeOf(context).toLanguageTag();
  PersonalFunctionCatalog? catalog;
  final index = PersonalTakeIndex(library.root);
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      settings: const RouteSettings(name: 'create/shared-voice'),
      builder: (context) => SharedVoiceSetupPage(
        load: () async {
          final active = catalog ??= await loadPersonalRecordingCatalog(
            PersonalFunctionCatalog.decode(
              await rootBundle.loadString('assets/personal/en-US.json'),
            ),
            locale: locale,
            loader: draftLoader,
          );
          final takes = await index.entries();
          final narration = {
            for (final item in await library.list())
              if (item.role == MediaRole.narration) item.key,
          };
          return inspectSharedVoiceProgress(active, takes, narration);
        },
        manage: (context) => Navigator.of(context).push<void>(
          MaterialPageRoute(
            settings: const RouteSettings(name: 'create/shared-voice/manage'),
            builder: (_) => AcceptedVoiceTakesPage(
              load: () async {
                final entries = await index.entries();
                final titles = {
                  for (final item in await library.list())
                    if (item.role == MediaRole.narration) item.key: item.title,
                };
                return [
                  for (final entry in entries.entries)
                    (
                      prompt: entry.key,
                      take: entry.value,
                      title: titles[entry.value.audio],
                    ),
                ];
              },
              unassign: (prompt, audio) =>
                  index.unassign(prompt, expectedAudio: audio),
            ),
          ),
        ),
        record: (context, prompt) async {
          await Navigator.of(context).push<LocalAudio>(
            MaterialPageRoute(
              builder: (_) => RecordingPage(
                library: library,
                engine: engine,
                guided: (
                  name: sharedVoiceLabel(prompt),
                  wording: prompt.text,
                  prompt: prompt.identity(),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

String sharedVoiceLabel(PersonalPromptRow prompt) {
  final words = prompt.key
      .split('.')
      .skip(2)
      .where((word) => word != 'v3')
      .join(' ')
      .replaceAll('-', ' ');
  return '${words[0].toUpperCase()}${words.substring(1)}';
}

class SharedVoiceSetupPage extends StatefulWidget {
  const SharedVoiceSetupPage({
    super.key,
    required this.load,
    required this.record,
    this.manage,
  });
  final Future<SharedVoiceProgress> Function() load;
  final Future<void> Function(BuildContext, PersonalPromptRow) record;
  final Future<void> Function(BuildContext)? manage;

  @override
  State<SharedVoiceSetupPage> createState() => _SharedVoiceSetupPageState();
}

class _SharedVoiceSetupPageState extends State<SharedVoiceSetupPage> {
  SharedVoiceProgress? _progress;
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final progress = await widget.load();
      if (mounted) {
        setState(() {
          _progress = progress;
          _error = null;
        });
      }
    } on PersonalDraftUnavailable catch (error) {
      if (mounted) {
        final copy = ocfStrings(context);
        setState(() {
          _progress = null;
          _error = error.reason == PersonalDraftFailure.notBundled
              ? copy.personalDraftNotBundled
              : copy.personalDraftInvalid;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not check your saved takes. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _record(PersonalPromptRow prompt) async {
    if (_busy || _error != null) return;
    setState(() => _busy = true);
    try {
      await widget.record(context, prompt);
      if (mounted) await _load();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error =
              'Could not open the recorder. Your saved takes are unchanged.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final next = progress?.prompts
        .where((prompt) => !progress.ready.contains(prompt.identity()))
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(ocfStrings(context).sharedVoice),
        actions: const [AppHelpButton(AppHelpTopic.voices)],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          child: TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Done for now'),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (progress != null)
                Text(
                  '${progress.ready.length} of ${progress.prompts.length} shared takes ready',
                ),
              if (_busy) const LinearProgressIndicator(),
              if (_error case final error?) ...[
                Semantics(liveRegion: true, child: Text(error)),
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () {
                          setState(() => _busy = true);
                          _load();
                        },
                  child: const Text('Try again'),
                ),
              ],
              if (next != null)
                FilledButton.icon(
                  onPressed: _busy || _error != null
                      ? null
                      : () => _record(next),
                  icon: const Icon(Icons.mic_none),
                  label: Text('Record next: ${sharedVoiceLabel(next)}'),
                ),
              if (progress != null && next == null)
                const Text('All standard shared takes are ready.'),
              const Text(
                'Record these standard prompts once, then reuse them in Personal Functions. Do as many as you like and come back any time. Function-specific scripts stay in the builder.',
              ),
              if (widget.manage case final manage?)
                OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () async {
                          setState(() => _busy = true);
                          try {
                            await manage(context);
                          } finally {
                            if (mounted) await _load();
                          }
                        },
                  icon: const Icon(Icons.tune),
                  label: Text(ocfStrings(context).acceptedTakesTitle),
                ),
              const SizedBox(height: 12),
              if (progress != null)
                ExpansionTile(
                  title: const Text('See individual shared prompts'),
                  children: [
                    for (final prompt in progress.prompts)
                      ListTile(
                        title: Text(sharedVoiceLabel(prompt)),
                        subtitle: Text(
                          progress.ready.contains(prompt.identity())
                              ? 'Accepted take ready'
                              : 'Needs a take',
                        ),
                        onTap: _busy || _error != null
                            ? null
                            : () => _record(prompt),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
